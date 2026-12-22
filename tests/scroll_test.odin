package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Sk_App :: struct {
	keys:   dui.Scroll_Keys,
	nudges: int,
	rows:   int,
}

sk_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Sk_App)(data)
	if dui.row(ui, {padding = dui.all(20), gap = 20}) {
		if dui.scroll(
			ui,
			{
				width = dui.fixed(240),
				height = dui.fixed(200),
				role = .Scroll_Area,
				label = "Layers",
			},
			keys = state.keys,
		) {
			rows := 40
			if state.rows > 0 do rows = state.rows

			for row_idx in 0 ..< rows {
				dui.scope(ui, row_idx)
				if row_idx == 0 {
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(30),
							clickable = true,
							role = .Group,
							label = "Row",
						},
					) {}
					continue
				}
				dui.text(ui, "Layer line")
			}
		}
		if dui.box(
			ui,
			{
				width = dui.fixed(300),
				height = dui.fixed(300),
				clickable = true,
				role = .Group,
				label = "Canvas",
			},
		) {}
	}
	if dui.key_pressed(ui, .Down) do state.nudges += 1
}

sk_offset :: proc(harness: ^dt.Harness) -> f32 {
	area := dt.find(harness, .Scroll_Area, "Layers")
	return dui.scroll_state(&harness.ui, area.id).offset.y
}

@(test)
scroll_keys_follow_click_not_hover :: proc(t: ^testing.T) {
	state: Sk_App
	harness: dt.Harness
	dt.start(&harness, sk_app, &state)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "Layers")
	dt.move(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 0)
	testing.expect_value(t, state.nudges, 1)

	dt.click(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 40)
	testing.expect_value(t, state.nudges, 1)

	dt.click_on(&harness, .Group, "Canvas")
	dt.move(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 40)
	testing.expect_value(t, state.nudges, 2)

	dt.key(&harness, .Home)
	harness.time += 1
	dt.click(&harness, dt.center(area))
	dt.key(&harness, .Home)
	testing.expect_value(t, sk_offset(&harness), 0)
	dt.click_on(&harness, .Group, "Row")
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 0)
	testing.expect_value(t, state.nudges, 3)
}

@(test)
scroll_keys_modes :: proc(t: ^testing.T) {
	state := Sk_App {
		keys = .None,
	}
	harness: dt.Harness
	dt.start(&harness, sk_app, &state)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "Layers")
	dt.click(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 0)
	testing.expect_value(t, state.nudges, 1)

	state.keys = .Focus
	harness.time += 1
	dt.frame(&harness)
	dt.click(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 0)

	state.keys = .Page
	harness.time += 1
	dt.frame(&harness)
	dt.click_on(&harness, .Group, "Canvas")
	dt.move(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 40)
	testing.expect_value(t, state.nudges, 2)

	dt.move(&harness, {700, 500})
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 80)
}

SK_THUMB :: dui.Color{1, 2, 3, 200}

sk_thumb :: proc(harness: ^dt.Harness) -> (dui.Command, bool) {
	for command in harness.out.commands {
		if command.kind == .Rect && command.color.rgb == SK_THUMB.rgb {
			return command, true
		}
	}
	return {}, false
}

