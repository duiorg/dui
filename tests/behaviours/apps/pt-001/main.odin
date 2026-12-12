package pt001

import "core:fmt"
import "libs:dui"

Payload :: struct {
	id: int,
}

Counts :: struct {
	clicks, double, right, middle, count, drops, enters: int,
	back, forward, long:                                 int,
	hover, press:                                        bool,
}

State :: struct {
	// counts, order and row_click keep these labels across frames.
	rows:      [30][16]u8,
	tips:      [10][16]u8,
	counts:    map[string]Counts,
	order:     [dynamic]string,
	modal:     bool,
	fresh:     bool,
	vanish:    bool,
	gone:      bool,
	ticks:     int,
	slide:     f32,
	keyed:     int,
	hover_row: string,
	row_click: string,
	nowhere:   int,
}

at :: proc(x, y, w, h: f32) -> dui.Box {
	return {position = .Absolute, offset = {x, y}, width = dui.fixed(w), height = dui.fixed(h)}
}

name_key :: proc(name: string) -> u64 {
	hash: u64 = 14695981039346656037
	for c in transmute([]u8)name {
		hash = (hash ~ u64(c)) * 1099511628211
	}
	return hash
}

record :: proc(
	state: ^State,
	name: string,
	result: dui.Result,
	count: int,
	logged := true,
	drops := 0,
) {
	if result.id == 0 do return

	_, known := state.counts[name]
	if !known && logged {
		append(&state.order, name)
	}

	counts := state.counts[name]
	if result.clicked {
		counts.clicks += 1
		counts.count = count
	}
	if result.double_clicked {
		counts.double += 1
	}
	if result.right_clicked {
		counts.right += 1
		counts.count = count
	}
	if result.hovered && !counts.hover {
		counts.enters += 1
	}
	counts.hover = result.hovered
	counts.press = result.pressed
	counts.drops += drops

	state.counts[name] = counts
}

probe :: proc(
	ui: ^dui.UI,
	state: ^State,
	name: string,
	box: dui.Box,
	passive := false,
	logged := true,
) -> dui.Result {
	probe_box := box
	probe_box.label = name
	probe_box.key = name_key(name)
	if probe_box.role == .None {
		probe_box.role = .Button
	}
	if !passive {
		probe_box.clickable = true
	}
	if dui.box(ui, probe_box) {}
	result := dui.interact(ui, ui.last_id)
	record(state, name, result, ui.pointer.clicks, logged)
	return result
}

drag_probe :: proc(ui: ^dui.UI, state: ^State, name: string, box: dui.Box) {
	probe_box := box
	probe_box.label = name
	probe_box.key = name_key(name)
	probe_box.role = .Button
	probe_box.clickable = true
	if dui.box(ui, probe_box) {}
	result := dui.interact(ui, ui.last_id)
	dui.drag_source(ui, Payload{id = 1})
	record(state, name, result, ui.pointer.clicks)
}

drop_probe :: proc(ui: ^dui.UI, state: ^State, name: string, box: dui.Box) {
	probe_box := box
	probe_box.label = name
	probe_box.key = name_key(name)
	probe_box.role = .Button
	probe_box.clickable = true
	if dui.box(ui, probe_box) {}
	result := dui.interact(ui, ui.last_id)
	drops := 0
	if _, ok := dui.drop_target(ui, Payload); ok {
		drops = 1
	}

	record(state, name, result, ui.pointer.clicks, true, drops)
}

