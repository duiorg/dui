package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

@(test)
selectable_shift_keys :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Pl_App
		h: dt.Harness
		pl_setup(&h, &s, p)
		n := dt.find(&h, .Static_Text, s.body)
		cw: f32 = 14 * 0.6
		dt.click(&h, {n.rect.x + cw * 0.2, n.rect.y + n.rect.h / 2})
		dt.key(&h, .Right, {.Shift})
		dt.key(&h, .Right, {.Shift})
		dt.key(&h, .Right, {.Shift})
		a, b := sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, 3)
		dt.key(&h, .Right, {.Shift, doui.word_mod(&h.ui)})
		a, b = sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, 5)
		dt.key(&h, .End, {.Shift})
		a, b = sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, len(s.body))
		dt.key(&h, .Home, {.Shift})
		a, b = sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, 0)
		dt.key(&h, .Right)
		a, b = sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, 0)
		pl_teardown(&h, &s)
	}
}

@(test)
selectable_shift_left_and_word :: proc(t: ^testing.T) {
	s: Pl_App
	h: dt.Harness
	pl_setup(&h, &s, .Windows)
	defer pl_teardown(&h, &s)
	n := dt.find(&h, .Static_Text, s.body)
	cw: f32 = 14 * 0.6
	dt.click(&h, {n.rect.x + cw * 10.2, n.rect.y + n.rect.h / 2})
	a, b := sel(&h, .Static_Text, s.body)
	testing.expect_value(t, a, 10)
	dt.key(&h, .Left, {.Shift, .Ctrl})
	a, b = sel(&h, .Static_Text, s.body)
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 10)
	dt.key(&h, .Left, {.Shift})
	a, b = sel(&h, .Static_Text, s.body)
	testing.expect_value(t, a, 5)
	testing.expect_value(t, b, 10)
}
