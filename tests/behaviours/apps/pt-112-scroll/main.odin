package pt_112_scroll

import "core:fmt"
import "libs:dui"

Row_Drag :: struct {
	name: string,
}

State :: struct {
	presses:    int,
	zoom:       int,
	log_lines:  int,
	feed:       [dynamic]int,
	next_feed:  int,
	view:       int,
	level:      f32,
	pick:       dui.Selection,
	short_pick: dui.Selection,
	contain:    bool,
	scroll_a:   dui.Id,
	page:       int,
	refreshing: bool,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(16), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Scrolling")
		dui.text(ui, "Plain note")
		dui.text(ui, fmt.tprintf("Presses: %d", state.presses))
		state.page = max(1, state.page + dui.navigated(ui))
		dui.text(ui, fmt.tprintf("Page: %d", state.page))

		if dui.row(ui, {gap = 16, row_gap = 16, wrap = true, width = dui.grow()}) {
			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Scroll A"},
			) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					name := fmt.tprintf("A %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}
			state.scroll_a = ui.last_id

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Scroll B"},
			) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					name := fmt.tprintf("B %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Keys area"},
				keys = .Page,
			) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					name := fmt.tprintf("Key %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Slider area"},
				keys = .Page,
			) {
				dui.slider(ui, &state.level, {min = 0, max = 100, step = 1, width = dui.grow(), label = "Level"})
				for i in 1 ..= 30 {
					dui.scope(ui, i)
					name := fmt.tprintf("Slide %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Tab list"},
			) {
				for i in 1 ..= 20 {
					dui.scope(ui, i)
					if dui.button(ui, fmt.tprintf("Item %d", i), {width = dui.grow()}).clicked {}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Touch list"},
			) {
				for i in 1 ..= 30 {
					dui.scope(ui, i)
					if dui.button(ui, fmt.tprintf("Touch %d", i), {width = dui.grow()}).clicked {
						state.presses += 1
					}
				}
			}

			if dui.column(ui, {gap = 8, width = dui.fixed(330)}) {
				if dui.button(ui, "Insert above", {width = dui.fixed(120)}).clicked {
					state.next_feed += 1
					inject_at(&state.feed, 0, state.next_feed)
				}
				if dui.scroll(
					ui,
					{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Feed"},
				) {
					for id in state.feed {
						dui.scope(ui, id)
						name := fmt.tprintf("Feed %d", id)
						if dui.box(
							ui,
							{
								width = dui.grow(),
								height = dui.fixed(40),
								role = .Group,
								label = name,
								padding = dui.all(8),
							},
						) {
							dui.text(ui, name)
						}
					}
				}
			}

			if dui.column(ui, {gap = 8, width = dui.fixed(220)}) {
				if dui.button(ui, "Add line", {width = dui.fixed(120)}).clicked {
					state.log_lines += 1
				}
				if dui.scroll(
					ui,
					{width = dui.fixed(220), height = dui.fixed(200), role = .Scroll_Area, label = "Log"},
					follow = true,
				) {
					for i in 1 ..= state.log_lines {
						dui.scope(ui, i)
						name := fmt.tprintf("Log %d", i)
						if dui.box(
							ui,
							{
								width = dui.grow(),
								height = dui.fixed(40),
								role = .Group,
								label = name,
								padding = dui.all(8),
							},
						) {
							dui.text(ui, name)
						}
					}
				}
			}

			if dui.column(ui, {gap = 8, width = dui.fixed(220)}) {
				show_label := "Show A"
				if state.view == 0 {
					show_label = "Show B"
				}
				if dui.button(ui, show_label, {width = dui.fixed(120)}).clicked {
					state.view = 1 - state.view
				}
				if dui.scroll(
					ui,
					{width = dui.fixed(200), height = dui.fixed(200), role = .Scroll_Area, label = "Pane"},
				) {
					for i in 1 ..= 40 {
						dui.scope(ui, i)
						pane_side := "Second"
						if state.view == 0 {
							pane_side = "First"
						}
						name := fmt.tprintf("%s pane %d", pane_side, i)
						if dui.box(
							ui,
							{
								width = dui.grow(),
								height = dui.fixed(40),
								role = .Group,
								label = name,
								padding = dui.all(8),
							},
						) {
							dui.text(ui, name)
						}
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Bounce"},
			) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					name := fmt.tprintf("Bounce %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}
			if dui.pulled(ui, ui.last_id) {
				state.refreshing = true
			}
			if state.refreshing {
				dui.text(ui, "Refreshing")
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(80), role = .Scroll_Area, label = "Short bounce"},
			) {
				for i in 1 ..= 1 {
					dui.scope(ui, i)
					name := fmt.tprintf("Short row %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.listbox_multi(
				ui,
				&state.pick,
				{label = "Pick list", width = dui.fixed(170), height = dui.fixed(200)},
			) {
				for i in 1 ..= 20 {
					dui.option(ui, fmt.tprintf("Pick %d", i), {key = u64(i)})
				}
			}

			if dui.listbox_multi(
				ui,
				&state.short_pick,
				{label = "Short pick", width = dui.fixed(170), height = dui.fixed(80)},
			) {
				for i in 1 ..= 5 {
					dui.option(ui, fmt.tprintf("Short %d", i), {key = u64(i)})
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Long list"},
			) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					name := fmt.tprintf("Long %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
					dui.drag_source(ui, Row_Drag{name})
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(220), height = dui.fixed(300), role = .Scroll_Area, label = "Drag outer"},
			) {
				for i in 1 ..= 3 {
					dui.scope(ui, i)
					name := fmt.tprintf("DO %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
					dui.drag_source(ui, Row_Drag{name})
				}
				if dui.scroll(
					ui,
					{width = dui.grow(), height = dui.fixed(120), role = .Scroll_Area, label = "Drag inner"},
				) {
					for i in 1 ..= 20 {
						dui.scope(ui, 100 + i)
						name := fmt.tprintf("DI %d", i)
						if dui.box(
							ui,
							{
								width = dui.grow(),
								height = dui.fixed(40),
								role = .Group,
								label = name,
								padding = dui.all(8),
							},
						) {
							dui.text(ui, name)
						}
						dui.drag_source(ui, Row_Drag{name})
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(420), height = dui.fixed(240), role = .Scroll_Area, label = "Outer"},
				horizontal = true,
			) {
				if dui.column(ui, {width = dui.fixed(480), gap = 6}) {
					for i in 1 ..= 2 {
						dui.scope(ui, i)
						if dui.button(ui, fmt.tprintf("Outer %d", i), {width = dui.grow()}).clicked {}
					}
					if dui.scroll(
						ui,
						{width = dui.grow(), height = dui.fixed(120), role = .Scroll_Area, label = "Inner"},
						contain = state.contain,
					) {
						for i in 1 ..= 30 {
							dui.scope(ui, 200 + i)
							if dui.button(ui, fmt.tprintf("Inner %d", i), {width = dui.grow()}).clicked {}
						}
					}
					for i in 3 ..= 12 {
						dui.scope(ui, i)
						if dui.button(ui, fmt.tprintf("Outer %d", i), {width = dui.grow()}).clicked {}
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(260), height = dui.fixed(240), role = .Scroll_Area, label = "Board"},
				horizontal = true,
			) {
				if dui.box(
					ui,
					{width = dui.fixed(500), height = dui.fixed(500), role = .Group, label = "Board content"},
				) {
					dui.text(ui, "Board")
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(240), role = .Scroll_Area, label = "Vertical"},
			) {
				for i in 1 ..= 30 {
					dui.scope(ui, i)
					name := fmt.tprintf("Vert %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(220), height = dui.fixed(240), role = .Scroll_Area, label = "Chart host"},
			) {
				for i in 1 ..= 2 {
					dui.scope(ui, i)
					name := fmt.tprintf("Host %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
				dui.text(ui, fmt.tprintf("Zoom: %d%%", 100 + 10 * state.zoom))
				region := dui.region_bare(
					ui,
					{width = dui.fixed(200), height = dui.fixed(160), role = .Group, label = "Chart"},
				)
				if region.wheel.y != 0 && (.Ctrl in region.mods || .Cmd in region.mods) {
					if region.wheel.y < 0 {
						state.zoom += 1
					} else {
						state.zoom -= 1
					}
				} else {
					dui.pass_wheel(ui, region)
				}
				for i in 3 ..= 12 {
					dui.scope(ui, i)
					name := fmt.tprintf("Host %d", i)
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = name,
							padding = dui.all(8),
						},
					) {
						dui.text(ui, name)
					}
				}
			}

			if dui.column(ui, {gap = 8}) {
				dui.checkbox(ui, "Contain overscroll", &state.contain)
				if dui.button(ui, "Jump to 500").clicked {
					dui.scroll_to(ui, state.scroll_a, {0, 500})
				}
			}

			if dui.scroll(
				ui,
				{width = dui.fixed(170), height = dui.fixed(200), role = .Scroll_Area, label = "Sticky list"},
			) {
				sticky := dui.Box {
					position = .Sticky,
					width    = dui.grow(),
					padding  = dui.all(6),
					fill     = dui.rgb(0xe5e7eb),
					role     = .Group,
					label    = "Sticky header",
				}
				if dui.row(ui, sticky) {
					dui.text(ui, "Entries")
				}
				for i in 1 ..= 20 {
					dui.scope(ui, i)
					dui.button(ui, fmt.tprintf("Entry %d", i), {width = dui.grow()})
				}
			}
		}
	}
}

main :: proc() {
	state: State
	state.log_lines = 10
	for id in 1 ..= 30 {
		append(&state.feed, id)
	}
	state.next_feed = 30
	dui.run({title = "Scroll lab", size = {1280, 1400}}, app, &state)
}
