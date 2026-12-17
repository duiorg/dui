package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"

// A grid of cards drawn with most of what a box can be: gradients, a picture, an svg, borders on
// some sides, dashed and above the content, shadows and corners that change on hover, press and
// focus and glide there, a slight turn about a pivot, a translate, faded ones, and text to select.
// The grid is in fixed columns or as many as fit, with a wide first card. A sidebar in the system
// material filters them, and a busy veil blocks the pointer for a moment after a shuffle. Cards
// are added, taken out, shuffled and renamed by buttons and by a server.
CARDS := Scenario {
	name = "cards",
	size = {640, 500},
	steps = 90,
	glides = true,
	motion = 1,
	weights = #partial{
		.Wait = 6,
		.Move = 4,
		.Press = 2,
		.Click = 10,
		.Key = 4,
		.Wheel = 2,
		.Resize = 2,
		.Blur = 1,
		.A11y_Press = 3,
		.App = 3,
	},
	keys = {.Tab, .Enter, .Space, .Escape},
	app = cards_app,
	create = proc(config: Config) -> rawptr {
		state := new(Cards_State)
		for _ in 0 ..< 6 do cards_add(state)
		state.selected = -1
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Cards_Model)
	},
	generate = cards_generate,
	predict = cards_predict,
	apply = cards_apply,
	check = cards_check,
	minimums = {
		{"cards picked", 48},
		{"picks blocked", 2},
		{"cards removed", 21},
		{"column layouts", 160},
	},
}

CARDS_MAX :: 12
CARDS_BUSY :: 0.8
CARDS_NAMES := []string {
	"Harbor",
	"Meadow",
	"Summit",
	"Canyon",
	"Lagoon",
	"Tundra",
	"Delta",
	"Prairie",
}
CARDS_PICTURE :: "card-cover"
CARDS_SVG :: `<svg viewBox="0 0 40 24" xmlns="http://www.w3.org/2000/svg"><path d="M0 24 L14 6 L22 16 L28 10 L40 24 Z" fill="#0f766e"/><circle cx="32" cy="6" r="3" fill="#f59e0b"/></svg>`
CARDS_SELECTED :: dui.Color{37, 99, 235, 255}

Cards_Card :: struct {
	key:    u64,
	title:  string,
	kind:   int,
	pinned: bool,
	off:    bool,
}

Cards_State :: struct {
	cards:      [dynamic]Cards_Card,
	next_key:   u64,
	selected:   int,
	columns:    bool,
	dim:        bool,
	only_pins:  bool,
	busy_until: f64,
	shuffles:   int,
}

Cards_Model :: struct {
	picked:  string,
	blocked: bool,
	// The card picked before a click the veil held back.
	before:  string,
	removed: string,
}

cards_add :: proc(state: ^Cards_State) {
	if len(state.cards) >= CARDS_MAX do return

	state.next_key += 1
	key := state.next_key
	title := fmt.aprintf("%s %d", CARDS_NAMES[int(key) % len(CARDS_NAMES)], key)
	append(&state.cards, Cards_Card{key, title, int(key % 4), key % 3 == 0, key % 5 == 0})
}

