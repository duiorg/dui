// What each kind of event costs: builds, paints, CPU and GPU time, and how much of it changed
// nothing. Runs the real loop (dui.run) in a hidden window: mise run bench.
package bench

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import "core:fmt"
import "core:hash/xxhash"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"

EVENTS :: 120
CHECKED_EVENTS :: 20
WARM_UP_POLLS :: 4
POLL_EVERY :: 0.1
// How long the cases with no events are checked for, after they are timed.
CHECK_SECONDS :: 0.5
// The caret case is timed for this many blinks.
CARET_BLINKS :: 4

Scene :: enum {
	Rows,
	Virtual,
	Memo,
	Grid,
	Cells,
	Canvas,
	Dashboard,
	Numbers,
	Document,
	Shadows,
	Log,
	Diff,
	Code,
	Form,
}

Action :: enum {
	Move_Blank,
	Cross_Rows,
	Hover_Button,
	Type,
	Same,
	Change,
	Scroll,
	Idle,
	Caret,
	Spinner,
}

// seconds: how long to watch, for cases that take no events. The caret watches CARET_BLINKS
// blinks instead, when the system blinks it.
Case :: struct {
	name:    string,
	scene:   Scene,
	action:  Action,
	count:   int,
	whole:   bool,
	seconds: f64,
}

// The rows are mygo's BenchmarkLiveRows: a label and a button each, under a field. "whole" builds
// them all, as mygo's does; "culled" is what dui does by default.
CASES := [?]Case {
	{"idle", .Rows, .Idle, 1000, false, 1},
	{"caret", .Rows, .Caret, 1000, false, 2},
	{"spinner", .Rows, .Spinner, 1000, false, 1},
	{"move blank", .Rows, .Move_Blank, 1000, false, 0},
	{"cross rows", .Rows, .Cross_Rows, 1000, false, 0},
	{"hover button", .Rows, .Hover_Button, 1000, false, 0},
	{"type", .Rows, .Type, 1000, false, 0},
	{"scroll", .Rows, .Scroll, 1000, false, 0},
	{"change", .Rows, .Change, 1000, false, 0},
	{"change", .Rows, .Change, 3000, false, 0},
	{"change", .Rows, .Change, 20000, false, 0},
	{"scroll", .Rows, .Scroll, 20000, false, 0},
	{"virtual change", .Virtual, .Change, 20000, false, 0},
	{"virtual scroll", .Virtual, .Scroll, 20000, false, 0},
	{"memo same", .Memo, .Same, 3000, true, 0},
	{"memo change", .Memo, .Change, 3000, true, 0},
	{"grid change", .Grid, .Change, 3000, false, 0},
	{"move blank", .Rows, .Move_Blank, 1000, true, 0},
	{"change", .Rows, .Change, 1000, true, 0},
	{"move blank", .Rows, .Move_Blank, 3000, true, 0},
	{"cross rows", .Rows, .Cross_Rows, 3000, true, 0},
	{"hover button", .Rows, .Hover_Button, 3000, true, 0},
	{"type", .Rows, .Type, 3000, true, 0},
	{"same", .Rows, .Same, 3000, true, 0},
	{"change", .Rows, .Change, 3000, true, 0},
	{"cells move", .Cells, .Move_Blank, 3000, false, 0},
	{"cells change", .Cells, .Change, 3000, false, 0},
	{"canvas move", .Canvas, .Move_Blank, 1000, false, 0},
	{"canvas same", .Canvas, .Same, 1000, false, 0},
	{"dashboard change", .Dashboard, .Change, 12, false, 0},
	{"dashboard change", .Dashboard, .Change, 1200, true, 0},
	{"numbers change", .Numbers, .Change, 600, false, 0},
	{"document resize", .Document, .Change, 40, false, 0},
	{"document resize", .Document, .Change, 400, true, 0},
	{"shadows move", .Shadows, .Change, 600, false, 0},
	{"log scroll", .Log, .Scroll, 100000, false, 0},
	{"diff same", .Diff, .Same, DIFF_LINES, false, 0},
	{"diff scroll", .Diff, .Scroll, DIFF_LINES, false, 0},
	{"code type", .Code, .Type, 1000, false, 0},
	{"code type", .Code, .Type, 10000, false, 0},
	{"code type", .Code, .Type, 100000, false, 0},
	{"form type", .Form, .Type, 10, false, 0},
	{"form scroll", .Form, .Scroll, 100, false, 0},
	{"form type", .Form, .Type, 100, true, 0},
}

