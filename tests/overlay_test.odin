package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

O_App :: struct {
	popover_open: bool,
	dialog_open:  bool,
	saved:        int,
	outside:      int,
	name:         strings.Builder,
}

o_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^O_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		if dui.button(ui, "Options").clicked {
			state.popover_open = !state.popover_open
		}
		if dui.popover(ui, &state.popover_open, {label = "Options panel"}) {
			dui.text(ui, "Popover body")
			dui.button(ui, "Inner")
		}
		if dui.button(ui, "Open dialog").clicked {
			state.dialog_open = true
		}
		dui.tooltip(ui, "Opens a dialog")
		if dui.button(ui, "Outside").clicked {
			state.outside += 1
		}
		if dui.dialog(
			ui,
			&state.dialog_open,
			{title = "Edit profile", description = "Make changes"},
		) {
			dui.field(ui, &state.name, {label = "Display name"})
			if dui.row(ui, {gap = 8}) {
				if dui.button(ui, "Cancel").clicked {
					state.dialog_open = false
				}
				if dui.button(ui, "Save", {variant = .Primary}).clicked {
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

	outside_button := dt.find(&harness, .Button, "Outside")
	dt.click_on(&harness, .Button, "Open dialog")
	testing.expect(t, state.dialog_open, "open")

	dialog_node := dt.find(&harness, .Dialog, "Edit profile")
	testing.expect(t, !dt.has(&harness, .Button, "Outside"), "background hidden from AT")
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

	testing.expect(t, !dt.has(&harness, .Button, "Outside"), "background hidden from a11y")
	dt.click(&harness, dt.center(outside_button))
	testing.expect_value(t, state.outside, 0)
	testing.expect(t, state.dialog_open, "a backdrop click keeps the dialog, as a sheet")
	dt.key(&harness, .Escape)
	testing.expect(t, !state.dialog_open, "escape closes")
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
	testing.expect(t, !tooltip_shown(&harness), "not yet")
	testing.expect(t, harness.out.wake_at > harness.time, "wake requested")

	dt.advance(&harness, 0.6)
	testing.expect(t, tooltip_shown(&harness), "shown after delay")

	tip, _ := dt.drawn(&harness, .Tooltip, "Opens a dialog")
	trigger := dt.find(&harness, .Button, "Open dialog")
	testing.expect(t, tip.y + tip.h <= trigger.rect.y, "tooltip above")
	testing.expect_value(t, trigger.description, "Opens a dialog")
	tip_idx := -1
	for node, node_idx in harness.out.a11y {
		if node.role == .Tooltip && node.label == "Opens a dialog" {
			tip_idx = node_idx
		}
	}
	testing.expect(
		t,
		tip_idx >= 0 && dui.a11y_left_out(harness.out.a11y, tip_idx),
		"AT reads it as the description, not a node",
	)

	dt.move(&harness, {700, 500})
	testing.expect(t, !tooltip_shown(&harness), "hidden on leave")

	dt.key(&harness, .Tab)
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Open dialog")
	testing.expect(t, tooltip_shown(&harness), "keyboard focus shows instantly")

	dt.key(&harness, .Escape)
	testing.expect(t, !tooltip_shown(&harness), "escape hides")
}

@(test)
overlays_fade_out_without_taking_input :: proc(t: ^testing.T) {
	state: O_App
	harness: dt.Harness
	dt.start(&harness, o_app, &state)
	defer dt.stop(&harness)

	harness.ui.styles.motion = 1
	dt.click_on(&harness, .Button, "Options")
	dt.advance(&harness, 0.3)
	inner := dt.center(dt.find(&harness, .Button, "Inner"))
	testing.expect_value(t, dt.focused(&harness).label, "Inner")

	dt.key(&harness, .Escape)
	testing.expect(t, !state.popover_open)
	testing.expect_value(t, dt.focused(&harness).label, "Options")
	testing.expect(t, harness.out.wake_at > 0, "keeps animating while it fades")
	testing.expect(
		t,
		!dt.has(&harness, .Button, "Inner"),
		"closing popover is hidden from accessibility",
	)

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
		testing.expect(
			t,
			!(command.kind == .Text && command.text == "Popover body"),
			"gone after the fade",
		)
	}
}

Palette_App :: struct {
	open:   bool,
	query:  strings.Builder,
	direct: bool,
}

palette_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Palette_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.button(ui, "Background")
		if !state.direct && dui.shortcut(ui, {.Cmd}, .K) {
			state.open = true
		}
		if dui.dialog(ui, &state.open, {title = "Palette"}) {
			dui.field(ui, &state.query, {label = "Search", autofocus = true})
		}
		if state.direct && dui.shortcut(ui, {.Cmd}, .K) {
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
		dui.input_key(&harness.ui, .K, {.Cmd})
		dui.input_text(&harness.ui, "fid")
		dt.frame(&harness)
		dt.frame(&harness)
		dt.frame(&harness)

		testing.expect(t, state.open, "palette opened")
		query := strings.to_string(state.query)
		testing.expectf(t, query == "fid", "direct=%v query=%q", direct, query)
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
	dui.input_key(&harness.ui, .K, {.Cmd})
	dui.input_text(&harness.ui, "a")
	dui.input_key(&harness.ui, .Backspace, {})
	dui.input_text(&harness.ui, "b")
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
		if dt.focused(&harness).label == "Cancel" do break

		dt.key(&harness, .Tab)
	}
	testing.expect_value(t, dt.focused(&harness).label, "Cancel")
	field := dt.find(&harness, .Text_Field, "Display name")

	dt.tick(&harness)
	dui.input_a11y(&harness.ui, field.id, .Focus)
	dui.input_text(&harness.ui, "ada")
	dt.frame(&harness)

	testing.expect_value(t, strings.to_string(state.name), "ada")
}