cards_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cards_State)(data)
	busy := ui.time < state.busy_until
	if busy do dui.wake(ui, state.busy_until)

	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		sidebar := dui.Box {
			dir      = .Column,
			gap      = 8,
			padding  = dui.all(10),
			width    = dui.fixed(150),
			height   = dui.grow(),
			material = .Sidebar,
			fill     = {240, 240, 243, 255},
			role     = .Navigation,
			label    = "Filters",
		}
		if dui.box(ui, sidebar) {
			dui.checkbox(ui, "Pinned only", &state.only_pins)
			dui.checkbox(ui, "Dim others", &state.dim)
			dui.checkbox(ui, "Three columns", &state.columns)
			if dui.button(ui, "Add card", {size = .Small}).clicked do cards_add(state)
			if dui.button(ui, "Shuffle", {size = .Small}).clicked {
				state.shuffles += 1
				cards_shuffle(state, state.shuffles)
				state.busy_until = ui.time + CARDS_BUSY
			}
			if dui.box(ui, {select_text = true, width = dui.grow(), padding = {top = 8}}) {
				dui.text(
					ui,
					fmt.tprintf(
						"%d cards. Drag across these words to copy them.",
						len(state.cards),
					),
					{size = 12},
				)
			}
		}

		area := dui.Box {
			width   = dui.grow(),
			height  = dui.grow(),
			padding = dui.all(10),
			gap     = 8,
		}
		if dui.scroll(ui, area) {
			// Known gap: with all it holds out of view, a scroll area takes it there is something
			// focusable among them, and takes no focus itself, which it would with all built. A
			// button always there keeps that off.
			if dui.button(ui, "Sort by name", {size = .Small}).clicked do cards_sort(state)
			// Known gap: a culled grid cell keeps its last width, snapped to a whole pixel, which a
			// column of a fraction of a pixel takes as its least: so whole ones here.
			columns: []dui.Size
			if state.columns do columns = []dui.Size{dui.fixed(110), dui.fixed(110), dui.fixed(110)}
			grid := dui.Box {
				width    = dui.grow(),
				gap      = 10,
				row_gap  = 12,
				columns  = columns,
				fill_min = 140,
				role     = .Group,
				label    = "Cards",
			}
			if dui.grid(ui, grid) {
				first := true
				for &card, i in state.cards {
					if state.only_pins && !card.pinned do continue
					cards_card(ui, state, &card, i, first)
					first = false
				}
			}
			if busy {
				veil := dui.Box {
					position      = .Absolute,
					width         = dui.grow(),
					height        = dui.grow(),
					fill          = {255, 255, 255, 140},
					block_pointer = true,
					align         = .Center,
					justify       = .Center,
					role          = .Status,
					label         = "Shuffling",
				}
				if dui.box(ui, veil) do dui.spinner(ui)
			}
		}
	}
}

cards_card :: proc(ui: ^dui.UI, state: ^Cards_State, card: ^Cards_Card, at: int, first: bool) {
	selected := at == state.selected
	box := dui.Box {
		dir = .Column,
		gap = 6,
		padding = dui.all(10),
		height = dui.fixed(110),
		radius = 10,
		fill = {250, 250, 250, 255},
		border = {212, 212, 216, 255},
		border_width = 1,
		shadow = {color = {0, 0, 0, 30}, offset = {0, 1}, blur = 3},
		hover = {
			shadow = {color = {0, 0, 0, 60}, offset = {0, 4}, blur = 10},
			// Known gap: a hover look that moves the box off the pointer at its edge has it built
			// over and over in one frame, so no translate here.
			radius = 14,
		},
		pressed = {
			fill = {235, 235, 240, 255},
			radius = 8,
			shadow = {color = {0, 0, 0, 20}, blur = 1},
		},
		focus = {
			border = CARDS_SELECTED,
			radius = 12,
			shadow = {color = {37, 99, 235, 80}, spread = 3},
		},
		disabled_look = {radius = 4, border = {161, 161, 170, 255}},
		// Known gap: a card out of view is not built, so a change to it there skips its glide.
		// Only what the pointer and focus change glides, on cards in view.
		transition = {
			duration = 0.15,
			ease = dui.EASE,
			properties = {.Shadow, .Shape},
		},
		clickable = true,
		focusable = true,
		disabled = card.off,
		role = .Button,
		role_name = "card",
		label = card.title,
		key = card.key,
		clip = true,
	}
	if first do box.span = 2
	switch card.kind {
	case 0:
		box.gradient = dui.linear_gradient(135, {224, 231, 255, 255}, {252, 231, 243, 255})
	case 1:
		box.image = CARDS_PICTURE
		box.fit = .Cover
	case 2:
		box.svg = CARDS_SVG
	}
	if card.pinned {
		box.border_sides = {
			left   = 4,
			top    = 1,
			right  = 1,
			bottom = 1,
		}
		box.border = {245, 158, 11, 255}
		box.pivot = {0.5, 0.5}
		box.transform = {
			rotate = 0.02,
		}
	}
	if card.off do box.border_style = .Dashed
	if selected {
		box.border = CARDS_SELECTED
		box.border_width = 3
		box.border_above = true
		box.translate = {0, -1}
	}
	if state.dim && !selected && state.selected >= 0 do box.opacity = 0.6

	if dui.box(ui, box) {
		if selected do dui.a11y_info(ui).states += {.Selected}
		if dui.row(ui, {gap = 6, align = .Center, width = dui.grow(), justify = .Between}) {
			// Bolder when picked: a text that changes only its style, which layout must see.
			title_style := dui.Text_Options{weight = .Medium}
			if selected do title_style.weight = .Bold
			dui.text(ui, card.title, title_style)
			// Known gap: what is inside a disabled box reads as disabled, but still takes focus.
			remove := fmt.tprintf("Remove %s", card.title)
			if !card.off && dui.icon_button(ui, .Close, remove, {size = .Icon}).clicked {
				cards_remove(state, at)
				return
			}
		}
		dui.icon(ui, .Sun, 16)
	}
	// Known only once the card is built: build again to show it picked.
	card_id := ui.last_id
	if dui.interact(ui, card_id).clicked && !card.off && state.selected != at {
		state.selected = at
		ui.dirty = true
	}
}

