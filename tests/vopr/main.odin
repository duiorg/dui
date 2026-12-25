// Deterministic simulation of apps made with dui: a seed picks a random but believable use of
// each app, the clock and everything outside the UI are faked, and after each step the screen
// and the app's state must match a model. `mise run vopr` runs new seeds until stopped, and
// `mise run test:vopr` a fixed set.
//   vopr                        the fixed seeds, as `mise run test` does
//   vopr --pixels               draw and compare the final frames of a few solo seeds
//   vopr soak [seconds] [app]   new seeds until time is up, or forever
//   vopr APP [SEED]             one seed, printing what it does
//   vopr FILE                   replays a saved scenario
//   vopr digest OUT [app]       what every build puts out, hashed (digest.odin)
package vopr

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:sync"
import "core:thread"
import "core:time"

EXIT_FAILED :: 3
STEPS :: 150
SEEDS :: 8
// Seeds one job runs: persistent workers have zero spawn cost, so 1 balances slow apps best.
CHUNK :: 1
// Seeds a soak job runs before checking the clock.
SOAK_CHUNK :: 2
// Saved scenarios one job replays.
SAVED_CHUNK :: 6
HANG_SECONDS :: 30
OUT_DIR :: "build/vopr"
SAVED_DIR :: "tests/vopr/saved"

scenario_find :: proc(name: string) -> ^Scenario {
	for scenario in SCENARIOS {
		if scenario.name == name do return scenario
	}
	return nil
}

main :: proc() {
	context.assertion_failure_proc = crash_report
	args := os.args[1:]
	if len(args) == 0 {
		os.exit(fixed_run())
	}

	switch args[0] {
	case "--worker":
		worker_main()
	case "--pixels":
		require_pixels = true
		child_seeds({"random", "1", "8", "60", "0"})
		if pixel_checks == 0 {
			fmt.eprintln("no solo frames were drawn")
			os.exit(EXIT_FAILED)
		}
	case "--seeds":
		child_seeds(args[1:])
	case "--a11y-off":
		a11y_off_child(args[1:])
	case "--record":
		child_record(args[1:])
	case "--replay":
		child_replay(args[1:], saved = true)
	case "--replay-reduced":
		child_replay(args[1:], saved = false)
	case "--pictures":
		shot_path = strings.trim_suffix(args[1], ".txt")
		child_replay(args[1:], saved = true)
	case "soak":
		os.exit(soak(args[1:]))
	case "digest":
		os.exit(digest_main(args[1:]))
	case "--digest", "--digest-builds", "--digest-text":
		digest_child(args)
	case:
		os.exit(seed_or_file_run(args))
	}
}

// Child processes: each runs a few seeds and reports on standard output, so a crash or a hang
// takes down only itself and the parent can say which seed did it.

int_arg :: proc(text: string) -> int {
	value, ok := strconv.parse_int(text)
	if !ok {
		fmt.eprintfln("not a number: %q", text)
		os.exit(2)
	}
	return value
}

say :: proc(format: string, args: ..any) {
	line := fmt.aprintf(format, ..args)
	defer delete(line)
	_, _ = os.write_string(os.stdout, line)
	_, _ = os.write_string(os.stdout, "\n")
}

// APP FIRST COUNT STEPS [REPEAT]: REPEAT 0 leaves out running the first seed twice.
child_seeds :: proc(args: []string) {
	scenario := scenario_find(args[0])
	first := int_arg(args[1])
	seed_count := int_arg(args[2])
	steps := int_arg(args[3])
	repeat := len(args) < 5 || int_arg(args[4]) != 0
	watchdog_start()

	totals := make(map[string]int)
	for seed in first ..< first + seed_count {
		say("seed %d", seed)
		config := config_pick(scenario, u64(seed))
		actions := make([dynamic]Action)
		trace := seed_run(config, steps, &actions, &totals)
		if seed == first && repeat {
			// Same actions, same result: nothing outside the seed may decide anything.
			again := actions_run(config, actions[:])
			if again != trace {
				say("failure a seed replays the same")
				say("detail %x the first time, %x the second", trace, again)
				os.exit(EXIT_FAILED)
			}
		}
		delete(actions)
	}
	for name, total in totals do say("count %d %s", total, name)
	delete(totals)
}

