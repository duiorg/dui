package vopr

import dui "../../dui"
import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"

// Controls at their edges: a toolbar with a nested group and an accordion with more than 64
// items, a short toolbar with a nested group that fits wide windows, a range slider that assistive technology sets, and a calendar that starts in the first
// days of year 1.
CONTROLS := Scenario {
	name = "controls",
	size = {720, 520},
	weights = #partial{
		.Wait = 1,
		.Move = 1,
		.Press = 1,
		.Click = 6,
		.Key = 8,
		.Wheel = 2,
		.Resize = 1,
		.A11y_Press = 3,
		.A11y_Set = 4,
	},
	keys = {
		.Tab,
		.Enter,
		.Space,
		.Escape,
		.Left,
		.Right,
		.Up,
		.Down,
		.Home,
		.End,
		.Page_Up,
		.Page_Down,
	},
	app = controls_app,
	create = proc(config: Config) -> rawptr {
		state := new(Controls_State)
		state.low = 20
		state.high = 80
		state.day = {1, 1, 3}
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Controls_Model)
	},
	generate = controls_generate,
	predict = controls_predict,
	check = controls_check,
	minimums = {{"sections past 64", 4}, {"values set", 40}, {"calendar moves in year 1", 20}},
}

TOOLS :: 70
TOOLS_NESTED :: 4
EDITS :: 6
SECTIONS :: 70

Controls_State :: struct {
	tools: [TOOLS]bool,
	edits: [EDITS]bool,
	open:  dui.Accordion_Set,
	low:   f32,
	high:  f32,
	day:   dui.Date,
}

Controls_Model :: struct {
	sections: [SECTIONS]bool,
	// The values assistive technology just set, when the last step set one.
	set:      bool,
	low:      f32,
	high:     f32,
	// Keys moved focus inside the calendar grid, where it must stay.
	in_grid:  bool,
}

controls_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Controls_State)(data)
	if dui.column(ui, {padding = dui.all(8), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.toolbar(ui, {label = "Tools"}) {
			for i in 0 ..< TOOLS_NESTED {
				label := fmt.tprintf("Tool %d", i + 1)
				dui.toolbar_toggle(ui, label, &state.tools[i], {key = u64(i) + 1})
			}

			if dui.toolbar(ui, {label = "More tools"}) {
				for i in TOOLS_NESTED ..< TOOLS {
					label := fmt.tprintf("Tool %d", i + 1)
					dui.toolbar_toggle(ui, label, &state.tools[i], {key = u64(i) + 1})
				}
			}
		}

		if dui.toolbar(ui, {label = "Edit"}) {
			for i in 0 ..< EDITS / 2 {
				dui.toolbar_toggle(ui, fmt.tprintf("Edit %d", i + 1), &state.edits[i], {key = u64(i) + 1})
			}
			if dui.toolbar(ui, {label = "Style"}) {
				for i in EDITS / 2 ..< EDITS {
					label := fmt.tprintf("Edit %d", i + 1)
					dui.toolbar_toggle(ui, label, &state.edits[i], {key = u64(i) + 1})
				}
			}
		}

		if dui.row(ui, {gap = 12, width = dui.grow(), height = dui.grow()}) {
			if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
				if dui.accordion(ui, &state.open, {label = "Sections"}) {
					for i in 0 ..< SECTIONS {
						title := fmt.tprintf("Section %d", i + 1)
						if dui.accordion_item(ui, title) {
							dui.text(ui, fmt.tprintf("Body %d", i + 1))
						}
					}
				}
			}

			if dui.column(ui, {gap = 12, width = dui.fixed(260)}) {
				dui.range_slider(ui, &state.low, &state.high, {min = 0, max = 100, step = 1})
				dui.calendar(ui, &state.day, {today = {1, 1, 3}, label = "Day"})
			}
		}
	}
}

controls_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	node, focused := node_focused(fast(run))
	on_section := focused && node.role == .Button && strings.has_prefix(node.label, "Section ")
	if on_section && rng_chance(rng, 50) {
		key := rng_pick(rng, []dui.Key{.End, .End, .Enter, .Space, .Up, .Down})
		return {kind = .Key, key = key}, true
	}
	in_grid := focused && node.role == .Grid_Cell
	if in_grid && rng_chance(rng, 60) {
		key := rng_pick(rng, []dui.Key{.Left, .Up, .Home, .Page_Up, .Right, .Page_Down})
		mods: dui.Mods
		if key == .Page_Up && rng_chance(rng, 30) do mods = {.Shift}
		return {kind = .Key, key = key, mods = mods}, true
	}
	if rng_chance(rng, 6) {
		if month, ok := node_find(fast(run), .Button, "Previous month"); ok {
			return aimed_at(run, .Click, month), true
		}
	}
	return {}, false
}