cards_remove :: proc(state: ^Cards_State, at: int) {
	if at < 0 || at >= len(state.cards) do return

	ordered_remove(&state.cards, at)
	if state.selected == at {
		state.selected = -1
	} else if state.selected > at {
		state.selected -= 1
	}
}

cards_sort :: proc(state: ^Cards_State) {
	picked: Maybe(u64)
	if state.selected >= 0 do picked = state.cards[state.selected].key
	for i in 1 ..< len(state.cards) {
		for j := i; j > 0 && state.cards[j].title < state.cards[j - 1].title; j -= 1 {
			state.cards[j], state.cards[j - 1] = state.cards[j - 1], state.cards[j]
		}
	}
	if key, ok := picked.?; ok {
		for card, i in state.cards {
			if card.key == key do state.selected = i
		}
	}
}

cards_shuffle :: proc(state: ^Cards_State, seed: int) {
	if len(state.cards) < 2 do return

	picked: Maybe(u64)
	if state.selected >= 0 do picked = state.cards[state.selected].key
	count := len(state.cards)
	for i in 0 ..< count {
		j := (seed * 31 + i * 17) % count
		state.cards[i], state.cards[j] = state.cards[j], state.cards[i]
	}
	if key, ok := picked.?; ok {
		for card, i in state.cards {
			if card.key == key do state.selected = i
		}
	}
}

cards_apply :: proc(run: ^Run, world: ^World, action: Action) {
	state := (^Cards_State)(world.state)
	pick := action.value / 8
	switch action.value % 8 {
	case 0, 1:
		cards_add(state)
	case 2:
		if len(state.cards) > 0 do cards_remove(state, pick % len(state.cards))
	case 3:
		cards_shuffle(state, pick)
	case 4:
		if len(state.cards) == 0 do break
		card := &state.cards[pick % len(state.cards)]
		card.off = !card.off
		if card.off && state.selected == pick % len(state.cards) do state.selected = -1
	case 5:
		if len(state.cards) == 0 do break
		card := &state.cards[pick % len(state.cards)]
		card.title = fmt.aprintf("%s %d", CARDS_NAMES[pick / 7 % len(CARDS_NAMES)], card.key)
	case 6:
		// The cover picture comes in.
		if CARDS_PICTURE not_in world.harness.images {
			world.harness.images[strings.clone(CARDS_PICTURE, run.allocator)] = {64, 48}
		}
	case 7:
		state.columns = !state.columns
	}
}

