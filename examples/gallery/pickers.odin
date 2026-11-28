package gallery

import "libs:dui"

Pickers :: struct {
	ready:  bool,
	date:   dui.Date,
	due:    dui.Date,
	start:  dui.Date,
	accent: dui.Color,
	trip:   dui.Date_Range,
}

march_20_unavailable :: proc(date: dui.Date) -> bool {
	return date == {2026, 3, 20}
}

page_pickers :: proc(ui: ^dui.Context, pickers: ^Pickers) {
	if !pickers.ready {
		pickers^ = {
			ready  = true,
			date   = {2026, 3, 18},
			due    = {2026, 11, 27},
			start  = {2026, 3, 4},
			accent = dui.rgb(0x3366ff),
			trip   = {{2026, 3, 2}, {2026, 3, 6}},
		}
	}

	if dui.card(ui, {width = dui.fixed(280)}) {
		dui.label(ui, "Date")
		dui.date_field(
			ui,
			&pickers.date,
			{label = "Date", picker_label = "Pick a date", unavailable = march_20_unavailable},
		)
		dui.label(ui, "Due date")
		dui.date_field(ui, &pickers.due, {label = "Due date", open_on_click = true})
		dui.label(ui, "Start date")
		dui.date_picker(ui, &pickers.start, {label = "Start date"})
		dui.label(ui, "Trip")
		dui.date_range_picker(ui, &pickers.trip, {label = "Pick a range"})
		dui.label(ui, "Accent color")
		dui.color_well(ui, &pickers.accent, {label = "Accent color"})
	}
}

layout_inspector :: proc(ui: ^dui.Context) {
	if dui.floating_panel(ui, {title = "Inspector"}) {
		dui.muted(ui, "Drag the title bar to move this panel.")
	}
}