report_and_exit :: proc(run: ^Run) {
	if !run.failed do return

	say("failure %s", run.failure)
	say("detail step %d, %s: %s", run.step - 1, action_string(run.last), run.detail)
	os.exit(EXIT_FAILED)
}

seed_run :: proc(
	config: Config,
	steps: int,
	actions: ^[dynamic]Action,
	totals: ^map[string]int,
	record: ^os.File = nil,
	verbose := false,
) -> u64 {
	run := new(Run)
	defer free(run)
	run_start(run, config, record)
	report_and_exit(run)
	// Edits built together with the next one take no step of their own.
	for taken := 0; taken < steps; {
		sync.atomic_add(&progress, 1)
		action := action_next(run)
		// The label lives in the frame that showed it.
		action.label = strings.clone(action.label)
		action.text = strings.clone(action.text)
		append(actions, action)
		if verbose do say("%4d  %s", run.step, action_string(action))
		run_step(run, action)
		if !run.unbuilt do taken += 1
		report_and_exit(run)
	}
	run.record = nil
	run_settle(run)
	report_and_exit(run)
	if totals != nil {
		for name, amount in run.counts do totals[strings.clone(name)] += amount
		totals["builds"] += run.builds
		totals["steps"] += run.step
	}
	trace := run.trace
	run_stop(run)
	return trace
}

actions_run :: proc(config: Config, actions: []Action, saved := false) -> u64 {
	run := new(Run)
	defer free(run)
	run.saved = saved
	run_start(run, config)
	report_and_exit(run)
	for action in actions {
		sync.atomic_add(&progress, 1)
		run_step(run, action)
		report_and_exit(run)
	}
	run_settle(run)
	report_and_exit(run)
	trace := run.trace
	run_stop(run)
	return trace
}

child_record :: proc(args: []string) {
	watchdog_start()
	config := config_pick(scenario_find(args[0]), u64(int_arg(args[1])))
	file, err := os.create(args[3])
	if err != nil {
		fmt.eprintfln("cannot write %s: %v", args[3], err)
		os.exit(2)
	}
	_, _ = os.write_string(file, fmt.tprintf("%s\n", config_line(config)))
	actions: [dynamic]Action
	seed_run(config, int_arg(args[2]), &actions, nil, file)
}

// Each file in turn, until one fails. While a scenario is being reduced, a step may have lost its
// control along with the steps before it.
child_replay :: proc(paths: []string, saved: bool) {
	watchdog_start()
	for path in paths {
		say("file %s", path)
		config, actions, ok := scenario_read(path)
		if !ok do os.exit(2)

		actions_run(config, actions[:], saved)
		delete(actions)
		free_all(context.temp_allocator)
	}
}

progress: int
watchdog_started: bool
watchdog_busy: bool

watchdog_start :: proc() {
	if sync.atomic_exchange(&watchdog_started, true) do return
	sync.atomic_store(&watchdog_busy, true)
	watch :: proc() {
		seen := -1
		for {
			if !sync.atomic_load(&watchdog_busy) {
				seen = -1
				time.sleep(100 * time.Millisecond)
				continue
			}
			now := sync.atomic_load(&progress)
			if now == seen {
				say("failure a step finishes")
				say("detail one has been running for %d s", HANG_SECONDS)
				os.exit(EXIT_FAILED)
			}
			seen = now
			time.sleep(HANG_SECONDS * time.Second)
		}
	}
	thread.create_and_start(watch)
}

