// Deterministic simulation of apps made with dui: a seed picks a random but believable use of
// each app, the clock and everything outside the UI are faked, and after each step the screen
// and the app's state must match a model. `mise run vopr` runs new seeds until stopped, and
// `mise run test:vopr` a fixed set.
//   vopr                        the fixed seeds, as `mise run test` does
//   vopr soak [seconds] [app]   new seeds until time is up, or forever
//   vopr APP [SEED]             one seed, printing what it does
//   vopr FILE                   replays a saved scenario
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
// Seeds one child process runs: enough to hide what starting it costs.
CHUNK :: 2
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
	case "--seeds":
		child_seeds(args[1:])
	case "--record":
		child_record(args[1:])
	case "--replay":
		child_replay(args[1])
	case "soak":
		os.exit(soak(args[1:]))
	case:
		os.exit(one(args))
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

child_seeds :: proc(args: []string) {
	scenario := scenario_find(args[0])
	first := int_arg(args[1])
	seed_count := int_arg(args[2])
	steps := int_arg(args[3])
	watchdog_start()

	totals := make(map[string]int)
	for seed in first ..< first + seed_count {
		say("seed %d", seed)
		config := config_pick(scenario, u64(seed))
		actions := make([dynamic]Action)
		trace := seed_run(config, steps, &actions, &totals)
		if seed == first {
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
	for _ in 0 ..< steps {
		sync.atomic_add(&progress, 1)
		action := action_next(run)
		// The label lives in the frame that showed it.
		action.label = strings.clone(action.label)
		action.text = strings.clone(action.text)
		append(actions, action)
		if verbose do say("%4d  %s", run.step, action_string(action))
		run_step(run, action)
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

actions_run :: proc(config: Config, actions: []Action) -> u64 {
	run := new(Run)
	defer free(run)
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

child_replay :: proc(path: string) {
	watchdog_start()
	config, actions, ok := scenario_read(path)
	if !ok do os.exit(2)

	actions_run(config, actions[:])
}

progress: int
watchdog_start :: proc() {
	watch :: proc() {
		seen := -1
		for {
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

// Saved scenarios: a first line with the setup, then one action a line.

config_line :: proc(config: Config) -> string {
	return fmt.tprintf(
		"# %s seed=%d platform=%v size=%d,%d motion=%d",
		config.scenario,
		config.seed,
		config.platform,
		config.size.x,
		config.size.y,
		config.motion,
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
		}
	}
	return config, true
}

// The parent: hands out seeds to children, adds up what they reached, and reduces a failure.

Child_Result :: struct {
	ok:      bool,
	seed:    int,
	failure: string,
	detail:  string,
	counts:  map[string]int,
}

child_run :: proc(args: []string) -> Child_Result {
	self, path_err := os.get_executable_path(context.allocator)
	if path_err != nil {
		fmt.eprintfln("cannot find this program: %v", path_err)
		os.exit(2)
	}
	command := slice.concatenate([][]string{{self}, args})
	state, stdout, stderr, err := os.process_exec({command = command}, context.allocator)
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
		case "failure":
			result.failure = rest
		case "detail":
			result.detail = rest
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

Job :: struct {
	args:     []string,
	scenario: ^Scenario,
	name:     string,
	result:   Child_Result,
}

jobs_run :: proc(jobs: []Job) {
	Shared :: struct {
		jobs: []Job,
		next: int,
	}
	shared := Shared{jobs, 0}
	work :: proc(shared: ^Shared) {
		for {
			at := sync.atomic_add(&shared.next, 1)
			if at >= len(shared.jobs) do return

			job := &shared.jobs[at]
			job.result = child_run(job.args)
		}
	}
	workers := make([dynamic]^thread.Thread)
	for _ in 0 ..< min(len(jobs), os.get_processor_core_count()) {
		append(
			&workers,
			thread.create_and_start_with_poly_data(&shared, work, runtime.default_context()),
		)
	}
	for worker in workers {
		thread.join(worker)
		thread.destroy(worker)
	}
}

job_seeds :: proc(scenario: ^Scenario, first, seed_count, steps: int) -> Job {
	args := make([]string, 5)
	args[0] = "--seeds"
	args[1] = scenario.name
	args[2] = fmt.aprint(first)
	args[3] = fmt.aprint(seed_count)
	args[4] = fmt.aprint(steps)
	return {args = args, scenario = scenario, name = scenario.name}
}

scenario_steps :: proc(scenario: ^Scenario) -> int {
	if scenario.steps > 0 do return scenario.steps
	return STEPS
}

fixed_run :: proc() -> int {
	started := time.tick_now()
	jobs: [dynamic]Job
	for scenario in SCENARIOS {
		for first := 1; first <= SEEDS; first += CHUNK {
			append(&jobs, job_seeds(scenario, first, CHUNK, scenario_steps(scenario)))
		}
	}
	saved, _ := os.read_all_directory_by_path(SAVED_DIR, context.allocator)
	for file in saved {
		if !strings.has_suffix(file.name, ".txt") do continue

		args := make([]string, 2)
		args[0] = "--replay"
		args[1] = file.fullpath
		append(&jobs, Job{args = args, name = file.name})
	}
	jobs_run(jobs[:])

	failures := 0
	totals: map[^Scenario]map[string]int
	for job in jobs {
		if job.scenario == nil {
			if job.result.ok do continue

			failures += 1
			fmt.printfln("FAIL saved %s: %s", job.name, job.result.failure)
			fmt.printfln("     %s", job.result.detail)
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
	elapsed := time.duration_seconds(time.tick_since(started))
	fmt.printfln(
		"vopr: %d apps, %d seeds, %d saved, %d steps, %d builds in %.1f s: %d failed",
		len(SCENARIOS),
		len(SCENARIOS) * SEEDS,
		len(jobs) - len(SCENARIOS) * SEEDS / CHUNK,
		steps,
		builds,
		elapsed,
		failures,
	)
	if failures > 0 do return 1
	return 0
}

// Reduces and prints each failure; the same rule broken in the same app is reported once.
failure_report :: proc(job: Job) {
	@(static) reported: map[string]bool
	key := fmt.aprintf("%s: %s", job.name, job.result.failure)
	if key in reported do return
	reported[key] = true

	fmt.printfln("FAIL %s seed %d: %s", job.name, job.result.seed, job.result.failure)
	fmt.printfln("     %s", job.result.detail)
	reduce(job.scenario, job.result, int_arg(job.args[len(job.args) - 1]))
}

soak :: proc(args: []string) -> int {
	seconds := 0.0
	only: ^Scenario
	for arg in args {
		if scenario := scenario_find(arg); scenario != nil {
			only = scenario
		} else {
			seconds = f64(int_arg(arg))
		}
	}

	started := time.tick_now()
	first := int(time.time_to_unix(time.now())) % 1_000_000_000
	fmt.printfln("vopr: new seeds from %d", first)
	failures := 0
	totals: map[string]int
	for seconds == 0 || time.duration_seconds(time.tick_since(started)) < seconds {
		jobs: [dynamic]Job
		for _ in 0 ..< 4 {
			for scenario in SCENARIOS {
				if only != nil && scenario != only do continue
				append(&jobs, job_seeds(scenario, first, 8, scenario_steps(scenario) * 3))
				first += 8
			}
		}
		jobs_run(jobs[:])
		for job in jobs {
			for name, amount in job.result.counts do totals[name] += amount
			totals["seeds"] += 8
			if job.result.ok do continue

			failures += 1
			failure_report(job)
		}
		fmt.printfln(
			"vopr: %d seeds, %d steps, %.0f s, %d failed",
			totals["seeds"],
			totals["steps"],
			time.duration_seconds(time.tick_since(started)),
			failures,
		)
	}
	if failures > 0 do return 1
	return 0
}

one :: proc(args: []string) -> int {
	if strings.has_suffix(args[0], ".txt") {
		result := child_run({"--replay", args[0]})
		if result.ok {
			fmt.println("passes")
			return 0
		}
		fmt.printfln("FAIL %s\n     %s", result.failure, result.detail)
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

	result := child_run({"--seeds", scenario.name, fmt.aprint(seed), "1", fmt.aprint(steps)})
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
		result := child_run({"--replay", trial})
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
	fmt.printfln("     once fixed, keep it: move that file to %s", SAVED_DIR)
}
