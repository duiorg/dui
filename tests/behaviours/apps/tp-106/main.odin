package tp106

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	name:      strings.Builder,
	other:     strings.Builder,
	long:      strings.Builder,
	right:     strings.Builder,
	hint:      strings.Builder,
	limited:   strings.Builder,
	upper:     strings.Builder,
	locked:    strings.Builder,
	off:       strings.Builder,
	secret:    strings.Builder,
	notes:     strings.Builder,
	log:       strings.Builder,
	search:    strings.Builder,
	entries:   int,
	shortcuts: int,
	status:    string,
}

set_text :: proc(builder: ^strings.Builder, text: string) {
	strings.builder_reset(builder)
	strings.write_string(builder, text)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .J) {
		state.shortcuts += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .R) {
		set_text(&state.name, "Quarterly report")
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .L) {
		set_text(&state.name, "Hi")
	}

	current := strings.to_string(state.upper)
	upper := strings.to_upper(current, context.temp_allocator)
	if upper != current {
		set_text(&state.upper, upper)
	}

	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.heading(ui, "Text fields")
			edit_menu := dui.menu_button(ui, "Edit", {variant = .Secondary})
			if dui.menu(ui, edit_menu) {
				dui.edit_menu_items(ui)
			}
		}
		dui.text(ui, fmt.tprintf("shortcuts: %d", state.shortcuts))
		dui.text(ui, fmt.tprintf("status: %s", state.status))

		if dui.row(ui, {gap = 12, align = .Start}) {
			if dui.field(ui, &state.name, {label = "Name", width = dui.fixed(280)}).submitted {
				state.status = "submitted"
			}
			dui.field(ui, &state.other, {label = "Other", width = dui.fixed(200)})
			dui.field(ui, &state.long, {label = "Long", width = dui.fixed(120)})
		}
		if dui.row(ui, {gap = 12, align = .Start}) {
			dui.field(ui, &state.right, {label = "Right", align = .End, width = dui.fixed(280)})
			dui.field(
				ui,
				&state.hint,
				{label = "Hint", placeholder = "Search files", width = dui.fixed(280)},
			)
			dui.field(ui, &state.limited, {label = "Limited", max_len = 5, width = dui.fixed(150)})
		}
		if dui.row(ui, {gap = 12, align = .Start}) {
			dui.field(ui, &state.upper, {label = "Upper", width = dui.fixed(200)})
			dui.field(
				ui,
				&state.locked,
				{label = "Locked", read_only = true, width = dui.fixed(200)},
			)
			dui.field(ui, &state.off, {label = "Off", disabled = true, width = dui.fixed(200)})
			dui.field(
				ui,
				&state.secret,
				{label = "Secret", password = true, width = dui.fixed(200)},
			)
		}
		if dui.row(ui, {gap = 12, align = .Center}) {
			if dui.button(ui, "Set same", {variant = .Secondary}).clicked {
				set_text(&state.name, "Quarterly report")
			}
			if dui.button(ui, "Set short", {variant = .Secondary}).clicked {
				set_text(&state.name, "Hi")
			}
			if dui.button(ui, "Set other", {variant = .Secondary}).clicked {
				set_text(&state.other, "XYZ")
			}
			if dui.button(ui, "Append line", {variant = .Secondary}).clicked {
				state.entries += 1
				strings.write_string(&state.log, fmt.tprintf("\nentry %d", 12 + state.entries))
			}
		}
		dui.text_area(
			ui,
			&state.notes,
			{label = "Notes", rows = 3, max_rows = 3, width = dui.grow()},
		)
		dui.text_area(
			ui,
			&state.log,
			{label = "Log", rows = 3, max_rows = 3, width = dui.fixed(600)},
		)
		if dui.row(ui, {gap = 24, align = .Start}) {
			dui.text(ui, "Read only paragraph one", {selectable = true})
			dui.text(ui, "Block B text", {selectable = true})
		}
		dui.search_field(ui, &state.search, {width = dui.fixed(280)})
	}
}

main :: proc() {
	state: State
	strings.write_string(&state.name, "Quarterly report")
	strings.write_string(&state.other, "Second")
	strings.write_string(&state.long, "The quick brown fox jumps over the lazy dog")
	strings.write_string(&state.right, "Quarterly report")
	strings.write_string(&state.upper, "ABC")
	strings.write_string(&state.locked, "Read only text")
	strings.write_string(&state.off, "Disabled text")
	for i in 1 ..= 12 {
		strings.write_string(&state.notes, fmt.tprintf("Note %d\n", i))
		if i > 1 {
			strings.write_string(&state.log, "\n")
		}
		strings.write_string(&state.log, fmt.tprintf("entry %d", i))
	}
	state.entries = 0
	dui.run({title = "Text fields", size = {900, 760}}, app, &state)
}
