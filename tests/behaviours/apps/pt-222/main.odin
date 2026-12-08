package pt222

import "core:fmt"
import "core:strings"
import "libs:dui"

SCENARIOS := [?]string {
	"Rows",
	"Sections",
	"Shrink",
	"Bars",
	"Wide",
	"Nested",
	"Shift",
	"Tips",
	"Zoom",
}

SECTIONS := [?]string{"A", "B", "C", "D"}

State :: struct {
	scenario: int,
	items:    int,
	bar_rows: int,
	tall:     bool,
	shifted:  bool,
	note:     strings.Builder,
	last:     string,
	last_row: int,
	doubles:  int,
	zoom:     f32,
	cam:      dui.Vec2,
	turn:     int,
	page:     int,
	find:     strings.Builder,
	finding:  bool,
	found:    bool,
	headings: [len(SECTIONS)]dui.Id,
	contacts: [len(SECTIONS)][6]dui.Id,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {padding = dui.all(16), gap = 16, width = dui.grow(), height = dui.grow()}) {
		if dui.listbox(
			ui,
			&state.scenario,
			{label = "Scenario", width = dui.fixed(150), height = dui.grow()},
		) {
			for name in SCENARIOS {
				dui.option(ui, name)
			}
		}
		if dui.column(ui, {gap = 10, width = dui.grow()}) {
			switch SCENARIOS[state.scenario] {
			case "Rows":
				rows(ui, state)
			case "Sections":
				sections(ui, state)
			case "Shrink":
				shrink(ui, state)
			case "Bars":
				bars(ui, state)
			case "Wide":
				wide(ui)
			case "Nested":
				nested(ui)
			case "Shift":
				shift(ui, state)
			case "Tips":
				tips(ui, state)
			case "Zoom":
				zoom(ui, state)
			}
		}
	}
}

rows :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(200),
			padding = dui.all(8),
			gap = 4,
			role = .Scroll_Area,
			label = "Rows",
		},
	) {
		for i in 0 ..< 300 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Row %d", i + 1))
			if i % 4 == 0 {
				dui.text(ui, "A second, wrapped line that makes this row taller than the others.")
			}
			if state.tall && i < 100 {
				dui.text(ui, "Measured after the rows are built")
			}
		}
	}
	rows_id := ui.last_id
	if dui.button(ui, "Expand rows above").clicked {
		state.tall = !state.tall
	}
	if dui.button(ui, "Scroll to end").clicked {
		dui.scroll_to(ui, rows_id, {0, 1e9})
	}
}

sections :: proc(ui: ^dui.UI, state: ^State) {
	jump := dui.link(ui, "Jump to Section D").clicked
	find_id := dui.id(ui, "find")
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .F) {
		state.finding = true
		dui.focus(ui, find_id)
	}

	query := strings.to_string(state.find)
	if state.finding {
		dui.field(ui, &state.find, {id = find_id, label = "Find", width = dui.fixed(240)})
		if strings.to_string(state.find) != query {
			state.found = false
		}
		query = strings.to_string(state.find)
	}

	if jump {
		dui.scroll_into_view(ui, state.headings[3])
	}

	if len(query) > 0 && !state.found {
		find: for letter, section_idx in SECTIONS {
			for contact_num in 1 ..= 6 {
				if strings.contains(fmt.tprintf("Contact %s%d", letter, contact_num), query) {
					dui.scroll_into_view(ui, state.contacts[section_idx][contact_num - 1])
					state.found = true
					break find
				}
			}
		}
	}

	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(200),
			padding = dui.all(8),
			gap = 2,
			role = .Scroll_Area,
			label = "Contacts",
		},
	) {
		for letter, section_idx in SECTIONS {
			dui.scope(ui, section_idx)
			if dui.column(ui, {gap = 2, width = dui.grow()}) {
				if dui.row(
					ui,
					{position = .Sticky, width = dui.grow(), fill = dui.rgb(0xffffff)},
				) {
					dui.heading(ui, fmt.tprintf("Section %s", letter))
					state.headings[section_idx] = ui.last_id
				}
				for contact_num in 1 ..= 6 {
					dui.scope(ui, contact_num)
					name := fmt.tprintf("Contact %s%d", letter, contact_num)
					dui.text(ui, name)
					state.contacts[section_idx][contact_num - 1] = ui.last_id
				}
			}
		}
	}
}