Float_App :: struct {
	open:         bool,
	popover:      bool,
	canvas:       dui.Id,
	canvas_downs: int,
	escapes:      int,
	undos:        int,
	inside:       int,
}

float_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Float_App)(data)
	if dui.row(ui, {padding = dui.all(10), gap = 10}) {
		canvas := dui.region(
			ui,
			{width = dui.fixed(300), height = dui.fixed(300), focusable = true, label = "Canvas"},
		)
		state.canvas = canvas.id
		if canvas.went_down[.Left] {
			state.canvas_downs += 1
		}
		if state.open {
			panel := dui.Box {
				width   = dui.fixed(120),
				height  = dui.fixed(100),
				padding = dui.all(8),
				fill    = dui.rgb(0xffffff),
				label   = "Picker",
			}
			if dui.layer(
				ui,
				{anchor = {mode = .Point, rect = {50, 50, 0, 0}}, keep_focus = true, box = panel},
			) {
				if dui.button(ui, "Inside").clicked {
					state.inside += 1
				}
			}
		}
		_ = dui.button(ui, "After")
		_ = dui.button(ui, "Pick")
		if dui.popover(ui, &state.popover, {label = "Swatches", side = .Left, keep_focus = true}) {
			dui.text(ui, "Swatch grid")
		}
	}
	if dui.key_pressed(ui, .Escape) {
		state.escapes += 1
	}
	if dui.key_pressed(ui, .Z, {.Cmd}) {
		state.undos += 1
	}
}

@(test)
keep_focus_layer_leaves_keys_to_app :: proc(t: ^testing.T) {
	state: Float_App
	harness: dt.Harness
	dt.start(&harness, float_app, &state)
	defer dt.stop(&harness)

	dt.click(&harness, {100, 250})
	testing.expect_value(t, harness.ui.focus, state.canvas)
	testing.expect_value(t, state.canvas_downs, 1)

	state.open = true
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect_value(t, harness.ui.focus, state.canvas)

	dt.click(&harness, {150, 140})
	testing.expect_value(t, state.canvas_downs, 1)
	testing.expect_value(t, harness.ui.focus, state.canvas)

	dt.key(&harness, .Escape)
	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, state.escapes, 1)
	testing.expect_value(t, state.undos, 1)
	testing.expect(t, state.open, "the app decides when the layer closes")

	dt.click_on(&harness, .Button, "Inside")
	testing.expect_value(t, state.inside, 1)
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "After")
}

@(test)
keep_focus_popover_leaves_escape_to_app :: proc(t: ^testing.T) {
	state: Float_App
	harness: dt.Harness
	dt.start(&harness, float_app, &state)
	defer dt.stop(&harness)

	dt.click(&harness, {100, 250})
	state.popover = true
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect(t, dt.has(&harness, .Popover, "Swatches"), "popover open")
	testing.expect_value(t, harness.ui.focus, state.canvas)

	dt.key(&harness, .Escape)
	testing.expect_value(t, state.escapes, 1)
	testing.expect(t, state.popover, "Escape is left to the app")
	testing.expect_value(t, harness.ui.focus, state.canvas)
}

