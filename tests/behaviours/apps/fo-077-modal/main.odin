package fo_077_modal

import "core:fmt"
import "core:strings"
import "libs:dui"

COLOURS := [3]string{"Red", "Green", "Blue"}

State :: struct {
	status:                                        string,
	query, notes, colour_query:                    strings.Builder,
	colour:                                        int,
	form_open, empty_open, outer_open, inner_open: bool,
	unsaved_open, item_open, tip_open:             bool,
	inner_removed, item_removed:                   bool,
	other, cmd_k:                                  int,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .K) {
		state.cmd_k += 1
	}

	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.text(ui, state.status)
		dui.text(ui, fmt.tprintf("Other: %d", state.other))
		dui.text(ui, fmt.tprintf("Cmd k: %d", state.cmd_k))

		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Other").clicked {
				state.other += 1
			}
			dui.tooltip(ui, "Other tip")

			if !state.item_removed && dui.button(ui, "Open item").clicked do state.item_open = true
			if dui.button(ui, "Open form").clicked do state.form_open = true
			if dui.button(ui, "Open empty").clicked do state.empty_open = true
			if dui.button(ui, "Open outer").clicked do state.outer_open = true
			if dui.button(ui, "Open unsaved").clicked do state.unsaved_open = true
			if dui.button(ui, "Open tip").clicked do state.tip_open = !state.tip_open

			if dui.popover(ui, &state.tip_open, {label = "Tip", width = dui.fixed(200)}) {
				dui.button(ui, "Ok")
			}
		}
	}

	if dui.dialog(ui, &state.form_open, {title = "Form"}) {
		dui.field(ui, &state.query, {label = "Query", revert_on_escape = true, width = dui.grow()})
		dui.text_area(ui, &state.notes, {label = "Notes", rows = 3, width = dui.grow()})
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Cancel").clicked {
				state.form_open = false
				state.status = "Cancelled"
			}
			if dui.button(ui, "Save", {variant = .Primary, disabled = len(state.query.buf) == 0}).clicked {
				state.form_open = false
				state.status = "Saved"
			}
		}
	}

	if dui.dialog(ui, &state.empty_open, {title = "Empty", no_close = true}) {
		dui.text(ui, "Nothing to do here.")
	}

	if dui.dialog(ui, &state.outer_open, {title = "Outer"}) {
		dui.combobox(
			ui,
			&state.colour_query,
			&state.colour,
			COLOURS[:],
			{label = "Colour", width = dui.fixed(200)},
		)
		if !state.inner_removed && dui.button(ui, "Open inner").clicked {
			state.inner_open = true
		}
		if dui.dialog(ui, &state.inner_open, {title = "Inner"}) {
			dui.text(ui, "Inner content")
			if dui.button(ui, "Remove opener").clicked {
				state.inner_open = false
				state.inner_removed = true
			}
		}
	}

	if dui.dialog(
		ui,
		&state.unsaved_open,
		{
			title = "Unsaved changes",
			description = "Your edits are lost.",
			alert = true,
			no_close = true,
			width = 400,
		},
	) {
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Discard").clicked {
				state.unsaved_open = false
				state.status = "Discarded"
			}
			if dui.button(ui, "Keep editing").clicked {
				state.unsaved_open = false
				state.status = "Kept editing"
			}
		}
	}

	if dui.dialog(
		ui,
		&state.item_open,
		{
			title = "Remove item?",
			description = "This cannot be undone.",
			alert = true,
			no_close = true,
			width = 400,
		},
	) {
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Keep").clicked {
				state.item_open = false
			}
			if dui.button(ui, "Remove", {variant = .Danger}).clicked {
				state.item_open = false
				state.item_removed = true
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "fo-077-modal", size = {900, 700}}, app, &state)
}
