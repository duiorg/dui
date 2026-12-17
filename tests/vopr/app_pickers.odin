package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"

// A list longer than its box, a select and a combobox, each with entries that are off. A click
// on an entry picks it; what keys, typing and a held press pick is left to the control, within
// the entries it may pick.
PICKERS := Scenario {
	name = "pickers",
	size = {520, 360},
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 3,
		.Click = 8,
		.Key = 8,
		.Type = 3,
		.Wheel = 2,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 4,
	},
	keys = {
		.Tab,
		.Enter,
		.Space,
		.Escape,
		.Up,
		.Down,
		.Home,
		.End,
		.Page_Up,
		.Page_Down,
		.Backspace,
	},
	app = pickers_app,
	create = proc(config: Config) -> rawptr {
		return new_clone(Pickers_State{picks = {.Place = 0, .Size = -1, .City = -1}})
	},
	model = proc(run: ^Run) -> rawptr {
		start := [Pickers_Part]int {
			.Place = 0,
			.Size  = -1,
			.City  = -1,
		}
		return new_clone(Pickers_Model{picks = start, before = start})
	},
	generate = pickers_generate,
	predict = pickers_predict,
	check = pickers_check,
	minimums = {
		{"places picked", 85},
		{"sizes picked", 20},
		{"cities picked", 12},
		{"entries clicked", 85},
		{"entries clicked in an open list", 35},
		{"entries picked by key or hold", 24},
	},
}

PLACES :: 40
// Every so many places is off.
PLACE_OFF_EVERY :: 6
SIZES := []string{"Small", "Medium", "Large", "Huge", "Tiny"}
SIZES_OFF := []int{3}
CITIES := []string{"Amsterdam", "Athens", "Berlin", "Bern", "Lisbon", "London", "Madrid", "Oslo"}
CITIES_OFF := []int{1}

Pickers_Part :: enum {
	Place,
	Size,
	City,
}

Pickers_State :: struct {
	picks: [Pickers_Part]int,
	query: strings.Builder,
}

Pickers_Model :: struct {
	picks:  [Pickers_Part]int,
	// The parts the last action may have changed in a way the model leaves to the control.
	unsure: bit_set[Pickers_Part],
	// What was picked at the last check, to count the picks.
	before: [Pickers_Part]int,
}

PICKED := [Pickers_Part]string {
	.Place = "places picked",
	.Size  = "sizes picked",
	.City  = "cities picked",
}

place_off :: proc(place_idx: int) -> bool {
	return place_idx % PLACE_OFF_EVERY == PLACE_OFF_EVERY - 1
}

pickers_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Pickers_State)(data)
	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(12), gap = 12}) {
		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.select(
				ui,
				&state.picks[.Size],
				SIZES,
				{label = "Size", placeholder = "Pick a size", disabled_items = SIZES_OFF},
			)
			dui.combobox(
				ui,
				&state.query,
				&state.picks[.City],
				CITIES,
				{label = "City", width = dui.fixed(200), disabled_items = CITIES_OFF},
			)
		}
		if dui.listbox(ui, &state.picks[.Place], {label = "Places", height = dui.fixed(160)}) {
			for place_idx in 0 ..< PLACES {
				label := fmt.tprintf("Place %d", place_idx)
				dui.option(ui, label, {disabled = place_off(place_idx), key = u64(place_idx) + 1})
			}
		}
	}
}

// Opening a list and then picking from it is two steps in the right order, which chance alone
// gets to too rarely.
pickers_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	world := fast(run)
	open_part, open := pickers_open(world)
	if !open {
		if !rng_chance(rng, 12) do return {}, false

		trigger, found := target_pick(run, .Combobox)
		if !found do return {}, false
		return aimed_at(run, .Click, trigger), true
	}
	if !rng_chance(rng, 40) do return {}, false

	entries := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in world.harness.out.a11y {
		if node.role != .Option || node.rect.w < 4 || node.rect.h < 4 do continue

		part, _, ok := pickers_entry_of(node)
		if ok && part == open_part do append(&entries, node)
	}
	if len(entries) == 0 do return {}, false
	return aimed_at(run, .Click, rng_pick(rng, entries[:])), true
}

