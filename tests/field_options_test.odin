package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:math"
import "core:strings"
import "core:testing"

Options_App :: struct {
	text:      strings.Builder,
	other:     strings.Builder,
	options:   dui.Field,
	adorned:   bool,
	jump:      bool,
	style:     dui.Field_Style,
	styled:    bool,
	result:    dui.Result,
	committed: int,
	cancelled: int,
	submitted: int,
}

options_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Options_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		target := dui.id(ui, "target")
		if state.jump && dui.button(ui, "Edit").clicked {
			dui.focus(ui, target)
		}

		options := state.options
		options.label = "Value"
		if state.jump {
			options.id = target
		}
		if state.styled {
			options.style = &state.style
		}

		result: dui.Result
		if state.adorned {
			result = dui.field_begin(ui, &state.text, options)
			dui.icon(ui, .Search)
			dui.field_text(ui)
			dui.text(ui, "px")
			dui.field_end(ui)
		} else {
			result = dui.field(ui, &state.text, options)
		}

		state.result = result
		state.committed += int(result.committed)
		state.cancelled += int(result.cancelled)
		state.submitted += int(result.submitted)
		dui.field(ui, &state.other, {label = "Other", width = dui.fixed(200)})
	}
}

@(private)
options_run :: proc(harness: ^dt.Harness, state: ^Options_App, initial: string) {
	state.text = strings.builder_make()
	state.other = strings.builder_make()
	strings.write_string(&state.text, initial)
	dt.start(harness, options_app, state)
}

@(private)
options_stop :: proc(harness: ^dt.Harness, state: ^Options_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.text)
	strings.builder_destroy(&state.other)
}

@(private)
text_command :: proc(harness: ^dt.Harness, content: string) -> (dui.Command, dui.Rect, bool) {
	clip := dui.Rect{0, 0, -1, -1}
	for command in harness.out.commands {
		if command.kind == .Clip {
			clip = command.rect
		}
		if command.kind == .Text && command.text == content {
			return command, clip, true
		}
	}
	return {}, {}, false
}

@(private)
near :: proc(a, b: f32) -> bool {
	return abs(a - b) < 0.01
}

@(test)
field_prefix_suffix :: proc(t: ^testing.T) {
	state := Options_App {
		options = {prefix = "W", suffix = "px", width = dui.fixed(200)},
	}
	harness: dt.Harness
	options_run(&harness, &state, "12")
	defer options_stop(&harness, &state)

	field_node := dt.find(&harness, .Text_Field, "Value")
	prefix, _, has_prefix := text_command(&harness, "W")
	value, value_clip, has_value := text_command(&harness, "12")
	suffix, _, has_suffix := text_command(&harness, "px")
	testing.expect(t, has_prefix && has_value && has_suffix, "prefix, value and suffix drawn")
	testing.expect(t, near(prefix.rect.x, field_node.rect.x + 10), "prefix after the padding")
	value_x := math.round(prefix.rect.x + FAKE_CHAR_WIDTH + 6)
	testing.expect(t, near(value.rect.x, value_x), "value after prefix and gap")
	suffix_x := math.round(field_node.rect.x + 200 - 10 - 2 * FAKE_CHAR_WIDTH)
	testing.expect(t, near(suffix.rect.x, suffix_x), "suffix at the end, on a pixel")
	testing.expect_value(t, prefix.color, harness.ui.styles.field.adornment)
	testing.expect(t, near(value_clip.x, value.rect.x - 3), "clip leaves room for glyph edges")

	dt.click(&harness, {prefix.rect.x + 2, field_node.rect.y + field_node.rect.h / 2})
	testing.expect_value(t, dt.focused(&harness).label, "Value")
	dt.type(&harness, "3")
	testing.expect_value(t, strings.to_string(state.text), "312")

	dt.click(&harness, {value.rect.x + FAKE_CHAR_WIDTH * 2.6, field_node.rect.y + 4})
	sel_start, sel_end := sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 3)
	testing.expect_value(t, sel_end, 3)
	testing.expect(
		t,
		near(harness.out.ime.rect.x, value.rect.x + 3 * FAKE_CHAR_WIDTH),
		"caret after the text",
	)

	dt.type(&harness, "45678901234567890")
	_, value_clip, _ = text_command(&harness, "31245678901234567890")
	testing.expect(t, near(value_clip.x, value.rect.x), "scrolled text clips at the text edge")
	testing.expect(
		t,
		near(value_clip.x + value_clip.w, suffix.rect.x - 6 + 3),
		"room on the right while it fits",
	)
}