@(test)
scrollbar_overlay_style :: proc(t: ^testing.T) {
	state: Sk_App
	harness: dt.Harness
	dt.start(&harness, sk_app, &state)
	defer dt.stop(&harness)

	harness.ui.styles.motion = 1
	bar := &harness.ui.styles.scrollbar
	bar.thumb = SK_THUMB
	bar.thumb_hover = SK_THUMB
	bar.on_hover = false
	bar.width = 4
	bar.active_width = 4
	bar.inset = 5
	bar.min_thumb = 90
	bar.visible_for = 0.5
	bar.fade = 0.2
	bar.band = {}
	bar.smooth = 0

	area := dt.find(&harness, .Scroll_Area, "Layers")
	dt.move(&harness, dt.center(area))
	dt.advance(&harness, 0.5)
	_, shown := sk_thumb(&harness)
	testing.expect(t, !shown, "hidden while only hovered")

	dt.wheel(&harness, dt.center(area), {0, -40})
	dt.advance(&harness, 0.3)
	thumb, visible := sk_thumb(&harness)
	testing.expect(t, visible, "shown after scrolling")
	testing.expect_value(t, thumb.color.a, 200)
	testing.expect_value(t, thumb.rect.w, 4)
	testing.expect_value(t, thumb.rect.x, area.rect.x + area.rect.w - 5 - 4)
	testing.expect_value(t, thumb.rect.h, 90)

	dt.advance(&harness, 0.3)
	fading, still := sk_thumb(&harness)
	testing.expect(t, still && fading.color.a < 200 && fading.color.a > 0, "fades out")

	dt.advance(&harness, 0.5)
	_, after := sk_thumb(&harness)
	testing.expect(t, !after, "gone after fade")
}

@(test)
scroll_smooth_time_constant :: proc(t: ^testing.T) {
	state: Sk_App
	harness: dt.Harness
	dt.start(&harness, sk_app, &state)
	defer dt.stop(&harness)

	harness.ui.styles.motion = 1
	harness.ui.styles.scrollbar.smooth = 0
	area := dt.find(&harness, .Scroll_Area, "Layers")
	dt.wheel(&harness, dt.center(area), {0, -60})
	testing.expect_value(t, sk_offset(&harness), 60)

	harness.ui.styles.scrollbar.smooth = 0.2
	dt.wheel(&harness, dt.center(area), {0, -60})
	first := sk_offset(&harness)
	testing.expect(t, first > 60 && first < 100, "eases")
	dt.advance(&harness, 0.05)
	testing.expect(t, sk_offset(&harness) < 115, "slow with a long time constant")
	dt.advance(&harness, 2)
	testing.expect_value(t, sk_offset(&harness), 120)
}

Above_App :: struct {
	area:  dui.Id,
	above: f32,
}

// Reads the area's offset before building it, as a table header or a toolbar shadow does.
above_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Above_App)(data)
	if scroll := dui.scroll_state(ui, state.area); scroll != nil do state.above = scroll.offset.y
	if dui.scroll(
		ui,
		{width = dui.fixed(240), height = dui.fixed(200), role = .Scroll_Area, label = "Layers"},
	) {
		for row_idx in 0 ..< 40 {
			dui.scope(ui, row_idx)
			dui.text(ui, "Layer line")
		}
	}
}

@(test)
scroll_wheel_takes_one_build :: proc(t: ^testing.T) {
	state: Above_App
	harness: dt.Harness
	dt.start(&harness, above_app, &state)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "Layers")
	state.area = area.id
	dt.move(&harness, dt.center(area))
	runs := harness.runs
	dt.wheel(&harness, dt.center(area), {0, -40})
	testing.expect_value(t, harness.runs - runs, 1)
	testing.expect_value(t, dui.scroll_state(&harness.ui, area.id).offset.y, 40)
	testing.expect_value(t, state.above, 40)
}

Gutter_App :: struct {
	rows:    int,
	gutter:  Maybe(dui.Scrollbar_Gutter),
	clicked: int,
}

gutter_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Gutter_App)(data)
	if dui.scroll(
		ui,
		{width = dui.fixed(240), height = dui.fixed(200), role = .Scroll_Area, label = "Area"},
		gutter = state.gutter,
	) {
		for row_idx in 0 ..< state.rows {
			dui.scope(ui, row_idx)
			row := dui.leaf(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(30),
					clickable = true,
					role = .Button,
					label = "Row",
				},
			)
			if row.clicked do state.clicked = row_idx
		}
	}
}

gutter_row_width :: proc(harness: ^dt.Harness, state: ^Gutter_App, rows: int) -> f32 {
	state.rows = rows
	dt.advance(harness, 0.2)
	return dt.find(harness, .Button, "Row").rect.w
}

