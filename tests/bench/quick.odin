package bench

import dui "../../dui"
import "core:fmt"
import "core:strings"
import "core:time"

QUICK_SIZE :: dui.Vec2{1440, 900}
QUICK_TICK :: 1.0 / 60
QUICK_RERUNS :: 6

// The 3000 rows built whole, with no window and no GPU: only what builds the paint list, so a change
// shows in about a second.
Quick :: struct {
	ui:         dui.UI,
	renderer:   dui.Renderer,
	time:       f64,
	builds:     int,
	peak_nodes: int,
	build_ns:   i64,
	end_ns:     i64,
}

quick_frame :: proc(quick: ^Quick, state: ^State) {
	ui := &quick.ui
	for _ in 0 ..< QUICK_RERUNS {
		dui.frame_begin(ui, QUICK_SIZE, quick.time)
		build_start := time.tick_now()
		app(ui, state)
		build_end := time.tick_now()
		out := dui.frame_end(ui)
		quick.end_ns += i64(time.tick_since(build_end))
		quick.build_ns += i64(time.tick_diff(build_start, build_end))
		quick.builds += 1
		quick.peak_nodes = max(quick.peak_nodes, len(ui.nodes))
		if !out.rerun do break
	}
}

// A move dui.run would skip runs no frame.
quick_move :: proc(quick: ^Quick, state: ^State, pos: dui.Vec2) {
	dui.input_pointer_move(&quick.ui, pos)
	if dui.pointer_move_unseen(&quick.ui) do return

	quick_frame(quick, state)
}

quick_step :: proc(quick: ^Quick, state: ^State, shown: Case, event_idx: int) {
	ui := &quick.ui
	quick.time += QUICK_TICK
	odd := event_idx % 2 == 1
	switch shown.action {
	case .Idle, .Caret, .Spinner, .Scroll:
		panic("no quick case waits or scrolls")
	case .Move_Blank:
		quick_move(quick, state, {f32(300 + event_idx % 200), QUICK_SIZE.y - 10})
	case .Cross_Rows:
		at := state.open_rects[5 + event_idx % 2]
		quick_move(quick, state, {80, at.y + at.h / 2})
	case .Hover_Button:
		at := state.open_rects[5]
		x := at.x - 300 if odd else at.x + at.w / 2
		quick_move(quick, state, {x, at.y + at.h / 2})
	case .Type:
		if strings.builder_len(state.query) > 64 do strings.builder_reset(&state.query)
		dui.input_text(ui, "a")
		quick_frame(quick, state)
	case .Same:
		quick_frame(quick, state)
	case .Change:
		state.changes += 1
		delete(state.labels[5])
		state.labels[5] = fmt.aprintf("Row %d (5)", state.changes)
		quick_frame(quick, state)
	}
}

quick_warm_up :: proc(quick: ^Quick, state: ^State, shown: Case) {
	ui := &quick.ui
	quick_frame(quick, state)
	find_targets(ui, state)
	field := state.field_rect
	at := dui.Vec2{field.x + 30, field.y + field.h / 2}
	if shown.scene == .Memo || shown.action == .Type {
		quick.time += QUICK_TICK
		dui.input_pointer_move(ui, at)
		quick_frame(quick, state)
	}
	if shown.action == .Type {
		for down in ([]bool{true, false}) {
			quick.time += QUICK_TICK
			dui.input_pointer_button(ui, .Left, down, at)
			quick_frame(quick, state)
		}
	}
	for _ in 0 ..< WARM_UP_POLLS {
		quick.time += QUICK_TICK
		quick_frame(quick, state)
	}
	find_targets(ui, state)
}

quick_case :: proc(quick: ^Quick, state: ^State, shown: Case) -> Result {
	quick_warm_up(quick, state, shown)
	quick.builds = 0
	quick.peak_nodes = 0
	quick.build_ns = 0
	quick.end_ns = 0
	zones := dui.profile.zone_ns
	cpu_start := cpu_ms()
	instructions_start := instructions()

	for event_idx in 1 ..= EVENTS {
		quick_step(quick, state, shown, event_idx)
	}

	per := f64(EVENTS)
	layout := f64(dui.profile.zone_ns[.Layout] - zones[.Layout]) / 1e6 / per
	list := f64(dui.profile.zone_ns[.Paint] - zones[.Paint]) / 1e6 / per
	result := Result {
		name         = fmt.aprintf("%s %d whole", shown.name, shown.count),
		nodes        = max(quick.peak_nodes, len(quick.ui.nodes)),
		builds       = f64(quick.builds) / per,
		cpu          = (cpu_ms() - cpu_start) / per,
		instructions = f64(instructions() - instructions_start) / 1e6 / per,
		build        = f64(quick.build_ns) / 1e6 / per,
		layout       = layout,
		list         = list,
		rest         = f64(quick.end_ns) / 1e6 / per - layout - list,
	}
	return result
}

QUICK_HEADER ::
	"case                         peak builds |   cpu" +
	INSTRUCTIONS_HEADER +
	" | build layout  list  rest"

quick_print :: proc(result: Result) {
	instructions := ""
	when HAS_INSTRUCTIONS do instructions = fmt.tprintf(" %6.2f", result.instructions)
	fmt.printfln(
		"%-27s %5d %6.2f | %5.2f%s | %5.2f  %5.2f %5.2f %5.2f",
		result.name,
		result.nodes,
		result.builds,
		result.cpu,
		instructions,
		result.build,
		result.layout,
		result.list,
		result.rest,
	)
}

quick_run :: proc(state: ^State) {
	quick := new(Quick)
	// Its GPU device draws nothing: only its fonts and shaping are used.
	_ = dui.offscreen_init(&quick.renderer, 2)
	dui.offscreen_ui(&quick.ui, &quick.renderer)
	dui.profile.enabled = true

	fmt.println(QUICK_HEADER)
	for shown, case_idx in state.cases {
		if !shown.whole || shown.count != 3000 do continue

		state.at = case_idx
		strings.builder_reset(&state.query)
		result := quick_case(quick, state, shown)
		quick_print(result)
		append(&state.results, result)
	}
}
