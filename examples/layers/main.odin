package layers

import "core:fmt"
import "libs:dui"

Tool :: enum {
	Dot,
	Square,
	Ring,
}

Mark :: struct {
	at:    dui.Vec2,
	tool:  Tool,
	color: dui.Color,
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
	canvas_id: dui.Id,
}

COLORS := [?]dui.Color {
	{0x18, 0x18, 0x1b, 255},
	{0xef, 0x44, 0x44, 255},
	{0xf5, 0x9e, 0x0b, 255},
	{0x22, 0xc5, 0x5e, 255},
	{0x3b, 0x82, 0xf6, 255},
	{0xa8, 0x55, 0xf7, 255},
}

canvas_draw :: proc(ui: ^dui.UI, rect: dui.Rect, state: ^State) {
	for mark in state.marks {
		mark_rect := dui.Rect{rect.x + mark.at.x - 12, rect.y + mark.at.y - 12, 24, 24}
		switch mark.tool {
		case .Dot:
			dui.draw_rect(ui, mark_rect, mark.color, 12)
		case .Square:
			dui.draw_rect(ui, mark_rect, mark.color, 3)
		case .Ring:
			dui.draw_rect(ui, mark_rect, {}, 12, mark.color, 3)
		}
	}
}

palette :: proc(ui: ^dui.UI, state: ^State, canvas: dui.Rect) {
	panel := dui.Box {
		dir = .Column,
		gap = 4,
		padding = dui.all(6),
		radius = 10,
		fill = POPOVER_BG,
		border = BORDER,
		border_width = 1,
		shadow = {color = SHADOW, offset = {0, 4}, blur = 16},
		role = .Toolbar,
		label = "Tools",
	}
	anchor := dui.Anchor {
		mode = .Point,
		rect = {canvas.x + 12, canvas.y + 12, 0, 0},
	}
	if dui.layer(ui, {anchor = anchor, keep_focus = state.keep, box = panel}) {
		icons := [Tool]dui.Icon {
			.Dot    = .Dot,
			.Square = .Plus,
			.Ring   = .Search,
		}
		for tool in Tool {
			dui.scope(ui, int(tool))
			if dui.icon_button(ui, icons[tool], fmt.tprint(tool), {selected = state.tool == tool, focusable = !state.keep}).clicked {
				state.tool = tool
			}
		}
		dui.divider(ui)
		if dui.button_box_begin(
			ui,
			{variant = .Ghost, size = .Icon, label = "Color", focusable = !state.keep},
		) {
			if dui.box(
				ui,
				{
					width = dui.fixed(16),
					height = dui.fixed(16),
					radius = 8,
					fill = COLORS[state.color],
				},
			) {}
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.swatches = !state.swatches
		}
		if dui.popover(
			ui,
			&state.swatches,
			{label = "Colors", side = .Right, keep_focus = state.keep},
		) {
			if dui.row(ui, {wrap = true, gap = 6, row_gap = 6, width = dui.fixed(96)}) {
				for color, color_idx in COLORS {
					dui.scope(ui, color_idx)

					chip_border: dui.Color
					if state.color == color_idx do chip_border = RING

					chip := dui.Box {
						width        = dui.fixed(28),
						height       = dui.fixed(28),
						radius       = 14,
						fill         = color,
						border       = chip_border,
						border_width = 2,
						clickable    = true,
						cursor       = .Pointer,
						role         = .Button,
						label        = fmt.tprintf("Color %d", color_idx + 1),
					}
					if dui.box(ui, chip) {}
					if dui.interact(ui, ui.last_id).clicked {
						state.color = color_idx
						state.swatches = false
					}
				}
			}
		}
	}
}

status :: proc(ui: ^dui.UI, state: ^State) {
	lines := [?]string {
		fmt.tprintf("Canvas focused: %v", ui.focus == state.canvas_id),
		fmt.tprintf("layer_takes_keys: %v", dui.layer_takes_keys(ui)),
		fmt.tprintf("layer_takes_pointer: %v", dui.layer_takes_pointer(ui)),
		fmt.tprintf("ui.open_layers: %d", len(ui.open_layers)),
		fmt.tprintf("Escape seen by the app: %d", state.escapes),
		fmt.tprintf("%s seen by the app: %d", dui.shortcut_glyphs(ui, "⌘Z"), state.undos),
	}
	if dui.column(
		ui,
		{gap = 4, padding = dui.all(12), radius = 8, fill = MUTED, width = dui.fixed(260)},
	) {
		for line, i in lines {
			dui.scope(ui, i)
			dui.text(ui, line, {mono = true, size = 12})
		}
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.key_pressed(ui, .Escape) {
		state.escapes += 1
		state.swatches = false
	}
	if dui.key_pressed(ui, .Z, {dui.primary_mod(ui)}) {
		state.undos += 1
		if len(state.marks) > 0 {
			pop(&state.marks)
		}
	}

	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Layers")
		dui.muted(
			ui,
			fmt.tprintf(
				"layer puts any panel above everything. With keep_focus the tool palette and its color popover leave focus, Escape and shortcuts to the app, and their buttons use focusable = false. Click the canvas, pick a tool or color, then press %s or Escape. Turn keep_focus off to compare.",
				dui.shortcut_glyphs(ui, "⌘Z"),
			),
		)
		if dui.row(ui, {gap = 16, align = .Center}) {
			dui.toggle_switch(ui, "keep_focus", &state.keep)
			dui.toggle_switch(ui, "Show palette", &state.palette)
			if dui.button(ui, "Open dialog", {variant = .Secondary}).clicked {
				state.dialog = true
			}
		}

		if dui.row(ui, {gap = 16, width = dui.grow(), height = dui.grow()}) {
			canvas := dui.region(
				ui,
				{
					width = dui.grow(),
					height = dui.grow(),
					radius = 8,
					fill = BG,
					border = BORDER,
					border_width = 1,
					focusable = true,
					role = .Group,
					label = "Canvas",
				},
				canvas_draw,
				state,
			)
			state.canvas_id = canvas.id
			if canvas.went_down[.Left] {
				append(
					&state.marks,
					Mark{at = canvas.pointer, tool = state.tool, color = COLORS[state.color]},
				)
			}
			if state.palette {
				palette(ui, state, canvas.rect)
			}
			status(ui, state)
		}
	}

	if dui.dialog(
		ui,
		&state.dialog,
		{
			title = "Clipped dialog",
			description = "The art below is wider than the panel. clip = true cuts it at the panel's rounded edge.",
			clip = true,
		},
	) {
		header := dui.Box {
			width    = dui.fixed(640),
			height   = dui.fixed(80),
			radius   = 8,
			gradient = dui.linear_gradient(
				120,
				dui.rgb(0x6366f1),
				dui.rgb(0xec4899),
				dui.rgb(0xf59e0b),
			),
		}
		if dui.box(ui, header) {}
		dui.text(ui, fmt.tprintf("%d marks on the canvas.", len(state.marks)))
		if dui.button(ui, "Done", {variant = .Primary}).clicked {
			state.dialog = false
		}
	}
}

main :: proc() {
	state := State {
		keep    = true,
		palette = true,
	}
	defer delete(state.marks)
	dui.run({title = "Layers", size = {900, 640}}, app, &state)
}

BG :: dui.Color{0xff, 0xff, 0xff, 255}
BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
POPOVER_BG :: dui.Color{0xff, 0xff, 0xff, 255}
RING :: dui.Color{0x3b, 0x82, 0xf6, 255}
SHADOW :: dui.Color{0, 0, 0, 40}
