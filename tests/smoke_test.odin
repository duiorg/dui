package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:testing"

Smoke :: struct {
	clicks: int,
	on:     bool,
}

smoke_app :: proc(ui: ^dui.Context, data: rawptr) {
	state := (^Smoke)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.heading(ui, "Hello")
		if dui.button(ui, "Press me").clicked {
			state.clicks += 1
		}
		dui.checkbox(ui, "Agree", &state.on)
	}
}

@(test)
smoke :: proc(t: ^testing.T) {
	state: Smoke
	harness: dt.Harness
	dt.start(&harness, smoke_app, &state)
	defer dt.stop(&harness)

	fmt.println(dt.dump(&harness))
	button := dt.find(&harness, .Button, "Press me")
	fmt.println(button.rect)

	dt.click_on(&harness, .Button, "Press me")
	testing.expect_value(t, state.clicks, 1)

	dt.click_on(&harness, .Checkbox, "Agree")
	testing.expect_value(t, state.on, true)
	fmt.println(dt.dump(&harness))
}
