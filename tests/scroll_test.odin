package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Sk_App :: struct {
	keys:   dui.Scroll_Keys,
	nudges: int,
	rows:   int,
}

sk_app :: proc(ui: ^dui.Context, data: rawptr) {
	state := (^Sk_App)(data)
	if dui.row(ui, {padding = dui.all(20), gap = 20}) {
		if dui.scroll(
			ui,
			{width = dui.fixed(240), height = dui.fixed(200), role = .Scroll_Area, label = "Layers"},
			keys = state.keys,
		) {
			rows := 40
			if state.rows > 0 do rows = state.rows

			for row_idx in 0 ..< rows {
				dui.scope(ui, row_idx)
				if row_idx == 0 {
					if dui.box(
						ui,
						{width = dui.grow(), height = dui.fixed(30), clickable = true, role = .Group, label = "Row"},
					) {}
					continue
				}
				dui.text(ui, "Layer line")
			}
		}
		if dui.box(
			ui,
			{width = dui.fixed(300), height = dui.fixed(300), clickable = true, role = .Group, label = "Canvas"},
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
	dt.click(&harness, dt.center(area))
	dt.key(&harness, .Down)
	testing.expect_value(t, sk_offset(&harness), 0)

	state.keys = .Page
	harness.time += 1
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
