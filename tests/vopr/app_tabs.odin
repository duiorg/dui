package vopr

import dui "../../dui"
import "core:fmt"
import "core:slice"

// Tabs that close and reorder, with one disabled, and two rows of segments. A click's effect is
// worked out from the control it lands on; what a key or a slide does is left to the control,
// within what it may do.
TABS := Scenario {
	name = "tabs",
	size = {640, 320},
	weights = #partial{
		.Wait = 1,
		.Move = 2,
		.Press = 4,
		.Click = 8,
		.Key = 6,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 4,
	},
	keys = {.Tab, .Enter, .Space, .Escape, .Left, .Right, .Home, .End, .Backspace, .Delete},
	app = tabs_app,
	create = proc(config: Config) -> rawptr {
		state := new(Tabs_State)
		tabs_reset(state)
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Tabs_Model)
		tabs_reset(&model.state)
		return model
	},
	generate = tabs_generate,
	predict = tabs_predict,
	check = tabs_check,
	minimums = {
		{"tabs picked", 43},
		{"tabs picked by key", 6},
		{"tabs moved", 46},
		{"tabs closed", 23},
		{"tabs closed by key", 3},
		{"tabs reopened", 3},
		{"presses ended by a close", 1},
		{"ranges picked", 33},
		{"ranges picked by key or slide", 7},
		{"days turned", 63},
		{"days turned by key or slide", 5},
	},
}

TAB_NAMES := []string{"Account", "Password", "Billing", "Team", "Usage", "Logs"}
TAB_OFF :: "Billing"
REOPEN :: "Reopen tabs"
RANGES := []string{"Day", "Week", "Month", "Year"}
RANGE_OFF :: 2
DAYS := []string{"Mon", "Tue", "Wed", "Thu", "Fri"}

Tabs_State :: struct {
	names:    [dynamic]string,
	// Display position to tab.
	order:    [dynamic]int,
	selected: int,
	range:    int,
	days:     [5]bool,
}

Tabs_Part :: enum {
	Tabs,
	Range,
	Days,
}

Tabs_Model :: struct {
	using state: Tabs_State,
	// The parts the last action may have changed in a way the model leaves to the control.
	unsure:      bit_set[Tabs_Part],
	// The pointer is down on a tab or its close button.
	holds_tab:   bool,
}

tabs_reset :: proc(state: ^Tabs_State) {
	clear(&state.names)
	clear(&state.order)
	for name, i in TAB_NAMES {
		append(&state.names, name)
		append(&state.order, i)
	}
	state.selected = 0
}

tabs_remove :: proc(state: ^Tabs_State, closed: int) {
	ordered_remove(&state.names, closed)
	for tab_idx, i in state.order {
		if tab_idx != closed do continue

		ordered_remove(&state.order, i)
		break
	}
	for &tab_idx in state.order {
		if tab_idx > closed do tab_idx -= 1
	}
}

tabs_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Tabs_State)(data)
	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(12), gap = 12}) {
		closed := -1
		off := make([]bool, len(state.names), context.temp_allocator)
		for name, i in state.names {
			off[i] = name == TAB_OFF
		}
		options := dui.Tabs {
			label    = "Settings",
			closed   = &closed,
			disabled = off,
			order    = state.order[:],
		}
		if dui.tabs(ui, &state.selected, state.names[:], options) {
			if state.selected >= 0 && state.selected < len(state.names) {
				dui.text(ui, fmt.tprintf("Showing %s", state.names[state.selected]))
			} else if dui.button(ui, REOPEN).clicked {
				tabs_reset(state)
			}
		}
		if closed >= 0 do tabs_remove(state, closed)

		dui.segmented(ui, &state.range, RANGES, {label = "Range", off = {RANGE_OFF}})
		dui.segmented_multi(ui, state.days[:], DAYS, {label = "Days"})
	}
}

