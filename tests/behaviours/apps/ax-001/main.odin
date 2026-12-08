package ax001

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	count:  int,
	hits:   int,
	dim:    int,
	agree:  bool,
	all:    bool,
	bold:   bool,
	error:  bool,
	bad:    bool,
	email:  strings.Builder,
	code:   strings.Builder,
	locked: strings.Builder,
	search: strings.Builder,
	files:  dui.Table_State,
}

FILE_COLUMNS := [?]dui.Column {
	{label = "Name", width = 120, sortable = true},
	{label = "Size", width = 80, sortable = true},
}
FILE_KEYS := [?]u64{1, 2}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow()}) {
		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, fmt.tprintf("Count %d", state.count)).clicked {
				state.count += 1
			}
			if dui.button(ui, "Bold", {pressed = state.bold}).clicked {
				state.bold = !state.bold
			}
			dui.button(ui, "Économiser")
			if dui.box(
				ui,
				{role = .Button, clickable = true, focusable = true, dir = .Row, gap = 4},
			) {
				dui.text(ui, "Save")
				dui.text(ui, "draft")
			}
			if dui.box(
				ui,
				{role = .Button, clickable = true, focusable = true, dir = .Row, gap = 4},
			) {
				dui.text(ui, "Go")
				if dui.box(ui, {hidden = true}) {
					dui.text(ui, "Fading")
				}
			}
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.box(
				ui,
				{
					role = .Switch,
					label = "Dark mode",
					clickable = true,
					focusable = true,
					width = dui.fixed(40),
					height = dui.fixed(22),
					radius = 11,
					fill = dui.rgb(0xd4d4d8),
				},
			) {}
			if dui.box(
				ui,
				{
					clickable = true,
					focusable = true,
					label = "Open",
					width = dui.fixed(70),
					height = dui.fixed(28),
					fill = dui.rgb(0xe4e4e7),
				},
			) {}
			if dui.box(
				ui,
				{
					label = "Panel",
					padding = dui.all(8),
					border = dui.rgb(0xa1a1aa),
					border_width = 1,
				},
			) {
				dui.text(ui, "Panel body")
			}
			if dui.box(ui, {role = .None}) {
				dui.button(ui, "Inside none")
			}
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.box(ui, {role = .Group, label = "Name", dir = .Row, gap = 6}) {
				dui.text(ui, "Name")
				dui.button(ui, "Sort")
			}
			dimmed := dui.Box {
				role      = .Button,
				label     = "Dimmed",
				clickable = true,
				focusable = true,
				opacity   = 0.4,
				width     = dui.fixed(90),
				height    = dui.fixed(28),
				fill      = dui.rgb(0xe4e4e7),
			}
			if dui.leaf(ui, dimmed).clicked {
				state.dim += 1
			}
			dui.text(ui, fmt.tprintf("Dimmed clicks %d", state.dim))
		}

		dui.checkbox(ui, "Agree", &state.agree)
		dui.checkbox(ui, "Select all", &state.all, {mixed = true})

		if dui.button(ui, "Submit", {disabled = true, focusable = true, description = "Fill in the form to enable Submit."}).clicked {
			state.hits += 1
		}
		dui.text(ui, fmt.tprintf("Hits %d", state.hits))
		dui.button(ui, "Disabled", {disabled = true})

		if dui.column(ui, {disabled = true}) {
			dui.button(ui, "Inside disabled")
		}

		dui.field(
			ui,
			&state.code,
			{label = "Code", disabled = true, no_context_menu = true, width = dui.fixed(260)},
		)
		dui.field(
			ui,
			&state.locked,
			{label = "Locked", read_only = true, no_context_menu = true, width = dui.fixed(260)},
		)
		email := dui.field(
			ui,
			&state.email,
			{
				label = "Email",
				placeholder = "ada@example.com",
				invalid = state.bad || state.error,
				required = true,
				no_context_menu = true,
				width = dui.fixed(260),
			},
		)
		hint := dui.text(ui, "We never share your email.")
		hidden_hint: dui.Result
		if dui.box(ui, {hidden = true}) {
			hidden_hint = dui.text(ui, "Used for sign in only.")
		}
		gone := dui.Id(0xdead)
		dui.describe(ui, email.id, hint.id, hidden_hint.id, gone)
		dui.field(
			ui,
			&state.search,
			{placeholder = "Search", no_context_menu = true, width = dui.fixed(260)},
		)
		if dui.button(ui, "Send").clicked {
			state.error = true
			dui.announce(ui, "Enter an email address")
		}
		if state.error {
			message := dui.text(ui, "Enter an email address")
			dui.a11y_info(ui, email.id).error = message.id
		}
		if dui.box(ui, {role = .Status, label = "Loading", dir = .Row}) {
			dui.a11y_info(ui).states += {.Busy}
			dui.text(ui, "Loading")
		}
		if dui.box(ui, {dir = .Row}) {
			dui.a11y_info(ui).states += {.Busy}
			dui.text(ui, "Loading more")
		}
		files := [2][2]string{{"notes.txt", "2 KB"}, {"photo.png", "1 MB"}}
		if dui.table(
			ui,
			&state.files,
			FILE_COLUMNS[:],
			{label = "Files", width = dui.fixed(220), height = dui.fixed(90), keys = FILE_KEYS[:]},
		) {
			for row in dui.table_rows(ui) {
				if dui.table_row(ui, row, {label = files[row][0]}) {
					for column in dui.table_columns(ui) {
						if dui.table_cell(ui, column, files[row][column]) {}
					}
				}
			}
		}
	}
}

main :: proc() {
	state := State {
		bad = true,
	}
	strings.write_string(&state.locked, "Locked text")
	append(&state.files.sort, dui.Table_Sort{column = 0})
	dui.run({title = "ax-001", size = {900, 700}}, app, &state)
}
