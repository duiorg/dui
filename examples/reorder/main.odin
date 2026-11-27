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
}

move :: proc(list: ^[dynamic]$T, result: dui.Reorder) {
	if !result.moved do return

	item := list[result.from]
	ordered_remove(list, result.from)
	inject_at(list, result.to, item)
}

section :: proc(ui: ^dui.Context, title, note: string) {
	dui.gap(ui, 8)
	dui.text(ui, title, {weight = .Bold, size = 16})
	dui.muted(ui, note)
}

status :: proc(s: ^State, name: string, result: dui.Reorder) {
	if result.dragging >= 0 {
		s.status = fmt.bprintf(
			s.buf[:],
			"%s: dragging item %d, would land at %d",
			name,
			result.dragging,
			result.insert,
		)
	}
	if result.moved {
		s.status = fmt.bprintf(s.buf[:], "%s: moved %d to %d", name, result.from, result.to)
	}
}

tasks :: proc(ui: ^dui.Context, s: ^State) {
	section(
		ui,
		"List",
		"reorder wraps the list, reorder_item each row. The dragged row follows the pointer on one axis and the others slide out of the way. Escape cancels.",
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
	if dui.reorder(ui, &result, list) {
		for task, i in s.tasks {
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
			if dui.reorder_item(ui, i, row) {
				dui.icon(ui, .Grip, 14, MUTED_FG)
				dui.text(ui, task)
			}
		}
	}
	status(s, "List", result)
	move(&s.tasks, result)
}

tiles :: proc(ui: ^dui.Context, s: ^State) {
	section(ui, "Wrapping grid", "On a wrap row or a grid, reorder finds the slot under the pointer in 2D.")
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
		for tile, i in s.tiles {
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
			if dui.reorder_item(ui, i, card) {
				dui.text(ui, tile.name)
			}
		}
	}
	status(s, "Grid", result)
	move(&s.tiles, result)
}

queue :: proc(ui: ^dui.Context, s: ^State) {
	section(
		ui,
		"Options and a custom preview",
		"threshold is how far the pointer moves before a drag starts. free lets the preview leave the list, cancel_outside makes a drop outside it cancel. drag_preview draws your own preview.",
	)
	if dui.row(ui, {gap = 16}) {
		dui.checkbox(ui, "free", &s.free)
		dui.checkbox(ui, "cancel_outside", &s.cancel)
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
	if dui.reorder(ui, &result, list, {threshold = 8, free = s.free, cancel_outside = s.cancel}) {
		for song, i in s.queue {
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
			if dui.reorder_item(ui, i, chip) {
				dui.text(ui, song, {nowrap = true})
			}
		}
	}
	s.queue_id = ui.last_id
	status(s, "Queue", result)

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
	if drag, ok := dui.dragging(ui, dui.Reorder_Drag); ok && drag.list == s.queue_id && drag.index < len(s.queue) {
		if dui.drag_preview(ui, preview) {
			dui.icon(ui, .Grip, 14, PRIMARY_FG)
			dui.text(ui, s.queue[drag.index], {nowrap = true})
		}
	}
	move(&s.queue, result)
}

app :: proc(ui: ^dui.Context, s: ^State) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
			dui.heading(ui, "Reorder")
			dui.text(ui, s.status == "" ? "Drag anything below." : s.status, {color = MUTED_FG})
			tasks(ui, s)
			tiles(ui, s)
			queue(ui, s)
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