// A tab is pressed now and then, and one held down is dragged along the row, which reorders it.
tabs_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	if !run.down {
		if !rng_chance(rng, 8) do return {}, false

		tab, found := target_pick(run, .Tab)
		if !found do return {}, false
		return aimed_at(run, .Press, tab), true
	}

	pressed, ok := node_by_id(fast(run), run.press)
	if !ok || pressed.role != .Tab do return {}, false

	switch rng_below(rng, 10) {
	case 0 ..< 6:
		width := int(fast(run).harness.size.x)
		return {kind = .Move, at = {rng_below(rng, width), int(pressed.rect.y) + 8}}, true
	case 6:
		return {kind = .Key, key = .Escape}, true
	}
	return {}, false
}

tab_named :: proc(state: ^Tabs_State, name: string) -> int {
	for tab_name, i in state.names {
		if tab_name == name do return i
	}
	return -1
}

label_idx :: proc(labels: []string, label: string) -> int {
	for known, i in labels {
		if known == label do return i
	}
	return -1
}

// The part a node belongs to: every label is in one part only.
tabs_part_of :: proc(node: dui.A11y_Node) -> (Tabs_Part, bool) {
	#partial switch node.role {
	case .Tab:
		return .Tabs, true
	case .Radio:
		return .Range, true
	case .Checkbox:
		return .Days, true
	}
	return {}, false
}

tabs_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Tabs_Model)(run.model)
	world := fast(run)
	model.unsure = {}
	model.holds_tab = false
	if pressed, ok := node_by_id(world, run.press); ok && run.down {
		model.holds_tab = pressed.role == .Tab || pressed.role == .Button
	}

	// A tab picks itself as the press goes down: let go after a drag, it is no click, and a key
	// may have picked another meanwhile.
	if effect.has_click && action.kind == .Release && effect.clicks.role == .Tab {
		model.unsure += {.Tabs}
		return
	}
	if effect.has_click {
		tabs_click(run, model, effect.clicks)
		return
	}

	#partial switch action.kind {
	case .Key, .Key_Down, .Key_Up, .Type, .Compose:
		// Arrows move the choice with the focus, and Delete closes a tab.
		focused, has_focus := node_focused(world)
		if !has_focus do return

		if part, in_part := tabs_part_of(focused); in_part do model.unsure += {part}
	case .Press:
		// A tab is picked as the button goes down, so a drag can start from it.
		hit, found, _ := hit_at(world, effect.pos)
		if !found || hit.role != .Tab || .Disabled in hit.states do return

		model.selected = tab_named(model, hit.label)
		count(run, "tabs picked")
	case .Release:
		// A press that slides along a row of segments picks the one it is let go over, and a
		// dragged tab is under the pointer wherever that goes.
		pressed, ok := node_by_id(world, run.press)
		if !ok do return

		if part, in_part := tabs_part_of(pressed); in_part do model.unsure += {part}
	}
}

tabs_click :: proc(run: ^Run, model: ^Tabs_Model, clicked: dui.A11y_Node) {
	#partial switch clicked.role {
	case .Tab:
		model.selected = tab_named(model, clicked.label)
		count(run, "tabs picked")
	case .Radio:
		model.range = label_idx(RANGES, clicked.label)
		count(run, "ranges picked")
	case .Checkbox:
		day_idx := label_idx(DAYS, clicked.label)
		model.days[day_idx] = !model.days[day_idx]
		count(run, "days turned")
	case .Button:
		if clicked.label == REOPEN {
			tabs_reset(model)
			count(run, "tabs reopened")
			return
		}

		closed := tab_named(model, clicked.label[len("Close "):])
		if closed == model.selected do model.selected = tabs_next(model, closed)
		if model.selected > closed do model.selected -= 1
		tabs_remove(model, closed)
		tabs_let_go(run, model)
		count(run, "tabs closed")
	}
}

// A tab is known by its place in the row, so a press on one ends when a tab closes.
tabs_let_go :: proc(run: ^Run, model: ^Tabs_Model) {
	if !model.holds_tab do return

	run.press = 0
	count(run, "presses ended by a close")
}

// The tab that takes over from a closed one: the next enabled one in the row, else the one before.
tabs_next :: proc(state: ^Tabs_State, closed: int) -> int {
	pos := slice.linear_search(state.order[:], closed) or_else 0
	for tab_idx in state.order[pos + 1:] {
		if state.names[tab_idx] != TAB_OFF do return tab_idx
	}
	for i := pos - 1; i >= 0; i -= 1 {
		tab_idx := state.order[i]
		if state.names[tab_idx] != TAB_OFF do return tab_idx
	}
	return -1
}