controls_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Controls_Model)(run.model)
	model.set = false
	model.in_grid = false
	world := fast(run)

	node, focused := node_focused(world)
	grid_keys := []dui.Key{.Left, .Right, .Up, .Down, .Home, .End, .Page_Up, .Page_Down}
	if focused && node.role == .Grid_Cell && action.kind == .Key && !run.blurred {
		for key in grid_keys {
			if action.key == key do model.in_grid = true
		}
		if model.in_grid && calendar_year(world) == 1 do count(run, "calendar moves in year 1")
	}

	// A click outside an open menu only closes it.
	outside_menu := false
	for menu in world.harness.out.a11y {
		if menu.role != .Menu || !node_shown(menu) || action.kind != .Click do continue
		if !rect_has(menu.rect, effect.pos) do outside_menu = true
	}
	if effect.has_click && effect.clicks.role == .Button && !outside_menu {
		label := effect.clicks.label
		if strings.has_prefix(label, "Section ") {
			number, _ := strconv.parse_int(label[len("Section "):])
			section_idx := number - 1
			opens := !model.sections[section_idx]
			model.sections = {}
			model.sections[section_idx] = opens
			if section_idx >= 64 do count(run, "sections past 64")
		}
	}

	// A drag goes on setting the thumb it holds.
	if action.kind != .A11y_Set || effect.target.role != .Slider || run.down do return

	low, low_ok := node_find(world, .Slider, "Minimum")
	high, high_ok := node_find(world, .Slider, "Maximum")
	if !low_ok || !high_ok do return

	model.set = true
	model.low = f32(low.num)
	model.high = f32(high.num)
	wanted := f32(action.value)
	if effect.target.label == "Minimum" {
		model.low = clamp(wanted, 0, model.high)
	} else {
		model.high = clamp(wanted, model.low, 100)
	}
	count(run, "values set")
}

// The year of the month the calendar shows, from its grid's label: "January 1".
calendar_year :: proc(world: ^World) -> int {
	for node in world.harness.out.a11y {
		if node.role != .Grid do continue

		space := strings.last_index_byte(node.label, ' ')
		year, ok := strconv.parse_int(node.label[space + 1:])
		if !ok do return 0
		return year
	}
	return 0
}

controls_check :: proc(run: ^Run, world: ^World) {
	model := (^Controls_Model)(run.model)

	for node in world.harness.out.a11y {
		if node.role != .Button || !strings.has_prefix(node.label, "Section ") do continue

		number, _ := strconv.parse_int(node.label[len("Section "):])
		expanded := .Expanded in node.states
		check(
			run,
			expanded == model.sections[number - 1],
			"accordion sections open as clicked",
			"%s is %v, not %v",
			node.label,
			expanded,
			model.sections[number - 1],
		)
	}

	year := calendar_year(world)
	check(
		run,
		year >= 1 && year <= 9999,
		"the calendar stays in years 1 to 9999",
		"it shows year %d",
		year,
	)
	if model.in_grid {
		node, focused := node_focused(world)
		check(
			run,
			focused && node.role == .Grid_Cell,
			"calendar keys keep focus on a day",
			"focus is on %v %q",
			node.role,
			node.label,
		)
	}

	controls_check_spill(run, world, "Tools", "Tool ")
	controls_check_spill(run, world, "Edit", "Edit ")

	if !model.set do return

	RULE :: "assistive technology sets a range slider"
	for wanted in ([2]struct {
			label: string,
			value: f32,
		}{{"Minimum", model.low}, {"Maximum", model.high}}) {
		node, ok := node_find(world, .Slider, wanted.label)
		check(run, ok, RULE, "no %s thumb", wanted.label)
		if !ok do return

		check(
			run,
			math.abs(f32(node.num) - wanted.value) < 0.01,
			RULE,
			"%s is %v, not %v",
			wanted.label,
			node.num,
			wanted.value,
		)
	}
}

// The "»" menu takes only the items that don't fit: no room is left for another.
controls_check_spill :: proc(run: ^Run, world: ^World, label, item_prefix: string) {
	toolbar, has_toolbar := node_find(world, .Toolbar, label)
	more_right: f32 = -1
	widest: f32 = 0
	for item in nodes_inside(world, .Toolbar, label, .Button) {
		if item.label == "»" do more_right = item.rect.x + item.rect.w
		if strings.has_prefix(item.label, item_prefix) do widest = max(widest, item.rect.w)
	}
	if !has_toolbar || more_right < 0 do return

	TOOLBAR_INSET :: 4
	TOOLBAR_GAP :: 4
	// The next item's label has at most one digit more than the widest shown.
	DIGIT :: 10
	free := toolbar.rect.x + toolbar.rect.w - TOOLBAR_INSET - more_right
	check(
		run,
		free < widest + TOOLBAR_GAP + DIGIT,
		"a toolbar spills only what doesn't fit",
		"%.1f px free after » in %s",
		free,
		label,
	)
}