Phase :: enum {
	Warm_Up,
	Timed,
	Checked,
}

Totals :: struct {
	builds, paints, frames: int,
	cpu_ms:                 f64,
	instructions:           u64,
	zones:                  [dui.Zone]i64,
}

Result :: struct {
	name:                      string,
	nodes:                     int,
	builds, paints:            f64,
	same_frames, same_paints:  f64,
	cpu, p95:                  f64,
	// Millions retired per event, or per second.
	instructions:              f64,
	build, layout, list, rest: f64,
	render, a11y, gpu:         f64,
}

State :: struct {
	cases:        []Case,
	at:           int,
	phase:        Phase,
	polls:        int,
	events:       int,
	started:      time.Tick,
	released:     time.Tick,
	start:        Totals,
	labels:       [dynamic]string,
	changes:      int,
	query:        strings.Builder,
	canvas_fresh: bool,
	open_rects:   [dynamic]dui.Rect,
	field_rect:   dui.Rect,
	// One pixel, read back to wait for the GPU.
	probe:        dui.Texture,
	frames:       int,
	paints_seen:  int,
	peak_nodes:   int,
	frame_ms:     [dynamic]f64,
	gpu_ms:       [dynamic]f64,
	build_ms:     f64,
	end_ms:       f64,
	last_hash:    u64,
	frames_same:  int,
	checked:      int,
	skipped:      int,
	wrong_skips:  int,
	pixels:       u64,
	paints_same:  int,
	paints_read:  int,
	results:      [dynamic]Result,
	usual:        Usual,
}

// The scene

row :: proc(ui: ^dui.UI, state: ^State, row_idx: int) {
	dui.scope(ui, row_idx)
	if dui.row(ui, {gap = 8, padding = {4, 8, 4, 8}, width = dui.grow(), key = u64(row_idx)}) {
		dui.text(ui, state.labels[row_idx], {width = dui.grow()})
		dui.button(ui, "Open")
	}
}

all_rows :: proc(ui: ^dui.UI, state: ^State, count: int) {
	for i in 0 ..< count {
		row(ui, state, i)
	}
}

rows :: proc(ui: ^dui.UI, state: ^State, shown: Case) {
	dui.field(ui, &state.query, {label = "Search", width = dui.grow()})
	if shown.action == .Spinner do dui.spinner(ui)
	if shown.scene == .Virtual {
		if list, ok := dui.rows(ui, shown.count, {estimate = 40}); ok {
			for i in dui.rows_next(ui, &list) {
				row(ui, state, i)
			}
		}
		return
	}
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if shown.scene == .Memo {
			if dui.memo(ui, u64(state.changes), {width = dui.grow()}) {
				all_rows(ui, state, shown.count)
			}
		} else {
			all_rows(ui, state, shown.count)
		}
	}
}

cells :: proc(ui: ^dui.UI, state: ^State, shown: Case) {
	if dui.row(ui, {wrap = true, gap = 2, row_gap = 2, width = dui.grow()}) {
		for cell_idx in 0 ..< shown.count {
			cell := dui.Box {
				key    = u64(cell_idx),
				width  = dui.fixed(22),
				height = dui.fixed(12),
				fill   = {230, 236, 245, 255},
				radius = 2,
			}
			if dui.box(ui, cell) {
				dui.text(
					ui,
					state.labels[cell_idx][4:min(8, len(state.labels[cell_idx]))],
					{size = 8, nowrap = true},
				)
			}
		}
	}
}

canvas_prepare :: proc(gpu: ^dui.Gpu_Region, state: ^State) -> bool {
	if !gpu.fresh do return false

	empty: dui.Batch
	dui.draw_batch(gpu.renderer, &empty, gpu.handle, clear = dui.Color{51, 77, 128, 255})
	return false
}

