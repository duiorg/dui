package vopr

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:slice"
import "core:strings"

// Cards that are added, taken away, replaced and moved while they are clicked: a click never
// reaches another card that took the place of the one it was for.
DYNAMIC_COUNTERS := Scenario {
	name = "dynamic_counters",
	size = {460, 380},
	slack = PIXEL,
	weights = COUNTER_WEIGHTS,
	app = counters_app,
	create = proc(config: Config) -> rawptr {
		return counters_create(false)
	},
	model = proc(run: ^Run) -> rawptr {
		return new_clone(Counters_Model{state = counters_create(false)^})
	},
	generate = counters_generate,
	allow = counters_allow,
	predict = counters_predict,
	apply = counters_apply,
	check = counters_check,
	minimums = COUNTER_MINIMUMS,
}

// The same with each card's count in dui.state: a new card starts at 0, also under a key used
// before, and what a card that is gone held is freed.
RETAINED_COUNTERS := Scenario {
	name = "retained_counters",
	size = {460, 380},
	slack = PIXEL,
	weights = COUNTER_WEIGHTS,
	app = counters_app,
	create = proc(config: Config) -> rawptr {
		return counters_create(true)
	},
	model = proc(run: ^Run) -> rawptr {
		return new_clone(Counters_Model{state = counters_create(true)^})
	},
	generate = counters_generate,
	allow = counters_allow,
	predict = counters_predict,
	apply = counters_apply,
	check = counters_check,
	minimums = COUNTER_MINIMUMS,
}

COUNTER_WEIGHTS :: #partial [Action_Kind]int {
	.Wait       = 2,
	.Move       = 2,
	.Press      = 4,
	.Click      = 8,
	.Key        = 3,
	.Wheel      = 2,
	.Resize     = 1,
	.Blur       = 1,
	.Cancel     = 1,
	.A11y_Press = 2,
	.App        = 5,
}

COUNTER_MINIMUMS := []Minimum {
	{"adds", 39},
	{"removed", 69},
	{"gone while pressed", 2},
	{"gone while a key held it", 8},
	{"came back", 18},
}

Card :: struct {
	id:    int,
	count: int,
}

Counters_State :: struct {
	cards:    [dynamic]Card,
	gone:     [dynamic]int,
	last_id:  int,
	retained: bool,
}

Counters_Model :: struct {
	using state: Counters_State,
	// The button Space went down on.
	held:        dui.Id,
	held_label:  string,
	space_down:  bool,
}

Card_Local :: struct {
	card:  int,
	count: int,
}

counters_create :: proc(retained: bool) -> ^Counters_State {
	state := new(Counters_State)
	state.retained = retained
	for id in 1 ..= 5 do append(&state.cards, Card{id = id})
	state.last_id = 5
	return state
}

counters_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Counters_State)(data)
	column := dui.Box {
		padding = dui.all(10),
		gap     = 8,
		width   = dui.grow(),
		height  = dui.grow(),
	}
	if dui.column(ui, column) {
		if dui.button(ui, "New card").clicked {
			state.last_id += 1
			append(&state.cards, Card{id = state.last_id})
		}
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow(), gap = 6}) {
			removed := 0
			for &card in state.cards {
				box := dui.Box {
					key     = u64(card.id),
					width   = dui.grow(),
					gap     = 8,
					padding = dui.all(6),
					fill    = {240, 240, 245, 255},
					dir     = .Row,
				}
				if state.retained && card.id % 3 == 0 {
					if dui.memo(ui, u64(card.id), box) {
						if counter_card(ui, state, &card) do removed = card.id
					}
				} else if dui.row(ui, box) {
					if counter_card(ui, state, &card) do removed = card.id
				}
			}
			if removed > 0 do card_remove(state, removed)
		}
	}
}

counter_card :: proc(ui: ^dui.UI, state: ^Counters_State, card: ^Card) -> bool {
	count := &card.count
	if state.retained {
		local := dui.state(ui, Card_Local)
		if local.card == 0 do local.card = card.id
		count = &local.count
	}
	if dui.button(ui, fmt.tprintf("Count %d", card.id)).clicked do count^ += 1
	dui.text(ui, fmt.tprintf("%d", count^))
	return dui.button(ui, fmt.tprintf("Remove %d", card.id)).clicked
}

card_place :: proc(state: ^Counters_State, id: int) -> (int, bool) {
	for card, place in state.cards {
		if card.id == id do return place, true
	}
	return 0, false
}

card_remove :: proc(state: ^Counters_State, id: int) {
	if place, ok := card_place(state, id); ok {
		ordered_remove(&state.cards, place)
		append(&state.gone, id)
	}
}

