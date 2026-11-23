package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

REGION_MARK :: doui.Color{1, 2, 3, 255}

Rg_App :: struct {
	in_scroll: bool,
	overlay:   bool,
	focusable: bool,
	last:      doui.Region,
	downs:     [doui.Mouse_Button]int,
	ups:       [doui.Mouse_Button]int,
	delta:     doui.Vec2,
	dragged:   doui.Vec2,
	wheel:     doui.Vec2,
	zoom:      f32,
	scroll_id: doui.Id,
	overlay_r: doui.Rect,
	data:      int,
}

rg_draw :: proc(ui: ^doui.Context, rect: doui.Rect, data: rawptr) {
	doui.draw_rect(ui, {rect.x, rect.y, 10, 10}, REGION_MARK)
}

rg_record :: proc(state: ^Rg_App, region: doui.Region) {
	state.last = region
	for button in doui.Mouse_Button {
		if region.went_down[button] {
			state.downs[button] += 1
		}
		if region.went_up[button] {
			state.ups[button] += 1
		}
	}
	state.delta += region.delta
	if region.held[.Left] {
		state.dragged += region.delta
	}
	state.wheel += region.wheel
	state.zoom *= region.zoom
}

rg_reset :: proc(state: ^Rg_App) {
	state.downs = {}
	state.ups = {}
	state.delta = {}
	state.dragged = {}
	state.wheel = {}
	state.zoom = 1
}

rg_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Rg_App)(data)
	region_box := doui.Box {
		width     = doui.fixed(200),
		height    = doui.fixed(100),
		label     = "Canvas",
		focusable = state.focusable,
	}
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		if state.in_scroll {
			if doui.scroll(ui, {height = doui.fixed(200), width = doui.fixed(300)}) {
				rg_record(state, doui.region(ui, region_box, rg_draw, &state.data))
				_ = doui.leaf(ui, {width = doui.fixed(200), height = doui.fixed(1000)})
			}
			state.scroll_id = doui.last_id(ui)
		} else {
			rg_record(state, doui.region(ui, region_box, rg_draw, &state.data))
		}
		if state.overlay {
			overlay := doui.leaf(
				ui,
				{
					position = .Absolute,
					offset = {20, 20},
					width = doui.fixed(50),
					height = doui.fixed(50),
					clickable = true,
				},
			)
			state.overlay_r = overlay.rect
		}
	}
}

@(private)
rg_setup :: proc(harness: ^dt.Harness, state: ^Rg_App) {
	rg_reset(state)
	dt.start(harness, rg_app, state)
	dt.frame(harness)
}

@(test)
region_pointer_is_local :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {70, 50})
	testing.expect_value(t, state.last.rect, doui.Rect{20, 20, 200, 100})
	testing.expect_value(t, state.last.pointer, doui.Vec2{50, 30})
	testing.expect(t, state.last.hovered)
	testing.expect_value(t, state.last.zoom, 1)
}

@(test)
region_buttons_across_frames :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {70, 50})
	rg_reset(&state)
	dt.press(&harness, {70, 50})
	testing.expect_value(t, state.downs[.Left], 1)
	testing.expect(t, state.last.held[.Left])

	rg_reset(&state)
	dt.move(&harness, {80, 50})
	testing.expect_value(t, state.downs[.Left], 0)
	testing.expect(t, state.last.held[.Left])

	rg_reset(&state)
	dt.release(&harness, {80, 50})
	testing.expect_value(t, state.ups[.Left], 1)
	testing.expect(t, !state.last.held[.Left])

	rg_reset(&state)
	dt.press(&harness, {80, 50}, .Right)
	testing.expect_value(t, state.downs[.Right], 1)
	testing.expect_value(t, state.downs[.Left], 0)
	dt.release(&harness, {80, 50}, .Right)
	testing.expect_value(t, state.ups[.Right], 1)
}