worker_main :: proc() {
	watchdog_start()
	sync.atomic_store(&watchdog_busy, false)
	line_buf: [dynamic]u8
	read_buf: [4096]u8
	for {
		n, err := os.read(os.stdin, read_buf[:])
		if n <= 0 || err != nil do break
		for b in read_buf[:n] {
			if b != '\n' {
				append(&line_buf, b)
				continue
			}
			line := strings.trim_right(string(line_buf[:]), "\r")
			if line == "quit" do return
			if line != "" {
				args := strings.split(line, "\t", context.allocator)
				sync.atomic_add(&progress, 1)
				sync.atomic_store(&watchdog_busy, true)
				switch args[0] {
				case "--seeds":
					child_seeds(args[1:])
				case "--a11y-off":
					a11y_off_child(args[1:])
				case "--replay":
					child_replay(args[1:], saved = true)
				case "--digest", "--digest-builds", "--digest-text":
					digest_child(args)
				}
				sync.atomic_store(&watchdog_busy, false)
				delete(args)
				say("done")
				free_all(context.temp_allocator)
			}
			clear(&line_buf)
		}
	}
}

worker_count :: proc() -> int {
	if text := os.get_env("VOPR_WORKERS", context.temp_allocator); text != "" {
		if n, ok := strconv.parse_int(text); ok && n > 0 do return n
	}
	return max(os.get_processor_core_count(), 1)
}

// Saved scenarios: a first line with the setup, then one action a line.

config_line :: proc(config: Config) -> string {
	return fmt.tprintf(
		"# %s seed=%d platform=%v size=%d,%d motion=%d forced=%v",
		config.scenario,
		config.seed,
		config.platform,
		config.size.x,
		config.size.y,
		config.motion,
		config.forced,
	)
}

scenario_read :: proc(path: string) -> (Config, [dynamic]Action, bool) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil {
		fmt.eprintfln("cannot read %s: %v", path, err)
		return {}, nil, false
	}

	config: Config
	actions: [dynamic]Action
	text := string(data)
	for line in strings.split_lines_iterator(&text) {
		if strings.has_prefix(line, "# ") && config.scenario == "" {
			config = config_parse(line[2:]) or_break
			continue
		}
		if line == "" || line[0] == '#' do continue

		action, ok := action_parse(line)
		if !ok {
			fmt.eprintfln("%s: bad action: %s", path, line)
			return {}, nil, false
		}
		append(&actions, action)
	}
	if scenario_find(config.scenario) == nil {
		fmt.eprintfln("%s: no such app: %q", path, config.scenario)
		return {}, nil, false
	}
	return config, actions, true
}

config_parse :: proc(line: string) -> (config: Config, ok: bool) {
	words := strings.fields(line)
	if len(words) == 0 do return {}, false

	config.scenario = words[0]
	for word in words[1:] {
		equals := strings.index_byte(word, '=')
		if equals < 0 do return {}, false

		value := word[equals + 1:]
		switch word[:equals] {
		case "seed":
			config.seed = strconv.parse_u64(value) or_return
		case "platform":
			config.platform = reflect.enum_from_name(dui.Platform, value) or_return
		case "size":
			config.size = pair_parse(value) or_return
		case "motion":
			config.motion = strconv.parse_int(value) or_return
		case "forced":
			config.forced = strconv.parse_bool(value) or_return
		}
	}
	return config, true
}

// The parent: hands out seeds to children, adds up what they reached, and reduces a failure.

Child_Result :: struct {
	ok:      bool,
	seed:    int,
	// The saved scenario it was replaying last.
	file:    string,
	failure: string,
	detail:  string,
	counts:  map[string]int,
	digest:  string,
	// Files with what it showed before and after the frame that broke a rule.
	shots:   [dynamic]string,
}

