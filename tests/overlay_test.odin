package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

O_App :: struct {
	popover_open: bool,
	dialog_open:  bool,
	saved:        int,
	outside:      int,
	name:         strings.Builder,
}

o_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^O_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		if doui.button(ui, "Options").clicked {
			state.popover_open = !state.popover_open
		}
		if doui.popover(ui, &state.popover_open, {label = "Options panel"}) {
			doui.text(ui, "Popover body")
			doui.button(ui, "Inner")
		}
		if doui.button(ui, "Open dialog").clicked {
			state.dialog_open = true
		}
		doui.tooltip(ui, "Opens a dialog")
		if doui.button(ui, "Outside").clicked {
			state.outside += 1
		}
		if doui.dialog(ui, &state.dialog_open, {title = "Edit profile", description = "Make changes"}) {
			doui.field(ui, &state.name, {label = "Display name"})
			if doui.row(ui, {gap = 8}) {
				if doui.button(ui, "Cancel").clicked {
					state.dialog_open = false
				}
				if doui.button(ui, "Save", {variant = .Primary}).clicked {
					state.saved += 1
					state.dialog_open = false
				}
			}
		}
	}
}

@(test)
popover_open_dismiss_restore :: proc(t: ^testing.T) {
	state: O_App
	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Options")
	testing.expect(t, state.popover_open, "open")

	popover := dt.find(&harness, .Popover, "Options panel")
	trigger := dt.find(&harness, .Button, "Options")
	testing.expect(t, popover.rect.y >= trigger.rect.y + trigger.rect.h, "popover below trigger")

	dt.click(&harness, {popover.rect.x + 4, popover.rect.y + 4})
	testing.expect(t, state.popover_open, "click inside keeps open")

	dt.click(&harness, {700, 500})
	testing.expect(t, !state.popover_open, "click outside closes")

	dt.click_on(&harness, .Button, "Options")
	dt.click_on(&harness, .Button, "Options")
	testing.expect(t, !state.popover_open, "trigger toggles closed")

	dt.key(&harness, .Tab, {.Shift})
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Options")

	dt.key(&harness, .Enter)
	testing.expect(t, state.popover_open, "opened by key")
	testing.expect_value(t, dt.focused(&harness).label, "Inner")

	dt.key(&harness, .Escape)
	testing.expect(t, !state.popover_open, "escape closes")
	testing.expect_value(t, dt.focused(&harness).label, "Options")
}

@(test)
dialog_modal_trap_and_restore :: proc(t: ^testing.T) {
	state: O_App
	state.name = strings.builder_make()
	defer strings.builder_destroy(&state.name)

	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Open dialog")
	testing.expect(t, state.dialog_open, "open")

	dialog_node := dt.find(&harness, .Dialog, "Edit profile")
	testing.expect(t, .Modal in dialog_node.states, "modal dialog")
	testing.expect_value(t, dt.focused(&harness).label, "Display name")

	seen: [dynamic]string
	defer delete(seen)

	for _ in 0 ..< 4 {
		dt.key(&harness, .Tab)
		append(&seen, dt.focused(&harness).label)
	}
	testing.expect_value(t, seen[0], "Cancel")
	testing.expect_value(t, seen[1], "Save")
	testing.expect_value(t, seen[2], "Display name")
	testing.expect_value(t, seen[3], "Cancel")

	outside_button := dt.find(&harness, .Button, "Outside")
	dt.click(&harness, dt.center(outside_button))
	testing.expect_value(t, state.outside, 0)
	testing.expect(t, !state.dialog_open, "backdrop click closes")
	testing.expect_value(t, dt.focused(&harness).label, "Open dialog")

	dt.key(&harness, .Enter)
	testing.expect(t, state.dialog_open, "reopened")

	dt.type(&harness, "Ada")
	dt.key(&harness, .Escape)
	testing.expect(t, !state.dialog_open, "escape closes")
	testing.expect_value(t, dt.focused(&harness).label, "Open dialog")
	testing.expect_value(t, strings.to_string(state.name), "Ada")

	dt.key(&harness, .Enter)
	dt.click_on(&harness, .Button, "Save")
	testing.expect_value(t, state.saved, 1)
	testing.expect(t, !state.dialog_open, "save closes")
}

@(test)
tooltip_delay_uses_wake :: proc(t: ^testing.T) {
	state: O_App
	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	dt.hover_on(&harness, .Button, "Open dialog")
	testing.expect(t, !dt.has(&harness, .Tooltip, "Opens a dialog"), "not yet")
	testing.expect(t, harness.out.wake_at > harness.time, "wake requested")

	dt.advance(&harness, 0.6)
	testing.expect(t, dt.has(&harness, .Tooltip, "Opens a dialog"), "shown after delay")

	tip := dt.find(&harness, .Tooltip, "Opens a dialog")
	trigger := dt.find(&harness, .Button, "Open dialog")
	testing.expect(t, tip.rect.y + tip.rect.h <= trigger.rect.y, "tooltip above")

	dt.move(&harness, {700, 500})
	testing.expect(t, !dt.has(&harness, .Tooltip, "Opens a dialog"), "hidden on leave")

	dt.key(&harness, .Tab)
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Open dialog")
	testing.expect(t, dt.has(&harness, .Tooltip, "Opens a dialog"), "keyboard focus shows instantly")

	dt.key(&harness, .Escape)
	testing.expect(t, !dt.has(&harness, .Tooltip, "Opens a dialog"), "escape hides")
}

@(test)
overlays_fade_out_without_taking_input :: proc(t: ^testing.T) {
	state: O_App
	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	harness.ui.theme.motion = 0.15
	dt.click_on(&harness, .Button, "Options")
	dt.advance(&harness, 0.3)
	inner := dt.center(dt.find(&harness, .Button, "Inner"))
	testing.expect_value(t, dt.focused(&harness).label, "Inner")

	dt.key(&harness, .Escape)
	testing.expect(t, !state.popover_open)
	testing.expect_value(t, dt.focused(&harness).label, "Options")
	testing.expect(t, harness.out.wake_at > 0, "keeps animating while it fades")
	testing.expect(t, !dt.has(&harness, .Button, "Inner"), "closing popover is hidden from accessibility")

	hidden := 0
	for command in harness.out.commands {
		if command.kind == .Text && command.text == "Popover body" {
			hidden += 1
		}
	}
	testing.expect_value(t, hidden, 1)

	outside := state.outside
	dt.move(&harness, inner)
	dt.press(&harness, inner)
	dt.release(&harness, inner)
	testing.expect(t, !state.popover_open)
	testing.expect_value(t, state.outside, outside + 1)

	dt.advance(&harness, 0.3)
	for command in harness.out.commands {
		testing.expect(t, !(command.kind == .Text && command.text == "Popover body"), "gone after the fade")
	}
}