// Like Designobo: a canvas drawn by the app, which asks for a repaint every frame as dui can't
// know whether the canvas changed.
canvas :: proc(ui: ^dui.UI, state: ^State, shown: Case) {
	ui.repaint = true
	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.scroll(ui, {width = dui.fixed(260), height = dui.grow()}) {
			all_rows(ui, state, shown.count)
		}
		dui.gpu_box(ui, {width = dui.grow(), height = dui.grow()}, canvas_prepare, state)
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if state.at >= len(state.cases) do return

	shown := state.cases[state.at]
	ui.cull_disabled = shown.whole
	// Events come faster than real ones, so a hover fade would never get to show.
	ui.styles.motion = 0
	dui.push_scope(ui, u64(state.at + 1))
	defer dui.pop_scope(ui)

	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = {0, 0, 24, 0}}) {
		switch shown.scene {
		case .Rows, .Virtual, .Memo:
			rows(ui, state, shown)
		case .Grid:
			if dui.grid(ui, {width = dui.grow(), fill_min = 20, gap = 2}) {
				for i in 0 ..< shown.count {
					dui.text(ui, state.labels[i], {nowrap = true})
				}
			}
		case .Cells:
			cells(ui, state, shown)
		case .Canvas:
			canvas(ui, state, shown)
		case .Dashboard:
			dashboard(ui, state, shown.count)
		case .Numbers:
			numbers(ui, state, shown.count)
		case .Document:
			document(ui, state, shown.count)
		case .Shadows:
			shadows(ui, state, shown.count)
		case .Log:
			log(ui, shown.count)
		case .Diff:
			diff(ui, state)
		case .Code:
			code(ui, state, shown.count)
		case .Form:
			form(ui, state, shown.count)
		}
	}
}

// The driver: one event per turn of the loop, pushed as SDL would

window_id :: proc() -> sdl.WindowID {
	count: i32
	windows := sdl.GetWindows(&count)
	defer sdl.free(windows)
	return sdl.GetWindowID(windows[0])
}

push_move :: proc(x, y: f32) {
	event: sdl.Event
	event.type = .MOUSE_MOTION
	event.motion.windowID = window_id()
	event.motion.x = x
	event.motion.y = y
	_ = sdl.PushEvent(&event)
}

push_button :: proc(x, y: f32, down: bool) {
	event: sdl.Event
	event.type = .MOUSE_BUTTON_DOWN if down else .MOUSE_BUTTON_UP
	event.button.windowID = window_id()
	event.button.button = sdl.BUTTON_LEFT
	event.button.down = down
	event.button.clicks = 1
	event.button.x = x
	event.button.y = y
	_ = sdl.PushEvent(&event)
}

push_wheel :: proc(x, y, dy: f32) {
	event: sdl.Event
	event.type = .MOUSE_WHEEL
	event.wheel.windowID = window_id()
	event.wheel.y = dy
	event.wheel.mouse_x = x
	event.wheel.mouse_y = y
	_ = sdl.PushEvent(&event)
}

push_text :: proc() {
	event: sdl.Event
	event.type = .TEXT_INPUT
	event.text.windowID = window_id()
	event.text.text = "a"
	_ = sdl.PushEvent(&event)
}

// Returns whether the app has something new to show, as Config.poll does.
step :: proc(ui: ^dui.UI, state: ^State, shown: Case, event_idx: int) -> bool {
	odd := event_idx % 2 == 1
	height := ui.size.y
	switch shown.action {
	case .Idle, .Caret, .Spinner:
	case .Move_Blank:
		x := f32(300 + event_idx % 200)
		push_move(x, height - 10)
	case .Cross_Rows:
		at := state.open_rects[5 + event_idx % 2]
		push_move(80, at.y + at.h / 2)
	case .Hover_Button:
		at := state.open_rects[5]
		push_move(at.x - 300 if odd else at.x + at.w / 2, at.y + at.h / 2)
	case .Type:
		if strings.builder_len(state.query) > 64 do strings.builder_reset(&state.query)
		push_text()
	case .Same:
		return true
	case .Change:
		state.changes += 1
		delete(state.labels[5])
		state.labels[5] = fmt.aprintf("Row %d (5)", state.changes)
		return true
	case .Scroll:
		push_wheel(400, height / 2, 2 if event_idx / 30 % 2 == 1 else -2)
	}
	return false
}

