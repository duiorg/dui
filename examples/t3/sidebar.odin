package t3

import doui "../../doui"
import "core:fmt"
import "core:strings"

status_color :: proc(status: Status) -> doui.Color {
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

rel_time :: proc(t: f64) -> string {
	d := wall_now() - t
	if d < 60 {
		return "now"
	}
	if d < 3600 {
		return fmt.tprintf("%dm", int(d / 60))
	}
	if d < 86400 {
		return fmt.tprintf("%dh", int(d / 3600))
	}
	return fmt.tprintf("%dd", int(d / 86400))
}

thread_matches :: proc(t: ^Thread, query: string) -> bool {
	if len(query) == 0 {
		return true
	}
	return strings.contains(strings.to_lower(t.title, context.temp_allocator), query)
}

draw_search :: proc(ui: ^doui.Context, s: ^State) {
	focused := s.search_id != 0 && doui.focused(ui) == s.search_id
	if doui.row(
		ui,
		{
			width = doui.grow(),
			height = doui.fixed(30),
			align = .Center,
			gap = 6,
			padding = {10, 0, 6, 0},
			radius = 8,
			fill = C_BG,
			border = focused ? C_BORDER_HI : C_BORDER,
			border_width = 1,
		},
	) {
		doui.icon(ui, .Search, 13, C_MUTED)
		result := doui.field(
			ui,
			&s.search,
			{placeholder = "Search threads", label = "Search threads", width = doui.grow(), borderless = true},
		)
		s.search_id = result.id
		if focused && doui.key_pressed(ui, .Escape) {
			if strings.builder_len(s.search) > 0 {
				strings.builder_reset(&s.search)
			} else {
				doui.blur(ui)
			}
		}
		if strings.builder_len(s.search) > 0 {
			if icon_button_builtin(ui, .Close, "Clear search", 20) {
				strings.builder_reset(&s.search)
			}
		}
	}
}

icon_button_builtin :: proc(
	ui: ^doui.Context,
	icon: doui.Icon,
	label: string,
	size: f32,
	key: u64 = 0,
	loc := #caller_location,
) -> bool {
	box := button_box(label, false, true, key)
	box.width = doui.fixed(size)
	box.height = doui.fixed(size)
	box.padding = {}
	box.justify = .Center
	box.radius = 5
	if doui.box(ui, box, loc) {
		doui.icon(ui, icon, size * 0.5, doui.here(ui).hovered ? C_TEXT : C_MUTED)
	}
	return doui.interact(ui, ui.last_id).clicked
}

draw_thread_row :: proc(ui: ^doui.Context, s: ^State, t: ^Thread) {
	selected := t == s.selected
	fill: doui.Color
	if selected {
		fill = C_SELECTED
	}
	if doui.row(
		ui,
		{
			key = u64(uintptr(t)),
			width = doui.grow(),
			height = doui.fixed(28),
			align = .Center,
			gap = 8,
			padding = {18, 0, 10, 0},
			radius = 7,
			fill = fill,
			hover = {fill = selected ? C_SELECTED : C_HOVER},
			clickable = true,
			focusable = true,
			cursor = .Pointer,
			role = .Button,
			label = t.title,
		},
	) {
		hovered := doui.here(ui).hovered
		col := status_color(t.status)
		switch t.status {
		case .Running:
			glyph(ui, .Pulse, 12, col)
		case .Idle:
			glyph(ui, .Ring, 12, col)
		case .Done, .Error:
			glyph(ui, .Dot, 12, col)
		}
		text_color := C_TEXT_DIM
		if selected || hovered {
			text_color = C_TEXT
		}
		doui.text(ui, t.title, {size = 13, color = text_color, nowrap = true, ellipsis = true, width = doui.grow()})
		if t.status != .Running {
			doui.text(ui, rel_time(t.updated), {size = 11.5, color = C_FAINT, nowrap = true})
		}
	}
	if doui.interact(ui, ui.last_id).clicked {
		s.selected = t
		t.stick = true
		s.focus_composer = true
		if s.narrow {
			s.sidebar_open = false
		}
	}
}

draw_project :: proc(ui: ^doui.Context, s: ^State, p: ^Project, query: string) {
	count := 0
	for t in p.threads {
		if thread_matches(t, query) {
			count += 1
		}
	}
	if len(query) > 0 && count == 0 {
		return
	}
	open := p.expanded || len(query) > 0

	doui.scope(ui, p.name)
	if doui.row(
		ui,
		{
			width = doui.grow(),
			height = doui.fixed(28),
			align = .Center,
			gap = 8,
			padding = {6, 0, 4, 0},
			radius = 7,
			hover = {fill = C_HOVER},
			clickable = true,
			focusable = true,
			cursor = .Pointer,
			role = .Button,
			label = p.name,
		},
	) {
		hovered := doui.here(ui).hovered
		doui.icon(ui, open ? .Chevron_Down : .Chevron_Right, 11, C_FAINT)
		glyph(ui, .Folder, 12, C_MUTED)
		doui.text(ui, p.name, {size = 13, color = C_TEXT_DIM, nowrap = true, ellipsis = true, width = doui.grow()})
		if hovered {
			if icon_button_builtin(ui, .Plus, fmt.tprintf("New thread in %s", p.name), 20) {
				new_thread(s, p)
			}
		}
	}
	if doui.interact(ui, ui.last_id).clicked {
		p.expanded = !p.expanded
	}

	if open {
		for t in p.threads {
			if thread_matches(t, query) {
				draw_thread_row(ui, s, t)
			}
		}
	}
}

sidebar_width :: proc(ui: ^doui.Context, s: ^State) -> f32 {
	if s.narrow {
		return min(300, ui.size.x - 48)
	}
	return s.sidebar_w
}

draw_sidebar_overlay :: proc(ui: ^doui.Context, s: ^State) {
	open := doui.tween(ui, s.sidebar_open ? f32(1) : 0, {duration = 0.22, ease = doui.EASE_OUT})
	if open < 0.005 {
		return
	}
	if doui.box(
		ui,
		{
			position = .Absolute,
			width = doui.grow(),
			height = doui.grow(),
			fill = {0, 0, 0, u8(140 * open)},
			clickable = true,
			label = "Close sidebar",
		},
	) {
	}
	if doui.interact(ui, ui.last_id).clicked {
		s.sidebar_open = false
	}
	if doui.box(ui, {position = .Absolute, height = doui.grow()}) {
		draw_sidebar(ui, s)
	}
}

draw_sidebar :: proc(ui: ^doui.Context, s: ^State) {
	open := doui.tween(ui, s.sidebar_open ? f32(1) : 0, {duration = 0.22, ease = doui.EASE_OUT})
	if open < 0.005 {
		return
	}
	sidebar_w := sidebar_width(ui, s)
	shown_w := f32(int(sidebar_w * open + 0.5))

	if doui.box(ui, {width = doui.fixed(shown_w), height = doui.grow(), clip = true}) {
		if doui.column(
			ui,
			{
				width = doui.fixed(sidebar_w),
				height = doui.grow(),
				padding = {10, 0, 10, 0},
				fill = C_SIDEBAR,
				role = .Group,
				label = "Sidebar",
			},
		) {
			if doui.row(
				ui,
				{width = doui.grow(), height = doui.fixed(HEADER_H), align = .Center, gap = 8, padding = {6, 0, 0, 0}},
			) {
				doui.text(ui, "T3 Code", {size = 15, weight = .Bold})
				if doui.box(
					ui,
					{padding = {5, 1, 5, 1}, radius = 4, fill = C_CARD, border = C_BORDER, border_width = 1},
				) {
					doui.text(ui, "ALPHA", {size = 9.5, weight = .Bold, color = C_MUTED})
				}
				doui.spacer(ui)
				if icon_button(ui, .Sidebar, "Hide sidebar") {
					s.sidebar_open = false
				}
			}

			new_box := button_box("New thread")
			new_box.width = doui.grow()
			new_box.height = doui.fixed(32)
			if doui.box(ui, new_box) {
				doui.icon(ui, .Plus, 12, C_TEXT_DIM)
				doui.text(ui, "New thread", {size = 13})
				doui.spacer(ui)
				doui.text(ui, ui.host.platform == .Mac ? "⌘N" : "Ctrl+N", {size = 12, color = C_FAINT})
			}
			if doui.interact(ui, ui.last_id).clicked {
				new_thread(s, s.selected.project)
			}
			doui.gap(ui, 8)
			draw_search(ui, s)
			doui.gap(ui, 14)

			if doui.row(ui, {width = doui.grow(), align = .Center, padding = {6, 0, 4, 0}}) {
				doui.text(ui, "PROJECTS", {size = 10.5, weight = .Bold, color = C_FAINT})
				doui.spacer(ui)
				if icon_button_builtin(ui, .Plus, "Add project", 20) {
					toast(ui, s, "Add project: pick a folder (not implemented)")
				}
			}
			doui.gap(ui, 4)

			query := strings.to_lower(strings.trim_space(strings.to_string(s.search)), context.temp_allocator)
			if doui.scroll(
				ui,
				{width = doui.grow(), height = doui.grow(), gap = 2, role = .Scroll_Area, label = "Threads"},
			) {
				for p in s.projects {
					draw_project(ui, s, p, query)
				}
			}

			doui.divider(ui)
			settings := button_box("Settings", false, true)
			settings.width = doui.grow()
			settings.height = doui.fixed(32)
			if doui.box(ui, settings) {
				hovered := doui.here(ui).hovered
				glyph(ui, .Gear, 14, hovered ? C_TEXT : C_MUTED)
				doui.text(ui, "Settings", {size = 13, color = hovered ? C_TEXT : C_TEXT_DIM})
			}
			if doui.interact(ui, ui.last_id).clicked {
				toast(ui, s, "Settings panel coming soon")
			}
			doui.gap(ui, 9)
		}

		if s.narrow {
			return
		}
		edge_color: doui.Color = C_BORDER
		if doui.box(
			ui,
			{
				position = .Absolute,
				offset = {shown_w - 6, 0},
				width = doui.fixed(6),
				height = doui.grow(),
				clickable = true,
				cursor = .Resize_EW,
				dir = .Row,
				justify = .End,
			},
		) {
			edge := doui.here(ui)
			if edge.pressed {
				edge_color = C_ACCENT
				x := doui.pointer_pos(ui).x
				if !s.resizing {
					s.resizing = true
					s.resize_grab = x - s.sidebar_w
				}
				s.sidebar_w = clamp(x - s.resize_grab, SIDEBAR_MIN, SIDEBAR_MAX)
			} else {
				s.resizing = false
			}
			doui.leaf(ui, {width = doui.fixed(1), height = doui.grow(), fill = edge_color})
		}
	}
}
