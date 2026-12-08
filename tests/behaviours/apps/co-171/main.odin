package co171

import "core:fmt"
import "libs:dui"

Chip :: struct {
	name: string,
}

Row :: struct {
	name: string,
	on:   bool,
}

State :: struct {
	tasks:    [dynamic]string,
	done:     [dynamic]string,
	long:     [dynamic]Row,
	status:   string,
	buf:      [160]u8,
	tasks_id: dui.Id,
}

set_status :: proc(state: ^State, format: string, args: ..any) {
	state.status = fmt.bprintf(state.buf[:], format, ..args)
}

move :: proc(list: ^[dynamic]$T, result: dui.Reorder) {
	if !result.moved do return

	item := list[result.from]
	ordered_remove(list, result.from)
	inject_at(list, result.to, item)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow()}) {
			dui.heading(ui, "Drag")
			status_text := state.status
			if state.status == "" {
				status_text = "Drag Chip or a task."
			}
			dui.muted(ui, status_text)

			if dui.row(ui, {gap = 16, width = dui.grow()}) {
				if dui.column(ui, {gap = 8, width = dui.fixed(240)}) {
					dui.button(ui, "Chip")
					dui.drag_source(ui, Chip{name = "Chip"})
				}

				result: dui.Reorder
				tasks := dui.Box {
					gap          = 4,
					width        = dui.fixed(240),
					padding      = dui.all(6),
					radius       = 8,
					border       = BORDER,
					border_width = 1,
					role         = .Group,
					label        = "Tasks",
					clickable    = true,
				}
				if dui.reorder(ui, &result, tasks) {
					for task, task_idx in state.tasks {
						dui.scope(ui, task)
						row := dui.Box {
							dir     = .Row,
							gap     = 8,
							width   = dui.grow(),
							padding = dui.all(8),
							radius  = 6,
							fill    = BG,
							role    = .Group,
							label   = task,
						}
						if dui.reorder_item(ui, task_idx, row) {
							dui.text(ui, task)
						}
					}
				}
				state.tasks_id = ui.last_id

				if chip, ok := dui.drop_target(ui, Chip); ok {
					append(&state.tasks, chip.name)
					set_status(state, "Tasks: added %s", chip.name)
				}
				if result.moved {
					set_status(state, "Tasks: moved %d to %d", result.from, result.to)
				}
				move(&state.tasks, result)

				if dui.column(ui, {gap = 8, width = dui.fixed(240)}) {
					done := dui.Box {
						gap          = 4,
						padding      = dui.all(6),
						radius       = 8,
						border       = BORDER,
						border_width = 1,
						role         = .Group,
						label        = "Done",
						clickable    = true,
						width        = dui.grow(),
						height       = dui.fixed(120),
					}
					if dui.box(ui, done) {
						for item in state.done {
							dui.text(ui, item)
						}
					}
					drag, drag_ok := dui.drop_target(ui, dui.Reorder_Drag)
					if drag_ok && drag.list == state.tasks_id && drag.index < len(state.tasks) {
						dragged_task := state.tasks[drag.index]
						append(&state.done, dragged_task)
						set_status(state, "Done: got %s", dragged_task)
						ordered_remove(&state.tasks, drag.index)
					}

					locked := dui.Box {
						padding      = dui.all(8),
						radius       = 8,
						border       = BORDER,
						border_width = 1,
						disabled     = true,
						role         = .Group,
						label        = "Locked",
						clickable    = true,
					}
					if dui.box(ui, locked) {
						dui.text(ui, "Locked")
					}
					if _, ok := dui.drop_target(ui, dui.Reorder_Drag); ok {
						set_status(state, "Locked: dropped")
					}
				}
			}

			dui.heading(ui, "Long list", 14)
			if dui.scroll(
				ui,
				{
					height = dui.fixed(200),
					width = dui.fixed(240),
					label = "Long",
					role = .Scroll_Area,
				},
			) {
				long: dui.Reorder
				if dui.reorder(ui, &long, {gap = 2, width = dui.grow()}) {
					for row, row_idx in state.long {
						dui.scope(ui, row.name)
						line := dui.Box {
							dir   = .Row,
							gap   = 6,
							align = .Center,
							width = dui.grow(),
							role  = .Group,
							label = row.name,
						}
						if dui.reorder_item(ui, row_idx, line) {
							dui.checkbox(ui, row.name, &state.long[row_idx].on)
						}
					}
				}
				move(&state.long, long)
			}
		}
	}
}

BG :: dui.Color{0xff, 0xff, 0xff, 255}
BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}

main :: proc() {
	state: State
	append(&state.tasks, "Alpha", "Beta", "Gamma", "Delta")
	for i in 1 ..= 30 {
		append(&state.long, Row{name = fmt.aprintf("Row %02d", i)})
	}

	dui.run({title = "Drag", size = {760, 800}}, app, &state)
}
