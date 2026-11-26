package reorder

import "core:fmt"
import "libs:doui"

Tile :: struct {
	name:  string,
	color: doui.Color,
}

State :: struct {
	tasks:    [dynamic]string,
	tiles:    [dynamic]Tile,
	queue:    [dynamic]string,
	free:     bool,
	cancel:   bool,
	status:   string,
	buf:      [128]u8,
	queue_id: doui.Id,
}

move :: proc(list: ^[dynamic]$T, result: doui.Reorder) {
	if !result.moved do return

	item := list[result.from]
	ordered_remove(list, result.from)
	inject_at(list, result.to, item)
}

section :: proc(ui: ^doui.Context, title, note: string) {
	doui.gap(ui, 8)
	doui.text(ui, title, {weight = .Bold, size = 16})
	doui.muted(ui, note)
}

status :: proc(s: ^State, name: string, result: doui.Reorder) {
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

tasks :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"List",
		"reorder wraps the list, reorder_item each row. The dragged row follows the pointer on one axis and the others slide out of the way. Escape cancels.",
	)
	result: doui.Reorder
	list := doui.Box {
		gap          = 4,
		width        = doui.fixed(360),
		padding      = doui.all(4),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		role         = .Group,
		label        = "Tasks",
	}
	if doui.reorder(ui, &result, list) {
		for task, i in s.tasks {
			doui.scope(ui, task)
			row := doui.Box {
				dir = .Row,
				gap = 8,
				align = .Center,
				width = doui.grow(),
				padding = {8, 8, 8, 8},
				radius = 6,
				fill = BG,
				hover = {fill = MUTED},
				cursor = .Grab,
				role = .Group,
				label = task,
			}
			if doui.reorder_item(ui, i, row) {
				doui.icon(ui, .Grip, 14, MUTED_FG)
				doui.text(ui, task)
			}
		}
	}
	status(s, "List", result)
	move(&s.tasks, result)
}

tiles :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Wrapping grid", "On a wrap row or a grid, reorder finds the slot under the pointer in 2D.")
	result: doui.Reorder
	grid := doui.Box {
		dir     = .Row,
		wrap    = true,
		gap     = 10,
		row_gap = 10,
		width   = doui.fixed(460),
		role    = .Group,
		label   = "Tiles",
	}
	if doui.reorder(ui, &result, grid) {
		for tile, i in s.tiles {
			doui.scope(ui, tile.name)
			card := doui.Box {
				width = doui.fixed(80),
				height = doui.fixed(80),
				radius = 12,
				fill = tile.color,
				align = .Center,
				justify = .Center,
				cursor = .Grab,
				text = {color = doui.rgb(0xffffff), weight = .Bold},
				role = .Group,
				label = tile.name,
			}
			if doui.reorder_item(ui, i, card) {
				doui.text(ui, tile.name)
			}
		}
	}
	status(s, "Grid", result)
	move(&s.tiles, result)
}

queue :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Options and a custom preview",
		"threshold is how far the pointer moves before a drag starts. free lets the preview leave the list, cancel_outside makes a drop outside it cancel. drag_preview draws your own preview.",
	)
	if doui.row(ui, {gap = 16}) {
		doui.checkbox(ui, "free", &s.free)
		doui.checkbox(ui, "cancel_outside", &s.cancel)
	}
	result: doui.Reorder
	list := doui.Box {
		dir     = .Row,
		gap     = 8,
		padding = doui.all(8),
		radius  = 8,
		fill    = MUTED,
		role    = .Group,
		label   = "Queue",
	}
	if doui.reorder(ui, &result, list, {threshold = 8, free = s.free, cancel_outside = s.cancel}) {
		for song, i in s.queue {
			doui.scope(ui, song)
			chip := doui.Box {
				padding      = {12, 8, 12, 8},
				radius       = 999,
				fill         = BG,
				border       = BORDER,
				border_width = 1,
				cursor       = .Grab,
				role         = .Group,
				label        = song,
			}
			if doui.reorder_item(ui, i, chip) {
				doui.text(ui, song, {nowrap = true})
			}
		}
	}
	s.queue_id = ui.last_id
	status(s, "Queue", result)

	preview := doui.Drag_Preview {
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
	if drag, ok := doui.dragging(ui, doui.Reorder_Drag); ok && drag.list == s.queue_id && drag.index < len(s.queue) {
		if doui.drag_preview(ui, preview) {
			doui.icon(ui, .Grip, 14, PRIMARY_FG)
			doui.text(ui, s.queue[drag.index], {nowrap = true})
		}
	}
	move(&s.queue, result)
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.scroll(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {padding = doui.all(24), gap = 10, width = doui.grow()}) {
			doui.heading(ui, "Reorder")
			doui.text(ui, s.status == "" ? "Drag anything below." : s.status, {color = MUTED_FG})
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
		append(&state.tiles, Tile{name = fmt.aprintf("%c", 'A' + i), color = doui.rgb(color)})
	}
	append(&state.queue, "Intro", "Verse", "Chorus", "Bridge", "Outro")
	doui.run({title = "Reorder", size = {760, 900}}, app, &state)
}

BG :: doui.Color{0xff, 0xff, 0xff, 255}
BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: doui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: doui.Color{0xfa, 0xfa, 0xfa, 255}
SHADOW :: doui.Color{0, 0, 0, 40}
