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

	harness.ui.theme.motion = 1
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

Palette_App :: struct {
	open:   bool,
	query:  strings.Builder,
	direct: bool,
}

palette_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Palette_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.button(ui, "Background")
		if !state.direct && doui.shortcut(ui, {.Cmd}, .K) {
			state.open = true
		}
		if doui.dialog(ui, &state.open, {title = "Palette"}) {
			doui.field(ui, &state.query, {label = "Search", autofocus = true})
		}
		if state.direct && doui.shortcut(ui, {.Cmd}, .K) {
			state.open = true
		}
	}
}

@(test)
typing_right_after_focus_change_reaches_field :: proc(t: ^testing.T) {
	for direct in ([]bool{false, true}) {
		state := Palette_App {
			direct = direct,
		}
		defer strings.builder_destroy(&state.query)
		harness: dt.Harness
		dt.start(&harness, palette_app, &state)
		defer dt.stop(&harness)

		dt.tick(&harness)
		doui.input_key(&harness.ui, .K, {.Cmd})
		doui.input_text(&harness.ui, "fid")
		dt.frame(&harness)
		dt.frame(&harness)
		dt.frame(&harness)

		testing.expect(t, state.open, "palette opened")
		testing.expectf(
			t,
			strings.to_string(state.query) == "fid",
			"direct=%v query=%q",
			direct,
			strings.to_string(state.query),
		)
		testing.expect_value(t, dt.focused(&harness).label, "Search")
	}
}

@(test)
consumed_shortcut_is_not_redelivered :: proc(t: ^testing.T) {
	state: Palette_App
	defer strings.builder_destroy(&state.query)
	harness: dt.Harness
	dt.start(&harness, palette_app, &state)
	defer dt.stop(&harness)

	dt.tick(&harness)
	doui.input_key(&harness.ui, .K, {.Cmd})
	doui.input_text(&harness.ui, "a")
	doui.input_key(&harness.ui, .Backspace, {})
	doui.input_text(&harness.ui, "b")
	dt.frame(&harness)
	dt.frame(&harness)

	testing.expect_value(t, strings.to_string(state.query), "b")
	testing.expect(t, len(harness.ui.pending) == 0, "nothing left pending")
}

@(test)
typing_after_a11y_focus_reaches_field :: proc(t: ^testing.T) {
	state: O_App
	defer strings.builder_destroy(&state.name)
	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Open dialog")
	for _ in 0 ..< 4 {
		if dt.focused(&harness).label == "Cancel" {
			break
		}
		dt.key(&harness, .Tab)
	}
	testing.expect_value(t, dt.focused(&harness).label, "Cancel")
	field := dt.find(&harness, .Text_Field, "Display name")

	dt.tick(&harness)
	doui.input_a11y(&harness.ui, field.id, .Focus)
	doui.input_text(&harness.ui, "ada")
	dt.frame(&harness)

	testing.expect_value(t, strings.to_string(state.name), "ada")
}

Float_App :: struct {
	open:         bool,
	popover:      bool,
	canvas:       doui.Id,
	canvas_downs: int,
	escapes:      int,
	undos:        int,
	inside:       int,
}

float_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Float_App)(data)
	if doui.row(ui, {padding = doui.all(10), gap = 10}) {
		canvas := doui.region(
			ui,
			{width = doui.fixed(300), height = doui.fixed(300), focusable = true, label = "Canvas"},
		)
		state.canvas = canvas.id
		if canvas.went_down[.Left] {
			state.canvas_downs += 1
		}
		if state.open {
			panel := doui.Box {
				width   = doui.fixed(120),
				height  = doui.fixed(100),
				padding = doui.all(8),
				fill    = doui.rgb(0xffffff),
				label   = "Picker",
			}
			if doui.layer(ui, {anchor = {mode = .Point, rect = {50, 50, 0, 0}}, keep_focus = true, box = panel}) {
				if doui.button(ui, "Inside").clicked {
					state.inside += 1
				}
			}
		}
		_ = doui.button(ui, "After")
		_ = doui.button(ui, "Pick")
		if doui.popover(ui, &state.popover, {label = "Swatches", side = .Left, keep_focus = true}) {
			doui.text(ui, "Swatch grid")
		}
	}
	if doui.key_pressed(ui, .Escape) {
		state.escapes += 1
	}
	if doui.key_pressed(ui, .Z, {.Cmd}) {
		state.undos += 1
	}
}