cards_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	if rng_chance(rng, 6) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if rng_chance(rng, 25) {
		node, ok := target_pick(run, .Button)
		if ok do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

// The cards in the grid, in order: buttons that call themselves cards.
cards_shown :: proc(world: ^World) -> [dynamic]dui.A11y_Node {
	cards := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in nodes_inside(world, .Group, "Cards", .Button) {
		if node.role_name == "card" do append(&cards, node)
	}
	return cards
}

// Whether the veil is at pos, and whether pos is too near its edge to call.
cards_veiled :: proc(world: ^World, pos: dui.Vec2) -> (veiled, near_edge: bool) {
	veil, ok := node_find(world, .Status, "Shuffling")
	if !ok do return false, false

	outer := rect_has(rect_grown(veil.rect, 2), pos)
	inner := rect_has(rect_grown(veil.rect, -2), pos)
	return inner, outer != inner
}

cards_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Cards_Model)(run.model)
	model^ = {}
	world := fast(run)
	if popup_open(world) || !effect.has_click do return

	clicked := effect.clicks
	if clicked.role != .Button do return

	if strings.has_prefix(clicked.label, "Remove ") {
		veiled, near_edge := cards_veiled(world, effect.pos)
		if (veiled || near_edge) && action.kind != .A11y_Press do return
		model.removed = strings.clone(clicked.label[len("Remove "):])
		count(run, "cards removed")
		return
	}
	is_card := false
	for card in cards_shown(world) do is_card ||= card.id == clicked.id
	// A pinned card is turned a little, so the corners of a sliver of it are outside it.
	sliver := clicked.rect.w < 24 || clicked.rect.h < 24
	if !is_card || sliver do return

	// The veil holds back the pointer, not a key or assistive technology.
	pointer := action.kind == .Click || action.kind == .Release
	veiled, near_edge := cards_veiled(world, effect.pos)
	if pointer && near_edge do return
	if pointer && veiled {
		// It may go between press and release.
		state := (^Cards_State)(world.state)
		if state.busy_until < world.harness.time + 0.1 do return

		model.blocked = true
		// The slow copy has the cards out of view too.
		for card in cards_shown(slow(run)) {
			if .Selected in card.states do model.before = strings.clone(card.label)
		}
		count(run, "picks blocked")
		return
	}
	model.picked = strings.clone(clicked.label)
	count(run, "cards picked")
}

cards_check :: proc(run: ^Run, world: ^World) {
	state := (^Cards_State)(world.state)
	model := (^Cards_Model)(run.model)
	shown := cards_shown(world)

	CLICKED :: "a click does what it says"
	wanted := ""
	has_wanted := false
	if model.picked != "" {
		wanted = model.picked
		has_wanted = true
	} else if model.blocked {
		wanted = model.before
		has_wanted = true
	}
	if has_wanted {
		for card in shown {
			selected := .Selected in card.states
			check(
				run,
				selected == (card.label == wanted),
				CLICKED,
				"card %q selected %v, wanted %q (blocked %v)",
				card.label,
				selected,
				wanted,
				model.blocked,
			)
		}
	}
	if model.removed != "" {
		for card in shown {
			check(run, card.label != model.removed, CLICKED, "card %q is still there", card.label)
		}
	}
	if run.failed do return

	// The cards are the app's, in its order, and inside the grid.
	SHOWN :: "the grid shows the app's cards"
	grid, grid_ok := node_find(world, .Group, "Cards")
	next := 0
	for card in shown {
		found := -1
		for next < len(state.cards) && found < 0 {
			if state.cards[next].title == card.label do found = next
			next += 1
		}
		check(run, found >= 0, SHOWN, "card %q is out of place", card.label)
		if run.failed do return

		app_card := state.cards[found]
		check(
			run,
			(.Selected in card.states) == (found == state.selected),
			SHOWN,
			"card %q selected %v",
			card.label,
			card.states,
		)
		check(
			run,
			(.Disabled in card.states) == app_card.off,
			SHOWN,
			"card %q is %v",
			card.label,
			card.states,
		)
		check(run, !state.only_pins || app_card.pinned, SHOWN, "card %q isn't pinned", card.label)
		// Columns narrower than a card's content let it run out on the right, as in CSS.
		if grid_ok && grid.rect.w >= 300 && node_shown(card) && !app_card.pinned {
			inside := card.rect.x >= grid.rect.x - 1 && card.rect.x < grid.rect.x + grid.rect.w
			check(
				run,
				inside,
				SHOWN,
				"card %q at %v starts outside the grid at %v",
				card.label,
				card.rect,
				grid.rect,
			)
		}
		if run.failed do return
	}
	if world.slow && state.columns {
		check(run, cards_rows_fit(shown[:], 3), SHOWN, "more than three cards share a row")
		if !run.failed do count(run, "column layouts")
	}
}

// No row holds more than so many cards; the first spans two. Cards the scroll area cuts are
// left out.
cards_rows_fit :: proc(cards: []dui.A11y_Node, columns: int) -> bool {
	for card in cards {
		if card.rect.h < 109 do continue
		in_row := 0
		for other, j in cards {
			if other.rect.h < 109 || abs(other.rect.y - card.rect.y) > 1 do continue
			in_row += 1
			if j == 0 do in_row += 1
		}
		if in_row > columns do return false
	}
	return true
}
