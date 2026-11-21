package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Tm_App :: struct {
	name:    strings.Builder,
	locked:  strings.Builder,
	scratch: strings.Builder,
	body:    string,
}

tm_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Tm_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &state.name, {label = "Name", width = doui.fixed(300)})
		doui.field(ui, &state.locked, {label = "Locked", read_only = true, width = doui.fixed(300)})
		doui.field(ui, &state.scratch, {label = "Scratch", no_context_menu = true, width = doui.fixed(300)})
		doui.text(ui, state.body, {selectable = true, width = doui.fixed(300)})
	}
}

@(private)
tm_setup :: proc(harness: ^dt.Harness, state: ^Tm_App, platform: doui.Platform) {
	state.name = strings.builder_make()
	state.locked = strings.builder_make()
	strings.write_string(&state.locked, "locked")
	state.scratch = strings.builder_make()
	state.body = "alpha beta gamma delta"
	dt.start(harness, tm_app, state, platform = platform)
}

@(private)
tm_teardown :: proc(harness: ^dt.Harness, state: ^Tm_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.name)
	strings.builder_destroy(&state.locked)
	strings.builder_destroy(&state.scratch)
}

@(private)
enabled :: proc(harness: ^dt.Harness, label: string) -> bool {
	return .Disabled not_in dt.find(harness, .Menu_Item, label).states
}

@(test)
field_menu_actions :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Tm_App
		harness: dt.Harness
		tm_setup(&harness, &state, platform)
		primary := prim_of(platform)

		dt.click_on(&harness, .Text_Field, "Name")
		dt.type(&harness, "hello")
		dt.key(&harness, .Menu)
		testing.expect(t, dt.has(&harness, .Menu_Item, "Cut"), "menu opens with the Menu key")
		testing.expect(t, dt.has(&harness, .Menu_Item, "Select All"), "select all item")
		testing.expect(t, !enabled(&harness, "Cut"), "cut disabled without selection")
		testing.expect(t, !enabled(&harness, "Copy"), "copy disabled without selection")
		testing.expect(t, !enabled(&harness, "Paste"), "paste disabled with an empty clipboard")

		dt.key(&harness, .Escape)
		dt.set_clipboard(&harness, "x")
		dt.key(&harness, .Menu)
		testing.expect(t, enabled(&harness, "Paste"), "paste enabled")

		copy_hint := "Ctrl+C"
		if platform == .Mac {
			copy_hint = "⌘C"
		}
		testing.expect_value(t, dt.find(&harness, .Menu_Item, "Copy").shortcut, copy_hint)

		dt.key(&harness, .Escape)
		testing.expect(t, !dt.has(&harness, .Menu, ""), "escape closes the menu")
		testing.expect_value(t, dt.focused(&harness).label, "Name")

		dt.key(&harness, .A, {primary})
		dt.key(&harness, .Menu)
		testing.expect(t, enabled(&harness, "Copy"), "copy enabled with selection")

		dt.click_on(&harness, .Menu_Item, "Copy")
		testing.expect_value(t, dt.clipboard(&harness), "hello")
		testing.expect(t, !dt.has(&harness, .Menu, ""), "menu closed after pick")
		testing.expect_value(t, dt.focused(&harness).label, "Name")

		dt.set_clipboard(&harness, "x")
		dt.key(&harness, .Menu)
		dt.click_on(&harness, .Menu_Item, "Paste")
		testing.expect_value(t, strings.to_string(state.name), "x")

		dt.key(&harness, .A, {primary})
		dt.key(&harness, .Menu)
		dt.click_on(&harness, .Menu_Item, "Cut")
		testing.expect_value(t, strings.to_string(state.name), "")
		testing.expect_value(t, dt.clipboard(&harness), "x")

		tm_teardown(&harness, &state)
	}
}