@(test)
keep_focus_layer_leaves_keys_to_app :: proc(t: ^testing.T) {
	state: Float_App
	h: dt.Harness
	dt.start(&h, float_app, &state)
	defer dt.stop(&h)

	dt.click(&h, {100, 250})
	testing.expect_value(t, h.ui.focus, state.canvas)
	testing.expect_value(t, state.canvas_downs, 1)

	state.open = true
	dt.frame(&h)
	dt.frame(&h)
	testing.expect_value(t, h.ui.focus, state.canvas)

	dt.click(&h, {150, 140})
	testing.expect_value(t, state.canvas_downs, 1)
	testing.expect_value(t, h.ui.focus, state.canvas)

	dt.key(&h, .Escape)
	dt.key(&h, .Z, {.Cmd})
	testing.expect_value(t, state.escapes, 1)
	testing.expect_value(t, state.undos, 1)
	testing.expect(t, state.open, "the app decides when the layer closes")

	dt.click_on(&h, .Button, "Inside")
	testing.expect_value(t, state.inside, 1)
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "After")
}

@(test)
keep_focus_popover_leaves_escape_to_app :: proc(t: ^testing.T) {
	state: Float_App
	h: dt.Harness
	dt.start(&h, float_app, &state)
	defer dt.stop(&h)

	dt.click(&h, {100, 250})
	state.popover = true
	dt.frame(&h)
	dt.frame(&h)
	testing.expect(t, dt.has(&h, .Popover, "Swatches"), "popover open")
	testing.expect_value(t, h.ui.focus, state.canvas)

	dt.key(&h, .Escape)
	testing.expect_value(t, state.escapes, 1)
	testing.expect(t, state.popover, "Escape is left to the app")
	testing.expect_value(t, h.ui.focus, state.canvas)
}

Takes_App :: struct {
	kept:   bool,
	modal:  bool,
	kept_x: doui.Id,
}

takes_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Takes_App)(data)
	if doui.column(ui, {padding = doui.all(10), width = doui.fixed(120)}) {
		_ = doui.button(ui, "Plain")
	}
	if state.kept {
		panel := doui.Box {
			width  = doui.fixed(100),
			height = doui.fixed(80),
			fill   = doui.rgb(0xffffff),
		}
		if doui.layer(ui, {anchor = {mode = .Point, rect = {300, 100, 0, 0}}, keep_focus = true, box = panel}) {
			_ = doui.button(ui, "Kept")
		}
	}
	if state.modal {
		panel := doui.Box {
			width  = doui.fixed(100),
			height = doui.fixed(80),
			fill   = doui.rgb(0xffffff),
		}
		if doui.layer(ui, {anchor = {mode = .Point, rect = {500, 100, 0, 0}}, box = panel}) {
			doui.text(ui, "Plain layer")
		}
	}
}

@(test)
layer_takes_keys_and_pointer :: proc(t: ^testing.T) {
	state: Takes_App
	h: dt.Harness
	dt.start(&h, takes_app, &state)
	defer dt.stop(&h)

	dt.move(&h, {700, 500})
	testing.expect(t, !doui.layer_takes_keys(&h.ui), "nothing open")
	testing.expect(t, !doui.layer_takes_pointer(&h.ui), "pointer over nothing")

	state.kept = true
	dt.frame(&h)
	dt.frame(&h)
	testing.expect_value(t, len(h.ui.open_layers), 1)
	testing.expect(t, h.ui.open_layers[0].keep_focus, "open layer records keep_focus")
	testing.expect(t, !doui.layer_takes_keys(&h.ui), "keep_focus layer leaves keys")
	testing.expect(t, !doui.layer_takes_pointer(&h.ui), "keep_focus layer leaves the pointer outside it")

	dt.move(&h, {320, 120})
	testing.expect(t, doui.layer_takes_pointer(&h.ui), "pointer over the layer")

	dt.click_on(&h, .Button, "Plain")
	testing.expect(t, doui.layer_takes_keys(&h.ui), "focused node takes keys")
	dt.click(&h, {700, 500})
	testing.expect(t, !doui.layer_takes_keys(&h.ui), "blurred")

	state.modal = true
	dt.frame(&h)
	dt.frame(&h)
	testing.expect(t, doui.layer_takes_keys(&h.ui), "plain layer takes keys")
	testing.expect(t, doui.layer_takes_pointer(&h.ui), "plain layer takes the pointer")
}

@(test)
keep_focus_layer_does_not_restore_focus :: proc(t: ^testing.T) {
	state: Takes_App
	h: dt.Harness
	dt.start(&h, takes_app, &state)
	defer dt.stop(&h)

	dt.click_on(&h, .Button, "Plain")
	state.kept = true
	dt.frame(&h)
	dt.frame(&h)
	dt.click(&h, {700, 500})
	testing.expect_value(t, h.ui.focus, doui.Id(0))
	state.kept = false
	dt.frame(&h)
	dt.frame(&h)
	testing.expect_value(t, h.ui.focus, doui.Id(0))
}