@(test)
field_begin_end_adornments :: proc(t: ^testing.T) {
	state := Options_App {
		adorned = true,
		options = {width = dui.fixed(200), align = .End},
	}
	harness: dt.Harness
	options_run(&harness, &state, "40")
	defer options_stop(&harness, &state)

	field_node := dt.find(&harness, .Text_Field, "Value")
	value, _, _ := text_command(&harness, "40")
	suffix, _, _ := text_command(&harness, "px")
	testing.expect(
		t,
		near(value.rect.x + 2 * FAKE_CHAR_WIDTH + 6, suffix.rect.x),
		"value right-aligned before suffix",
	)

	dt.click(&harness, {field_node.rect.x + 3, field_node.rect.y + 3})
	testing.expect_value(t, dt.focused(&harness).label, "Value")
	testing.expect(t, state.result.focused, "focused through the padding")
	dt.key(&harness, .End)
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.text), "4")

	dt.set_clipboard(&harness, "9")
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.text), "49")
}

@(test)
field_text_align :: proc(t: ^testing.T) {
	state := Options_App {
		options = {width = dui.fixed(200), align = .End},
	}
	harness: dt.Harness
	options_run(&harness, &state, "ab")
	defer options_stop(&harness, &state)

	field_node := dt.find(&harness, .Text_Field, "Value")
	right := field_node.rect.x + 200 - 10
	value, _, _ := text_command(&harness, "ab")
	testing.expect(t, near(value.rect.x, right - 2 * FAKE_CHAR_WIDTH), "right aligned")

	y := field_node.rect.y + field_node.rect.h / 2
	dt.click(&harness, {right - 2 * FAKE_CHAR_WIDTH + 2, y})
	sel_start, _ := sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 0)
	testing.expect(
		t,
		near(harness.out.ime.rect.x, right - 2 * FAKE_CHAR_WIDTH),
		"caret at the text start",
	)

	dt.type(&harness, "xyz")
	testing.expect_value(t, strings.to_string(state.text), "xyzab")
	value, _, _ = text_command(&harness, "xyzab")
	testing.expect(t, near(value.rect.x, right - 5 * FAKE_CHAR_WIDTH), "still right aligned")

	state.styled = true
	state.style = harness.ui.styles.field
	state.style.align = .Center
	state.options.align = .Start
	dt.frame(&harness)
	value, _, _ = text_command(&harness, "xyzab")
	testing.expect(
		t,
		near(value.rect.x, field_node.rect.x + 10 + (180 - 5 * FAKE_CHAR_WIDTH) / 2),
		"centered by style",
	)

	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "0123456789012345678901234")
	value, _, _ = text_command(&harness, "0123456789012345678901234")
	testing.expect(
		t,
		near(value.rect.x, right - 25 * FAKE_CHAR_WIDTH),
		"overflow scrolls to the caret",
	)
	dt.key(&harness, .Home)
	value, _, _ = text_command(&harness, "0123456789012345678901234")
	testing.expect(t, near(value.rect.x, field_node.rect.x + 10), "overflow starts at the left")
}

@(test)
field_fits_exactly :: proc(t: ^testing.T) {
	state := Options_App {
		options = {width = dui.fixed(20 + 10 * FAKE_CHAR_WIDTH)},
	}
	harness: dt.Harness
	options_run(&harness, &state, "")
	defer options_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Value")
	dt.type(&harness, "0123456789")
	field_node := dt.find(&harness, .Text_Field, "Value")
	value, clip, _ := text_command(&harness, "0123456789")
	testing.expect(t, near(value.rect.x, field_node.rect.x + 10), "exact fit does not scroll")
	testing.expect(t, near(clip.x, field_node.rect.x + 1), "clip inside the border")

	dt.type(&harness, "x")
	value, _, _ = text_command(&harness, "0123456789x")
	testing.expect(
		t,
		near(value.rect.x, field_node.rect.x + 10 - FAKE_CHAR_WIDTH),
		"one more glyph scrolls by one",
	)

	state.options.borderless = true
	dt.frame(&harness)
	field_node = dt.find(&harness, .Text_Field, "Value")
	_, clip, _ = text_command(&harness, "0123456789x")
	testing.expect(t, near(clip.x, field_node.rect.x), "borderless clip keeps the glyph edge")
}

@(test)
field_id_before_call :: proc(t: ^testing.T) {
	state := Options_App {
		jump = true,
	}
	harness: dt.Harness
	options_run(&harness, &state, "hello")
	defer options_stop(&harness, &state)

	dt.click_on(&harness, .Button, "Edit")
	testing.expect_value(t, dt.focused(&harness).label, "Value")
	sel_start, sel_end := sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 5)
}

