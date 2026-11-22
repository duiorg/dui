package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

W_App :: struct {
	clicks: int,
	check:  bool,
	wifi:   bool,
	radio:  int,
	volume: f32,
	tab:    int,
	open:   bool,
}

w_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^W_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, width = doui.grow()}) {
		if doui.button(ui, "Save", {variant = .Primary}).clicked {
			state.clicks += 1
		}
		doui.button(ui, "Disabled", {disabled = true})
		doui.checkbox(ui, "Check", &state.check)
		doui.toggle_switch(ui, "Wifi", &state.wifi)
		doui.radio_group(ui, &state.radio, {"Small", "Medium", "Large"}, {label = "Size"})
		doui.slider(ui, &state.volume, {min = 0, max = 10, step = 1, label = "Volume", width = doui.fixed(200)})
		if doui.tabs(ui, &state.tab, {"Account", "Password", "Team"}) {
			switch state.tab {
			case 0:
				doui.text(ui, "account panel")
			case 1:
				doui.text(ui, "password panel")
			case 2:
				doui.text(ui, "team panel")
			}
		}
		if doui.disclosure(ui, "Advanced", &state.open) {
			doui.text(ui, "hidden stuff")
		}
	}
}

@(test)
button_mouse_and_keys :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Save")
	testing.expect_value(t, state.clicks, 1)

	dt.key(&harness, .Enter)
	dt.key(&harness, .Space)
	testing.expect_value(t, state.clicks, 3)

	save_button := dt.find(&harness, .Button, "Save")
	dt.move(&harness, dt.center(save_button))
	dt.press(&harness, dt.center(save_button))
	dt.move(&harness, {600, 500})
	dt.release(&harness, {600, 500})
	testing.expect_value(t, state.clicks, 3)

	dt.click_on(&harness, .Button, "Disabled")
	disabled_button := dt.find(&harness, .Button, "Disabled")
	testing.expect(t, .Disabled in disabled_button.states, "disabled state")
	testing.expect(t, .Focused not_in disabled_button.states, "disabled not focusable")

	dt.a11y(&harness, save_button.id, .Press)
	testing.expect_value(t, state.clicks, 4)
}

@(test)
tab_order_skips_disabled_and_roves :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	order := [?]string{"Save", "Check", "Wifi", "Small", "Volume", "Account", "Advanced", "Save"}
	for want in order {
		dt.key(&harness, .Tab)
		testing.expect_value(t, dt.focused(&harness).label, want)
	}
	testing.expect(t, harness.ui.focus_visible, "keyboard focus is visible")

	dt.key(&harness, .Tab, {.Shift})
	testing.expect_value(t, dt.focused(&harness).label, "Advanced")

	dt.click_on(&harness, .Button, "Save")
	testing.expect(t, !harness.ui.focus_visible, "pointer focus hides ring")
}

@(test)
checkbox_switch_radio :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Checkbox, "Check")
	testing.expect(t, state.check, "checked")
	testing.expect(t, .Checked in dt.find(&harness, .Checkbox, "Check").states, "a11y checked")

	dt.key(&harness, .Space)
	testing.expect(t, !state.check, "space toggles")

	harness.ui.theme.motion = 1
	dt.click_on(&harness, .Switch, "Wifi")
	testing.expect(t, state.wifi, "switch on")
	testing.expect(t, harness.out.wake_at > 0, "switch animates")

	dt.advance(&harness, 0.5)
	testing.expect_value(t, harness.out.wake_at, 0)

	dt.click_on(&harness, .Radio, "Medium")
	testing.expect_value(t, state.radio, 1)

	dt.key(&harness, .Down)
	testing.expect_value(t, state.radio, 2)
	testing.expect_value(t, dt.focused(&harness).label, "Large")

	dt.key(&harness, .Down)
	testing.expect_value(t, state.radio, 0)

	dt.key(&harness, .Up)
	testing.expect_value(t, state.radio, 2)

	dt.key(&harness, .Tab, {.Shift})
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Large")
}

@(test)
slider_keys_drag_a11y :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	slider := dt.find(&harness, .Slider, "Volume")
	dt.click(&harness, {slider.rect.x + slider.rect.w - 2, slider.rect.y + 10})
	testing.expect_value(t, state.volume, 10)

	dt.key(&harness, .Left)
	dt.key(&harness, .Left)
	testing.expect_value(t, state.volume, 8)

	dt.key(&harness, .Home)
	testing.expect_value(t, state.volume, 0)

	dt.key(&harness, .Page_Up)
	testing.expect_value(t, state.volume, 1)

	track_start := doui.Vec2{slider.rect.x + 8, slider.rect.y + 10}
	track_middle := track_start + {(slider.rect.w - 16) / 2, 0}
	dt.drag(&harness, track_start, track_middle)
	testing.expect_value(t, state.volume, 5)

	dt.a11y(&harness, slider.id, .Increment)
	testing.expect_value(t, state.volume, 6)
	testing.expect_value(t, dt.find(&harness, .Slider, "Volume").num, 6)
}

@(test)
tabs_arrows_and_panel :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	testing.expect(t, dt.has(&harness, .Static_Text, "account panel"), "first panel")

	dt.click_on(&harness, .Tab, "Password")
	testing.expect_value(t, state.tab, 1)
	testing.expect(t, dt.has(&harness, .Static_Text, "password panel"), "second panel")

	dt.key(&harness, .Right)
	testing.expect_value(t, state.tab, 2)

	dt.key(&harness, .Right)
	testing.expect_value(t, state.tab, 0)

	dt.key(&harness, .End)
	testing.expect_value(t, state.tab, 2)
	testing.expect(t, .Selected in dt.find(&harness, .Tab, "Team").states, "selected tab")
	testing.expect_value(t, dt.find(&harness, .Tab_Panel, "Team").label, "Team")
}

@(test)
disclosure_toggle :: proc(t: ^testing.T) {
	state: W_App
	harness: dt.Harness
	dt.start(&harness, w_app, &state)
	defer dt.stop(&harness)

	testing.expect(t, !dt.has(&harness, .Static_Text, "hidden stuff"), "closed")

	dt.click_on(&harness, .Button, "Advanced")
	testing.expect(t, dt.has(&harness, .Static_Text, "hidden stuff"), "opened")
	testing.expect(t, .Expanded in dt.find(&harness, .Button, "Advanced").states, "expanded")
}