child_run :: proc(args: []string) -> Child_Result {
	self, path_err := os.get_executable_path(context.allocator)
	if path_err != nil {
		fmt.eprintfln("cannot find this program: %v", path_err)
		os.exit(2)
	}
	command := slice.concatenate([][]string{{self}, args})
	state, stdout, stderr, err := process_run(command)
	if err != nil {
		fmt.eprintfln("cannot run %v: %v", command, err)
		os.exit(2)
	}

	result := Child_Result {
		ok   = state.exit_code == 0 && state.success,
		seed = -1,
	}
	text := string(stdout)
	for line in strings.split_lines_iterator(&text) {
		space := strings.index_byte(line, ' ')
		if space < 0 do continue

		rest := line[space + 1:]
		switch line[:space] {
		case "seed":
			result.seed, _ = strconv.parse_int(rest)
		case "file":
			result.file = rest
		case "failure":
			result.failure = rest
		case "detail":
			result.detail = rest
		case "digest":
			result.digest = rest
		case "picture":
			append(&result.shots, rest)
		case "count":
			name_at := strings.index_byte(rest, ' ')
			amount, _ := strconv.parse_int(rest[:name_at])
			result.counts[rest[name_at + 1:]] += amount
		}
	}
	if !result.ok && result.failure == "" {
		// A trap, such as an index out of range: Odin says where on standard error.
		errors := string(stderr)
		first, _ := strings.split_lines_iterator(&errors)
		where_end := strings.index_byte(first, ')')
		where_start := strings.last_index_any(first[:max(where_end, 0)], "/\\")
		result.failure = "crash"
		if where_end > 0 do result.failure = fmt.aprintf("crash at %s", first[where_start + 1:where_end + 1])
		result.detail = first
	}
	return result
}

// os.process_exec polls both pipes without blocking, which keeps a core busy for each child it
// waits on. Here standard output is read as it comes, and standard error goes to a file.
process_run :: proc(
	command: []string,
) -> (
	state: os.Process_State,
	stdout: []u8,
	stderr: []u8,
	err: os.Error,
) {
	errors := os.create_temp_file("", "vopr-stderr-*") or_return
	defer os.close(errors)
	defer os.remove(os.name(errors))
	out_read, out_write := os.pipe() or_return
	defer os.close(out_read)

	process, start_err := os.process_start(
		{command = command, stdout = out_write, stderr = errors},
	)
	os.close(out_write)
	if start_err != nil do return {}, nil, nil, start_err

	output: [dynamic]u8
	buffer: [4096]u8
	for {
		read, read_err := os.read(out_read, buffer[:])
		if read <= 0 || read_err != nil do break
		append(&output, ..buffer[:read])
	}
	exited := os.process_wait(process) or_return
	_ = os.seek(errors, 0, .Start) or_return
	error_text := os.read_entire_file(errors, context.allocator) or_return
	return exited, output[:], error_text, nil
}

Job :: struct {
	args:     []string,
	scenario: ^Scenario,
	name:     string,
	result:   Child_Result,
}

Persistent_Worker :: struct {
	self:    string,
	process: os.Process,
	in_w:    ^os.File,
	out_r:   ^os.File,
	errors:  ^os.File,
	buf:     [dynamic]u8,
	alive:   bool,
}

worker_spawn_lock: sync.Mutex

worker_start :: proc(w: ^Persistent_Worker) -> bool {
	if w.self == "" {
		self, err := os.get_executable_path(context.allocator)
		if err != nil do return false
		w.self = self
	}
	sync.mutex_lock(&worker_spawn_lock)
	defer sync.mutex_unlock(&worker_spawn_lock)

	errors, err0 := os.create_temp_file("", "vopr-stderr-*")
	if err0 != nil do return false
	in_r, in_w, err1 := os.pipe()
	if err1 != nil {
		os.close(errors)
		os.remove(os.name(errors))
		return false
	}
	out_r, out_w, err2 := os.pipe()
	if err2 != nil {
		os.close(in_r)
		os.close(in_w)
		os.close(errors)
		os.remove(os.name(errors))
		return false
	}
	process, start_err := os.process_start(
		{command = {w.self, "--worker"}, stdin = in_r, stdout = out_w, stderr = errors},
	)
	os.close(in_r)
	os.close(out_w)
	if start_err != nil {
		os.close(in_w)
		os.close(out_r)
		os.close(errors)
		os.remove(os.name(errors))
		return false
	}
	w.process = process
	w.in_w = in_w
	w.out_r = out_r
	w.errors = errors
	clear(&w.buf)
	w.alive = true
	return true
}

worker_close :: proc(w: ^Persistent_Worker) -> (state: os.Process_State, stderr: []u8) {
	if !w.alive do return
	w.alive = false
	_, _ = os.write_string(w.in_w, "quit\n")
	os.close(w.in_w)
	os.close(w.out_r)
	state, _ = os.process_wait(w.process)
	_, _ = os.seek(w.errors, 0, .Start)
	stderr, _ = os.read_entire_file(w.errors, context.allocator)
	err_path := os.name(w.errors)
	os.close(w.errors)
	os.remove(err_path)
	return
}