totals :: proc(ui: ^dui.UI, state: ^State) -> Totals {
	stats := dui.stats(ui)
	return {
		stats.builds,
		stats.paints,
		state.frames,
		cpu_ms(),
		instructions(),
		dui.profile.zone_ns,
	}
}

find_targets :: proc(ui: ^dui.UI, state: ^State) {
	clear(&state.open_rects)
	for node in dui.a11y_now(ui) {
		if node.role == .Button && node.label == "Open" do append(&state.open_rects, node.rect)
		if node.label == "Search" do state.field_rect = node.rect
	}
}

phase_start :: proc(ui: ^dui.UI, state: ^State, phase: Phase) {
	state.phase = phase
	ui.check_skips = phase == .Checked
	state.polls = 0
	state.events = 0
	state.started = time.tick_now()
	clear(&state.frame_ms)
	clear(&state.gpu_ms)
	state.build_ms, state.end_ms = 0, 0
	state.frames_same = 0
	state.peak_nodes = 0
	state.paints_same, state.paints_read = 0, 0
	state.start = totals(ui, state)
}

poll :: proc(ui: ^dui.UI, data: rawptr) -> bool {
	state := (^State)(data)
	if state.at >= len(state.cases) {
		event: sdl.Event
		event.type = .QUIT
		_ = sdl.PushEvent(&event)
		return false
	}

	shown := state.cases[state.at]
	state.polls += 1
	if state.phase == .Warm_Up {
		find_targets(ui, state)
		if state.polls == 1 {
			dui.wake_from_thread(ui)
			return true
		}
		field := state.field_rect
		x, y := field.x + 30, field.y + field.h / 2
		if shown.scene == .Memo && state.polls == 3 do push_move(x, y)
		if shown.action == .Type || shown.action == .Caret {
			if state.polls == 3 do push_move(x, y)
			if state.polls == 5 do push_button(x, y, true)
			if state.polls == 7 {
				push_button(x, y, false)
				state.released = time.tick_now()
			}
		}
		// Each turn comes as soon as the last ends, with no frame, as no time needs to pass.
		if state.polls < WARM_UP_POLLS * 3 {
			dui.wake_from_thread(ui)
			return false
		}

		// The caret blinks from the click: half a blink later no blink falls on an end of the
		// timed window.
		blink := ui.system.caret_blink
		since_click := time.duration_seconds(time.tick_since(state.released))
		if shown.action == .Caret && blink > 0 && since_click < blink / 2 do return false

		phase_start(ui, state, .Timed)
		if shown.seconds == 0 do dui.wake_from_thread(ui)
		return false
	}

	if shown.seconds > 0 {
		elapsed := time.duration_seconds(time.tick_since(state.started))
		watch := min(shown.seconds, CHECK_SECONDS)
		if state.phase == .Timed do watch = case_seconds(ui, shown)
		if elapsed < watch do return false

		if state.phase == .Timed {
			finish_timed(ui, state, shown, elapsed)
			return false
		}
		finish_case(state)
		return false
	}

	// The last event's frame comes after the poll that sees it, so wait one more turn.
	wanted := EVENTS if state.phase == .Timed else CHECKED_EVENTS
	if state.events >= wanted {
		if state.events < wanted + 1 {
			state.events += 1
			event: sdl.Event
			event.type = .USER
			_ = sdl.PushEvent(&event)
			return false
		}
		if state.phase == .Timed do finish_timed(ui, state, shown, f64(wanted))
		else do finish_case(state)
		return false
	}

	state.events += 1
	changed := step(ui, state, shown, state.events)
	if changed {
		// Wakes the loop for the next turn, which no event would.
		event: sdl.Event
		event.type = .USER
		_ = sdl.PushEvent(&event)
	}
	return changed
}

case_seconds :: proc(ui: ^dui.UI, shown: Case) -> f64 {
	blink := ui.system.caret_blink
	if shown.action == .Caret && blink > 0 do return CARET_BLINKS * blink

	return shown.seconds
}

percentile :: proc(samples: []f64, part: f64) -> f64 {
	if len(samples) == 0 do return 0

	slice.sort(samples)
	return samples[min(int(f64(len(samples)) * part), len(samples) - 1)]
}

