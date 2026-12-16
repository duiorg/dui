package vopr

import dui "../../dui"
import "core:fmt"
import "core:slice"
import "core:strings"

// Search as you type, with the work cut in slices between frames: typing starts it anew, what it
// finds is always right for what it says it looked for, and it ends by itself.
JOBS_MAIN_THREAD := Scenario {
	name = "jobs_main_thread",
	size = {400, 340},
	measures = true,
	weights = #partial{
		.Wait = 5,
		.Move = 2,
		.Press = 4,
		.Click = 5,
		.Key = 5,
		.Type = 9,
		.Compose = 1,
		.Wheel = 3,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 3,
	},
	keys = {.Tab, .Enter, .Space, .Escape, .Up, .Down, .Home, .End, .Backspace, .Backspace},
	app = search_app,
	create = proc(config: Config) -> rawptr {
		state := new(Search_State)
		state.names = search_names()
		for i in 0 ..< len(state.names) do append(&state.shown, i)
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Search_Model)
		model.names = search_names()
		return model
	},
	generate = search_generate,
	predict = search_predict,
	check = search_check,
	minimums = {
		{"searches", 32},
		{"typed over a search", 100},
		{"stopped", 8},
		{"picked", 12},
		{"picked while searching", 6},
		{"results changed during a press", 1},
	},
}

SEARCH_ITEMS :: 1200
SEARCH_SLICE :: 150
SEARCH_DELAY :: 0.15
// Room for the frames that don't come exactly one tick apart.
SEARCH_LATE :: 0.1
SEARCH_WORDS := []string {
	"fig",
	"milk",
	"call mum",
	"日本",
	"Zebra",
	"café",
	"b1b",
	"a a",
	"שלום",
}
SEARCH_TEXTS := []string{"a", "b", "1", "2", "mi", "日", "é", " ", "m", "Z"}

Search_State :: struct {
	names:     []string,
	text:      strings.Builder,
	wanted:    string,
	// When the work starts; 0 if it isn't due.
	due:       f64,
	working:   bool,
	worked_at: f64,
	place:     int,
	found:     [dynamic]int,
	shown:     [dynamic]int,
	shown_for: string,
	stopped:   bool,
	picked:    int,
	picks:     int,
}

Search_Model :: struct {
	names:      []string,
	text:       string,
	changed_at: f64,
	busy:       bool,
	stopping:   bool,
	picked:     int,
	picks:      int,
	// The results may change in the frame that takes the click.
	pick:       int,
	pick_loose: bool,
	expected:   [dynamic]int,
	expects:    string,
	has:        bool,
}

search_names :: proc() -> []string {
	names := make([]string, SEARCH_ITEMS)
	for &name, i in names {
		name = fmt.aprintf("%s %d", SEARCH_WORDS[i % len(SEARCH_WORDS)], i + 1)
	}
	return names
}

search_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Search_State)(data)
	search_work(state, ui.time)
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		dui.field(ui, &state.text, {label = "Search", width = dui.grow(), no_drag = true})
		if strings.to_string(state.text) != state.wanted {
			state.wanted = strings.clone(strings.to_string(state.text))
			state.due = ui.time + SEARCH_DELAY
			state.working = false
			state.stopped = false
			state.place = 0
		}
		if dui.row(ui, {gap = 8, height = dui.fixed(32), width = dui.grow(), align = .Center}) {
			if state.working || state.due > 0 {
				if dui.button(ui, "Stop").clicked {
					state.working = false
					state.due = 0
					state.stopped = true
				}
				dui.progress(ui, f32(state.place) / SEARCH_ITEMS, "Searching")
			} else {
				dui.text(ui, fmt.tprintf("%d found", len(state.shown)))
			}
		}
		options := dui.Rows {
			estimate = 36,
			role     = .Scroll_Area,
			label    = "Results",
		}
		if list, ok := dui.rows(ui, len(state.shown), options); ok {
			for row in dui.rows_next(ui, &list) {
				item := state.shown[row]
				if dui.row(ui, {key = u64(item) + 1, height = dui.fixed(36)}) {
					if dui.button(ui, state.names[item]).clicked {
						state.picked = item
						state.picks += 1
					}
				}
			}
		}
	}
	if state.due > 0 do dui.wake(ui, state.due)
	if state.working do dui.next_frame(ui)
}

// One slice a frame, however often the frame is built.
search_work :: proc(state: ^Search_State, now: f64) {
	if state.due > 0 && now >= state.due {
		state.due = 0
		state.working = true
		state.place = 0
		clear(&state.found)
	}
	if !state.working || now == state.worked_at do return

	state.worked_at = now
	end := min(state.place + SEARCH_SLICE, SEARCH_ITEMS)
	for item in state.place ..< end {
		if strings.contains(state.names[item], state.wanted) do append(&state.found, item)
	}
	state.place = end
	if end < SEARCH_ITEMS do return

	state.working = false
	clear(&state.shown)
	append(&state.shown, ..state.found[:])
	state.shown_for = state.wanted
}

