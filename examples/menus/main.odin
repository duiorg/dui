package menus

import "core:fmt"
import "libs:dui"

COPY :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/></svg>`
TRASH :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18M8 6V4h8v2M6 6l1 14h10l1-14"/></svg>`
SHARE :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12v8h16v-8M12 3v13M7 8l5-5 5 5"/></svg>`
TICK :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 12"><path d="M2 6.5l2.5 2.5L10 3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`

Shape :: struct {
	at:     dui.Vec2,
	color:  dui.Color,
	square: bool,
}

State :: struct {
	last:    string,
	grid:    bool,
	rulers:  bool,
	snap:    bool,
	color:   int,
	shapes:  [dynamic]Shape,
	menu_at: dui.Vec2,
	quiet:   dui.Menu_Style,
	styled:  bool,
}

COLORS := [?]dui.Color {
	{0xef, 0x44, 0x44, 255},
	{0xf5, 0x9e, 0x0b, 255},
	{0x22, 0xc5, 0x5e, 255},
	{0x3b, 0x82, 0xf6, 255},
	{0xa8, 0x55, 0xf7, 255},
}
COLOR_NAMES := [?]string{"Red", "Amber", "Green", "Blue", "Purple"}

section :: proc(ui: ^dui.Context, title, note: string) {
	dui.gap(ui, 8)
	dui.text(ui, title, {weight = .Bold, size = 16})
	dui.muted(ui, note)
}

menubar :: proc(ui: ^dui.Context, s: ^State) {
	if dui.menubar(ui) {
		if dui.menubar_menu(ui, "File") {
			if dui.menu_item(ui, "New", {shortcut = "⌘N", icon = .Plus}) {
				s.last = "New"
			}
			if dui.menu_item(ui, "Share…", {icon_svg = SHARE}) {
				s.last = "Share"
			}
			dui.menu_separator(ui)
			if dui.submenu(ui, "Export") {
				if dui.menu_item(ui, "PNG") {
					s.last = "Export PNG"
				}
				if dui.menu_item(ui, "SVG") {
					s.last = "Export SVG"
				}
			}
		}
		if dui.menubar_menu(ui, "View") {
			dui.menu_check(ui, "Grid", &s.grid, {shortcut = "⌘'"})
			dui.menu_check(ui, "Rulers", &s.rulers)
			dui.menu_check(ui, "Snap to grid", &s.snap, {disabled = !s.grid})
		}
	}
}

dropdowns :: proc(ui: ^dui.Context, s: ^State) {
	section(
		ui,
		"Item icons and custom items",
		"Items take icon, icon_svg or icon_image. menu_item_begin, then your content, menu_item_text to place the label, then menu_item_end.",
	)
	if dui.row(ui, {gap = 12}) {
		if dui.menu(ui, dui.menu_button(ui, "Edit")) {
			dui.menu_label(ui, "Clipboard")
			if dui.menu_item(ui, "Copy", {icon_svg = COPY, shortcut = "⌘C"}) {
				s.last = "Copy"
			}
			if dui.menu_item(ui, "Share", {icon_svg = SHARE}) {
				s.last = "Share"
			}
			if dui.menu_item(ui, "Paste", {icon = .Plus, disabled = true, shortcut = "⌘V"}) {
				s.last = "Paste"
			}
			dui.menu_separator(ui)
			if dui.menu_item(ui, "Delete", {icon_svg = TRASH, danger = true, shortcut = "⌫"}) {
				s.last = "Delete"
			}
		}

		if dui.menu(ui, dui.menu_button(ui, fmt.tprintf("Color: %s", COLOR_NAMES[s.color]), {variant = .Outline})) {
			for name, i in COLOR_NAMES {
				dui.scope(ui, i)
				picked := dui.menu_item_begin(ui, name, {checked = s.color == i})
				swatch := dui.Box {
					width  = dui.fixed(14),
					height = dui.fixed(14),
					radius = 7,
					fill   = COLORS[i],
				}
				if dui.box(ui, swatch) {}
				dui.menu_item_text(ui)
				if i == 3 {
					dui.badge(ui, "Default")
				}
				dui.menu_item_end(ui)
				if picked {
					s.color = i
					s.last = fmt.tprintf("Color %s", name)
				}
			}
		}
	}
}

styled :: proc(ui: ^dui.Context, s: ^State) {
	if !s.styled {
		s.styled = true
		s.quiet = ui.styles.menu
		s.quiet.check_trailing = true
		s.quiet.tick_svg = TICK
		s.quiet.tick_inset = 1
		s.quiet.check = RING
		s.quiet.icon = MUTED_FG
		s.quiet.icon_hover = RING
		s.quiet.separator_px = 1
	}
	section(
		ui,
		"Menu_Style",
		"check_trailing puts the tick after the label, tick_svg draws it, icon and icon_hover tint item icons, separator_px is a one device pixel hairline.",
	)
	if dui.menu(ui, dui.menu_button(ui, "View options", {variant = .Secondary}), {style = &s.quiet}) {
		dui.menu_check(ui, "Grid", &s.grid)
		dui.menu_check(ui, "Rulers", &s.rulers)
		dui.menu_check(ui, "Snap to grid", &s.snap)
		dui.menu_separator(ui)
		if dui.menu_item(ui, "Copy view link", {icon_svg = COPY}) {
			s.last = "Copy view link"
		}
		if dui.menu_item(ui, "Share view", {icon_svg = SHARE}) {
			s.last = "Share view"
		}
	}
}

canvas_draw :: proc(ui: ^dui.Context, rect: dui.Rect, s: ^State) {
	if s.grid {
		for x := rect.x + 20; x < rect.x + rect.w; x += 20 {
			dui.draw_line(ui, {x, rect.y}, {x, rect.y + rect.h}, 1, dui.with_alpha(FG, 16))
		}
		for y := rect.y + 20; y < rect.y + rect.h; y += 20 {
			dui.draw_line(ui, {rect.x, y}, {rect.x + rect.w, y}, 1, dui.with_alpha(FG, 16))
		}
	}
	for shape in s.shapes {
		size: f32 = 28
		r := dui.Rect{rect.x + shape.at.x - size / 2, rect.y + shape.at.y - size / 2, size, size}
		dui.draw_rect(ui, r, shape.color, shape.square ? 4 : size / 2)
	}
}

programmatic :: proc(ui: ^dui.Context, s: ^State) {
	section(
		ui,
		"Menus without a trigger",
		"Right click the canvas: open_menu_at opens a menu at a point. ⌘. toggles a menu anchored to the button with toggle_menu, and menu_open tells whether it is open.",
	)
	canvas_menu := dui.id(ui, "canvas menu")
	more_menu := dui.id(ui, "more menu")

	if dui.row(ui, {gap = 12, align = .Center}) {
		more := dui.button(ui, "More", {icon_right = .More})
		if more.clicked || dui.shortcut(ui, {.Cmd}, .Period) {
			dui.toggle_menu(ui, more_menu, more.id)
		}
		dui.text(ui, fmt.tprintf("menu_open: %v", dui.menu_open(ui, more_menu)), {color = MUTED_FG})
	}
	if dui.menu(ui, {}, {id = more_menu}) {
		if dui.menu_item(ui, "Clear canvas", {danger = true, disabled = len(s.shapes) == 0}) {
			clear(&s.shapes)
			s.last = "Clear canvas"
		}
		dui.menu_check(ui, "Grid", &s.grid)
	}

	canvas := dui.region(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(240),
			radius = 8,
			fill = MUTED,
			border = BORDER,
			border_width = 1,
			role = .Group,
			label = "Canvas",
		},
		canvas_draw,
		s,
	)
	if canvas.went_down[.Right] {
		s.menu_at = canvas.pointer
		dui.open_menu_at(ui, canvas_menu, ui.pointer.pos)
	}
	if canvas.went_down[.Left] {
		append(&s.shapes, Shape{at = canvas.pointer, color = COLORS[s.color]})
	}

	if dui.menu(ui, {}, {id = canvas_menu}) {
		if dui.menu_item(ui, "Circle here") {
			append(&s.shapes, Shape{at = s.menu_at, color = COLORS[s.color]})
		}
		if dui.menu_item(ui, "Square here") {
			append(&s.shapes, Shape{at = s.menu_at, color = COLORS[s.color], square = true})
		}
		if dui.submenu(ui, "Color") {
			for name, i in COLOR_NAMES {
				dui.scope(ui, i)
				if dui.menu_item(ui, name, {checked = s.color == i}) {
					s.color = i
				}
			}
		}
		dui.menu_separator(ui)
		dui.menu_check(ui, "Grid", &s.grid)
	}
	dui.muted(ui, fmt.tprintf("Left click adds a %s circle. %d shapes.", COLOR_NAMES[s.color], len(s.shapes)))
}

context_area :: proc(ui: ^dui.Context, s: ^State) {
	section(
		ui,
		"Context menu",
		"context_menu attaches to the box drawn just before it. Right click, or press the Menu key when it has focus.",
	)
	area := dui.Box {
		width = dui.fixed(320),
		height = dui.fixed(80),
		radius = 8,
		border = INPUT,
		border_width = 1,
		border_style = .Dashed,
		align = .Center,
		justify = .Center,
		focusable = true,
		label = "Note",
		text = {color = MUTED_FG},
	}
	if dui.box(ui, area) {
		dui.text(ui, "Right click here")
	}
	if dui.context_menu(ui) {
		if dui.menu_item(ui, "Copy", {icon_svg = COPY, shortcut = "⌘C"}) {
			s.last = "Copy note"
		}
		if dui.menu_item(ui, "Delete", {icon_svg = TRASH, danger = true}) {
			s.last = "Delete note"
		}
	}
}

app :: proc(ui: ^dui.Context, s: ^State) {
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.box(
			ui,
			{width = dui.grow(), padding = {16, 8, 16, 8}, border = BORDER, border_sides = {bottom = 1}},
		) {
			menubar(ui, s)
		}
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
			if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
				dui.heading(ui, "Menus")
				dui.text(
					ui,
					fmt.tprintf("Last action: %s", s.last == "" ? "none" : s.last),
					{color = MUTED_FG},
				)
				dropdowns(ui, s)
				styled(ui, s)
				programmatic(ui, s)
				context_area(ui, s)
			}
		}
	}
}

main :: proc() {
	state := State {
		grid  = true,
		color = 3,
	}
	defer delete(state.shapes)
	dui.run({title = "Menus", size = {900, 760}}, app, &state)
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
FG :: dui.Color{0x09, 0x09, 0x0b, 255}
INPUT :: dui.Color{0xd4, 0xd4, 0xd8, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
RING :: dui.Color{0x3b, 0x82, 0xf6, 255}
