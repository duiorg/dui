package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Editor_App :: struct {
	color:     dui.Color,
	swatches:  bool,
	committed: int,
}

editor_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Editor_App)(data)
	if dui.column(ui, {padding = dui.all(20)}) {
		swatches: []dui.Swatch
		if state.swatches do swatches = {{"Lime", {0, 255, 0, 255}}}
		result := dui.color_editor(
			ui,
			&state.color,
			{swatches = swatches, width = 180, alpha_label = "Opacity"},
		)
		if result.committed do state.committed += 1
	}
}

@(test)
color_editor_keeps_hue_through_grey :: proc(t: ^testing.T) {
	state := Editor_App {
		color = {0, 0, 255, 255},
	}
	harness: dt.Harness
	dt.start(&harness, editor_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, dt.find(&harness, .Slider, "Hue").value, "240°")
	testing.expect(t, dt.has(&harness, .Slider, "Opacity"), "alpha label")
	testing.expect(t, !dt.has(&harness, .Listbox, "Swatches"), "no swatch row without swatches")
	hue_bar, _ := dt.drawn(&harness, .Slider, "Hue")
	testing.expect_value(t, hue_bar.w, 180)

	state.color = {128, 128, 128, 255}
	dt.frame(&harness)
	testing.expect_value(t, dt.find(&harness, .Slider, "Hue").value, "240°")

	dt.click_on(&harness, .Slider, "Saturation")
	dt.key(&harness, .End)
	testing.expect(
		t,
		state.color.b > state.color.r && state.color.b > state.color.g,
		"saturates towards the kept hue",
	)

	dt.key(&harness, .Up)
	testing.expect(
		t,
		dt.focused(&harness).label == "Brightness",
		"an arrow on the other axis hands focus over",
	)
}

@(test)
color_editor_swatch_commits :: proc(t: ^testing.T) {
	state := Editor_App {
		color    = {0, 0, 255, 255},
		swatches = true,
	}
	harness: dt.Harness
	dt.start(&harness, editor_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Option, "Lime")
	testing.expect_value(t, state.color, dui.Color{0, 255, 0, 255})
	testing.expect_value(t, state.committed, 1)
	testing.expect_value(t, dt.find(&harness, .Slider, "Hue").value, "120°")
}

spinner_app :: proc(ui: ^dui.UI, data: rawptr) {
	dui.spinner(ui, {size = 20, label = "Loading fonts"})
}

@(test)
spinner_is_a_busy_progress_bar :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, spinner_app)
	defer dt.stop(&harness)

	node := dt.find(&harness, .Progress_Bar, "Loading fonts")
	testing.expect(t, node.indeterminate, "indeterminate")
	testing.expect(t, .Busy in node.states, "busy")
	testing.expect_value(t, node.rect.w, 20)
	testing.expect(t, harness.out.wake_at > harness.time, "keeps turning")

	lines := 0
	for command in harness.out.commands {
		if command.kind == .Line do lines += 1
	}
	testing.expect_value(t, lines, 12)
}

Rect_Popover_App :: struct {
	open: bool,
}

rect_popover_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rect_Popover_App)(data)
	_ = dui.button(ui, "Elsewhere")
	if dui.popover(ui, &state.open, {label = "Picker", anchor_rect = {300, 200, 40, 20}}) {
		dui.text(ui, "Inside")
	}
}

@(test)
popover_anchors_to_rect :: proc(t: ^testing.T) {
	state := Rect_Popover_App {
		open = true,
	}
	harness: dt.Harness
	dt.start(&harness, rect_popover_app, &state)
	defer dt.stop(&harness)
	dt.frame(&harness)

	rect, ok := dt.drawn(&harness, .Popover, "Picker")
	testing.expect(t, ok, "open")
	testing.expect_value(t, rect.x, 300)
	testing.expect(t, rect.y >= 220 && rect.y < 240, "below the rect")

	dt.key(&harness, .Escape)
	testing.expect(t, !state.open, "Escape closes it")
}

segmented_app :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.column(ui, {width = dui.fixed(300)}) {
		dui.segmented(ui, (^int)(data), {"Light", "Dark"}, {label = "Mode", width = dui.grow()})
	}
}

@(test)
segmented_width_fills_the_track :: proc(t: ^testing.T) {
	value := 0
	harness: dt.Harness
	dt.start(&harness, segmented_app, &value)
	defer dt.stop(&harness)

	track, _ := dt.drawn(&harness, .Radio_Group, "Mode")
	light, _ := dt.drawn(&harness, .Radio, "Light")
	dark, _ := dt.drawn(&harness, .Radio, "Dark")
	testing.expect_value(t, track.w, 300)
	testing.expect(t, light.w + dark.w > 280, "segments grow to fill the track")
}

@(test)
clean_text_takes_text_as_fields_do :: proc(t: ^testing.T) {
	testing.expect_value(t, dui.clean_text("a\r\nb\rc\x00d\te\x7f"), "a\nb\ncd\te")
	testing.expect_value(t, dui.clean_text("plain"), "plain")
}

sticky_app :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.scroll(ui, {width = dui.fixed(200), height = dui.fixed(200)}) {
		if dui.column(ui, {width = dui.grow()}) {
			if dui.row(
				ui,
				{height = dui.fixed(20), position = .Sticky, role = .Heading, label = "Head"},
			) {}
			for row_idx in 0 ..< 200 {
				if dui.row(ui, {height = dui.fixed(30), key = u64(row_idx)}) {}
			}
		}
	}
}

@(test)
sticky_box_stays_when_its_place_scrolls_far :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, sticky_app)
	defer dt.stop(&harness)

	for _ in 0 ..< 20 {
		dt.wheel(&harness, {100, 100}, {0, -300})
	}
	head, shown := dt.drawn(&harness, .Heading, "Head")
	testing.expect(t, shown, "the sticky box is drawn")
	testing.expect(t, head.y >= 0 && head.y < 200, "at the top of the scroll area")
}
