package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Press_App :: struct {
	clicks:  int,
	wifi:    bool,
	segment: int,
	fruit:   int,
	last:    string,
	lit:     bool,
}

press_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Press_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		// Asks about itself while it's open, as a row does to light up what is in it.
		row := dui.enter(
			ui,
			{
				role = .Button,
				label = "Row",
				clickable = true,
				focusable = true,
				padding = dui.all(10),
			},
		)
		state.lit = dui.here(ui).hovered
		dui.text(ui, "Row")
		dui.leave(ui)
		if dui.interact(ui, row).clicked do state.clicks += 1

		dui.toggle_switch(ui, "Wifi", &state.wifi)
		dui.segmented(ui, &state.segment, {"Day", "Week"}, {label = "Range"})
		dui.select(ui, &state.fruit, {"Apple", "Pear"}, {label = "Fruit"})
		if dui.menu(ui, dui.button(ui, "Edit")) {
			if dui.menu_item(ui, "Copy") do state.last = "copy"
		}
	}
}

@(test)
a_control_that_asks_about_itself_still_takes_keys :: proc(t: ^testing.T) {
	state: Press_App
	harness: dt.Harness
	dt.start(&harness, press_app, &state)
	defer dt.stop(&harness)

	dt.key(&harness, .Tab)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.clicks, 1)
	dt.key(&harness, .Space)
	testing.expect_value(t, state.clicks, 2)
	dt.a11y(&harness, dt.find(&harness, .Button, "Row").id, .Press)
	testing.expect_value(t, state.clicks, 3)
	dt.click_on(&harness, .Button, "Row")
	testing.expect_value(t, state.clicks, 4)
}

// The system takes the pointer away, as for a gesture of its own, with the button still down.
pointer_taken :: proc(harness: ^dt.Harness) {
	dui.input_pointer_cancel(&harness.ui)
	dt.frame(harness)
}

@(test)
a_press_the_system_takes_away_does_nothing :: proc(t: ^testing.T) {
	state: Press_App
	harness: dt.Harness
	dt.start(&harness, press_app, &state)
	defer dt.stop(&harness)

	wifi := dt.find(&harness, .Switch, "Wifi").rect
	dt.press(&harness, {wifi.x + 8, wifi.y + wifi.h / 2})
	for step in 1 ..= 6 do dt.move(&harness, {wifi.x + 8 + f32(step) * 4, wifi.y + wifi.h / 2})
	pointer_taken(&harness)
	testing.expect(t, !state.wifi, "the switch stays off")

	dt.press(&harness, dt.center(dt.find(&harness, .Radio, "Week")))
	pointer_taken(&harness)
	testing.expect_value(t, state.segment, 0)

	dt.press(&harness, dt.center(dt.find(&harness, .Button, "Edit")))
	dt.move(&harness, dt.center(dt.find(&harness, .Menu_Item, "Copy")))
	dt.advance(&harness, 0.5)
	pointer_taken(&harness)
	testing.expect_value(t, state.last, "")
	dt.key(&harness, .Escape)

	dt.press(&harness, dt.center(dt.find(&harness, .Combobox, "Fruit")))
	dt.move(&harness, dt.center(dt.find(&harness, .Option, "Pear")))
	dt.advance(&harness, 0.5)
	pointer_taken(&harness)
	testing.expect_value(t, state.fruit, 0)
}

Swap_App :: struct {
	results: []string,
	picked:  string,
}

swap_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Swap_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		for result, i in state.results {
			if dui.button(ui, result, {key = u64(len(result) * 100 + i)}).clicked {
				state.picked = result
			}
		}
	}
}

@(test)
a_key_for_a_control_that_went_away_does_not_press_its_neighbour :: proc(t: ^testing.T) {
	for key in ([]dui.Key{.Space, .Enter}) {
		state := Swap_App {
			results = {"Milk", "Tea"},
		}
		harness: dt.Harness
		dt.start(&harness, swap_app, &state)
		defer dt.stop(&harness)

		dt.key(&harness, .Tab)
		state.results = {"Bread", "Tea"}
		dt.key(&harness, key)
		testing.expect_value(t, state.picked, "")
		dt.key(&harness, key)
		testing.expect(t, state.picked != "", "the next one presses what has focus now")
	}
}