Takes_App :: struct {
	kept:   bool,
	modal:  bool,
	kept_x: dui.Id,
}

takes_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Takes_App)(data)
	if dui.column(ui, {padding = dui.all(10), width = dui.fixed(120)}) {
		_ = dui.button(ui, "Plain")
	}
	if state.kept {
		panel := dui.Box {
			width  = dui.fixed(100),
			height = dui.fixed(80),
			fill   = dui.rgb(0xffffff),
		}
		if dui.layer(
			ui,
			{anchor = {mode = .Point, rect = {300, 100, 0, 0}}, keep_focus = true, box = panel},
		) {
			_ = dui.button(ui, "Kept")
		}
	}
	if state.modal {
		panel := dui.Box {
			width  = dui.fixed(100),
			height = dui.fixed(80),
			fill   = dui.rgb(0xffffff),
		}
		if dui.layer(ui, {anchor = {mode = .Point, rect = {500, 100, 0, 0}}, box = panel}) {
			dui.text(ui, "Plain layer")
		}
	}
}

@(test)
layer_takes_keys_and_pointer :: proc(t: ^testing.T) {
	state: Takes_App
	harness: dt.Harness
	dt.start(&harness, takes_app, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {700, 500})
	testing.expect(t, !dui.layer_takes_keys(&harness.ui), "nothing open")
	testing.expect(t, !dui.layer_takes_pointer(&harness.ui), "pointer over nothing")

	state.kept = true
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect_value(t, len(harness.ui.open_layers), 1)
	testing.expect(t, harness.ui.open_layers[0].keep_focus, "open layer records keep_focus")
	testing.expect(t, !dui.layer_takes_keys(&harness.ui), "keep_focus layer leaves keys")
	testing.expect(
		t,
		!dui.layer_takes_pointer(&harness.ui),
		"keep_focus layer leaves the pointer outside it",
	)

	dt.move(&harness, {320, 120})
	testing.expect(t, dui.layer_takes_pointer(&harness.ui), "pointer over the layer")

	dt.a11y(&harness, dt.find(&harness, .Button, "Plain").id, .Focus)
	testing.expect(t, dui.layer_takes_keys(&harness.ui), "focused node takes keys")
	dt.click(&harness, {700, 500})
	testing.expect(t, !dui.layer_takes_keys(&harness.ui), "blurred")

	state.modal = true
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect(t, dui.layer_takes_keys(&harness.ui), "plain layer takes keys")
	testing.expect(t, dui.layer_takes_pointer(&harness.ui), "plain layer takes the pointer")
}

@(test)
keep_focus_layer_does_not_restore_focus :: proc(t: ^testing.T) {
	state: Takes_App
	harness: dt.Harness
	dt.start(&harness, takes_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Plain")
	state.kept = true
	dt.frame(&harness)
	dt.frame(&harness)
	dt.click(&harness, {700, 500})
	testing.expect_value(t, harness.ui.focus, dui.Id(0))
	state.kept = false
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect_value(t, harness.ui.focus, dui.Id(0))
}

tooltip_shown :: proc(harness: ^dt.Harness) -> bool {
	_, shown := dt.drawn(harness, .Tooltip, "Opens a dialog")
	return shown
}

// A dialog hides the window from a screen reader, but not a toast shown over it.
@(test)
toast_over_a_dialog_is_read :: proc(t: ^testing.T) {
	State :: struct {
		open:  bool,
		saved: bool,
	}
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^State)(data)
		dui.text(ui, "Behind")
		if dui.dialog(ui, &state.open, {title = "Settings"}) {
			if dui.button(ui, "Save").clicked && !state.saved {
				state.saved = true
				dui.toast(ui, "All saved")
			}
		}
		dui.toasts(ui)
	}

	state := State {
		open = true,
	}
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Save")
	dt.frame(&harness)

	testing.expect(t, state.saved)
	testing.expect(t, dt.has(&harness, .Status, "All saved"), "the toast is read out")
	testing.expect(t, dt.has(&harness, .Button, "Save"), "and so is the dialog")
	testing.expect(t, !dt.has(&harness, .Static_Text, "Behind"), "what is behind it isn't")
}