worker_parse_line :: proc(result: ^Child_Result, line: string) {
	space := strings.index_byte(line, ' ')
	if space < 0 do return

	rest := line[space + 1:]
	switch line[:space] {
	case "seed":
		result.seed, _ = strconv.parse_int(rest)
	case "file":
		result.file = strings.clone(rest)
	case "failure":
		result.failure = strings.clone(rest)
	case "detail":
		result.detail = strings.clone(rest)
	case "digest":
		result.digest = strings.clone(rest)
	case "count":
		name_at := strings.index_byte(rest, ' ')
		if name_at > 0 {
			amount, _ := strconv.parse_int(rest[:name_at])
			result.counts[strings.clone(rest[name_at + 1:])] += amount
		}
	}
}

worker_exec :: proc(w: ^Persistent_Worker, args: []string) -> Child_Result {
	if !w.alive && !worker_start(w) {
		return child_run(args)
	}
	cmd := strings.join(args, "\t", context.temp_allocator)
	line_out := fmt.tprintf("%s\n", cmd)
	if _, write_err := os.write_string(w.in_w, line_out); write_err != nil {
		_, _ = worker_close(w)
		return child_run(args)
	}

	result := Child_Result {
		ok   = false,
		seed = -1,
	}
	read_buf: [4096]u8
	for {
		for idx := 0; idx < len(w.buf); idx += 1 {
			if w.buf[idx] != '\n' do continue
			line := strings.trim_right(string(w.buf[:idx]), "\r")
			done := line == "done"
			if !done do worker_parse_line(&result, line)
			rem := len(w.buf) - idx - 1
			if rem > 0 do copy(w.buf[:rem], w.buf[idx + 1:])
			resize(&w.buf, rem)
			if done {
				result.ok = true
				return result
			}
			idx = -1
		}
		n, err := os.read(w.out_r, read_buf[:])
		if n <= 0 || err != nil do break
		append(&w.buf, ..read_buf[:n])
	}

	_, stderr := worker_close(w)
	if result.failure == "" {
		errors := string(stderr)
		first, _ := strings.split_lines_iterator(&errors)
		where_end := strings.index_byte(first, ')')
		where_start := strings.last_index_any(first[:max(where_end, 0)], "/\\")
		result.failure = "crash"
		if where_end > 0 do result.failure = fmt.aprintf("crash at %s", first[where_start + 1:where_end + 1])
		result.detail = first
	}
	return result
}

jobs_run :: proc(jobs: []Job) {
	Shared :: struct {
		jobs: []Job,
		next: int,
	}
	shared := Shared{jobs, 0}
	work :: proc(shared: ^Shared) {
		w: Persistent_Worker
		defer {
			_, _ = worker_close(&w)
			delete(w.buf)
		}
		for {
			at := sync.atomic_add(&shared.next, 1)
			if at >= len(shared.jobs) do return

			job := &shared.jobs[at]
			job.result = worker_exec(&w, job.args)
			free_all(context.temp_allocator)
		}
	}
	workers := make([dynamic]^thread.Thread)
	for _ in 0 ..< min(len(jobs), worker_count()) {
		append(
			&workers,
			thread.create_and_start_with_poly_data(&shared, work, runtime.default_context()),
		)
	}
	for worker in workers {
		thread.join(worker)
		thread.destroy(worker)
	}
	delete(workers)
}

job_seeds :: proc(scenario: ^Scenario, first, seed_count, steps: int, repeat := true) -> Job {
	args := make([]string, 6)
	args[0] = "--seeds"
	args[1] = scenario.name
	args[2] = fmt.aprint(first)
	args[3] = fmt.aprint(seed_count)
	args[4] = fmt.aprint(steps)
	args[5] = fmt.aprint(int(repeat))
	return {args = args, scenario = scenario, name = scenario.name}
}

job_replay :: proc(paths: []string) -> Job {
	args := make([dynamic]string)
	append(&args, "--replay")
	append(&args, ..paths)
	return {args = args[:]}
}