@(test)
region_capture_outside :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {70, 50})
	dt.press(&harness, {70, 50})
	rg_reset(&state)
	dt.move(&harness, {400, 300})
	testing.expect(t, !state.last.hovered)
	testing.expect(t, state.last.held[.Left])
	testing.expect_value(t, state.last.pointer, doui.Vec2{380, 280})
	testing.expect_value(t, state.delta, doui.Vec2{330, 250})

	rg_reset(&state)
	dt.release(&harness, {400, 300})
	testing.expect_value(t, state.ups[.Left], 1)

	rg_reset(&state)
	dt.move(&harness, {410, 300})
	testing.expect_value(t, state.delta, doui.Vec2{})

	dt.press(&harness, {410, 300})
	testing.expect_value(t, state.downs[.Left], 0)
	testing.expect(t, !state.last.held[.Left])
	dt.release(&harness, {410, 300})
}

@(test)
region_delta_while_dragging :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {30, 30})
	testing.expect_value(t, state.delta, doui.Vec2{})
	dt.press(&harness, {30, 30})
	rg_reset(&state)
	dt.move(&harness, {40, 35})
	testing.expect_value(t, state.delta, doui.Vec2{10, 5})
	dt.move(&harness, {60, 45})
	testing.expect_value(t, state.delta, doui.Vec2{30, 15})
	dt.release(&harness, {60, 45})
}

@(test)
region_takes_wheel_inside_scroll :: proc(t: ^testing.T) {
	state := Rg_App {
		in_scroll = true,
	}
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {70, 50})
	rg_reset(&state)
	dt.wheel(&harness, {70, 50}, {0, -40})
	testing.expect_value(t, state.wheel, doui.Vec2{0, -40})
	scroll_state := doui.scroll_state(&harness.ui, state.scroll_id)
	testing.expect(t, scroll_state != nil)
	testing.expect_value(t, scroll_state.offset, doui.Vec2{})

	rg_reset(&state)
	dt.wheel(&harness, {70, 180}, {0, -40})
	testing.expect_value(t, state.wheel, doui.Vec2{})
	testing.expect(t, scroll_state.offset.y > 0)
}

@(test)
region_zoom_when_hovered :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	rg_reset(&state)
	dt.zoom(&harness, {70, 50}, 1.5)
	testing.expect_value(t, state.zoom, 1.5)

	rg_reset(&state)
	dt.move(&harness, {70, 50})
	testing.expect_value(t, state.zoom, 1)
	testing.expect_value(t, state.last.zoom, 1)

	rg_reset(&state)
	dt.zoom(&harness, {400, 300}, 2)
	testing.expect_value(t, state.zoom, 1)
}

@(test)
region_overlay_blocks_input :: proc(t: ^testing.T) {
	state := Rg_App {
		overlay = true,
	}
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, state.overlay_r, doui.Rect{20, 20, 50, 50})
	dt.move(&harness, {40, 40})
	testing.expect(t, !state.last.hovered)
	rg_reset(&state)
	dt.press(&harness, {40, 40})
	testing.expect_value(t, state.downs[.Left], 0)
	dt.release(&harness, {40, 40})

	dt.move(&harness, {150, 50})
	testing.expect(t, state.last.hovered)
	rg_reset(&state)
	dt.press(&harness, {150, 50})
	testing.expect_value(t, state.downs[.Left], 1)
	dt.release(&harness, {150, 50})
}

@(test)
region_focusable_takes_keys :: proc(t: ^testing.T) {
	state := Rg_App {
		focusable = true,
	}
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.click(&harness, {70, 50})
	testing.expect(t, state.last.focused)
	testing.expect_value(t, harness.ui.focus, state.last.id)
}

@(test)
region_emits_host_command :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	host_at, mark_at := -1, -1
	for command, command_idx in harness.out.commands {
		if command.kind == .Host && host_at < 0 {
			host_at = command_idx
			testing.expect_value(t, command.rect, doui.Rect{20, 20, 200, 100})
			testing.expect_value(t, command.user, rawptr(&state.data))
		}
		if command.kind == .Rect && command.color == REGION_MARK {
			mark_at = command_idx
		}
	}
	testing.expect(t, host_at >= 0)
	testing.expect(t, mark_at > host_at)
}

@(test)
region_drag_includes_release_movement :: proc(t: ^testing.T) {
	state: Rg_App
	harness: dt.Harness
	rg_setup(&harness, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {70, 50})
	dt.press(&harness, {70, 50})
	rg_reset(&state)
	dt.move(&harness, {90, 50})
	dt.release(&harness, {120, 60})
	testing.expect_value(t, state.dragged, doui.Vec2{50, 10})
	testing.expect_value(t, state.ups[.Left], 1)
}
