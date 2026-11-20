package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

W_App :: struct {
	clicks: int,
	check:  bool,
	sw:     bool,
	radio:  int,
	vol:    f32,
	tab:    int,
	open:   bool,
}

w_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^W_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, width = doui.grow()}) {
		if doui.button(ui, "Save", {variant = .Primary}).clicked do s.clicks += 1
		doui.button(ui, "Disabled", {disabled = true})
		doui.checkbox(ui, "Check", &s.check)
		doui.toggle_switch(ui, "Wifi", &s.sw)
		doui.radio_group(ui, &s.radio, {"Small", "Medium", "Large"}, {label = "Size"})
		doui.slider(ui, &s.vol, {min = 0, max = 10, step = 1, label = "Volume", width = doui.fixed(200)})
		if doui.tabs(ui, &s.tab, {"Account", "Password", "Team"}) {
			switch s.tab {
			case 0:
				doui.text(ui, "account panel")
			case 1:
				doui.text(ui, "password panel")
			case 2:
				doui.text(ui, "team panel")
			}
		}
		if doui.disclosure(ui, "Advanced", &s.open) {
			doui.text(ui, "hidden stuff")
		}
	}
}

@(test)
button_mouse_and_keys :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Save")
	testing.expect_value(t, s.clicks, 1)
	dt.key(&h, .Enter)
	dt.key(&h, .Space)
	testing.expect_value(t, s.clicks, 3)
	b := dt.find(&h, .Button, "Save")
	dt.move(&h, dt.center(b))
	dt.press(&h, dt.center(b))
	dt.move(&h, {600, 500})
	dt.release(&h, {600, 500})
	testing.expect_value(t, s.clicks, 3)
	dt.click_on(&h, .Button, "Disabled")
	d := dt.find(&h, .Button, "Disabled")
	testing.expect(t, .Disabled in d.states, "disabled state")
	testing.expect(t, .Focused not_in d.states, "disabled not focusable")
	dt.a11y(&h, b.id, .Press)
	testing.expect_value(t, s.clicks, 4)
}

@(test)
tab_order_skips_disabled_and_roves :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	order := [?]string{"Save", "Check", "Wifi", "Small", "Volume", "Account", "Advanced", "Save"}
	for want in order {
		dt.key(&h, .Tab)
		testing.expect_value(t, dt.focused(&h).label, want)
	}
	testing.expect(t, h.ui.focus_visible, "keyboard focus is visible")
	dt.key(&h, .Tab, {.Shift})
	testing.expect_value(t, dt.focused(&h).label, "Advanced")
	dt.click_on(&h, .Button, "Save")
	testing.expect(t, !h.ui.focus_visible, "pointer focus hides ring")
}

@(test)
checkbox_switch_radio :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Checkbox, "Check")
	testing.expect(t, s.check, "checked")
	testing.expect(t, .Checked in dt.find(&h, .Checkbox, "Check").states, "a11y checked")
	dt.key(&h, .Space)
	testing.expect(t, !s.check, "space toggles")
	dt.click_on(&h, .Switch, "Wifi")
	testing.expect(t, s.sw, "switch on")
	testing.expect(t, h.out.wake_at > 0, "switch animates")
	dt.advance(&h, 0.5)
	testing.expect_value(t, h.out.wake_at, 0)
	dt.click_on(&h, .Radio, "Medium")
	testing.expect_value(t, s.radio, 1)
	dt.key(&h, .Down)
	testing.expect_value(t, s.radio, 2)
	testing.expect_value(t, dt.focused(&h).label, "Large")
	dt.key(&h, .Down)
	testing.expect_value(t, s.radio, 0)
	dt.key(&h, .Up)
	testing.expect_value(t, s.radio, 2)
	dt.key(&h, .Tab, {.Shift})
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "Large")
}

@(test)
slider_keys_drag_a11y :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	n := dt.find(&h, .Slider, "Volume")
	dt.click(&h, {n.rect.x + n.rect.w - 2, n.rect.y + 10})
	testing.expect_value(t, s.vol, 10)
	dt.key(&h, .Left)
	dt.key(&h, .Left)
	testing.expect_value(t, s.vol, 8)
	dt.key(&h, .Home)
	testing.expect_value(t, s.vol, 0)
	dt.key(&h, .Page_Up)
	testing.expect_value(t, s.vol, 1)
	dt.drag(&h, {n.rect.x + 8, n.rect.y + 10}, {n.rect.x + 8 + (n.rect.w - 16) / 2, n.rect.y + 10})
	testing.expect_value(t, s.vol, 5)
	dt.a11y(&h, n.id, .Increment)
	testing.expect_value(t, s.vol, 6)
	testing.expect_value(t, dt.find(&h, .Slider, "Volume").num, 6)
}

@(test)
tabs_arrows_and_panel :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	testing.expect(t, dt.has(&h, .Static_Text, "account panel"), "first panel")
	dt.click_on(&h, .Tab, "Password")
	testing.expect_value(t, s.tab, 1)
	testing.expect(t, dt.has(&h, .Static_Text, "password panel"), "second panel")
	dt.key(&h, .Right)
	testing.expect_value(t, s.tab, 2)
	dt.key(&h, .Right)
	testing.expect_value(t, s.tab, 0)
	dt.key(&h, .End)
	testing.expect_value(t, s.tab, 2)
	testing.expect(t, .Selected in dt.find(&h, .Tab, "Team").states, "selected tab")
	testing.expect_value(t, dt.find(&h, .Tab_Panel, "Team").label, "Team")
}

@(test)
disclosure_toggle :: proc(t: ^testing.T) {
	s: W_App
	h: dt.Harness
	dt.start(&h, w_app, &s)
	defer dt.stop(&h)
	testing.expect(t, !dt.has(&h, .Static_Text, "hidden stuff"), "closed")
	dt.click_on(&h, .Button, "Advanced")
	testing.expect(t, dt.has(&h, .Static_Text, "hidden stuff"), "opened")
	testing.expect(t, .Expanded in dt.find(&h, .Button, "Advanced").states, "expanded")
}
