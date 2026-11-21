package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

FAKE_CHAR_WIDTH: f32 : 14 * 0.6

@(test)
selectable_shift_keys :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Pl_App
		harness: dt.Harness
		pl_setup(&harness, &state, platform)

		body := dt.find(&harness, .Static_Text, state.body)
		dt.click(&harness, {body.rect.x + FAKE_CHAR_WIDTH * 0.2, body.rect.y + body.rect.h / 2})

		dt.key(&harness, .Right, {.Shift})
		dt.key(&harness, .Right, {.Shift})
		dt.key(&harness, .Right, {.Shift})
		sel_start, sel_end := sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, 3)

		dt.key(&harness, .Right, {.Shift, doui.word_mod(&harness.ui)})
		sel_start, sel_end = sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, 5)

		dt.key(&harness, .End, {.Shift})
		sel_start, sel_end = sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, len(state.body))

		dt.key(&harness, .Home, {.Shift})
		sel_start, sel_end = sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, 0)

		dt.key(&harness, .Right)
		sel_start, sel_end = sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, 0)

		pl_teardown(&harness, &state)
	}
}

@(test)
selectable_shift_left_and_word :: proc(t: ^testing.T) {
	state: Pl_App
	harness: dt.Harness
	pl_setup(&harness, &state, .Windows)
	defer pl_teardown(&harness, &state)

	body := dt.find(&harness, .Static_Text, state.body)
	dt.click(&harness, {body.rect.x + FAKE_CHAR_WIDTH * 10.2, body.rect.y + body.rect.h / 2})
	sel_start, sel_end := sel(&harness, .Static_Text, state.body)
	testing.expect_value(t, sel_start, 10)

	dt.key(&harness, .Left, {.Shift, .Ctrl})
	sel_start, sel_end = sel(&harness, .Static_Text, state.body)
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 10)

	dt.key(&harness, .Left, {.Shift})
	sel_start, sel_end = sel(&harness, .Static_Text, state.body)
	testing.expect_value(t, sel_start, 5)
	testing.expect_value(t, sel_end, 10)
}
