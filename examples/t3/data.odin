package t3

import "core:encoding/json"
import "core:strings"
import "core:time"
import "core:unicode/utf8"

Status :: enum u8 {
	Idle,
	Running,
	Done,
	Error,
}

Msg_Kind :: enum u8 {
	User,
	Assistant,
	Work,
}

Work_Kind :: enum u8 {
	Command,
	Edit,
	Read,
}

Work_Entry :: struct {
	kind:   Work_Kind,
	detail: string,
}

Message :: struct {
	id:       u64,
	kind:     Msg_Kind,
	text:     [dynamic]u8,
	work:     [dynamic]Work_Entry,
	expanded: bool,
	live:     bool,
	started:  f64,
	duration: f64,
}

Diff_Line_Kind :: enum u8 {
	Ctx,
	Add,
	Del,
	Hunk,
}

Diff_Line :: struct {
	kind:   Diff_Line_Kind,
	old_no: int,
	new_no: int,
	text:   string,
}

Diff_File :: struct {
	path:  string,
	lines: [dynamic]Diff_Line,
	adds:  int,
	dels:  int,
}

Sim :: struct {
	active:  bool,
	started: f64,
	script:  int,
	next:    f64,
	step:    int,
	work:    ^Message,
	reply:   ^Message,
	pos:     int,
}

Thread :: struct {
	id:       u64,
	title:    string,
	status:   Status,
	updated:  f64,
	project:  ^Project,
	messages: [dynamic]^Message,
	diffs:    [dynamic]^Diff_File,
	sim:      Sim,
	diff_sel: int,
	stick:    bool,
	// Where the conversation was scrolled to at the last build.
	seen_y:   f32,
}

Project :: struct {
	name:     string,
	path:     string,
	expanded: bool,
	threads:  [dynamic]^Thread,
}

Script_Diff :: struct {
	path: string,
	body: string,
}

Script :: struct {
	work:  []Work_Entry,
	reply: string,
	diffs: []Script_Diff,
}

Seed_Message :: struct {
	kind:     Msg_Kind,
	text:     string,
	duration: f64,
	work:     []Work_Entry,
}

Seed_Thread :: struct {
	title:    string,
	status:   Status,
	ago:      f64,
	messages: []Seed_Message,
	diffs:    []Script_Diff,
}

Seed_Project :: struct {
	name:     string,
	path:     string,
	expanded: bool,
	threads:  []Seed_Thread,
}

THREADS_JSON :: #load("assets/threads.json")
SCRIPTS_JSON :: #load("assets/scripts.json")

wall_now := proc() -> f64 {
	return f64(time.time_to_unix_nano(time.now())) / 1e9
}

make_thread :: proc(
	state: ^State,
	project: ^Project,
	title: string,
	status: Status,
	ago: f64,
) -> ^Thread {
	thread := new(Thread)
	state.last_thread += 1
	thread.id = state.last_thread
	thread.title = strings.clone(title)
	thread.status = status
	thread.updated = wall_now() - ago
	thread.project = project
	thread.stick = true
	return thread
}

add_msg :: proc(thread: ^Thread, kind: Msg_Kind, text: string) -> ^Message {
	message := new(Message)
	message.id = u64(len(thread.messages)) + 1
	message.kind = kind
	append(&message.text, text)
	append(&thread.messages, message)
	return message
}

add_diff :: proc(thread: ^Thread, path, body: string) {
	for diff_file in thread.diffs {
		if diff_file.path == path do return
	}

	append(&thread.diffs, parse_diff(path, body))
}

data_init :: proc(state: ^State) {
	if err := json.unmarshal(SCRIPTS_JSON, &state.scripts); err != nil {
		panic("invalid scripts.json")
	}

	seed: []Seed_Project
	if err := json.unmarshal(THREADS_JSON, &seed, allocator = context.temp_allocator); err != nil {
		panic("invalid threads.json")
	}

	for seed_project in seed {
		project := new(Project)
		project.name = strings.clone(seed_project.name)
		project.path = strings.clone(seed_project.path)
		project.expanded = seed_project.expanded
		append(&state.projects, project)

		for seed_thread in seed_project.threads {
			thread := make_thread(
				state,
				project,
				seed_thread.title,
				seed_thread.status,
				seed_thread.ago,
			)
			append(&project.threads, thread)

			for seed_message in seed_thread.messages {
				message := add_msg(thread, seed_message.kind, seed_message.text)
				message.duration = seed_message.duration
				for entry in seed_message.work {
					append(&message.work, Work_Entry{entry.kind, strings.clone(entry.detail)})
				}
			}

			for seed_diff in seed_thread.diffs {
				add_diff(thread, strings.clone(seed_diff.path), strings.clone(seed_diff.body))
			}
		}
	}

	first_project := state.projects[0]
	state.selected = first_project.threads[0]

	running_thread := first_project.threads[1]
	start_sim(running_thread, 0, 0)
	running_thread.sim.next = 1.2
	state.script_next = 1
}

new_thread :: proc(state: ^State, project: ^Project) {
	thread := make_thread(state, project, "New thread", .Idle, 0)
	inject_at(&project.threads, 0, thread)
	project.expanded = true
	state.selected = thread
	state.focus_composer = true
}

