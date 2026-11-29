package harness_ext

import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "libs:dui"

// A canvas whose cards aren't in the accessibility tree, with its own script steps and targets
// (dui.script_extend), as an app like a design tool registers them. tests/e2e.nu drives it.

Card :: struct {
	name:  string,
	pos:   dui.Vec2,
	color: dui.Color,
	hits:  int,
}

State :: struct {
	cards:      [4]Card,
	view:       dui.Rect,
	selected:   string,
	wheel:      f32,
	zoomed:     bool,
	load_until: f64,
	loaded:     bool,
}

CARD_SIZE :: dui.Vec2{120, 80}

card_rect :: proc(state: ^State, card: Card) -> dui.Rect {
	return {state.view.x + card.pos.x, state.view.y + card.pos.y, CARD_SIZE.x, CARD_SIZE.y}
}

draw_cards :: proc(ui: ^dui.Context, rect: dui.Rect, state: ^State) {
	for card in state.cards {
		dui.draw_rect(ui, card_rect(state, card), card.color, 8)
	}
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if state.load_until > 0 && ui.time >= state.load_until {
		state.load_until = 0
		state.loaded = true
	}
	if state.load_until > 0 do dui.wake(ui, state.load_until)

	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(12), gap = 8}) {
		dui.text(ui, fmt.tprintf("Selected %s", state.selected))
		dui.text(ui, fmt.tprintf("Wheel %.0f", state.wheel))
		if state.zoomed do dui.text(ui, "Zoomed")
		if state.loaded do dui.text(ui, "Loaded")

		canvas := dui.region(
			ui,
			{width = dui.grow(), height = dui.grow(), fill = dui.rgb(0xeeeeee), label = "Canvas"},
			draw_cards,
			state,
		)
		state.view = canvas.rect
		if canvas.went_down[.Left] {
			for &card in state.cards {
				r := card_rect(state, card)
				p := canvas.pointer + {state.view.x, state.view.y}
				if p.x >= r.x && p.x < r.x + r.w && p.y >= r.y && p.y < r.y + r.h {
					card.hits += 1
					state.selected = card.name
				}
			}
		}
		if canvas.wheel != {} {
			state.wheel += canvas.wheel.y
			if .Cmd in canvas.mods do state.zoomed = true
		}
	}
}

targets :: proc(ui: ^dui.Context, data: rawptr, out: ^[dynamic]dui.Script_Target) {
	state := (^State)(data)
	for card in state.cards {
		rect := card_rect(state, card)
		// A card scrolled past the canvas isn't on screen.
		if rect.y + rect.h > state.view.y + state.view.h do continue

		append(out, dui.Script_Target{role = "card", label = card.name, rect = rect})
	}
}

busy :: proc(ui: ^dui.Context, data: rawptr) -> bool {
	return (^State)(data).load_until > 0
}

find_card :: proc(state: ^State, name: string) -> ^Card {
	for &card in state.cards {
		if card.name == name do return &card
	}
	return nil
}

// select:Name picks a card without the pointer.
step_select :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	state := (^State)(data)
	card := find_card(state, arg)
	if card == nil {
		dui.script_fail(ui, "select: no card %q", arg)
		return .Next
	}
	state.selected = card.name
	return .Next
}

// expect-hits:Name|n checks how often a card was clicked.
step_expect_hits :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	name, _, want_text := strings.partition(arg, "|")
	want, _ := strconv.parse_int(want_text)
	card := find_card((^State)(data), name)
	got := -1
	if card != nil do got = card.hits
	if got == want {
		dui.script_pass(ui, "expect-hits:%s", arg)
	} else {
		dui.script_fail(ui, "expect-hits:%s, got %d", arg, got)
	}
	return .Next
}

// twice:STEP runs a step two times.
step_twice :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	dui.script_later(ui, arg)
	dui.script_later(ui, arg)
	return .Next
}

// load:ms starts work that ends ms later; load-idle:ms also waits for it, through busy.
step_load :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	state := (^State)(data)
	ms, _ := strconv.parse_f64(arg)
	state.loaded = false
	state.load_until = ui.time + ms / 1000
	dui.wake(ui, state.load_until)
	return .Next
}

step_load_idle :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	step_load(ui, arg, data)
	return .Settle
}

// await-load runs again each frame until the load is done.
step_await_load :: proc(ui: ^dui.Context, arg: string, data: rawptr) -> dui.Script_Result {
	if !(^State)(data).loaded do return .Again

	dui.script_pass(ui, "await-load")
	return .Next
}

STEPS := [?]dui.Script_Step {
	{"select", step_select},
	{"expect-hits", step_expect_hits},
	{"twice", step_twice},
	{"load", step_load},
	{"load-idle", step_load_idle},
	{"await-load", step_await_load},
}

main :: proc() {
	state := State {
		cards = {
			{name = "Red", pos = {20, 20}, color = dui.rgb(0xe5484d)},
			{name = "Blue", pos = {180, 20}, color = dui.rgb(0x3e63dd)},
			{name = "Green", pos = {340, 20}, color = dui.rgb(0x30a46c)},
			{name = "Purple", pos = {20, 2000}, color = dui.rgb(0x8e4ec6)},
		},
	}
	dui.script_extend({steps = STEPS[:], targets = targets, busy = busy})
	os.exit(dui.run({title = "harness-ext", size = {600, 400}}, app, &state))
}