// The saved scenarios, a few to a child, the longest first.
saved_jobs :: proc() -> [dynamic]Job {
	saved, _ := os.read_all_directory_by_path(SAVED_DIR, context.allocator)
	files := make([dynamic]os.File_Info)
	for file in saved {
		if strings.has_suffix(file.name, ".txt") do append(&files, file)
	}
	slice.sort_by(files[:], proc(a, b: os.File_Info) -> bool {return a.size > b.size})
	groups := make([][dynamic]string, (len(files) + SAVED_CHUNK - 1) / SAVED_CHUNK)
	for file, i in files {
		append(&groups[i % len(groups)], file.fullpath)
	}
	jobs := make([dynamic]Job)
	for group in groups {
		append(&jobs, job_replay(group[:]))
	}
	return jobs
}

// A replay that failed stopped at its file: the files after it go in a job of their own.
saved_rest :: proc(job: Job) -> (Job, bool) {
	paths := job.args[1:]
	for path, i in paths {
		if path != job.result.file do continue
		if i + 1 == len(paths) do return {}, false
		return job_replay(paths[i + 1:]), true
	}
	return {}, false
}

scenario_steps :: proc(scenario: ^Scenario) -> int {
	if scenario.steps > 0 do return scenario.steps
	return STEPS
}

fixed_run :: proc() -> int {
	started := time.tick_now()
	jobs := a11y_off_jobs()
	off_count := len(jobs)
	for scenario in SCENARIOS {
		seeds := SEEDS
		if scenario.seeds > 0 do seeds = scenario.seeds
		for first := 1; first <= seeds; first += CHUNK {
			// Once an app is enough to tell whether anything but the seed decides what happens.
			job := job_seeds(scenario, first, CHUNK, scenario_steps(scenario), first == 1)
			append(&jobs, job)
		}
	}
	seed_jobs := len(jobs) - off_count
	saved_count := 0
	for job in saved_jobs() {
		saved_count += len(job.args) - 1
		append(&jobs, job)
	}

	failures := 0
	widgets_init()
	for name in widgets_missing() {
		failures += 1
		fmt.printfln("FAIL dui.%s has no line in tests/vopr/random_widgets.odin", name)
	}
	totals: map[^Scenario]map[string]int
	all_jobs: [dynamic]Job
	for len(jobs) > 0 {
		jobs_run(jobs[:])
		append(&all_jobs, ..jobs[:])
		rest: [dynamic]Job
		for job in jobs {
			if job.args[0] == "--a11y-off" do continue
			if job.scenario == nil {
				if job.result.ok do continue

				failures += 1
				fmt.printfln("FAIL saved %s: %s", path_base(job.result.file), job.result.failure)
				fmt.printfln("     %s", job.result.detail)
				if next, more := saved_rest(job); more do append(&rest, next)
				continue
			}
			if !job.result.ok {
				failures += 1
				failure_report(job)
				continue
			}
			if job.scenario not_in totals do totals[job.scenario] = make(map[string]int)
			reached := &totals[job.scenario]
			for name, amount in job.result.counts do reached[name] += amount
		}
		jobs = rest
	}

	// A seed cut short by a failure reaches less.
	all_passed := failures == 0
	steps, builds := 0, 0
	for scenario in SCENARIOS {
		reached := totals[scenario]
		steps += reached["steps"]
		builds += reached["builds"]
		for minimum in scenario.minimums {
			if reached[minimum.name] >= minimum.count || !all_passed do continue

			failures += 1
			fmt.printfln(
				"FAIL %s reached %q %d times, and needs %d: the generator has stopped going there",
				scenario.name,
				minimum.name,
				reached[minimum.name],
				minimum.count,
			)
		}
	}
	failures += a11y_off_report(all_jobs[:off_count])
	elapsed := time.duration_seconds(time.tick_since(started))
	fmt.printfln(
		"vopr: %d apps, %d seeds, %d saved, %d steps, %d builds in %.1f s: %d failed",
		len(SCENARIOS),
		seed_jobs * CHUNK,
		saved_count,
		steps,
		builds,
		elapsed,
		failures,
	)
	if failures > 0 do return 1
	return 0
}

