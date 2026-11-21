package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

O_App :: struct {
	pop:     bool,
	dlg:     bool,
	saved:   int,
	outside: int,
	name:    strings.Builder,
}

o_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^O_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		if doui.button(ui, "Options").clicked do s.pop = !s.pop
		if doui.popover(ui, &s.pop, {label = "Options panel"}) {
			doui.text(ui, "Popover body")
			doui.button(ui, "Inner")
		}
		if doui.button(ui, "Open dialog").clicked do s.dlg = true
		doui.tooltip(ui, "Opens a dialog")
		if doui.button(ui, "Outside").clicked do s.outside += 1
		if doui.dialog(ui, &s.dlg, {title = "Edit profile", description = "Make changes"}) {
			doui.field(ui, &s.name, {label = "Display name"})
			if doui.row(ui, {gap = 8}) {
				if doui.button(ui, "Cancel").clicked do s.dlg = false
				if doui.button(ui, "Save", {variant = .Primary}).clicked {
					s.saved += 1
					s.dlg = false
				}
			}
		}
	}
}

@(test)
popover_open_dismiss_restore :: proc(t: ^testing.T) {
	s: O_App
	h: dt.Harness
	dt.start(&h, o_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Options")
	testing.expect(t, s.pop, "open")
	p := dt.find(&h, .Popover, "Options panel")
	b := dt.find(&h, .Button, "Options")
	testing.expect(t, p.rect.y >= b.rect.y + b.rect.h, "popover below trigger")
	dt.click(&h, {p.rect.x + 4, p.rect.y + 4})
	testing.expect(t, s.pop, "click inside keeps open")
	dt.click(&h, {700, 500})
	testing.expect(t, !s.pop, "click outside closes")
	dt.click_on(&h, .Button, "Options")
	dt.click_on(&h, .Button, "Options")
	testing.expect(t, !s.pop, "trigger toggles closed")
	dt.key(&h, .Tab, {.Shift})
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "Options")
	dt.key(&h, .Enter)
	testing.expect(t, s.pop, "opened by key")
	testing.expect_value(t, dt.focused(&h).label, "Inner")
	dt.key(&h, .Escape)
	testing.expect(t, !s.pop, "escape closes")
	testing.expect_value(t, dt.focused(&h).label, "Options")
}

@(test)
dialog_modal_trap_and_restore :: proc(t: ^testing.T) {
	s: O_App
	s.name = strings.builder_make()
	defer strings.builder_destroy(&s.name)
	h: dt.Harness
	dt.start(&h, o_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Open dialog")
	testing.expect(t, s.dlg, "open")
	d := dt.find(&h, .Dialog, "Edit profile")
	testing.expect(t, .Modal in d.states, "modal dialog")
	testing.expect_value(t, dt.focused(&h).label, "Display name")
	seen: [dynamic]string
	defer delete(seen)
	for _ in 0 ..< 4 {
		dt.key(&h, .Tab)
		append(&seen, dt.focused(&h).label)
	}
	testing.expect_value(t, seen[0], "Cancel")
	testing.expect_value(t, seen[1], "Save")
	testing.expect_value(t, seen[2], "Display name")
	testing.expect_value(t, seen[3], "Cancel")
	o := dt.find(&h, .Button, "Outside")
	dt.click(&h, dt.center(o))
	testing.expect_value(t, s.outside, 0)
	testing.expect(t, !s.dlg, "backdrop click closes")
	testing.expect_value(t, dt.focused(&h).label, "Open dialog")
	dt.key(&h, .Enter)
	testing.expect(t, s.dlg, "reopened")
	dt.type(&h, "Ada")
	dt.key(&h, .Escape)
	testing.expect(t, !s.dlg, "escape closes")
	testing.expect_value(t, dt.focused(&h).label, "Open dialog")
	testing.expect_value(t, strings.to_string(s.name), "Ada")
	dt.key(&h, .Enter)
	dt.click_on(&h, .Button, "Save")
	testing.expect_value(t, s.saved, 1)
	testing.expect(t, !s.dlg, "save closes")
}

@(test)
tooltip_delay_uses_wake :: proc(t: ^testing.T) {
	s: O_App
	h: dt.Harness
	dt.start(&h, o_app, &s)
	defer dt.stop(&h)
	dt.hover_on(&h, .Button, "Open dialog")
	testing.expect(t, !dt.has(&h, .Tooltip, "Opens a dialog"), "not yet")
	testing.expect(t, h.out.wake_at > h.time, "wake requested")
	dt.advance(&h, 0.6)
	testing.expect(t, dt.has(&h, .Tooltip, "Opens a dialog"), "shown after delay")
	tip := dt.find(&h, .Tooltip, "Opens a dialog")
	b := dt.find(&h, .Button, "Open dialog")
	testing.expect(t, tip.rect.y + tip.rect.h <= b.rect.y, "tooltip above")
	dt.move(&h, {700, 500})
	testing.expect(t, !dt.has(&h, .Tooltip, "Opens a dialog"), "hidden on leave")
	dt.key(&h, .Tab)
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "Open dialog")
	testing.expect(t, dt.has(&h, .Tooltip, "Opens a dialog"), "keyboard focus shows instantly")
	dt.key(&h, .Escape)
	testing.expect(t, !dt.has(&h, .Tooltip, "Opens a dialog"), "escape hides")
}

@(test)
overlays_fade_out_without_taking_input :: proc(t: ^testing.T) {
	s: O_App
	h: dt.Harness
	dt.start(&h, o_app, &s)
	defer dt.stop(&h)
	h.ui.theme.motion = 0.15
	dt.click_on(&h, .Button, "Options")
	dt.advance(&h, 0.3)
	inner := dt.center(dt.find(&h, .Button, "Inner"))
	testing.expect_value(t, dt.focused(&h).label, "Inner")
	dt.key(&h, .Escape)
	testing.expect(t, !s.pop)
	testing.expect_value(t, dt.focused(&h).label, "Options")
	testing.expect(t, h.out.wake_at > 0, "keeps animating while it fades")
	testing.expect(t, !dt.has(&h, .Button, "Inner"), "closing popover is hidden from accessibility")
	hidden := 0
	for c in h.out.commands {
		if c.kind == .Text && c.text == "Popover body" do hidden += 1
	}
	testing.expect_value(t, hidden, 1)
	outside := s.outside
	dt.move(&h, inner)
	dt.press(&h, inner)
	dt.release(&h, inner)
	testing.expect(t, !s.pop)
	testing.expect_value(t, s.outside, outside + 1)
	dt.advance(&h, 0.3)
	for c in h.out.commands {
		testing.expect(t, !(c.kind == .Text && c.text == "Popover body"), "gone after the fade")
	}
}
