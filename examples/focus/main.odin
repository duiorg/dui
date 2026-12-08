package focus

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	search:  strings.Builder,
	first:   strings.Builder,
	last:    strings.Builder,
	city:    strings.Builder,
	clicks:  int,
	focused: string,
}

pane :: proc(ui: ^dui.UI, title, note: string, keys: dui.Scroll_Keys, smooth: Maybe(f32) = nil) {
	if dui.column(ui, {gap = 6, width = dui.grow()}) {
		dui.text(ui, title, {weight = .Bold})
		dui.text(ui, note, {size = 12, color = MUTED_FG})

		box := dui.Box {
			width        = dui.grow(),
			height       = dui.fixed(180),
			padding      = dui.all(8),
			gap          = 2,
			radius       = 8,
			border       = BORDER,
			border_width = 1,
			role         = .Scroll_Area,
			label        = title,
		}
		if dui.scroll(ui, box, keys = keys, smooth = smooth) {
			if keys == .Focus {
				dui.button(ui, "Focus me", {size = .Small})
			}

			for line in 0 ..< 40 {
				dui.scope(ui, line)
				dui.text(ui, fmt.tprintf("%s line %d", title, line + 1), {size = 13})
			}
		}
	}
}

form :: proc(ui: ^dui.UI, app_state: ^State) {
	search_id := dui.id(ui, "search")
	city_id := dui.id(ui, "city")

	if dui.shortcut(ui, {}, .Slash) do dui.focus(ui, search_id)

	if dui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8}) {
		if dui.button(ui, "Focus city").clicked do dui.focus(ui, city_id)
		if dui.button(ui, "Blur").clicked do dui.blur(ui)

		if dui.button(ui, fmt.tprintf("Mouse only (%d)", app_state.clicks), {focusable = false}).clicked {
			app_state.clicks += 1
		}
		dui.text(ui, fmt.tprintf("Focused: %s", app_state.focused), {color = MUTED_FG})
	}

	app_state.focused = "nothing"
	if dui.row(ui, {gap = 8, wrap = true, row_gap = 8, width = dui.grow()}) {
		fields := [?]struct {
			builder: ^strings.Builder,
			label:   string,
			id:      dui.Id,
		} {
			{&app_state.search, "Search (/)", search_id},
			{&app_state.first, "First name", 0},
			{&app_state.last, "Last name", 0},
			{&app_state.city, "City", city_id},
		}
		for field, field_idx in fields {
			dui.scope(ui, field_idx)
			result := dui.field(
				ui,
				field.builder,
				{
					id = field.id,
					label = field.label,
					placeholder = field.label,
					width = dui.fixed(180),
				},
			)
			if result.focused {
				how := ""
				if result.focus_visible do how = ", by keyboard"

				app_state.focused = fmt.tprintf("%s%s", field.label, how)
			}
		}
	}
}

app :: proc(ui: ^dui.UI, app_state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Focus and keyboard")
		dui.muted(
			ui,
			"Press / to focus the search field and keep typing: keys sent in the same burst land in the field. dui.focus works on an id before its field is drawn. focusable = false keeps a button out of Tab order.",
		)
		form(ui, app_state)

		dui.gap(ui, 8)
		dui.muted(
			ui,
			"Arrow keys, Page Up/Down, Space and Home/End scroll. Each pane passes a different keys mode to scroll; the last two compare smooth scrolling.",
		)
		if dui.row(ui, {gap = 12, width = dui.grow()}) {
			pane(ui, ".Click", "after a click inside", .Click)
			pane(ui, ".Page", "when nothing else takes keys", .Page)
			pane(ui, ".Focus", "while focus is inside", .Focus)
			pane(ui, ".None", "wheel and scrollbar only", .None)
		}

		if dui.row(ui, {gap = 12, width = dui.grow()}) {
			pane(ui, "Smooth", "Scrollbar_Style.smooth from ui.styles", .Click)
			pane(ui, "Instant", "smooth = 0 for this scroll only", .Click, 0)
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "Focus", size = {1000, 820}}, app, &state)
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