tabs_check :: proc(run: ^Run, world: ^World) {
	model := (^Tabs_Model)(run.model)
	state := (^Tabs_State)(world.state)
	if !world.slow do tabs_follow(run, model, state)
	if run.failed do return

	RULE :: "tabs and segments match the model"
	check(
		run,
		slice.equal(state.names[:], model.names[:]),
		RULE,
		"the tabs are %v, not %v",
		state.names,
		model.names,
	)
	check(
		run,
		state.selected == model.selected,
		RULE,
		"tab %d is picked, not %d",
		state.selected,
		model.selected,
	)
	check(run, state.range == model.range, RULE, "range %d, not %d", state.range, model.range)
	check(run, state.days == model.days, RULE, "days %v, not %v", state.days, model.days)
	if run.failed || !world.slow do return

	tabs_check_screen(run, world, state)
}

// Takes from the app what the model left to the controls, after checking it is something they
// may do.
tabs_follow :: proc(run: ^Run, model: ^Tabs_Model, state: ^Tabs_State) {
	RULE :: "a control changes only what it may"
	if .Tabs in model.unsure {
		// A key closes at most the tab it is on.
		gone := len(model.names) - len(state.names)
		check(run, gone == 0 || gone == 1, RULE, "%d tabs went at once", gone)
		if run.failed do return

		if gone == 1 {
			tabs_let_go(run, model)
			count(run, "tabs closed by key")
		}
		if state.selected != model.selected do count(run, "tabs picked by key")
		clear(&model.names)
		append(&model.names, ..state.names[:])
		model.selected = state.selected
	}
	if .Range in model.unsure {
		if state.range != model.range do count(run, "ranges picked by key or slide")
		model.range = state.range
	}
	if .Days in model.unsure {
		if state.days != model.days do count(run, "days turned by key or slide")
		model.days = state.days
	}

	// Where each tab sits is the drag's to say.
	if len(state.order) == len(model.order) && !slice.equal(state.order[:], model.order[:]) {
		count(run, "tabs moved")
	}
	clear(&model.order)
	append(&model.order, ..state.order[:])

	seen: bit_set[0 ..< 64]
	for tab_idx in state.order {
		in_range := tab_idx >= 0 && tab_idx < len(state.names)
		check(run, in_range && tab_idx not_in seen, RULE, "the order is %v", state.order)
		if run.failed do return

		seen += {tab_idx}
	}
	check(run, len(state.order) == len(state.names), RULE, "the order is %v", state.order)

	picked_ok := state.selected == -1
	if state.selected >= 0 && state.selected < len(state.names) {
		picked_ok = state.names[state.selected] != TAB_OFF
	}
	check(run, picked_ok, RULE, "tab %d is picked of %v", state.selected, state.names)
	check(run, state.range != RANGE_OFF, RULE, "the range that is off is picked")
}

tabs_check_screen :: proc(run: ^Run, world: ^World, state: ^Tabs_State) {
	RULE :: "the screen shows what is picked"
	shown_tabs := 0
	for node in world.harness.out.a11y {
		#partial switch node.role {
		case .Tab:
			shown_tabs += 1
			picked := state.selected >= 0 && state.names[state.selected] == node.label
			check(
				run,
				(.Selected in node.states) == picked,
				RULE,
				"tab %q, with %q picked",
				node.label,
				node.states,
			)
		case .Radio:
			picked := RANGES[state.range] == node.label
			check(run, (.Checked in node.states) == picked, RULE, "range %q", node.label)
		case .Checkbox:
			turned_on := state.days[label_idx(DAYS, node.label)]
			check(run, (.Checked in node.states) == turned_on, RULE, "day %q", node.label)
		}
	}
	check(
		run,
		shown_tabs == len(state.names),
		RULE,
		"%d tabs on screen for %d",
		shown_tabs,
		len(state.names),
	)
}