// per: the events the case took, or its seconds.
finish_timed :: proc(ui: ^dui.UI, state: ^State, shown: Case, per: f64) {
	end := totals(ui, state)
	start := state.start
	zone_ms :: proc(start, end: Totals, zone: dui.Zone, per: f64) -> f64 {
		return f64(end.zones[zone] - start.zones[zone]) / 1e6 / per
	}

	frames := end.frames - start.frames
	list := zone_ms(start, end, .Paint, per)
	layout := zone_ms(start, end, .Layout, per)
	how := " whole" if shown.whole else ""
	unit := " /s" if shown.seconds > 0 else ""
	result := Result {
		name         = fmt.aprintf("%s %d%s%s", shown.name, shown.count, how, unit),
		nodes        = max(state.peak_nodes, dui.stats(ui).nodes),
		builds       = f64(end.builds - start.builds) / per,
		paints       = f64(end.paints - start.paints) / per,
		same_frames  = f64(state.frames_same) / f64(max(frames, 1)),
		cpu          = (end.cpu_ms - start.cpu_ms) / per,
		instructions = f64(end.instructions - start.instructions) / 1e6 / per,
		p95          = percentile(state.frame_ms[:], 0.95),
		build        = state.build_ms / per,
		layout       = layout,
		list         = list,
		rest         = state.end_ms / per - layout - list,
		render       = zone_ms(start, end, .Render, per),
		a11y         = zone_ms(start, end, .A11y_Update, per),
	}
	append(&state.results, result)
	phase_start(ui, state, .Checked)
	dui.wake_from_thread(ui)
}

finish_case :: proc(state: ^State) {
	result := &state.results[len(state.results) - 1]
	result.same_paints = f64(state.paints_same) / f64(max(state.paints_read, 1))
	result.gpu = percentile(state.gpu_ms[:], 0.5)
	print(result^)

	state.at += 1
	state.phase = .Warm_Up
	state.polls = 0
	strings.builder_reset(&state.query)
	event: sdl.Event
	event.type = .USER
	_ = sdl.PushEvent(&event)
}

// Out of the timed events: how long the GPU takes to draw, and whether it drew anything new.
on_rendered :: proc(ui: ^dui.UI, renderer: ^dui.Renderer, data: rawptr) {
	state := (^State)(data)
	if state.phase == .Timed do return

	if state.probe == 0 do state.probe = dui.target_create(renderer, 1, 1)
	submitted := time.tick_now()
	_, _, _, _ = dui.texture_read(renderer, state.probe)
	append(&state.gpu_ms, time.duration_milliseconds(time.tick_since(submitted)))

	pixels, _, _, ok := dui.texture_read(renderer, renderer.main.texture)
	if !ok do return

	hash := xxhash.XXH3_64(pixels)
	if state.phase == .Checked {
		state.paints_read += 1
		if hash == state.pixels do state.paints_same += 1
	}
	state.pixels = hash
}

after_frame :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^State)(data)
	state.frames += 1
	stats := dui.stats(ui)
	state.skipped, state.wrong_skips = stats.skipped, stats.wrong_skips
	state.peak_nodes = max(state.peak_nodes, stats.nodes)
	state.build_ms += stats.build_ms
	state.end_ms += stats.end_ms
	if ui.last_hash == state.last_hash && !ui.out.a11y_changed do state.frames_same += 1
	state.last_hash = ui.last_hash

	painted := stats.paints != state.paints_seen
	state.paints_seen = stats.paints
	render_ms := stats.render_ms if painted else 0
	append(&state.frame_ms, stats.build_ms + stats.end_ms + render_ms)
}

// The report

INSTRUCTIONS_HEADER :: "  Minst" when HAS_INSTRUCTIONS else ""
HEADER ::
	"case                         peak builds  same paints  same |   cpu   p95" +
	INSTRUCTIONS_HEADER +
	" | build layout  list  rest render  a11y |   gpu"

