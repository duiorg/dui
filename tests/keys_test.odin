package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Held_App :: struct {
	space: bool,
}

held_app :: proc(ui: ^dui.Context, data: rawptr) {
	state := (^Held_App)(data)
	state.space = dui.key_down(ui, .Space)
	dui.text(ui, "canvas")
}

@(test)
key_down_follows_press_and_release :: proc(t: ^testing.T) {
	state: Held_App
	harness: dt.Harness
	dt.start(&harness, held_app, &state)
	defer dt.stop(&harness)

	dt.tick(&harness)
	testing.expect(t, !state.space, "not held at start")

	dui.input_key(&harness.ui, .Space, {}, true)
	dt.frame(&harness)
	testing.expect(t, state.space, "held after press")

	dui.input_key(&harness.ui, .Space, {}, true, true)
	dt.frame(&harness)
	testing.expect(t, state.space, "still held on repeat")

	dui.input_key(&harness.ui, .Space, {}, false)
	testing.expect(t, dui.has_input(&harness.ui), "a release alone asks for a frame")
	dt.frame(&harness)
	testing.expect(t, !state.space, "released")
}

@(test)
key_down_clears_on_window_blur :: proc(t: ^testing.T) {
	state: Held_App
	harness: dt.Harness
	dt.start(&harness, held_app, &state)
	defer dt.stop(&harness)

	dt.tick(&harness)
	dui.input_key(&harness.ui, .Space, {}, true)
	dt.frame(&harness)
	testing.expect(t, state.space, "held after press")

	dui.input_window_focus(&harness.ui, false)
	dt.frame(&harness)
	testing.expect(t, !state.space, "losing window focus releases held keys")
}
