package t3

import "core:fmt"
import "core:strings"
import "libs:dui"

status_color :: proc(status: Status) -> dui.Color {
	switch status {
	case .Running:
		return C_ACCENT
	case .Done:
		return C_GREEN
	case .Error:
		return C_RED
	case .Idle:
		return C_FAINT
	}
	return C_FAINT
}

rel_time :: proc(timestamp: f64) -> string {
	age := wall_now() - timestamp
	if age < 60 do return "now"
	if age < 3600 do return fmt.tprintf("%dm", int(age / 60))
	if age < 86400 do return fmt.tprintf("%dh", int(age / 3600))

	return fmt.tprintf("%dd", int(age / 86400))
}

thread_matches :: proc(thread: ^Thread, query: string) -> bool {
	if len(query) == 0 do return true

	return strings.contains(strings.to_lower(thread.title, context.temp_allocator), query)
}

draw_search :: proc(ui: ^dui.UI, state: ^State) {
	focused := state.search_id != 0 && ui.focus == state.search_id

	search_border := C_BORDER
	if focused do search_border = C_BORDER_HI

	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(30),
			align = .Center,
			gap = 6,
			padding = {10, 0, 6, 0},
			radius = 8,
			fill = C_BG,
			border = search_border,
			border_width = 1,
		},
	) {
		dui.icon(ui, .Search, 13, C_MUTED)
		result := dui.field(
			ui,
			&state.search,
			{
				placeholder = "Search threads",
				label = "Search threads",
				width = dui.grow(),
				borderless = true,
			},
		)
		state.search_id = result.id
		if focused && dui.key_pressed(ui, .Escape) {
			if strings.builder_len(state.search) > 0 {
				strings.builder_reset(&state.search)
			} else {
				dui.blur(ui)
			}
		}
		if strings.builder_len(state.search) > 0 {
			if icon_button_builtin(ui, .Close, "Clear search", 20) {
				strings.builder_reset(&state.search)
			}
		}
	}
}

icon_button_builtin :: proc(
	ui: ^dui.UI,
	icon: dui.Icon,
	label: string,
	size: f32,
	key: u64 = 0,
	loc := #caller_location,
) -> bool {
	style := ui.styles.button
	style.sizes[.Icon] = {size, 0}
	style.icon_size = size * 0.5
	style.radius = 5
	return dui.icon_button(ui, icon, label, {key = key, style = &style}, loc).clicked
}

draw_thread_row :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	selected := thread == state.selected
	fill: dui.Color
	if selected do fill = C_SELECTED

	hover_fill := C_HOVER
	if selected do hover_fill = C_SELECTED

	if dui.row(
		ui,
		{
			key = thread.id,
			width = dui.grow(),
			height = dui.fixed(28),
			align = .Center,
			gap = 8,
			padding = {18, 0, 10, 0},
			radius = 7,
			fill = fill,
			hover = {fill = hover_fill},
			clickable = true,
			focusable = true,
			cursor = .Pointer,
			role = .Button,
			label = thread.title,
		},
	) {
		hovered := dui.here(ui).hovered
		dot_color := status_color(thread.status)
		switch thread.status {
		case .Running:
			glyph(ui, .Pulse, 12, dot_color)
		case .Idle:
			glyph(ui, .Ring, 12, dot_color)
		case .Done, .Error:
			glyph(ui, .Dot, 12, dot_color)
		}
		text_color := C_TEXT_DIM
		if selected || hovered do text_color = C_TEXT

		dui.text(
			ui,
			thread.title,
			{size = 13, color = text_color, nowrap = true, ellipsis = true, width = dui.grow()},
		)
		if thread.status != .Running {
			updated := rel_time(thread.updated)
			dui.a11y_info(ui).description = updated
			dui.text(ui, updated, {size = 11.5, color = C_FAINT, nowrap = true})
		}
	}
	if dui.interact(ui, ui.last_id).clicked {
		state.selected = thread
		thread.stick = true
		state.focus_composer = true
		if state.narrow {
			state.sidebar_open = false
		}
	}
}

draw_project :: proc(ui: ^dui.UI, state: ^State, project: ^Project, query: string) {
	count := 0
	for thread in project.threads {
		if thread_matches(thread, query) {
			count += 1
		}
	}
	if len(query) > 0 && count == 0 do return

	expanded := project.expanded || len(query) > 0

	dui.scope(ui, project.name)
	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(28),
			align = .Center,
			gap = 8,
			padding = {6, 0, 4, 0},
			radius = 7,
			hover = {fill = C_HOVER},
			clickable = true,
			focusable = true,
			cursor = .Pointer,
			role = .Button,
			label = project.name,
		},
	) {
		hovered := dui.here(ui).hovered

		chevron := dui.Icon.Chevron_Right
		if expanded do chevron = .Chevron_Down

		dui.icon(ui, chevron, 11, C_FAINT)
		glyph(ui, .Folder, 12, C_MUTED)
		dui.text(
			ui,
			project.name,
			{size = 13, color = C_TEXT_DIM, nowrap = true, ellipsis = true, width = dui.grow()},
		)
		if hovered {
			if icon_button_builtin(ui, .Plus, fmt.tprintf("New thread in %s", project.name), 20) {
				new_thread(state, project)
			}
		}
	}
	if dui.interact(ui, ui.last_id).clicked {
		project.expanded = !project.expanded
	}

	if expanded {
		for thread in project.threads {
			if thread_matches(thread, query) {
				draw_thread_row(ui, state, thread)
			}
		}
	}
}

sidebar_width :: proc(ui: ^dui.UI, state: ^State) -> f32 {
	if state.narrow do return min(300, ui.size.x - 48)

	return state.sidebar_w
}

