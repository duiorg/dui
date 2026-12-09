package reorder

import "core:fmt"
import "libs:dui"

Tile :: struct {
	name:  string,
	color: dui.Color,
}

State :: struct {
	tasks:    [dynamic]string,
	tiles:    [dynamic]Tile,
	queue:    [dynamic]string,
	free:     bool,
	cancel:   bool,
	status:   string,
	buf:      [128]u8,
	queue_id: dui.Id,
	picked:   dui.Selection,
}


section :: proc(ui: ^dui.UI, title, note: string) {
	dui.gap(ui, 8)
	dui.text(ui, title, {weight = .Bold, size = 16})
	dui.muted(ui, note)
}

status :: proc(state: ^State, name: string, result: dui.Reorder) {
	if result.dragging >= 0 {
		state.status = fmt.bprintf(
			state.buf[:],
			"%s: dragging item %d, would land at %d",
			name,
			result.dragging,
			result.insert,
		)
	}
	if result.moved && len(result.group) > 0 {
		state.status = fmt.bprintf(
			state.buf[:],
			"%s: moved %d items before %d",
			name,
			len(result.group),
			result.before,
		)
	} else if result.moved {
		state.status = fmt.bprintf(
			state.buf[:],
			"%s: moved %d to %d",
			name,
			result.from,
			result.to,
		)
	}
}

tasks :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"List",
		fmt.tprintf(
			"reorder wraps the list, reorder_item each row. The dragged row follows the pointer on one axis and the others slide out of the way. Click, %s+click and Shift+click select rows; dragging a selected row moves them all. Escape cancels.",
			ui.host.platform == .Mac ? "Cmd" : "Ctrl",
		),
	)
	result: dui.Reorder
	list := dui.Box {
		gap          = 4,
		width        = dui.fixed(360),
		padding      = dui.all(4),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		role         = .Group,
		label        = "Tasks",
	}
	if dui.reorder(ui, &result, list, {selection = &state.picked}) {
		for task, task_idx in state.tasks {
			dui.scope(ui, task)
			row := dui.Box {
				dir = .Row,
				gap = 8,
				align = .Center,
				width = dui.grow(),
				padding = {8, 8, 8, 8},
				radius = 6,
				fill = BG,
				hover = {fill = MUTED},
				cursor = .Grab,
				role = .Group,
				label = task,
			}
			if dui.reorder_item(ui, task_idx, row) {
				dui.icon(ui, .Grip, 14, MUTED_FG)
				dui.text(ui, task)
			}
		}
	}
	status(state, "List", result)
	dui.reorder_apply(&state.tasks, result)
}

tiles :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Wrapping grid",
		"On a wrap row or a grid, reorder finds the slot under the pointer in 2D.",
	)
	result: dui.Reorder
	grid := dui.Box {
		dir     = .Row,
		wrap    = true,
		gap     = 10,
		row_gap = 10,
		width   = dui.fixed(460),
		role    = .Group,
		label   = "Tiles",
	}
	if dui.reorder(ui, &result, grid) {
		for tile, tile_idx in state.tiles {
			dui.scope(ui, tile.name)
			card := dui.Box {
				width = dui.fixed(80),
				height = dui.fixed(80),
				radius = 12,
				fill = tile.color,
				align = .Center,
				justify = .Center,
				cursor = .Grab,
				text = {color = dui.rgb(0xffffff), weight = .Bold},
				role = .Group,
				label = tile.name,
			}
			if dui.reorder_item(ui, tile_idx, card) {
				dui.text(ui, tile.name)
			}
		}
	}
	status(state, "Grid", result)
	dui.reorder_apply(&state.tiles, result)
}

queue :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Options and a custom preview",
		"threshold is how far the pointer moves before a drag starts. free lets the preview leave the list, cancel_outside makes a drop outside it cancel. drag_preview draws your own preview.",
	)
	if dui.row(ui, {gap = 16}) {
		dui.checkbox(ui, "free", &state.free)
		dui.checkbox(ui, "cancel_outside", &state.cancel)
	}
	result: dui.Reorder
	list := dui.Box {
		dir     = .Row,
		gap     = 8,
		padding = dui.all(8),
		radius  = 8,
		fill    = MUTED,
		role    = .Group,
		label   = "Queue",
	}
	if dui.reorder(
		ui,
		&result,
		list,
		{threshold = 8, free = state.free, cancel_outside = state.cancel},
	) {
		for song, song_idx in state.queue {
			dui.scope(ui, song)
			chip := dui.Box {
				padding      = {12, 8, 12, 8},
				radius       = 999,
				fill         = BG,
				border       = BORDER,
				border_width = 1,
				cursor       = .Grab,
				role         = .Group,
				label        = song,
			}
			if dui.reorder_item(ui, song_idx, chip) {
				dui.text(ui, song, {nowrap = true})
			}
		}
	}
	state.queue_id = ui.last_id
	status(state, "Queue", result)

	preview := dui.Drag_Preview {
		box = {
			dir = .Row,
			gap = 8,
			align = .Center,
			padding = {12, 8, 12, 8},
			radius = 999,
			fill = PRIMARY,
			text = {color = PRIMARY_FG},
		},
		lift = {shadow = {color = SHADOW, offset = {0, 10}, blur = 28}, translate = {0, -4}},
	}
	drag, dragging := dui.dragging(ui, dui.Reorder_Drag)
	if dragging && drag.list == state.queue_id && drag.index < len(state.queue) {
		if dui.drag_preview(ui, preview) {
			dui.icon(ui, .Grip, 14, PRIMARY_FG)
			dui.text(ui, state.queue[drag.index], {nowrap = true})
		}
	}
	dui.reorder_apply(&state.queue, result)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
			dui.heading(ui, "Reorder")

			status_text := state.status
			if state.status == "" do status_text = "Drag anything below."
			dui.text(ui, status_text, {color = MUTED_FG})

			tasks(ui, state)
			tiles(ui, state)
			queue(ui, state)
		}
	}
}

main :: proc() {
	state: State
	append(
		&state.tasks,
		"Write the release notes",
		"Fix the flaky test",
		"Review the menu PR",
		"Update the screenshots",
		"Tag v0.4",
	)
	colors := [?]u32 {
		0xef4444,
		0xf97316,
		0xf59e0b,
		0x84cc16,
		0x22c55e,
		0x14b8a6,
		0x06b6d4,
		0x3b82f6,
		0x6366f1,
		0xa855f7,
		0xec4899,
	}
	for color, i in colors {
		append(&state.tiles, Tile{name = fmt.aprintf("%c", 'A' + i), color = dui.rgb(color)})
	}
	append(&state.queue, "Intro", "Verse", "Chorus", "Bridge", "Outro")
	dui.run({title = "Reorder", size = {760, 900}}, app, &state)
}

BG :: dui.Color{0xff, 0xff, 0xff, 255}
BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: dui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: dui.Color{0xfa, 0xfa, 0xfa, 255}
SHADOW :: dui.Color{0, 0, 0, 40}