print :: proc(result: Result) {
	instructions := ""
	when HAS_INSTRUCTIONS do instructions = fmt.tprintf(" %6.2f", result.instructions)
	fmt.printfln(
		"%-27s %5d %6.2f %4.0f%% %6.2f %4.0f%% | %5.2f %5.2f%s | %5.2f  %5.2f %5.2f %5.2f  %5.2f %5.2f | %5.2f",
		result.name,
		result.nodes,
		result.builds,
		result.same_frames * 100,
		result.paints,
		result.same_paints * 100,
		result.cpu,
		result.p95,
		instructions,
		result.build,
		result.layout,
		result.list,
		result.rest,
		result.render,
		result.a11y,
		result.gpu,
	)
}

save :: proc(path: string, results: []Result) {
	out := strings.builder_make()
	for result in results {
		fmt.sbprintf(
			&out,
			"%s\t%f\t%f\t%f\t%f",
			result.name,
			result.builds,
			result.paints,
			result.cpu,
			result.gpu,
		)
		when HAS_INSTRUCTIONS do fmt.sbprintf(&out, "\t%f", result.instructions)
		strings.write_byte(&out, '\n')
	}
	if err := os.write_entire_file(path, out.buf[:]); err != nil do fmt.eprintln("cannot write", path, err)
}

compare :: proc(path: string, results: []Result) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do return

	instructions_header := ""
	when HAS_INSTRUCTIONS do instructions_header = "  M instructions"
	fmt.printfln(
		"\nAgainst %s%-13s builds          paints          cpu ms          gpu ms%s",
		path,
		"",
		instructions_header,
	)
	lines := strings.split_lines(string(data))
	for result in results {
		for line in lines {
			cells := strings.split(line, "\t")
			if len(cells) < 5 || cells[0] != result.name do continue

			fmt.printf("%-38s", result.name)
			now := [4]f64{result.builds, result.paints, result.cpu, result.gpu}
			for value, value_idx in now {
				before, _ := strconv.parse_f64(cells[value_idx + 1])
				fmt.printf(" %5.2f -> %5.2f ", before, value)
			}
			when HAS_INSTRUCTIONS {
				if len(cells) > 5 {
					before, _ := strconv.parse_f64(cells[5])
					change := (result.instructions / max(before, 1e-9) - 1) * 100
					fmt.printf(" %6.2f -> %6.2f %+5.1f%%", before, result.instructions, change)
				}
			}
			fmt.println()
		}
	}
}

// bench SAVE [AGAINST] [FILTER] [quick]
main :: proc() {
	save_path := os.args[1] if len(os.args) > 1 else ""
	against := os.args[2] if len(os.args) > 2 else ""
	filter := os.args[3] if len(os.args) > 3 else ""
	quick := len(os.args) > 4 && os.args[4] == "quick"

	state: State
	chosen: [dynamic]Case
	most := 0
	most_sections := 0
	for entry in CASES {
		// As the row reads, so "change 20000" picks one.
		row_name := fmt.tprintf("%s %d", entry.name, entry.count)
		if entry.whole do row_name = fmt.tprintf("%s whole", row_name)
		if filter != "" && !strings.contains(row_name, filter) do continue
		append(&chosen, entry)
		most = max(most, entry.count)
		if entry.scene == .Form do most_sections = max(most_sections, entry.count)
	}
	state.cases = chosen[:]
	for label_idx in 0 ..< most {
		append(&state.labels, fmt.aprintf("Row %d", label_idx))
	}

	usual_init(&state.usual, most_sections)

	if quick {
		quick_run(&state)
		if against != "" do compare(against, state.results[:])
		if save_path != "" do save(save_path, state.results[:])
		return
	}

	// No Dock icon and no focus taken from what you are doing.
	_ = sdl.SetHint(sdl.HINT_MAC_BACKGROUND_APP, "1")
	dui.profile.enabled = true
	fmt.println(HEADER)
	config := dui.Config {
		title       = "dui bench",
		size        = {1440, 900},
		hidden      = true,
		poll        = poll,
		poll_every  = POLL_EVERY,
		on_rendered = on_rendered,
		after_frame = after_frame,
	}
	dui.run(config, app, &state)

	fmt.printfln(
		"\n%d pointer moves needed no frame; of those checked, %d were wrong",
		state.skipped,
		state.wrong_skips,
	)
	if against != "" do compare(against, state.results[:])
	if save_path != "" do save(save_path, state.results[:])
}