// What the app does by itself, the same in both copies and in the model.
counters_change :: proc(state: ^Counters_State, value: int) -> string {
	where_to := value / 8
	size := len(state.cards)
	switch value % 8 {
	case 0, 1:
		if size > 14 do break

		state.last_id += 1
		inject_at(&state.cards, where_to % (size + 1), Card{id = state.last_id})
		return "adds"
	case 2, 3:
		if size == 0 do break

		card_remove(state, state.cards[where_to % size].id)
		return "removed"
	case 4, 5:
		if size == 0 do break

		place := where_to % size
		card_remove(state, state.cards[place].id)
		state.last_id += 1
		inject_at(&state.cards, place, Card{id = state.last_id})
		return "replaced"
	case 6:
		slice.reverse(state.cards[:])
		return "turned around"
	case 7:
		if len(state.gone) == 0 || size > 14 do break

		id := pop(&state.gone)
		inject_at(&state.cards, where_to % (size + 1), Card{id = id})
		return "came back"
	}
	return "left alone"
}

counters_apply :: proc(run: ^Run, world: ^World, action: Action) {
	_ = counters_change((^Counters_State)(world.state), action.value)
}

counters_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Counters_Model)(run.model)
	rng := &run.rng
	if model.space_down {
		switch rng_below(rng, 4) {
		case 0, 1:
			return {kind = .App, value = rng_below(rng, 1 << 20)}, true
		case 2:
			return {kind = .Key_Up, key = .Space}, true
		case 3:
			return {kind = .Wait, ms = rng_range(rng, 1, 300)}, true
		}
	}
	if run.down && rng_chance(rng, 40) {
		return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	}
	node, focused := node_focused(fast(run))
	if !run.down && !run.blurred && focused && node.role == .Button && rng_chance(rng, 25) {
		return {kind = .Key_Down, key = .Space}, true
	}
	return {}, false
}

counters_allow :: proc(run: ^Run, action: Action, effect: Effect) -> bool {
	model := (^Counters_Model)(run.model)
	#partial switch action.kind {
	case .Key_Up:
		return model.space_down
	case .App, .Wait, .Move, .Blur, .Activate:
		return true
	case .Cancel:
		return !model.space_down
	}
	return !model.space_down
}

counters_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Counters_Model)(run.model)
	#partial switch action.kind {
	case .App:
		pressed, _ := node_by_id(slow(run), run.press)
		pressed_card := card_of(pressed.label)
		held_card := card_of(model.held_label)

		count(run, counters_change(&model.state, action.value))
		if pressed_card > 0 {
			if _, ok := card_place(&model.state, pressed_card); !ok do count(run, "gone while pressed")
		}
		if held_card > 0 {
			if _, ok := card_place(&model.state, held_card); !ok {
				count(run, "gone while a key held it")
				model.held = 0
				model.held_label = ""
			}
		}
	case .Key_Down:
		node, focused := node_focused(fast(run))
		model.space_down = true
		if focused && node.role == .Button {
			model.held = node.id
			model.held_label = fmt.aprint(node.label)
		}
	case .Key_Up:
		if model.held != 0 do counters_click(run, model, model.held_label)
		model.held = 0
		model.held_label = ""
		model.space_down = false
	case .Blur:
		model.held = 0
		model.held_label = ""
		model.space_down = false
	}
	if effect.has_click do counters_click(run, model, effect.clicks.label)
}

counters_click :: proc(run: ^Run, model: ^Counters_Model, label: string) {
	id := card_of(label)
	switch {
	case label == "New card":
		model.last_id += 1
		append(&model.cards, Card{id = model.last_id})
	case strings.has_prefix(label, "Count"):
		place, ok := card_place(&model.state, id)
		if ok do model.cards[place].count += 1
		count(run, "counted")
	case strings.has_prefix(label, "Remove"):
		card_remove(&model.state, id)
		count(run, "removed")
	}
}

// The number at the end of a button's label; 0 for the one that adds.
card_of :: proc(label: string) -> int {
	id := 0
	for c in label {
		if c >= '0' && c <= '9' do id = id * 10 + int(c - '0')
	}
	return id
}

counters_check :: proc(run: ^Run, world: ^World) {
	model := (^Counters_Model)(run.model)
	state := (^Counters_State)(world.state)
	RULE :: "clicks reach their card"
	check(
		run,
		len(state.cards) == len(model.cards),
		RULE,
		"%d cards, not %d",
		len(state.cards),
		len(model.cards),
	)
	if run.failed do return

	for card, place in state.cards {
		wanted := model.cards[place]
		check(run, card.id == wanted.id, RULE, "card %d is %d, not %d", place, card.id, wanted.id)
		if !state.retained {
			check(
				run,
				card.count == wanted.count,
				RULE,
				"card %d counts %d, not %d",
				card.id,
				card.count,
				wanted.count,
			)
		}
	}
	if !state.retained || run.failed do return

	counts := make(map[int]int, context.temp_allocator)
	for _, entry in world.harness.ui.states {
		if entry.type != Card_Local do continue

		local := (^Card_Local)(entry.data)
		_, alive := card_place(state, local.card)
		check(
			run,
			alive,
			"what a card held goes with it",
			"card %d is gone, its state isn't",
			local.card,
		)
		check(run, local.card not_in counts, "a card has one state", "card %d has two", local.card)
		counts[local.card] = local.count
	}
	for card in model.cards {
		check(
			run,
			counts[card.id] == card.count,
			RULE,
			"card %d counts %d, not %d",
			card.id,
			counts[card.id],
			card.count,
		)
	}
}
