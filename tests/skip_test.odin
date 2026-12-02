package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Skip_App :: struct {
	follows: bool,
	fenced:  bool,
	builds:  int,
	at:      dui.Vec2,
	in_box:  bool,
}

SKIP_FENCE :: dui.Rect{600, 400, 100, 100}

skip_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Skip_App)(data)
	state.builds += 1
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.heading(ui, "Hello")
		dui.text(ui, "Plain words nobody asks about")
		dui.button(ui, "Press me")
		if state.follows do state.at = dui.pointer_pos(ui)
		if state.fenced do state.in_box = dui.pointer_in(ui, SKIP_FENCE)
	}
}

// Whether a move to pos would run no frame; the frame runs anyway.
skip_unseen :: proc(harness: ^dt.Harness, pos: dui.Vec2) -> bool {
	dui.input_pointer_move(&harness.ui, pos)
	unseen := dui.pointer_move_unseen(&harness.ui)
	dt.move(harness, pos)
	return unseen
}

@(test)
skip_pointer_moves :: proc(t: ^testing.T) {
	state: Skip_App
	harness: dt.Harness
	dt.start(&harness, skip_app, &state)
	defer dt.stop(&harness)

	button := dt.find(&harness, .Button, "Press me")
	words := dt.find(&harness, .Static_Text, "Plain words nobody asks about")
	on_button := dt.center(button)
	blank := dui.Vec2{700, 500}

	dt.move(&harness, blank)
	testing.expect(t, skip_unseen(&harness, blank + {5, 5}), "a move over nothing")
	testing.expect(t, skip_unseen(&harness, dt.center(words)), "a move onto plain text")
	testing.expect(t, !skip_unseen(&harness, on_button), "a move onto a button")
	testing.expect(t, skip_unseen(&harness, on_button + {2, 1}), "a move inside a button")
	testing.expect(t, !skip_unseen(&harness, blank), "a move off a button")

	dt.press(&harness, blank)
	testing.expect(t, !skip_unseen(&harness, blank + {5, 5}), "a move with a button down")
	dt.release(&harness, blank + {5, 5})

	dui.input_key(&harness.ui, .A, {})
	testing.expect(t, !dui.pointer_move_unseen(&harness.ui), "a key waiting")
	dt.frame(&harness)

	state.fenced = true
	dt.frame(&harness)
	testing.expect(t, skip_unseen(&harness, {300, 500}), "a move outside a rect asked about")
	testing.expect(t, !skip_unseen(&harness, {650, 450}), "a move into the rect")
	testing.expect(t, state.in_box)
	testing.expect(t, skip_unseen(&harness, {660, 460}), "a move inside the rect")
	testing.expect(t, !skip_unseen(&harness, blank), "a move out of the rect")
	state.fenced = false

	state.follows = true
	dt.frame(&harness)
	testing.expect(t, !skip_unseen(&harness, blank), "a move the app follows")
	testing.expect_value(t, state.at, blank)
}