path_base :: proc(path: string) -> string {
	slash := strings.last_index_any(path, "/\\")
	return path[slash + 1:]
}

// Reduces and prints each failure; the same rule broken in the same app is reported once.
failure_report :: proc(job: Job) {
	@(static) reported: map[string]bool
	key := fmt.aprintf("%s: %s", job.name, job.result.failure)
	if key in reported do return
	reported[key] = true

	fmt.printfln("FAIL %s seed %d: %s", job.name, job.result.seed, job.result.failure)
	fmt.printfln("     %s", job.result.detail)
	reduce(job.scenario, job.result, int_arg(job.args[4]))
}

// New seeds handed out to the cores as each comes free, each app in turn, until time is up.
soak :: proc(args: []string) -> int {
	Soak :: struct {
		mutex:     sync.Mutex,
		reporting: sync.Mutex,
		only:      ^Scenario,
		seconds:   f64,
		started:   time.Tick,
		printed:   time.Tick,
		next_seed: int,
		next_app:  int,
		failures:  int,
		totals:    map[string]int,
	}
	soak_state := Soak {
		started = time.tick_now(),
	}
	for arg in args {
		if scenario := scenario_find(arg); scenario != nil {
			soak_state.only = scenario
		} else {
			soak_state.seconds = f64(int_arg(arg))
		}
	}
	soak_state.printed = soak_state.started
	soak_state.next_seed = int(time.time_to_unix(time.now())) % 1_000_000_000
	fmt.printfln("vopr: new seeds from %d", soak_state.next_seed)

	progress_print :: proc(soak_state: ^Soak) {
		fmt.printfln(
			"vopr: %d seeds, %d steps, %.0f s, %d failed",
			soak_state.totals["seeds"],
			soak_state.totals["steps"],
			time.duration_seconds(time.tick_since(soak_state.started)),
			soak_state.failures,
		)
	}
	work :: proc(soak_state: ^Soak) {
		w: Persistent_Worker
		defer {
			_, _ = worker_close(&w)
			delete(w.buf)
		}
		for {
			sync.mutex_lock(&soak_state.mutex)
			elapsed := time.duration_seconds(time.tick_since(soak_state.started))
			if soak_state.seconds > 0 && elapsed >= soak_state.seconds {
				sync.mutex_unlock(&soak_state.mutex)
				return
			}
			scenario := soak_state.only
			if scenario == nil {
				scenario = SCENARIOS[soak_state.next_app % len(SCENARIOS)]
				soak_state.next_app += 1
			}
			steps := scenario_steps(scenario) * 3
			job := job_seeds(scenario, soak_state.next_seed, SOAK_CHUNK, steps, true)
			soak_state.next_seed += SOAK_CHUNK
			sync.mutex_unlock(&soak_state.mutex)

			job.result = worker_exec(&w, job.args)

			if !job.result.ok {
				// Reducing takes a while: the others go on meanwhile.
				sync.mutex_lock(&soak_state.reporting)
				failure_report(job)
				sync.mutex_unlock(&soak_state.reporting)
			}

			sync.mutex_lock(&soak_state.mutex)
			for name, amount in job.result.counts do soak_state.totals[name] += amount
			soak_state.totals["seeds"] += SOAK_CHUNK
			if !job.result.ok do soak_state.failures += 1
			if time.duration_seconds(time.tick_since(soak_state.printed)) >= 5 {
				soak_state.printed = time.tick_now()
				progress_print(soak_state)
			}
			sync.mutex_unlock(&soak_state.mutex)
			free_all(context.temp_allocator)
		}
	}
	workers := make([dynamic]^thread.Thread)
	for _ in 0 ..< worker_count() {
		worker := thread.create_and_start_with_poly_data(
			&soak_state,
			work,
			runtime.default_context(),
		)
		append(&workers, worker)
	}
	for worker in workers {
		thread.join(worker)
		thread.destroy(worker)
	}
	progress_print(&soak_state)
	if soak_state.failures > 0 do return 1
	return 0
}