// The part an entry or a control belongs to, and which entry it is: every label is in one part.
pickers_entry_of :: proc(node: dui.A11y_Node) -> (part: Pickers_Part, entry: int, ok: bool) {
	if node.role == .Combobox {
		if node.label == "Size" do return .Size, -1, true
		return .City, -1, true
	}
	if node.role != .Option && node.role != .Text_Field do return {}, -1, false

	if strings.has_prefix(node.label, "Place ") {
		entry = 0
		for digit in node.label[len("Place "):] {
			entry = entry * 10 + int(digit - '0')
		}
		return .Place, entry, true
	}
	if size_idx := label_idx(SIZES, node.label); size_idx >= 0 do return .Size, size_idx, true
	if city_idx := label_idx(CITIES, node.label); city_idx >= 0 do return .City, city_idx, true
	return {}, -1, false
}

pickers_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Pickers_Model)(run.model)
	world := fast(run)
	model.unsure = {}

	#partial switch action.kind {
	case .Press, .Release, .Click:
		// An open list is over the rest, and a click beside it only closes it. One aimed at an
		// entry of it lands there; where any other lands is the list's to say.
		open_part := pickers_open(world) or_break
		if action.kind == .Click && effect.has_target && effect.target.role == .Option {
			part, entry, _ := pickers_entry_of(effect.target)
			if part == open_part && .Disabled not_in effect.target.states {
				model.picks[part] = entry
				count(run, "entries clicked in an open list")
				return
			}
		}
		model.unsure = {.Place, .Size, .City}
		return
	}

	if effect.has_click {
		part, entry, ok := pickers_entry_of(effect.clicks)
		if ok && entry >= 0 && effect.clicks.role == .Option {
			model.picks[part] = entry
			count(run, "entries clicked")
			return
		}
	}

	#partial switch action.kind {
	case .Key, .Key_Down, .Key_Up, .Type, .Compose:
		focused, has_focus := node_focused(world)
		if !has_focus do return

		if part, _, ok := pickers_entry_of(focused); ok do model.unsure += {part}
	case .Press, .Release, .Move, .Cancel, .Blur:
		// A press held on a select picks the entry it is let go over, and a list follows a press
		// that slides along it.
		if !run.down && action.kind != .Press do return

		model.unsure = {.Place, .Size, .City}
	}
}

// The select or the combobox whose list is open.
pickers_open :: proc(world: ^World) -> (Pickers_Part, bool) {
	for node in world.harness.out.a11y {
		if node.role != .Combobox || .Expanded not_in node.states do continue

		part, _, _ := pickers_entry_of(node)
		return part, true
	}
	return {}, false
}

pickers_off :: proc(part: Pickers_Part, entry: int) -> bool {
	switch part {
	case .Place:
		return place_off(entry)
	case .Size:
		return entry == SIZES_OFF[0]
	case .City:
		return entry == CITIES_OFF[0]
	}
	return false
}

pickers_count :: proc(part: Pickers_Part) -> int {
	switch part {
	case .Place:
		return PLACES
	case .Size:
		return len(SIZES)
	case .City:
		return len(CITIES)
	}
	return 0
}

pickers_check :: proc(run: ^Run, world: ^World) {
	model := (^Pickers_Model)(run.model)
	state := (^Pickers_State)(world.state)

	MAY :: "a control picks only what it may"
	RULE :: "the lists match the model"
	for part in Pickers_Part {
		picked := state.picks[part]
		in_range := picked >= -1 && picked < pickers_count(part)
		check(run, in_range, MAY, "%v picked entry %d", part, picked)
		check(
			run,
			picked < 0 || !pickers_off(part, picked),
			MAY,
			"%v picked %d, which is off",
			part,
			picked,
		)
		if run.failed do return

		if part in model.unsure && !world.slow {
			if picked != model.picks[part] do count(run, "entries picked by key or hold")
			model.picks[part] = picked
		}
		check(
			run,
			picked == model.picks[part],
			RULE,
			"%v has entry %d picked, not %d",
			part,
			picked,
			model.picks[part],
		)
	}
	if run.failed do return

	if !world.slow {
		for part in Pickers_Part {
			if state.picks[part] != model.before[part] do count(run, PICKED[part])
		}
		model.before = state.picks
		return
	}

	SHOWN :: "the screen shows what is picked"
	for node in world.harness.out.a11y {
		part, entry, ok := pickers_entry_of(node)
		if !ok || node.role != .Option || part != .Place do continue

		picked := state.picks[.Place] == entry
		check(
			run,
			(.Selected in node.states) == picked,
			SHOWN,
			"%q with %v",
			node.label,
			node.states,
		)
	}
}
