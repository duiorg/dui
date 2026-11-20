package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:testing"

Smoke :: struct {
	clicks: int,
	on:     bool,
}

smoke_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Smoke)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.heading(ui, "Hello")
		if doui.button(ui, "Press me").clicked do s.clicks += 1
		doui.checkbox(ui, "Agree", &s.on)
	}
}

@(test)
smoke :: proc(t: ^testing.T) {
	s: Smoke
	h: dt.Harness
	dt.start(&h, smoke_app, &s)
	defer dt.stop(&h)
	fmt.println(dt.dump(&h))
	b := dt.find(&h, .Button, "Press me")
	fmt.println(b.rect)
	dt.click_on(&h, .Button, "Press me")
	testing.expect_value(t, s.clicks, 1)
	dt.click_on(&h, .Checkbox, "Agree")
	testing.expect_value(t, s.on, true)
	fmt.println(dt.dump(&h))
}