@(test)
scrollbar_gutter :: proc(t: ^testing.T) {
	state: Gutter_App
	harness: dt.Harness
	dt.start(&harness, gutter_app, &state)
	defer dt.stop(&harness)

	system := &harness.ui.system
	style := &harness.ui.styles.scrollbar
	reserved := 240 - style.track_width

	system.scrollbars = .Always
	testing.expect_value(t, gutter_row_width(&harness, &state, 2), 240)
	testing.expect_value(t, gutter_row_width(&harness, &state, 20), reserved)

	style.gutter = .Overlay
	testing.expect_value(t, gutter_row_width(&harness, &state, 2), 240)
	testing.expect_value(t, gutter_row_width(&harness, &state, 20), 240)

	state.gutter = .Stable
	testing.expect_value(t, gutter_row_width(&harness, &state, 2), reserved)
	testing.expect_value(t, gutter_row_width(&harness, &state, 20), reserved)

	system.scrollbars = .When_Scrolling
	testing.expect_value(t, gutter_row_width(&harness, &state, 2), 240)
	testing.expect_value(t, gutter_row_width(&harness, &state, 20), 240)
}

@(test)
scrollbar_overlay_takes_presses_on_thumb_only :: proc(t: ^testing.T) {
	state := Gutter_App {
		rows    = 20,
		gutter  = .Overlay,
		clicked = -1,
	}
	harness: dt.Harness
	dt.start(&harness, gutter_app, &state)
	defer dt.stop(&harness)
	harness.ui.system.scrollbars = .Always
	dt.advance(&harness, 0.5)

	area := dt.find(&harness, .Scroll_Area, "Area")
	scroll := dui.scroll_state(&harness.ui, area.id)
	bar_x := area.rect.x + area.rect.w - 6

	dt.click(&harness, {bar_x, area.rect.y + 165})
	testing.expect_value(t, state.clicked, 5)
	testing.expect_value(t, scroll.offset.y, 0)

	state.clicked = -1
	dt.click(&harness, {bar_x, area.rect.y + 15})
	testing.expect_value(t, state.clicked, -1)

	dt.drag(&harness, {bar_x, area.rect.y + 15}, {bar_x, area.rect.y + 300})
	testing.expect_value(t, scroll.offset.y, scroll.content.y - scroll.view.y)
	testing.expect_value(t, state.clicked, -1)

	// The hit area follows the thumb to the bottom.
	dt.click(&harness, {bar_x, area.rect.y + 15})
	testing.expect(t, state.clicked >= 0, "row under the old thumb spot is clickable")
	state.clicked = -1
	dt.click(&harness, {bar_x, area.rect.y + 185})
	testing.expect_value(t, state.clicked, -1)
}

squeezed_scroll_app :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.box(ui, {width = dui.fixed(200), height = dui.grow()}) {}
		if dui.scroll(
			ui,
			{width = dui.grow(), height = dui.grow(), role = .Scroll_Area, label = "Page"},
		) {
			wide := dui.Box {
				width  = dui.fixed(900),
				height = dui.fixed(2000),
				role   = .Group,
				label  = "Wide",
			}
			if dui.box(ui, wide) {}
		}
	}
}

// Squeezed below its content's width, a scroll area clips it and keeps its bar in the window,
// as an overflow: auto box does.
@(test)
scroll_area_squeezed_stays_in_window :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, squeezed_scroll_app, size = {800, 600})
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	area, _ := dt.drawn(&harness, .Scroll_Area, "Page")
	testing.expect_value(t, area.x + area.w, 800)
	bar, bar_drawn := dt.drawn(&harness, .Scroll_Bar, "")
	testing.expect(t, bar_drawn && bar.x + bar.w <= 800, "the bar is in the window")
}

Area_App :: struct {
	text:    strings.Builder,
	area:    dui.Id,
	text_id: dui.Id,
}

AREA_NOTES :: "1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12"