log_lines :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(
		ui,
		{position = .Absolute, offset = {1300, 20}, width = dui.fixed(490), gap = 3},
	) {
		dui.text(
			ui,
			fmt.tprintf(
				"Pointer: %.0f,%.0f down %v",
				dui.pointer_pos(ui).x,
				dui.pointer_pos(ui).y,
				ui.pointer.down[.Left],
			),
		)
		dui.text(ui, fmt.tprintf("Hovered row: %s", state.hover_row))
		dui.text(ui, fmt.tprintf("Row clicked: %s", state.row_click))
		dui.text(
			ui,
			fmt.tprintf("Drag active: %v, nowhere drops: %d", ui.drag.active, state.nowhere),
		)
		dui.text(ui, fmt.tprintf("Slide value: %.0f", state.slide))
		dui.text(ui, fmt.tprintf("Keyed clicks: %d, ticks: %d", state.keyed, state.ticks))
		dui.text(ui, fmt.tprintf("Stable enters: %d", state.counts["Stable"].enters))
		dui.text(ui, fmt.tprintf("Mid A middle: %d", state.counts["Mid A"].middle))
		dui.text(ui, fmt.tprintf("Drop here drops: %d", state.counts["Drop here"].drops))
		dui.text(ui, fmt.tprintf("Fwd A back %d", state.counts["Fwd A"].back))
		dui.text(ui, fmt.tprintf("Fwd A button 5: %d", state.counts["Fwd A"].forward))
		dui.text(ui, fmt.tprintf("Long A long press: %d", state.counts["Long A"].long))
		for name in state.order {
			counts := state.counts[name]
			hover_text := "no"
			if counts.hover {
				hover_text = "yes"
			}
			press_text := "no"
			if counts.press {
				press_text = "yes"
			}

			dui.text(
				ui,
				fmt.tprintf(
					"%s: clicks %d, double %d, right %d, count %d, hover %s, press %s",
					name,
					counts.clicks,
					counts.double,
					counts.right,
					counts.count,
					hover_text,
					press_text,
				),
				{size = 12},
			)
		}
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.key_pressed(ui, .V) do state.vanish = !state.vanish
	if dui.key_pressed(ui, .G) do state.gone = !state.gone
	if dui.key_pressed(ui, .T) do state.ticks += 1

	state.hover_row = "none"

	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		// hit testing
		probe(ui, state, "Under", at(20, 20, 200, 120))
		probe(ui, state, "Over", at(80, 60, 200, 120))

		moved := at(20, 200, 100, 60)
		moved.translate = {200, 0}
		probe(ui, state, "Moved", moved)

		if dui.scroll(
			ui,
			{
				position = .Absolute,
				offset = {340, 20},
				width = dui.fixed(200),
				height = dui.fixed(160),
				role = .Scroll_Area,
				label = "List",
			},
		) {
			for i in 1 ..= 30 {
				name := fmt.bprintf(state.rows[i - 1][:], "Row %d", i)
				row_cursor: dui.Cursor = .Default
				if i % 2 == 0 {
					row_cursor = .Pointer
				}
				row := probe(
					ui,
					state,
					name,
					{width = dui.grow(), height = dui.fixed(24), cursor = row_cursor},
					logged = i == 2,
				)
				if row.hovered {
					state.hover_row = name
				}
				if row.clicked {
					state.row_click = name
				}
			}
		}

		clip := at(340, 200, 200, 60)
		clip.clip = true
		clip.role = .Group
		clip.label = "Clip parent"
		if dui.box(ui, clip) {
			probe(
				ui,
				state,
				"Clipped",
				{
					position = .Absolute,
					offset = {150, 0},
					width = dui.fixed(100),
					height = dui.fixed(40),
				},
			)
		}

		probe(
			ui,
			state,
			"Round",
			{
				position = .Absolute,
				offset = {660, 20},
				width = dui.fixed(100),
				height = dui.fixed(100),
				radius = 50,
			},
		)
		probe(
			ui,
			state,
			"Clear pad",
			{
				position = .Absolute,
				offset = {780, 20},
				width = dui.fixed(120),
				height = dui.fixed(60),
				fill = {0, 0, 0, 0},
			},
		)

		probe(ui, state, "Under pass", at(780, 100, 120, 60))
		pass := at(780, 100, 120, 60)
		pass.fill = {0xdd, 0xdd, 0xdd, 255}
		pass.label = "Pass"
		if dui.box(ui, pass) {
			probe(
				ui,
				state,
				"Opt in",
				{
					position = .Absolute,
					offset = {10, 10},
					width = dui.fixed(40),
					height = dui.fixed(20),
				},
			)
		}

		probe(ui, state, "Beneath", at(660, 140, 120, 60))
		probe(
			ui,
			state,
			"Disabled",
			{
				position = .Absolute,
				offset = {660, 140},
				width = dui.fixed(120),
				height = dui.fixed(60),
				disabled = true,
			},
		)

		card := at(20, 280, 240, 120)
		card.label = "Card"
		card.role = .Group
		if dui.box(ui, card) {
			probe(
				ui,
				state,
				"Card child",
				{
					position = .Absolute,
					offset = {20, 20},
					width = dui.fixed(120),
					height = dui.fixed(40),
				},
			)
		}
		record(state, "Card", dui.interact(ui, ui.last_id), ui.pointer.clicks)

		probe(
			ui,
			state,
			"Docs link",
			{
				position = .Absolute,
				offset = {20, 420},
				width = dui.fixed(120),
				height = dui.fixed(24),
				role = .Link,
				cursor = .Pointer,
			},
		)
		probe(ui, state, "Plain", at(20, 460, 140, 32))

		probe(ui, state, "Tip target", at(340, 280, 120, 30))
		dui.tooltip(ui, "Tip text", {below = true})
		if dui.scroll(
			ui,
			{
				position = .Absolute,
				offset = {340, 320},
				width = dui.fixed(200),
				height = dui.fixed(120),
				role = .Scroll_Area,
				label = "Tip list",
			},
		) {
			for i in 1 ..= 10 {
				probe(
					ui,
					state,
					fmt.bprintf(state.tips[i - 1][:], "Tip row %d", i),
					{width = dui.grow(), height = dui.fixed(24)},
					logged = false,
				)
			}
		}

		probe(ui, state, "Dbl A", at(20, 520, 120, 40))
		probe(ui, state, "Dbl B", at(160, 520, 120, 40))

		outer := at(20, 580, 260, 120)
		outer.label = "Outer"
		outer.role = .Button
		outer.clickable = true
		outer.key = name_key("Outer")
		if dui.box(ui, outer) {
			probe(
				ui,
				state,
				"Inner",
				{
					position = .Absolute,
					offset = {20, 20},
					width = dui.fixed(120),
					height = dui.fixed(40),
				},
			)
		}
		record(state, "Outer", dui.interact(ui, ui.last_id), ui.pointer.clicks)

		probe(ui, state, "Tiny", at(20, 720, 12, 12))

		if !state.gone {
			drag_probe(ui, state, "Drag src", at(20, 760, 120, 40))
		}
		drop_probe(ui, state, "Drop here", at(160, 760, 120, 40))
		no_drop := at(20, 820, 120, 40)
		no_drop.cursor = .Default
		if ui.drag.active {
			no_drop.cursor = .Not_Allowed
		}
		probe(ui, state, "No drop", no_drop)
		if state.gone {
			probe(ui, state, "Gone src", at(160, 820, 120, 40))
		} else {
			drag_probe(ui, state, "Gone src", at(160, 820, 120, 40))
		}
		probe(ui, state, "Cap A", at(20, 880, 120, 40))
		probe(ui, state, "Cap B", at(160, 880, 120, 40))

		if dui.box(ui, at(340, 840, 200, 24)) {
			dui.slider(
				ui,
				&state.slide,
				{min = 0, max = 100, step = 1, label = "Slide", width = dui.grow()},
			)
		}
		split := at(340, 680, 8, 120)
		split.cursor = .Resize_EW
		probe(ui, state, "Split", split)

		if state.fresh {
			probe(ui, state, "Fresh", at(340, 460, 120, 40))
		} else if probe(ui, state, "Reveal", at(340, 460, 120, 40)).clicked {
			state.fresh = true
		}

		forward_box := at(340, 580, 120, 40)
		forward_box.label = "Fwd A"
		forward_box.role = .Button
		forward_box.key = name_key("Fwd A")
		forward_region := dui.region_bare(ui, forward_box)
		record(state, "Fwd A", forward_region.result, ui.pointer.clicks)
		if forward_region.went_down[.Back] || forward_region.went_down[.Forward] {
			counts := state.counts["Fwd A"]
			if forward_region.went_down[.Back] {
				counts.back += 1
			}
			if forward_region.went_down[.Forward] {
				counts.forward += 1
			}
			state.counts["Fwd A"] = counts
		}

		middle_box := at(340, 520, 120, 40)
		middle_box.label = "Mid A"
		middle_box.role = .Button
		middle_box.clickable = true
		middle_box.key = name_key("Mid A")
		middle_region := dui.region_bare(ui, middle_box)
		record(state, "Mid A", middle_region.result, ui.pointer.clicks)
		if middle_region.went_down[.Middle] {
			counts := state.counts["Mid A"]
			counts.middle += 1
			state.counts["Mid A"] = counts
		}

		probe(ui, state, "Long A", at(480, 520, 120, 40))
		if dui.long_press(ui) {
			counts := state.counts["Long A"]
			counts.long += 1
			state.counts["Long A"] = counts
		}
		if dui.box(ui, at(480, 580, 200, 60)) {
			dui.text(ui, "Paragraph text", {selectable = true})
		}

		if dui.box(ui, at(480, 800, 100, 32)) {
			if dui.button(ui, "Keyed", {}).clicked {
				state.keyed += 1
			}
		}
		probe(ui, state, "Stable", at(480, 900, 120, 40))

		if state.vanish {
			probe(ui, state, "Replacement", at(340, 900, 120, 40))
		} else {
			probe(ui, state, "Vanish", at(340, 900, 120, 40))
		}

		if dui.box(ui, at(660, 260, 140, 32)) {
			if dui.button(ui, "Open modal", {}).clicked {
				state.modal = true
			}
		}
		probe(ui, state, "Behind", at(820, 260, 140, 50))

		cursor_parent := at(660, 340, 200, 60)
		cursor_parent.cursor = .Pointer
		cursor_parent.label = "Cursor parent"
		cursor_parent.role = .Group
		if dui.box(ui, cursor_parent) {
			probe(
				ui,
				state,
				"Cursor child",
				{
					position = .Absolute,
					offset = {10, 10},
					width = dui.fixed(80),
					height = dui.fixed(40),
				},
				passive = true,
			)
		}

		probe(ui, state, "Corner", at(1700, 900, 100, 100))
		canvas := at(1000, 200, 250, 150)
		canvas.cursor = .Crosshair
		probe(ui, state, "Canvas", canvas)

		log_lines(ui, state)
		if ui.drag.dropped && ui.drag.over == 0 {
			state.nowhere += 1
		}
	}

	if dui.dialog(ui, &state.modal, {title = "Modal"}) {
		dui.text(ui, "Modal body")
	}
}

main :: proc() {
	state: State
	defer delete(state.counts)
	defer delete(state.order)
	dui.run({title = "PT-001", size = {1800, 1000}}, app, &state)
}
