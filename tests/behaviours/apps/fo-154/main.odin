package fo154

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	page_name:    strings.Builder,
	profile:      strings.Builder,
	scope_width:  strings.Builder,
	second:       strings.Builder,
	long:         [14]strings.Builder,
	zoom:         f32,
	level:        f32,
	trigger:      bool,
	trigger_id:   dui.Id,
	row_open:     bool,
	pop_open:     bool,
	sibling_open: bool,
	outer_open:   bool,
	inner_open:   bool,
	dlg_pop_open: bool,
	dlg_open:     bool,
	second_open:  bool,
	alert_open:   bool,
	long_open:    bool,
	under_count:  int,
	toasts:       int,
	undos:        int,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	page_id := dui.id(ui, "page-name")

	if dui.shortcut(ui, {dui.primary_mod(ui)}, .T) {
		state.toasts += 1
		dui.toast(ui, "Page archived", {action = "Undo"})
	}

	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.button(ui, "Edge tip")
		dui.tooltip(ui, "Edge tip help")

		dui.heading(ui, "Overlays")
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.field(
				ui,
				&state.page_name,
				{id = page_id, label = "Page name", width = dui.fixed(200)},
			)
			dui.slider(
				ui,
				&state.level,
				{min = 0, max = 100, step = 1, label = "Level", width = dui.fixed(200)},
			)
		}

		if dui.row(ui, {gap = 16, align = .Start}) {
			if dui.column(ui, {gap = 8}) {
				if state.trigger {
					if dui.button(ui, "Open popover").clicked {
						state.pop_open = !state.pop_open
					}
					state.trigger_id = ui.last_id
				}
				if dui.popover(
					ui,
					&state.pop_open,
					{label = "Dimensions", width = dui.fixed(260), anchor = state.trigger_id},
				) {
					dui.text(ui, "Dimensions", {weight = .Bold})
					dui.field(ui, &state.scope_width, {label = "Width", width = dui.grow()})
					dui.slider(
						ui,
						&state.zoom,
						{min = 0, max = 100, step = 1, label = "Zoom", width = dui.grow()},
					)
					if dui.button(ui, "Apply", {variant = .Primary}).clicked {
						state.pop_open = false
					}
				}
				if dui.button(ui, "Under").clicked {
					state.under_count += 1
				}
				dui.text(ui, fmt.tprintf("Under clicks: %d", state.under_count))
			}

			if dui.column(ui, {gap = 8}) {
				if dui.button(ui, "Open sibling").clicked {
					state.sibling_open = !state.sibling_open
				}
				if dui.popover(
					ui,
					&state.sibling_open,
					{label = "Sibling", width = dui.fixed(200)},
				) {
					dui.button(ui, "Sibling apply")
				}
			}

			if dui.column(ui, {gap = 8}) {
				if dui.button(ui, "Open outer").clicked {
					state.outer_open = !state.outer_open
				}
				if dui.popover(ui, &state.outer_open, {label = "Outer", width = dui.fixed(220)}) {
					if dui.button(ui, "Open inner").clicked {
						state.inner_open = !state.inner_open
					}
					if dui.popover(
						ui,
						&state.inner_open,
						{label = "Inner", width = dui.fixed(200)},
					) {
						dui.button(ui, "Inner apply")
					}
				}
			}
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Edit profile", {variant = .Primary}).clicked {
				state.dlg_open = true
			}
			dui.tooltip(ui, "Opens a modal dialog")

			if dui.button(ui, "Delete account", {variant = .Danger}).clicked {
				state.alert_open = true
			}
			dui.tooltip(ui, "Opens a confirmation")

			if dui.button(ui, "Long form").clicked {
				state.long_open = true
			}

			if dui.button(ui, "Hide trigger").clicked {
				state.trigger = !state.trigger
			}

			if dui.button(ui, "Show toast").clicked {
				state.toasts += 1
				dui.toast(ui, "Page archived", {action = "Undo"})
			}
			dui.text(ui, fmt.tprintf("Undo runs: %d", state.undos))

			dui.button(ui, "Locked", {disabled = true})
			dui.tooltip(ui, "Needs a plan")

			actions := dui.menu_button(ui, "Actions")
			dui.tooltip(ui, "More options")
			if dui.menu(ui, actions) {
				dui.menu_item(ui, "Rename")
				dui.menu_item(ui, "Duplicate")
				dui.menu_separator(ui)
				dui.menu_item(ui, "Archive")
			}
		}

		if dui.scroll(
			ui,
			dui.Box {
				width = dui.grow(),
				height = dui.fixed(140),
				padding = dui.all(8),
				gap = 2,
				radius = 8,
				border_width = 1,
				role = .Scroll_Area,
				label = "List",
			},
			keys = .Click,
		) {
			for i in 0 ..< 40 {
				dui.scope(ui, i)
				if i == 3 {
					if dui.button(ui, "Row tip", {size = .Small}).clicked {
						state.row_open = !state.row_open
					}
					dui.tooltip(ui, "Row tip help")
					if dui.popover(
						ui,
						&state.row_open,
						{label = "Row details", width = dui.fixed(200)},
					) {
						dui.text(ui, "Details")
					}
				} else {
					dui.text(ui, fmt.tprintf("Row %d", i))
				}
			}
		}
	}

	if dui.dialog(
		ui,
		&state.dlg_open,
		{title = "Edit profile", description = "Make changes to your profile here."},
	) {
		if dui.shortcut(ui, {dui.primary_mod(ui)}, .T) {
			state.toasts += 1
			dui.toast(ui, "Page archived", {action = "Undo"})
		}
		dui.field(ui, &state.profile, {label = "Profile name", width = dui.grow()})
		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Dialog popover").clicked {
				state.dlg_pop_open = !state.dlg_pop_open
			}
			if dui.popover(
				ui,
				&state.dlg_pop_open,
				{label = "Dialog scope", width = dui.fixed(220)},
			) {
				dui.field(ui, &state.scope_width, {label = "Scope width", width = dui.grow()})
				dui.button(ui, "Scope apply")
			}
			if dui.button(ui, "Open second").clicked {
				state.second_open = true
			}
			if dui.button(ui, "Focus page").clicked {
				dui.focus(ui, page_id)
			}
			if dui.button(ui, "Done", {variant = .Primary}).clicked {
				state.dlg_open = false
				strings.builder_reset(&state.profile)
			}
		}
	}
	if !state.dlg_open && strings.builder_len(state.profile) > 0 {
		state.dlg_open = true
	}

	if dui.dialog(ui, &state.second_open, {title = "Second"}) {
		dui.field(ui, &state.second, {label = "Second field", width = dui.grow()})
		if dui.button(ui, "Second done", {variant = .Primary}).clicked {
			state.second_open = false
		}
	}

	if dui.dialog(ui, &state.long_open, {title = "Long form"}) {
		for i in 0 ..< len(state.long) {
			dui.scope(ui, i)
			dui.field(
				ui,
				&state.long[i],
				{label = fmt.tprintf("Long %d", i + 1), width = dui.grow()},
			)
		}
	}

	if dui.dialog(
		ui,
		&state.alert_open,
		{
			title = "Are you absolutely sure?",
			description = "This action cannot be undone.",
			alert = true,
			no_close = true,
			width = 400,
		},
	) {
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Cancel").clicked {
				state.alert_open = false
			}
			if dui.button(ui, "Confirm delete", {variant = .Danger}).clicked {
				state.alert_open = false
			}
		}
	}

	if _, acted := dui.toasts(ui); acted {
		state.undos += 1
	}
}

main :: proc() {
	state: State
	state.trigger = true
	state.zoom = 50
	dui.run({title = "Overlays tests", size = {900, 720}}, app, &state)
}
