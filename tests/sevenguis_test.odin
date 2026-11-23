package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

Guis_App :: struct {
	text:      strings.Builder,
	menu_on:   bool,
	picked:    string,
	reveal:    int,
	revealed:  bool,
	scroll_id: doui.Id,
}

guis_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Guis_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, width = doui.grow(), height = doui.grow()}) {
		doui.field(ui, &state.text, {label = "Number", invalid = strings.builder_len(state.text) > 3})

		_ = doui.leaf(
			ui,
			{width = doui.fixed(200), height = doui.fixed(100), clickable = true, role = .Group, label = "Canvas"},
		)
		if doui.context_menu(ui, {disabled = !state.menu_on}) {
			if doui.menu_item(ui, "Adjust") do state.picked = "adjust"
		}

		if doui.scroll(
			ui,
			{width = doui.fixed(300), height = doui.fixed(100), dir = .Row, role = .Group, label = "Strip"},
			horizontal = true,
		) {
			state.scroll_id = doui.here(ui).id
			for i in 0 ..< 20 {
				doui.leaf(
					ui,
					{
						width = doui.fixed(80),
						height = doui.fixed(40),
						role = .Group,
						label = fmt.tprintf("Item %d", i),
						key = u64(i),
					},
				)
				if state.revealed && i == state.reveal {
					doui.reveal(ui, ui.last_id)
					state.revealed = false
				}
			}
		}
	}
}

@(test)
field_invalid_state :: proc(t: ^testing.T) {
	state: Guis_App
	harness: dt.Harness
	dt.start(&harness, guis_app, &state)
	defer dt.stop(&harness)

	testing.expect(t, .Invalid not_in dt.find(&harness, .Text_Field, "Number").states, "valid at first")
	dt.click_on(&harness, .Text_Field, "Number")
	dt.type(&harness, "12345")
	testing.expect(t, .Invalid in dt.find(&harness, .Text_Field, "Number").states, "invalid exposed")
}

@(test)
context_menu_disabled :: proc(t: ^testing.T) {
	state: Guis_App
	harness: dt.Harness
	dt.start(&harness, guis_app, &state)
	defer dt.stop(&harness)

	canvas := dt.find(&harness, .Group, "Canvas")
	testing.expect(t, .Has_Menu not_in canvas.states, "no menu state while disabled")
	dt.click(&harness, dt.center(canvas), .Right)
	testing.expect(t, !dt.has(&harness, .Menu_Item, "Adjust"), "disabled menu stays closed")

	state.menu_on = true
	dt.frame(&harness)
	dt.click(&harness, dt.center(canvas), .Right)
	testing.expect(t, dt.has(&harness, .Menu_Item, "Adjust"), "enabled menu opens")
}

@(test)
reveal_scrolls_horizontally :: proc(t: ^testing.T) {
	state: Guis_App
	harness: dt.Harness
	dt.start(&harness, guis_app, &state)
	defer dt.stop(&harness)

	strip := dt.find(&harness, .Group, "Strip")
	state.reveal = 15
	state.revealed = true
	dt.frame(&harness)
	dt.frame(&harness)

	item := dt.find(&harness, .Group, "Item 15")
	inside := item.rect.x >= strip.rect.x && item.rect.x + item.rect.w <= strip.rect.x + strip.rect.w
	testing.expect(t, inside, "revealed item is inside the strip")
}

@(private)
borderless_app :: proc(ui: ^doui.Context, data: rawptr) {
	if doui.row(ui, {padding = doui.all(20)}) {
		doui.field(ui, (^strings.Builder)(data), {label = "Cell", borderless = true})
	}
}

@(test)
borderless_empty_caret_visible :: proc(t: ^testing.T) {
	text: strings.Builder
	defer strings.builder_destroy(&text)
	harness: dt.Harness
	dt.start(&harness, borderless_app, &text)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Text_Field, "Cell")
	clip: doui.Rect
	visible := false
	for command in harness.out.commands {
		if command.kind == .Clip do clip = command.rect
		if command.kind == .Rect && command.rect.w == 1.5 {
			visible = command.rect.x >= clip.x && command.rect.x + command.rect.w <= clip.x + clip.w
		}
	}
	testing.expect(t, visible, "caret is inside the clip")
}
