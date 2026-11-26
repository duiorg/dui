package focus

import "core:fmt"
import "core:strings"
import "libs:doui"

State :: struct {
	search:  strings.Builder,
	first:   strings.Builder,
	last:    strings.Builder,
	city:    strings.Builder,
	clicks:  int,
	focused: string,
}

pane :: proc(ui: ^doui.Context, title, note: string, keys: doui.Scroll_Keys, smooth: Maybe(f32) = nil) {
	if doui.column(ui, {gap = 6, width = doui.grow()}) {
		doui.text(ui, title, {weight = .Bold})
		doui.text(ui, note, {size = 12, color = MUTED_FG})
		box := doui.Box {
			width        = doui.grow(),
			height       = doui.fixed(180),
			padding      = doui.all(8),
			gap          = 2,
			radius       = 8,
			border       = BORDER,
			border_width = 1,
			role         = .Scroll_Area,
			label        = title,
		}
		if doui.scroll(ui, box, keys = keys, smooth = smooth) {
			if keys == .Focus {
				doui.button(ui, "Focus me", {size = .Small})
			}
			for line in 0 ..< 40 {
				doui.scope(ui, line)
				doui.text(ui, fmt.tprintf("%s line %d", title, line + 1), {size = 13})
			}
		}
	}
}

form :: proc(ui: ^doui.Context, s: ^State) {
	search_id := doui.id(ui, "search")
	city_id := doui.id(ui, "city")

	if doui.shortcut(ui, {}, .Slash) {
		doui.focus(ui, search_id)
	}

	if doui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8}) {
		if doui.button(ui, "Focus city").clicked {
			doui.focus(ui, city_id)
		}
		if doui.button(ui, "Blur").clicked {
			doui.blur(ui)
		}
		if doui.button(ui, fmt.tprintf("Mouse only (%d)", s.clicks), {focusable = false}).clicked {
			s.clicks += 1
		}
		doui.text(ui, fmt.tprintf("Focused: %s", s.focused), {color = MUTED_FG})
	}

	s.focused = "nothing"
	if doui.row(ui, {gap = 8, wrap = true, row_gap = 8, width = doui.grow()}) {
		fields := [?]struct {
			builder: ^strings.Builder,
			label:   string,
			id:      doui.Id,
		} {
			{&s.search, "Search (/)", search_id},
			{&s.first, "First name", 0},
			{&s.last, "Last name", 0},
			{&s.city, "City", city_id},
		}
		for field, i in fields {
			doui.scope(ui, i)
			result := doui.field(
				ui,
				field.builder,
				{id = field.id, label = field.label, placeholder = field.label, width = doui.fixed(180)},
			)
			if result.focused {
				s.focused = fmt.tprintf("%s%s", field.label, result.focus_visible ? ", by keyboard" : "")
			}
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.column(ui, {padding = doui.all(24), gap = 12, width = doui.grow(), height = doui.grow()}) {
		doui.heading(ui, "Focus and keyboard")
		doui.muted(
			ui,
			"Press / to focus the search field and keep typing: keys sent in the same burst land in the field. doui.focus works on an id before its field is drawn. focusable = false keeps a button out of Tab order.",
		)
		form(ui, s)

		doui.gap(ui, 8)
		doui.muted(
			ui,
			"Arrow keys, Page Up/Down, Space and Home/End scroll. Each pane passes a different keys mode to scroll; the last two compare smooth scrolling.",
		)
		if doui.row(ui, {gap = 12, width = doui.grow()}) {
			pane(ui, ".Click", "after a click inside", .Click)
			pane(ui, ".Page", "when nothing else takes keys", .Page)
			pane(ui, ".Focus", "while focus is inside", .Focus)
			pane(ui, ".None", "wheel and scrollbar only", .None)
		}
		if doui.row(ui, {gap = 12, width = doui.grow()}) {
			pane(ui, "Smooth", "Scrollbar_Style.smooth from ui.styles", .Click)
			pane(ui, "Instant", "smooth = 0 for this scroll only", .Click, 0)
		}
	}
}

main :: proc() {
	state: State
	doui.run({title = "Focus", size = {1000, 820}}, app, &state)
}

BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