title_from :: proc(text: string) -> string {
	first := text
	if newline_idx := strings.index_byte(first, '\n'); newline_idx >= 0 {
		first = first[:newline_idx]
	}
	first = strings.trim_space(first)

	rune_count := 0
	for _, i in first {
		if rune_count == 48 {
			head := strings.trim_right_space(first[:i])
			return strings.concatenate({head, "…"})
		}
		rune_count += 1
	}
	return strings.clone(first)
}

send_message :: proc(state: ^State, thread: ^Thread, text: string, now: f64) -> bool {
	trimmed := strings.trim_space(text)
	if len(trimmed) == 0 || thread.status == .Running {
		return false
	}

	if len(thread.messages) == 0 {
		thread.title = title_from(trimmed)
	}
	add_msg(thread, .User, trimmed)

	start_sim(thread, state.script_next % len(state.scripts), now)
	state.script_next += 1
	thread.stick = true
	return true
}

start_sim :: proc(thread: ^Thread, script: int, now: f64) {
	thread.status = .Running
	thread.updated = wall_now()
	thread.sim = Sim {
		active  = true,
		script  = script,
		started = now,
		next    = now + 0.8,
	}
}

stop_sim :: proc(thread: ^Thread, now: f64) {
	if !thread.sim.active do return

	if thread.sim.work != nil && thread.sim.work.live {
		thread.sim.work.live = false
		thread.sim.work.duration = now - thread.sim.work.started
	}
	if thread.sim.reply == nil {
		add_msg(thread, .Assistant, "Stopped. Let me know how you want to continue.")
	} else {
		append(&thread.sim.reply.text, "\n\n_Interrupted._")
	}
	thread.sim.active = false
	thread.status = .Idle
}

// Steps the agent up to now, however many frames that took, and says when to come back.
update_sim :: proc(state: ^State, thread: ^Thread, now: f64) -> (wake_at: f64) {
	sim := &thread.sim
	if !sim.active do return 0

	script := &state.scripts[sim.script]
	for sim.step < len(script.work) {
		if now < sim.next do return sim.next

		if sim.work == nil {
			sim.work = add_msg(thread, .Work, "")
			sim.work.live = true
			sim.work.expanded = true
			sim.work.started = sim.next
		}
		append(&sim.work.work, script.work[sim.step])
		sim.step += 1
		sim.next += work_time(thread, sim.step)
		thread.updated = wall_now()
	}
	if now < sim.next do return sim.next

	if sim.reply == nil {
		if sim.work != nil {
			sim.work.live = false
			sim.work.duration = sim.next - sim.work.started
			sim.work.expanded = false
		}
		sim.reply = add_msg(thread, .Assistant, "")
		sim.pos = 0
	}

	reply := script.reply
	target := min(len(reply), int((now - sim.next) * 420))
	for target < len(reply) && !utf8.rune_start(reply[target]) {
		target += 1
	}
	if target > sim.pos {
		append(&sim.reply.text, reply[sim.pos:target])
		sim.pos = target
	}

	if sim.pos >= len(reply) {
		for script_diff in script.diffs {
			add_diff(thread, script_diff.path, script_diff.body)
		}
		sim.active = false
		thread.status = .Done
		thread.updated = wall_now()
		return 0
	}
	return now
}

// From 0.45 to 1.25 seconds, as if at random.
work_time :: proc(thread: ^Thread, step: int) -> f64 {
	seed := u32(thread.id) * 7919 + u32(len(thread.messages)) * 104729 + u32(step) * 1299709
	return 0.45 + 0.8 * f64(seed % 1009) / 1009
}

hunk_num :: proc(hunk_line: string, sign: u8) -> int {
	digit_idx := strings.index_byte(hunk_line, sign)
	if digit_idx < 0 do return 1

	digit_idx += 1
	number := 0
	for digit_idx < len(hunk_line) && hunk_line[digit_idx] >= '0' && hunk_line[digit_idx] <= '9' {
		number = number * 10 + int(hunk_line[digit_idx] - '0')
		digit_idx += 1
	}
	return number
}

parse_diff :: proc(path, body: string) -> ^Diff_File {
	diff_file := new(Diff_File)
	diff_file.path = path

	old_no := 0
	new_no := 0
	rest := strings.trim(body, "\n")
	for body_line in strings.split_lines_iterator(&rest) {
		if strings.has_prefix(body_line, "@@") {
			old_no = hunk_num(body_line, '-')
			new_no = hunk_num(body_line, '+')
			append(&diff_file.lines, Diff_Line{.Hunk, 0, 0, body_line})
			continue
		}

		sign: u8 = ' '
		line_text := ""
		if len(body_line) > 0 {
			sign = body_line[0]
			line_text = body_line[1:]
		}

		switch sign {
		case '+':
			append(&diff_file.lines, Diff_Line{.Add, 0, new_no, line_text})
			new_no += 1
			diff_file.adds += 1
		case '-':
			append(&diff_file.lines, Diff_Line{.Del, old_no, 0, line_text})
			old_no += 1
			diff_file.dels += 1
		case:
			append(&diff_file.lines, Diff_Line{.Ctx, old_no, new_no, line_text})
			old_no += 1
			new_no += 1
		}
	}
	return diff_file
}

diff_totals :: proc(thread: ^Thread) -> (adds, dels: int) {
	for diff_file in thread.diffs {
		adds += diff_file.adds
		dels += diff_file.dels
	}
	return adds, dels
}