search_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	if run.down || run.blurred || !rng_chance(rng, 35) do return {}, false

	node, focused := node_focused(fast(run))
	if !focused || node.role != .Text_Field {
		field, ok := node_find(fast(run), .Text_Field, "Search")
		if !ok || !rng_chance(rng, 40) do return {}, false
		return aimed_at(run, .Click, field), true
	}
	// Nothing has a long name in it.
	if len(node.value) > 2 && rng_chance(rng, 80) do return {kind = .Key, key = .Backspace}, true
	return {kind = .Type, text = rng_pick(rng, SEARCH_TEXTS)}, true
}

// Which item a button is for; -1 for one that isn't a result's.
search_item :: proc(model: ^Search_Model, label: string) -> int {
	item := card_of(label[strings.last_index_byte(label, ' ') + 1:]) - 1
	if item < 0 || item >= len(model.names) || model.names[item] != label do return -1
	return item
}

search_busy :: proc(run: ^Run) -> bool {
	state := (^Search_State)(fast(run).state)
	return state.working || state.due > 0
}

search_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Search_Model)(run.model)
	model.stopping = false
	model.busy = search_busy(run)
	model.pick = -1
	model.pick_loose = false
	if !effect.has_click || effect.clicks.role != .Button do return

	if effect.clicks.label == "Stop" {
		model.stopping = true
		return
	}
	model.pick = search_item(model, effect.clicks.label)
	if model.pick < 0 do return

	model.pick_loose = model.busy
	if !model.pick_loose {
		model.picked = model.pick
		model.picks += 1
		count(run, "picked")
	}
}

search_check :: proc(run: ^Run, world: ^World) {
	model := (^Search_Model)(run.model)
	state := (^Search_State)(world.state)
	now := world.harness.ui.time
	text := strings.to_string(state.text)
	if text != model.text {
		if model.busy do count(run, "typed over a search")
		model.text = strings.clone(text, run.allocator)
		model.changed_at = now
	}

	RULE :: "a search ends with what matches"
	busy := state.working || state.due > 0
	if state.stopped {
		check(
			run,
			!busy,
			"a stopped search stays so",
			"due %v, working %v",
			state.due,
			state.working,
		)
	} else {
		frames :: SEARCH_ITEMS / SEARCH_SLICE + 1
		done_by := model.changed_at + SEARCH_DELAY + frames * TICK + SEARCH_LATE
		if now > done_by {
			check(
				run,
				!busy && state.shown_for == model.text,
				RULE,
				"it shows %q for %q, %v s later",
				state.shown_for,
				model.text,
				now - model.changed_at,
			)
		}
	}
	if model.stopping && world == fast(run) {
		if state.stopped do count(run, "stopped")
		check(run, state.stopped || !busy, "a stopped search stays so", "it goes on")
	}

	if !model.has || model.expects != state.shown_for {
		model.has = true
		model.expects = strings.clone(state.shown_for, run.allocator)
		clear(&model.expected)
		for name, item in model.names {
			if strings.contains(name, model.expects) do append(&model.expected, item)
		}
		if run.down do count(run, "results changed during a press")
		count(run, "searches")
	}
	check(
		run,
		slice.equal(state.shown[:], model.expected[:]),
		RULE,
		"%d for %q, not %d",
		len(state.shown),
		state.shown_for,
		len(model.expected),
	)

	if model.pick_loose {
		picked := state.picks == model.picks + 1 && state.picked == model.pick
		if picked && world == slow(run) {
			model.picks += 1
			model.picked = model.pick
			count(run, "picked while searching")
		}
		check(
			run,
			picked || state.picks == model.picks,
			"a click picks its result",
			"%d, not %d",
			state.picked,
			model.pick,
		)
	} else {
		same := state.picks == model.picks && state.picked == model.picked
		check(run, same, "a click picks its result", "%d, not %d", state.picked, model.picked)
	}
	if !run.failed do search_check_screen(run, world, model)
}

// The rows on screen follow each other as in the results.
search_check_screen :: proc(run: ^Run, world: ^World, model: ^Search_Model) {
	view, ok := node_find(world, .Scroll_Area, "Results")
	if !ok do return

	before := -1
	bottom := view.rect.y
	for node in world.harness.out.a11y {
		if node.role != .Button || !node_shown(node) do continue

		item := search_item(model, node.label)
		if item < 0 do continue

		place, found := slice.binary_search(model.expected[:], item)
		check(run, found, "the rows are the results", "%q isn't one", node.label)
		if before >= 0 do check(run, place == before + 1, "the rows are the results", "%q after place %d", node.label, before)
		before = place
		bottom = node.rect.y + node.rect.h
	}
	if len(model.expected) > 0 && view.rect.h > 40 {
		check(
			run,
			before >= 0,
			"the rows are the results",
			"none shows of %d",
			len(model.expected),
		)
		last := before == len(model.expected) - 1
		check(
			run,
			last || bottom > view.rect.y + view.rect.h - 40,
			"the rows are the results",
			"they end at %v in %v",
			bottom,
			view.rect,
		)
	}
}