seed_or_file_run :: proc(args: []string) -> int {
	if strings.has_suffix(args[0], ".txt") {
		result := child_run({"--pictures", args[0]})
		if result.ok {
			fmt.println("passes")
			return 0
		}
		fmt.printfln("FAIL %s\n     %s", result.failure, result.detail)
		for shot in result.shots do fmt.printfln("     %s", shot)
		return 1
	}

	scenario := scenario_find(args[0])
	if scenario == nil {
		fmt.eprintfln("no such app: %q. There are:", args[0])
		for known in SCENARIOS do fmt.eprintfln("  %s", known.name)
		return 2
	}

	seed := int(time.time_to_unix(time.now())) % 1_000_000_000
	if len(args) > 1 do seed = int_arg(args[1])

	steps := scenario_steps(scenario)
	if len(args) > 2 do steps = int_arg(args[2])

	result := child_run({"--seeds", scenario.name, fmt.aprint(seed), "1", fmt.aprint(steps), "1"})
	if result.ok {
		fmt.printfln("%s seed %d passes", scenario.name, seed)
		names, _ := slice.map_keys(result.counts)
		slice.sort(names)
		for name in names do fmt.printfln("%8d  %s", result.counts[name], name)
		return 0
	}
	result.seed = seed
	fmt.printfln(
		"FAIL %s seed %d: %s\n     %s",
		scenario.name,
		seed,
		result.failure,
		result.detail,
	)
	reduce(scenario, result, steps)
	return 1
}

REDUCE_TIME :: 20 * time.Second

// Drops actions while the same rule still breaks, halves first, then single ones.
reduce :: proc(scenario: ^Scenario, failed: Child_Result, steps: int) {
	_ = os.make_directory_all(OUT_DIR)
	path := fmt.aprintf("%s/%s-%d.txt", OUT_DIR, scenario.name, failed.seed)
	trial := fmt.aprintf("%s.trial", path)
	child_run({"--record", scenario.name, fmt.aprint(failed.seed), fmt.aprint(steps), path})
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil {
		fmt.printfln("     cannot record it: %v", err)
		return
	}

	lines := strings.split_lines(strings.trim_space(string(data)))
	header := lines[0]
	kept := slice.clone_to_dynamic(lines[1:])
	last := failed
	fails := proc(header, trial: string, actions: []string, rule: string) -> (Child_Result, bool) {
		text := strings.concatenate({header, "\n", strings.join(actions, "\n"), "\n"})
		_ = os.write_entire_file(trial, transmute([]u8)text)
		result := child_run({"--replay-reduced", trial})
		return result, !result.ok && result.failure == rule
	}
	if _, same := fails(header, trial, kept[:], failed.failure); !same {
		fmt.printfln(
			"     its recording doesn't fail the same way; run: vopr %s %d",
			scenario.name,
			failed.seed,
		)
		return
	}

	recorded := len(kept)
	started := time.tick_now()
	for chunk := max(1, len(kept) / 2);; chunk = max(1, chunk / 2) {
		removed := false
		for at := 0; at < len(kept) && time.tick_since(started) < REDUCE_TIME; {
			without := make([dynamic]string)
			append(&without, ..kept[:at])
			append(&without, ..kept[min(at + chunk, len(kept)):])
			result, same := fails(header, trial, without[:], failed.failure)
			if same {
				kept = without
				last = result
				removed = true
			} else {
				at += chunk
			}
		}
		if chunk == 1 && !removed do break
		if time.tick_since(started) >= REDUCE_TIME do break
	}

	text := strings.concatenate({header, "\n", strings.join(kept[:], "\n"), "\n"})
	_ = os.write_entire_file(path, transmute([]u8)text)
	_ = os.remove(trial)
	fmt.printfln("     reduced from %d to %d actions, in %s:", recorded, len(kept), path)
	for line in kept do fmt.printfln("       %s", line)
	fmt.printfln("     %s", last.detail)
	for shot in child_run({"--pictures", path}).shots do fmt.printfln("     %s", shot)
	fmt.printfln("     once fixed, keep it: move that file to %s", SAVED_DIR)
}