shrink :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(200),
			padding = dui.all(8),
			gap = 2,
			role = .Scroll_Area,
			label = "List",
		},
	) {
		for i in 0 ..< state.items {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Item %d", i + 1))
		}
	}
	if dui.button(ui, "Keep 20").clicked {
		state.items = min(state.items, 20)
	}
}

bars :: proc(ui: ^dui.UI, state: ^State) {
	dui.field(ui, &state.note, {label = "Filter", width = dui.fixed(300)})
	dui.text(ui, fmt.tprintf("Clicked row %d", state.last_row))
	if dui.scroll(
		ui,
		{width = dui.fixed(300), height = dui.fixed(200), role = .Scroll_Area, label = "Bars"},
	) {
		for i in 0 ..< state.bar_rows {
			dui.scope(ui, i)
			if dui.button(ui, fmt.tprintf("Row %d", i + 1), {width = dui.grow()}).clicked {
				state.last_row = i + 1
			}
		}
	}
	if dui.button(ui, "Add rows").clicked {
		state.bar_rows += 40
	}
	if dui.scroll(
		ui,
		{width = dui.fixed(300), height = dui.fixed(60), role = .Scroll_Area, label = "Fits"},
	) {
		dui.text(ui, "Fits one")
		dui.text(ui, "Fits two")
	}
	if dui.scroll(
		ui,
		{
			width = dui.fixed(300),
			height = dui.fixed(120),
			role = .Scroll_Area,
			label = "Neighbour",
		},
	) {
		for i in 0 ..< 30 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Neighbour %d", i + 1))
		}
	}
	if dui.row(ui, {gap = 10}) {
		if dui.scroll(
			ui,
			{width = dui.fixed(300), height = dui.fixed(120), role = .Scroll_Area, label = "Kept"},
			bars = .Keep,
		) {
			for i in 0 ..< 30 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Kept %d", i + 1))
			}
		}
		if dui.scroll(
			ui,
			{
				width = dui.fixed(300),
				height = dui.fixed(120),
				role = .Scroll_Area,
				label = "Quiet",
			},
			bars = .Hide,
		) {
			for i in 0 ..< 30 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Quiet %d", i + 1))
			}
		}
	}
}

wide :: proc(ui: ^dui.UI) {
	if dui.scroll(
		ui,
		{width = dui.fixed(300), height = dui.fixed(120), role = .Scroll_Area, label = "Wide"},
		true,
	) {
		if dui.row(ui, {gap = 16}) {
			for i in 0 ..< 40 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Column %d", i + 1), {nowrap = true})
			}
		}
	}
}

nested :: proc(ui: ^dui.UI) {
	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(240),
			padding = dui.all(8),
			gap = 6,
			role = .Scroll_Area,
			label = "Outer",
		},
	) {
		dui.heading(ui, "Nested top")
		if dui.scroll(
			ui,
			{width = dui.grow(), height = dui.fixed(120), role = .Scroll_Area, label = "Inner"},
		) {
			for i in 0 ..< 30 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Inner %d", i + 1))
			}
		}
		for i in 0 ..< 20 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Outer %d", i + 1))
		}
	}
}

shift :: proc(ui: ^dui.UI, state: ^State) {
	dui.field(ui, &state.note, {label = "Note", width = dui.fixed(240)})
	if strings.builder_len(state.note) > 0 || state.shifted {
		replacement_result := dui.button(ui, "Replacement", {width = dui.fixed(200)})
		if replacement_result.clicked {
			state.last = "Replacement"
		}
		if replacement_result.double_clicked {
			state.doubles += 1
		}
		dui.tooltip(ui, "Replacement tip")
	} else {
		target_result := dui.button(ui, "Target", {width = dui.fixed(200)})

		if target_result.pressed do state.shifted = true
		if target_result.clicked do state.last = "Target"
		if target_result.double_clicked do state.doubles += 1

		dui.tooltip(ui, "Target tip")
	}
	other_result := dui.button(ui, "Other", {width = dui.fixed(200)})
	if other_result.clicked {
		state.last = "Other"
	}
	if other_result.double_clicked {
		state.doubles += 1
	}
	dui.tooltip(ui, "Other tip")
	dui.text(ui, fmt.tprintf("Last: %s", state.last))
	dui.text(ui, fmt.tprintf("Doubles: %d", state.doubles))
}