@(test)
field_select_on_focus :: proc(t: ^testing.T) {
	state := Options_App {
		options = {select_on_focus = true},
	}
	harness: dt.Harness
	options_run(&harness, &state, "hello")
	defer options_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Value")
	sel_start, sel_end := sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 5)

	field_node := dt.find(&harness, .Text_Field, "Value")
	dt.click(&harness, {field_node.rect.x + 10 + FAKE_CHAR_WIDTH * 2.2, field_node.rect.y + 10})
	sel_start, sel_end = sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 2)
	testing.expect_value(t, sel_end, 2)

	dt.key(&harness, .Tab)
	dt.key(&harness, .Tab, {.Shift})
	sel_start, sel_end = sel(&harness, .Text_Field, "Value")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 5)
}

@(test)
field_commit_and_cancel :: proc(t: ^testing.T) {
	state := Options_App {
		options = {revert_on_escape = true, blur_on_enter = true},
	}
	harness: dt.Harness
	options_run(&harness, &state, "10")
	defer options_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Value")
	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "25")
	dt.key(&harness, .Escape)
	testing.expect_value(t, strings.to_string(state.text), "10")
	testing.expect_value(t, state.cancelled, 1)
	testing.expect_value(t, state.committed, 0)
	testing.expect(t, dt.focused(&harness).label != "Value", "escape blurs")

	dt.click_on(&harness, .Text_Field, "Value")
	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "30")
	dt.key(&harness, .Enter)
	testing.expect_value(t, strings.to_string(state.text), "30")
	testing.expect_value(t, state.committed, 1)
	testing.expect_value(t, state.submitted, 1)
	testing.expect(t, dt.focused(&harness).label != "Value", "enter blurs")
	dt.frame(&harness)
	testing.expect_value(t, state.committed, 1)

	dt.click_on(&harness, .Text_Field, "Value")
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Other")
	testing.expect_value(t, state.committed, 1)

	dt.click_on(&harness, .Text_Field, "Value")
	dt.type(&harness, "5")
	dt.key(&harness, .Tab)
	testing.expect_value(t, strings.to_string(state.text), "305")
	testing.expect_value(t, state.committed, 2)
	testing.expect_value(t, state.cancelled, 1)
}

@(test)
field_escape_without_revert :: proc(t: ^testing.T) {
	state: Options_App
	harness: dt.Harness
	options_run(&harness, &state, "a")
	defer options_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Value")
	dt.type(&harness, "b")
	dt.key(&harness, .Escape)
	testing.expect_value(t, strings.to_string(state.text), "ab")
	testing.expect_value(t, dt.focused(&harness).label, "Value")
	testing.expect_value(t, state.cancelled, 0)

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.committed, 1)
	testing.expect_value(t, dt.focused(&harness).label, "Value")
}

@(test)
field_text_style :: proc(t: ^testing.T) {
	state := Options_App {
		styled = true,
	}
	harness: dt.Harness
	options_run(&harness, &state, "big")
	defer options_stop(&harness, &state)

	harness.ui.fonts.bold = 7
	state.style = harness.ui.styles.field
	state.style.text = {
		size   = 20,
		weight = .Bold,
	}
	dt.frame(&harness)
	value, _, _ := text_command(&harness, "big")
	testing.expect_value(t, value.size, 20)
	testing.expect_value(t, value.font, 7)

	state.styled = false
	dt.frame(&harness)
	plain, _, _ := text_command(&harness, "big")
	testing.expect_value(t, plain.size, harness.ui.styles.field.text.size)
	testing.expect(t, plain.font != 7, "regular weight by default")

	harness.ui.styles.field.text.size = 18
	dt.frame(&harness)
	plain, _, _ = text_command(&harness, "big")
	testing.expect_value(t, plain.size, 18)
}

@(test)
clipped_animations_sleep_until_visible :: proc(t: ^testing.T) {
	State :: struct {
		offset:  f32,
		text:    strings.Builder,
		spinner: bool,
	}
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^State)(data)
		if dui.column(ui, {position = .Absolute, offset = {0, state.offset}}) {
			dui.field(ui, &state.text, {label = "Search", width = dui.fixed(180)})
			if state.spinner do dui.spinner(ui)
		}
	}
	state: State
	defer strings.builder_destroy(&state.text)
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Text_Field, "Search")
	focused := harness.ui.focus
	testing.expect(t, focused != 0 && harness.out.wake_at > 0)
	state.spinner = true
	state.offset = 1000
	dt.frame(&harness)
	testing.expect_value(t, harness.ui.focus, focused)
	testing.expect_value(t, harness.out.wake_at, 0)
	state.offset = 0
	state.spinner = false
	dt.frame(&harness)
	testing.expect(t, harness.out.wake_at > harness.time)
}