@(test)
field_menu_right_click_selection :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Tm_App
		harness: dt.Harness
		tm_setup(&harness, &state, platform)

		dt.click_on(&harness, .Text_Field, "Name")
		dt.type(&harness, "hello world")

		text_node := dt.find(&harness, .Text_Field, "Name")
		text_x := text_node.rect.x + 10
		text_y := text_node.rect.y + text_node.rect.h / 2
		dt.drag(&harness, {text_x + FAKE_CHAR_WIDTH * 1.2, text_y}, {text_x + FAKE_CHAR_WIDTH * 4.2, text_y})
		sel_start, sel_end := sel(&harness, .Text_Field, "Name")
		testing.expect_value(t, sel_start, 1)
		testing.expect_value(t, sel_end, 4)

		dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 2.2, text_y}, .Right)
		testing.expect(t, dt.has(&harness, .Menu_Item, "Copy"), "right click opens the menu")

		sel_start, sel_end = sel(&harness, .Text_Field, "Name")
		testing.expect_value(t, sel_start, 1)
		testing.expect_value(t, sel_end, 4)
		testing.expect(t, enabled(&harness, "Copy"), "selection kept by right click inside it")

		dt.key(&harness, .Escape)
		dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 8.2, text_y}, .Right)
		sel_start, sel_end = sel(&harness, .Text_Field, "Name")
		testing.expect_value(t, sel_start, 8)
		testing.expect_value(t, sel_end, 8)
		testing.expect(t, !enabled(&harness, "Copy"), "right click outside moves the caret")

		tm_teardown(&harness, &state)
	}
}

@(test)
field_menu_read_only_and_off :: proc(t: ^testing.T) {
	state: Tm_App
	harness: dt.Harness
	tm_setup(&harness, &state, .Mac)
	defer tm_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Locked")
	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .Menu)
	testing.expect(t, !enabled(&harness, "Cut"), "cut disabled when read only")
	testing.expect(t, !enabled(&harness, "Paste"), "paste disabled when read only")
	testing.expect(t, enabled(&harness, "Copy"), "copy allowed when read only")

	dt.key(&harness, .Escape)
	dt.click_on(&harness, .Text_Field, "Scratch")
	dt.key(&harness, .Menu)
	testing.expect(t, !dt.has(&harness, .Menu, ""), "no_context_menu turns the menu off")

	scratch := dt.find(&harness, .Text_Field, "Scratch")
	dt.click(&harness, {scratch.rect.x + 20, scratch.rect.y + 10}, .Right)
	testing.expect(t, !dt.has(&harness, .Menu_Item, "Copy"), "no right click menu either")
}

@(test)
selectable_menu_items :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Tm_App
		harness: dt.Harness
		tm_setup(&harness, &state, platform)

		text_node := dt.find(&harness, .Static_Text, state.body)
		dt.click(&harness, {text_node.rect.x + 4, text_node.rect.y + text_node.rect.h / 2}, .Right)
		testing.expect(t, dt.has(&harness, .Menu_Item, "Copy"), "copy item")
		testing.expect(t, !dt.has(&harness, .Menu_Item, "Cut"), "no cut on selectable text")
		testing.expect(t, !dt.has(&harness, .Menu_Item, "Paste"), "no paste on selectable text")
		testing.expect(t, !enabled(&harness, "Copy"), "copy disabled without selection")
		testing.expect(t, enabled(&harness, "Select All"), "select all enabled")

		dt.click_on(&harness, .Menu_Item, "Select All")
		sel_start, sel_end := sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, len(state.body))

		dt.click(&harness, {text_node.rect.x + 4, text_node.rect.y + text_node.rect.h / 2}, .Right)
		testing.expect(t, enabled(&harness, "Copy"), "copy enabled after select all")

		dt.click_on(&harness, .Menu_Item, "Copy")
		testing.expect_value(t, dt.clipboard(&harness), state.body)

		tm_teardown(&harness, &state)
	}
}

@(test)
selectable_right_click_keeps_word_selection :: proc(t: ^testing.T) {
	state: Tm_App
	harness: dt.Harness
	tm_setup(&harness, &state, .Mac)
	defer tm_teardown(&harness, &state)

	text_node := dt.find(&harness, .Static_Text, state.body)
	word_pos := doui.Vec2{text_node.rect.x + FAKE_CHAR_WIDTH * 7.2, text_node.rect.y + text_node.rect.h / 2}
	dt.double_click(&harness, word_pos)
	sel_start, sel_end := sel(&harness, .Static_Text, state.body)
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 10)

	dt.click(&harness, word_pos, .Right)
	sel_start, sel_end = sel(&harness, .Static_Text, state.body)
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 10)
	testing.expect(t, enabled(&harness, "Copy"), "copy enabled")

	dt.key(&harness, .Escape)
	dt.key(&harness, .Menu)
	testing.expect(t, dt.has(&harness, .Menu_Item, "Select All"), "menu key opens the selectable text menu")
}