tips :: proc(ui: ^dui.UI, state: ^State) {
	dui.button(ui, "Edge")
	dui.tooltip(ui, "Edge tip")
	if dui.row(ui, {gap = 12, padding = {top = 50}}) {
		dui.button(ui, "Enabled")
		enabled_id := ui.last_id
		if dui.interactive_tooltip(ui, "Enabled tip") {
			dui.link(ui, "Details")
		}
		if dui.hover_card(ui, {anchor = enabled_id, label = "Enabled card"}) {
			dui.text(ui, "More about the Enabled button.")
		}
		dui.button(ui, "Disabled", {disabled = true})
		dui.tooltip(ui, "Disabled tip")
		dui.button(ui, "Instant")
		dui.tooltip(ui, "Instant tip", {delay = -1})
		dui.button(ui, "Slow")
		dui.tooltip(ui, "Slow tip", {delay = 2})
		dui.button(ui, "Other")
		dui.tooltip(ui, "Other tip")
	}
	if dui.row(ui, {width = dui.fixed(160)}) {
		dui.text(
			ui,
			"Long label that is truncated to fit the box",
			{nowrap = true, ellipsis = true},
		)
	}
	if dui.row(
		ui,
		{padding = dui.all(8), gap = 8, role = .Group, label = "Card", clickable = true},
	) {
		dui.button(ui, "Inner")
		dui.tooltip(ui, "Inner tip")
	}
	dui.tooltip(ui, "Card tip")
	dui.text(ui, "Drag source")
	dui.text(ui, fmt.tprintf("Last: %s", state.last))
}

zoom :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(260),
			padding = dui.all(8),
			gap = 8,
			role = .Scroll_Area,
			label = "Page",
		},
	) {
		dui.heading(ui, "Top of page")
		map_region := dui.region(
			ui,
			{
				width = dui.fixed(300),
				height = dui.fixed(200),
				fill = dui.rgb(0xe5e7eb),
				role = .Group,
				label = "Map",
			},
		)
		local := map_region.pointer
		if map_region.zoom != 0 && map_region.zoom != 1 {
			before := state.cam + local / state.zoom
			state.zoom = clamp(state.zoom * map_region.zoom, 0.5, 4)
			state.cam = before - local / state.zoom
		}

		world := state.cam + local / state.zoom
		dui.text(ui, fmt.tprintf("Zoom %d%%", int(state.zoom * 100)))
		dui.text(ui, fmt.tprintf("World %d,%d", int(world.x), int(world.y)))
		for i in 0 ..< 40 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Note %d", i + 1))
		}
	}
	if dui.row(ui, {gap = 8}) {
		if dui.button(ui, "Zoom in").clicked do state.zoom = min(state.zoom * 1.25, 4)
		if dui.button(ui, "Zoom out").clicked do state.zoom = max(state.zoom / 1.25, 0.5)
		if dui.button(ui, "Rotate left").clicked do state.turn = (state.turn + 270) % 360
		if dui.button(ui, "Rotate right").clicked do state.turn = (state.turn + 90) % 360
		if dui.button(ui, "Previous page").clicked do state.page = max(state.page - 1, 1)
		if dui.button(ui, "Next page").clicked do state.page += 1
	}
	dui.text(ui, fmt.tprintf("Rotation %d, page %d", state.turn, state.page))
}

main :: proc() {
	state := State {
		items    = 100,
		bar_rows = 40,
		zoom     = 1,
		page     = 1,
	}
	dui.run({title = "Scroll, pointer and tip behaviours", size = {900, 700}}, app, &state)
}
