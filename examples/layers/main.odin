package layers

import "core:fmt"
import "libs:doui"

Tool :: enum {
	Dot,
	Square,
	Ring,
}

Mark :: struct {
	at:    doui.Vec2,
	tool:  Tool,
	color: doui.Color,
}

State :: struct {
	marks:     [dynamic]Mark,
	tool:      Tool,
	color:     int,
	keep:      bool,
	palette:   bool,
	swatches:  bool,
	dialog:    bool,
	escapes:   int,
	undos:     int,
	canvas_id: doui.Id,
}

COLORS := [?]doui.Color {
	{0x18, 0x18, 0x1b, 255},
	{0xef, 0x44, 0x44, 255},
	{0xf5, 0x9e, 0x0b, 255},
	{0x22, 0xc5, 0x5e, 255},
	{0x3b, 0x82, 0xf6, 255},
	{0xa8, 0x55, 0xf7, 255},
}

canvas_draw :: proc(ui: ^doui.Context, rect: doui.Rect, s: ^State) {
	for mark in s.marks {
		r := doui.Rect{rect.x + mark.at.x - 12, rect.y + mark.at.y - 12, 24, 24}
		switch mark.tool {
		case .Dot:
			doui.draw_rect(ui, r, mark.color, 12)
		case .Square:
			doui.draw_rect(ui, r, mark.color, 3)
		case .Ring:
			doui.draw_rect(ui, r, {}, 12, mark.color, 3)
		}
	}
}

palette :: proc(ui: ^doui.Context, s: ^State, canvas: doui.Rect) {
	panel := doui.Box {
		dir = .Column,
		gap = 4,
		padding = doui.all(6),
		radius = 10,
		fill = POPOVER_BG,
		border = BORDER,
		border_width = 1,
		shadow = {color = SHADOW, offset = {0, 4}, blur = 16},
		role = .Toolbar,
		label = "Tools",
	}
	anchor := doui.Anchor {
		mode = .Point,
		rect = {canvas.x + 12, canvas.y + 12, 0, 0},
	}
	if doui.layer(ui, {anchor = anchor, keep_focus = s.keep, box = panel}) {
		icons := [Tool]doui.Icon {
			.Dot    = .Dot,
			.Square = .Plus,
			.Ring   = .Search,
		}
		for tool in Tool {
			doui.scope(ui, int(tool))
			if doui.icon_button(ui, icons[tool], fmt.tprint(tool), {selected = s.tool == tool, focusable = !s.keep}).clicked {
				s.tool = tool
			}
		}
		doui.divider(ui)
		if doui.button_box_begin(ui, {variant = .Ghost, size = .Icon, label = "Color", focusable = !s.keep}) {
			if doui.box(ui, {width = doui.fixed(16), height = doui.fixed(16), radius = 8, fill = COLORS[s.color]}) {}
		}
		if doui.interact(ui, ui.last_id).clicked {
			s.swatches = !s.swatches
		}
		if doui.popover(ui, &s.swatches, {label = "Colors", side = .Right, keep_focus = s.keep}) {
			if doui.row(ui, {wrap = true, gap = 6, row_gap = 6, width = doui.fixed(96)}) {
				for color, i in COLORS {
					doui.scope(ui, i)
					chip := doui.Box {
						width        = doui.fixed(28),
						height       = doui.fixed(28),
						radius       = 14,
						fill         = color,
						border       = s.color == i ? RING : {},
						border_width = 2,
						clickable    = true,
						cursor       = .Pointer,
						role         = .Button,
						label        = fmt.tprintf("Color %d", i + 1),
					}
					if doui.box(ui, chip) {}
					if doui.interact(ui, ui.last_id).clicked {
						s.color = i
						s.swatches = false
					}
				}
			}
		}
	}
}

status :: proc(ui: ^doui.Context, s: ^State) {
	lines := [?]string {
		fmt.tprintf("Canvas focused: %v", ui.focus == s.canvas_id),
		fmt.tprintf("layer_takes_keys: %v", doui.layer_takes_keys(ui)),
		fmt.tprintf("layer_takes_pointer: %v", doui.layer_takes_pointer(ui)),
		fmt.tprintf("ui.open_layers: %d", len(ui.open_layers)),
		fmt.tprintf("Escape seen by the app: %d", s.escapes),
		fmt.tprintf("⌘Z seen by the app: %d", s.undos),
	}
	if doui.column(ui, {gap = 4, padding = doui.all(12), radius = 8, fill = MUTED, width = doui.fixed(260)}) {
		for line, i in lines {
			doui.scope(ui, i)
			doui.text(ui, line, {mono = true, size = 12})
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.key_pressed(ui, .Escape) {
		s.escapes += 1
		s.swatches = false
	}
	if doui.key_pressed(ui, .Z, {.Cmd}) {
		s.undos += 1
		if len(s.marks) > 0 {
			pop(&s.marks)
		}
	}

	if doui.column(ui, {padding = doui.all(24), gap = 12, width = doui.grow(), height = doui.grow()}) {
		doui.heading(ui, "Layers")
		doui.muted(
			ui,
			"layer puts any panel above everything. With keep_focus the tool palette and its color popover leave focus, Escape and shortcuts to the app, and their buttons use focusable = false. Click the canvas, pick a tool or color, then press ⌘Z or Escape. Turn keep_focus off to compare.",
		)
		if doui.row(ui, {gap = 16, align = .Center}) {
			doui.toggle_switch(ui, "keep_focus", &s.keep)
			doui.toggle_switch(ui, "Show palette", &s.palette)
			if doui.button(ui, "Open dialog", {variant = .Secondary}).clicked {
				s.dialog = true
			}
		}

		if doui.row(ui, {gap = 16, width = doui.grow(), height = doui.grow()}) {
			canvas := doui.region(
				ui,
				{
					width = doui.grow(),
					height = doui.grow(),
					radius = 8,
					fill = BG,
					border = BORDER,
					border_width = 1,
					focusable = true,
					role = .Group,
					label = "Canvas",
				},
				canvas_draw,
				s,
			)
			s.canvas_id = canvas.id
			if canvas.went_down[.Left] {
				append(&s.marks, Mark{at = canvas.pointer, tool = s.tool, color = COLORS[s.color]})
			}
			if s.palette {
				palette(ui, s, canvas.rect)
			}
			status(ui, s)
		}
	}

	if doui.dialog(
		ui,
		&s.dialog,
		{
			title = "Clipped dialog",
			description = "The art below is wider than the panel. clip = true cuts it at the panel's rounded edge.",
			clip = true,
		},
	) {
		header := doui.Box {
			width    = doui.fixed(640),
			height   = doui.fixed(80),
			radius   = 8,
			gradient = doui.linear_gradient(120, doui.rgb(0x6366f1), doui.rgb(0xec4899), doui.rgb(0xf59e0b)),
		}
		if doui.box(ui, header) {}
		doui.text(ui, fmt.tprintf("%d marks on the canvas.", len(s.marks)))
		if doui.button(ui, "Done", {variant = .Primary}).clicked {
			s.dialog = false
		}
	}
}

main :: proc() {
	state := State {
		keep    = true,
		palette = true,
	}
	defer delete(state.marks)
	doui.run({title = "Layers", size = {900, 640}}, app, &state)
}

BG :: doui.Color{0xff, 0xff, 0xff, 255}
BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
POPOVER_BG :: doui.Color{0xff, 0xff, 0xff, 255}
RING :: doui.Color{0x3b, 0x82, 0xf6, 255}
SHADOW :: doui.Color{0, 0, 0, 40}