// A panel that scrolls, with a text area whose text is taller than it, as an inspector has.
area_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Area_App)(data)
	if dui.scroll(
		ui,
		{width = dui.fixed(240), height = dui.fixed(200), role = .Scroll_Area, label = "Panel"},
	) {
		state.area = dui.current_node(ui).id
		dui.leaf(ui, {width = dui.grow(), height = dui.fixed(40)})
		notes := dui.text_area(ui, &state.text, {label = "Notes", rows = 3, max_rows = 4})
		state.text_id = notes.id
		dui.leaf(ui, {width = dui.grow(), height = dui.fixed(600)})
	}
}

@(private)
area_scrolls :: proc(harness: ^dt.Harness, state: ^Area_App) -> (panel, notes: f32) {
	ui := &harness.ui
	edit_id := dui.sub_id(state.text_id, dui.EDIT_STATE_TAG)
	panel = dui.scroll_state(ui, state.area).offset.y
	notes = dui.peek_state(ui, edit_id, dui.Edit_State).scroll.y
	return panel, notes
}

@(private)
area_start :: proc(harness: ^dt.Harness, state: ^Area_App, text: string) {
	state.text = strings.builder_make()
	strings.write_string(&state.text, text)
	dt.start(harness, area_app, state)
	harness.ui.styles.scrollbar.smooth = 0
}

@(private)
area_stop :: proc(harness: ^dt.Harness, state: ^Area_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.text)
}

@(test)
text_area_in_scroll_takes_wheel :: proc(t: ^testing.T) {
	for focused in ([]bool{false, true}) {
		state: Area_App
		harness: dt.Harness
		area_start(&harness, &state, AREA_NOTES)
		defer area_stop(&harness, &state)

		if focused {
			dt.click_on(&harness, .Text_Area, "Notes")
			testing.expect_value(t, dt.focused(&harness).label, "Notes")
			dt.key(&harness, .Up, {.Cmd})
		}
		at := dt.center(dt.find(&harness, .Text_Area, "Notes"))
		_, before := area_scrolls(&harness, &state)
		testing.expect_value(t, before, 0)

		dt.wheel(&harness, at, {0, -20})
		panel, notes := area_scrolls(&harness, &state)
		testing.expectf(t, notes == 20, "the text scrolls, focused %v: at %v", focused, notes)
		testing.expectf(t, panel == 0, "the panel stays, focused %v: at %v", focused, panel)

		// The gesture that brought it to its end goes no further.
		dt.wheel(&harness, at, {0, -10000})
		dt.wheel(&harness, at, {0, -30})
		end: f32
		panel, end = area_scrolls(&harness, &state)
		testing.expect(t, end > 20, "the text goes to its end")
		testing.expect_value(t, panel, 0)

		// The next one moves the panel, and keeps to it with the text under the pointer.
		dt.advance(&harness, 0.5)
		dt.wheel(&harness, at, {0, -10})
		dt.wheel(&harness, at, {0, 4})
		panel, notes = area_scrolls(&harness, &state)
		testing.expect_value(t, panel, 6)
		testing.expect_value(t, notes, end)

		dt.advance(&harness, 0.5)
		dt.wheel(&harness, at, {0, 15})
		panel, notes = area_scrolls(&harness, &state)
		testing.expect_value(t, panel, 6)
		testing.expect_value(t, notes, end - 15)
	}
}

@(test)
text_area_that_fits_leaves_wheel_to_scroll :: proc(t: ^testing.T) {
	state: Area_App
	harness: dt.Harness
	area_start(&harness, &state, "short")
	defer area_stop(&harness, &state)

	at := dt.center(dt.find(&harness, .Text_Area, "Notes"))
	dt.wheel(&harness, at, {0, 10})
	dt.wheel(&harness, at, {0, -20})
	panel, notes := area_scrolls(&harness, &state)
	testing.expect_value(t, panel, 20)
	testing.expect_value(t, notes, 0)
}
