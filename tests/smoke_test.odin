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
	state := (^Smoke)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.heading(ui, "Hello")
		if doui.button(ui, "Press me").clicked {
			state.clicks += 1
		}
		doui.checkbox(ui, "Agree", &state.on)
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