draw_sidebar_overlay :: proc(ui: ^dui.UI, state: ^State) {
	tween_target: f32 = 0
	if state.sidebar_open do tween_target = 1

	open_amount := dui.tween(ui, tween_target, {duration = 0.22, ease = dui.EASE_OUT})
	if open_amount < 0.005 do return

	if dui.box(
		ui,
		{
			position = .Absolute,
			width = dui.grow(),
			height = dui.grow(),
			fill = {0, 0, 0, u8(140 * open_amount)},
			clickable = true,
			label = "Close sidebar",
		},
	) {
	}
	if dui.interact(ui, ui.last_id).clicked {
		state.sidebar_open = false
	}
	if dui.box(ui, {position = .Absolute, height = dui.grow()}) {
		draw_sidebar(ui, state)
	}
}

draw_sidebar :: proc(ui: ^dui.UI, state: ^State) {
	tween_target: f32 = 0
	if state.sidebar_open do tween_target = 1

	open_amount := dui.tween(ui, tween_target, {duration = 0.22, ease = dui.EASE_OUT})
	if open_amount < 0.005 do return

	sidebar_w := sidebar_width(ui, state)
	shown_w := f32(int(sidebar_w * open_amount + 0.5))

	if dui.box(ui, {width = dui.fixed(shown_w), height = dui.grow(), clip = true}) {
		if dui.column(
			ui,
			{
				width = dui.fixed(sidebar_w),
				height = dui.grow(),
				padding = {10, 0, 10, 0},
				fill = C_SIDEBAR,
				role = .Group,
				label = "Sidebar",
			},
		) {
			if dui.row(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(HEADER_H),
					align = .Center,
					gap = 8,
					padding = {6, 0, 0, 0},
				},
			) {
				dui.text(ui, "T3 Code", {size = 15, weight = .Bold})
				if dui.box(
					ui,
					{
						padding = {5, 1, 5, 1},
						radius = 4,
						fill = C_CARD,
						border = C_BORDER,
						border_width = 1,
					},
				) {
					dui.text(ui, "ALPHA", {size = 9.5, weight = .Bold, color = C_MUTED})
				}
				dui.spacer(ui)
				if icon_button(ui, .Sidebar, "Hide sidebar") {
					state.sidebar_open = false
				}
			}

			new_box := button_box("New thread")
			new_box.width = dui.grow()
			new_box.height = dui.fixed(32)
			if dui.box(ui, new_box) {
				dui.icon(ui, .Plus, 12, C_TEXT_DIM)
				dui.text(ui, "New thread", {size = 13})
				dui.spacer(ui)

				new_shortcut := "Ctrl+N"
				if ui.host.platform == .Mac do new_shortcut = "⌘N"

				dui.text(ui, new_shortcut, {size = 12, color = C_FAINT})
			}
			if dui.interact(ui, ui.last_id).clicked {
				new_thread(state, state.selected.project)
			}
			dui.gap(ui, 8)
			draw_search(ui, state)
			dui.gap(ui, 14)

			if dui.row(ui, {width = dui.grow(), align = .Center, padding = {6, 0, 4, 0}}) {
				dui.text(ui, "PROJECTS", {size = 10.5, weight = .Bold, color = C_FAINT})
				dui.spacer(ui)
				if icon_button_builtin(ui, .Plus, "Add project", 20) {
					toast(ui, state, "Add project: pick a folder (not implemented)")
				}
			}
			dui.gap(ui, 4)

			search_text := strings.to_string(state.search)
			trimmed_search := strings.trim_space(search_text)
			query := strings.to_lower(trimmed_search, context.temp_allocator)
			if dui.scroll(
				ui,
				{
					width = dui.grow(),
					height = dui.grow(),
					gap = 2,
					role = .Scroll_Area,
					label = "Threads",
				},
			) {
				for project in state.projects {
					draw_project(ui, state, project, query)
				}
			}

			dui.divider(ui)
			settings := button_box("Settings", false, true)
			settings.width = dui.grow()
			settings.height = dui.fixed(32)
			if dui.box(ui, settings) {
				hovered := dui.here(ui).hovered

				gear_color := C_MUTED
				if hovered do gear_color = C_TEXT
				settings_color := C_TEXT_DIM
				if hovered do settings_color = C_TEXT

				glyph(ui, .Gear, 14, gear_color)
				dui.text(ui, "Settings", {size = 13, color = settings_color})
			}
			if dui.interact(ui, ui.last_id).clicked {
				toast(ui, state, "Settings panel coming soon")
			}
			dui.gap(ui, 9)
		}

		if state.narrow do return

		edge_color: dui.Color = C_BORDER
		if dui.box(
			ui,
			{
				position = .Absolute,
				offset = {shown_w - 6, 0},
				width = dui.fixed(6),
				height = dui.grow(),
				clickable = true,
				cursor = .Resize_EW,
				dir = .Row,
				justify = .End,
			},
		) {
			edge := dui.here(ui)
			if edge.pressed {
				edge_color = C_ACCENT
				x := dui.pointer_pos(ui).x
				if !state.resizing {
					state.resizing = true
					state.resize_grab = x - state.sidebar_w
				}
				resized_w := clamp(x - state.resize_grab, SIDEBAR_MIN, SIDEBAR_MAX)
				// What is above is built already, so the frame starts over.
				if resized_w != state.sidebar_w do ui.dirty = true
				state.sidebar_w = resized_w
			} else {
				state.resizing = false
			}
			dui.leaf(ui, {width = dui.fixed(1), height = dui.grow(), fill = edge_color})
		}
	}
}
