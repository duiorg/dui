package canvas

import "core:fmt"
import "core:math"
import "core:path/filepath"
import "core:unicode/utf8"
import "libs:dui"

MIN_ZOOM :: 0.1
MAX_ZOOM :: 8
WHEEL_ZOOM :: 0.008
BUTTON_ZOOM :: 1.25
CARD_RADIUS :: 10
CARD_BORDER :: 1
RING_WIDTH :: 2
TITLE_SIZE :: 14
BODY_SIZE :: 12

Camera :: struct {
	x, y: f32,
	zoom: f32,
}

Card :: struct {
	pos:   dui.Vec2,
	size:  dui.Vec2,
	title: [dynamic]u8,
	body:  string,
	color: dui.Color,
}

State :: struct {
	camera:   Camera,
	cards:    [dynamic]Card,
	selected: int,
	// The card whose title is being edited, or -1.
	editing:  int,
	input:    dui.Text_Input,
	dragging: bool,
	panning:  bool,
	hand:     bool,
	view:     dui.Rect,
}

add_card :: proc(app_state: ^State, pos, size: dui.Vec2, title, body: string, color: dui.Color) {
	card := Card {
		pos   = pos,
		size  = size,
		body  = body,
		color = color,
	}
	append(&card.title, title)
	append(&app_state.cards, card)
}

state_init :: proc(app_state: ^State) {
	app_state.camera = {-80, -100, 1}
	app_state.selected = -1
	app_state.editing = -1
	add_card(app_state, {0, 0}, {220, 130}, "Research", "Interview five users", dui.rgb(0x6366f1))
	add_card(
		app_state,
		{280, 40},
		{200, 150},
		"Wireframes",
		"Sketch the main flows",
		dui.rgb(0x0ea5e9),
	)
	add_card(
		app_state,
		{80, 220},
		{240, 120},
		"Prototype",
		"Clickable in Figma",
		dui.rgb(0x10b981),
	)
	add_card(app_state, {540, -20}, {200, 120}, "Review", "Share with the team", dui.rgb(0xf59e0b))
	add_card(app_state, {380, 260}, {220, 140}, "Ship", "Release on Friday", dui.rgb(0xef4444))
}

to_world :: proc(app_state: ^State, local: dui.Vec2) -> dui.Vec2 {
	return {app_state.camera.x, app_state.camera.y} + local / app_state.camera.zoom
}

to_screen :: proc(app_state: ^State, rect: dui.Rect, world: dui.Vec2) -> dui.Vec2 {
	return(
		{rect.x, rect.y} +
		(world - {app_state.camera.x, app_state.camera.y}) * app_state.camera.zoom \
	)
}

zoom_at :: proc(app_state: ^State, factor: f32, local: dui.Vec2) {
	anchor := to_world(app_state, local)

	app_state.camera.zoom = clamp(app_state.camera.zoom * factor, MIN_ZOOM, MAX_ZOOM)
	app_state.camera.x = anchor.x - local.x / app_state.camera.zoom
	app_state.camera.y = anchor.y - local.y / app_state.camera.zoom
}

card_at :: proc(app_state: ^State, world: dui.Vec2) -> int {
	for card_idx := len(app_state.cards) - 1; card_idx >= 0; card_idx -= 1 {
		card := app_state.cards[card_idx]
		if world.x >= card.pos.x &&
		   world.y >= card.pos.y &&
		   world.x < card.pos.x + card.size.x &&
		   world.y < card.pos.y + card.size.y {
			return card_idx
		}
	}

	return -1
}

fit :: proc(app_state: ^State) {
	if len(app_state.cards) == 0 || app_state.view.w <= 0 || app_state.view.h <= 0 {
		return
	}

	lo := app_state.cards[0].pos
	hi := lo + app_state.cards[0].size
	for card in app_state.cards {
		lo = {min(lo.x, card.pos.x), min(lo.y, card.pos.y)}
		hi = {max(hi.x, card.pos.x + card.size.x), max(hi.y, card.pos.y + card.size.y)}
	}

	size := hi - lo
	app_state.camera.zoom = clamp(
		min(app_state.view.w / size.x, app_state.view.h / size.y) * 0.85,
		MIN_ZOOM,
		MAX_ZOOM,
	)

	center := (lo + hi) / 2
	app_state.camera.x = center.x - app_state.view.w / 2 / app_state.camera.zoom
	app_state.camera.y = center.y - app_state.view.h / 2 / app_state.camera.zoom
}

card_box :: proc(app_state: ^State, rect: dui.Rect, card: Card) -> dui.Rect {
	zoom := app_state.camera.zoom
	pos := to_screen(app_state, rect, card.pos)
	return {pos.x, pos.y, card.size.x * zoom, card.size.y * zoom}
}

title_pos :: proc(app_state: ^State, box: dui.Rect) -> dui.Vec2 {
	zoom := app_state.camera.zoom
	return {box.x + 20 * zoom, box.y + 16 * zoom}
}

// Where byte offset at of the title being edited sits, from the title's left edge.
title_x :: proc(ui: ^dui.UI, app_state: ^State, at: int) -> f32 {
	title := app_state.input.text
	end := clamp(at, 0, len(title))
	return dui.shape(ui, ui.fonts.bold, TITLE_SIZE * app_state.camera.zoom, title[:end]).width
}

draw_title_edit :: proc(ui: ^dui.UI, app_state: ^State, text_pos: dui.Vec2) {
	input := app_state.input
	line_h := TITLE_SIZE * app_state.camera.zoom * 1.25
	lo := min(input.selection[0], input.selection[1])
	hi := max(input.selection[0], input.selection[1])

	if input.marked[0] != input.marked[1] {
		x0 := text_pos.x + title_x(ui, app_state, input.marked[0])
		x1 := text_pos.x + title_x(ui, app_state, input.marked[1])
		dui.draw_rect(ui, {x0, text_pos.y + line_h - 1, x1 - x0, 1.5}, FG)
	}

	if lo != hi {
		x0 := text_pos.x + title_x(ui, app_state, lo)
		x1 := text_pos.x + title_x(ui, app_state, hi)
		dui.draw_rect(ui, {x0, text_pos.y, x1 - x0, line_h}, with_alpha(RING, 70))
	} else {
		x := text_pos.x + title_x(ui, app_state, lo)
		dui.draw_rect(ui, {x, text_pos.y, 1.5, line_h}, RING)
	}
}

draw_canvas :: proc(ui: ^dui.UI, rect: dui.Rect, app_state: ^State) {
	dui.draw_host(ui, rect, app_state)
	zoom := app_state.camera.zoom

	for card, card_idx in app_state.cards {
		box := card_box(app_state, rect, card)
		radius := CARD_RADIUS * zoom

		dui.draw_shadow(
			ui,
			box,
			radius,
			{color = SHADOW, offset = {0, 2 * zoom}, blur = 12 * zoom},
		)
		dui.draw_rect(ui, box, POPOVER_BG, radius, BORDER, CARD_BORDER)

		// The strip is in the card as in a box with overflow: hidden, inside its border.
		inside := dui.Rect {
			box.x + CARD_BORDER,
			box.y + CARD_BORDER,
			box.w - CARD_BORDER * 2,
			box.h - CARD_BORDER * 2,
		}
		dui.draw_clip_begin(ui, inside, radius - CARD_BORDER)
		dui.draw_rect(ui, {inside.x, inside.y, 6 * zoom, inside.h}, card.color)
		dui.draw_clip_end(ui)

		if card_idx == app_state.selected {
			outline := dui.Rect {
				box.x - RING_WIDTH,
				box.y - RING_WIDTH,
				box.w + RING_WIDTH * 2,
				box.h + RING_WIDTH * 2,
			}
			dui.draw_rect(ui, outline, {}, radius + RING_WIDTH, RING, RING_WIDTH)
		}

		if TITLE_SIZE * zoom < 4 do continue

		text_pos := title_pos(app_state, box)
		if card_idx == app_state.editing {
			draw_title_edit(ui, app_state, text_pos)
		}
		dui.draw_text(ui, text_pos, string(card.title[:]), ui.fonts.bold, TITLE_SIZE * zoom, FG)
		dui.draw_text(
			ui,
			text_pos + {0, 26 * zoom},
			card.body,
			ui.fonts.regular,
			BODY_SIZE * zoom,
			MUTED_FG,
		)
	}
}

canvas :: proc(ui: ^dui.UI, app_state: ^State) {
	cursor := dui.Cursor.Default
	if app_state.panning {
		cursor = .Grabbing
	} else if app_state.hand {
		cursor = .Grab
	}

	canvas_region := dui.region(
		ui,
		{
			width = dui.grow(),
			height = dui.grow(),
			fill = MUTED,
			cursor = cursor,
			label = "Canvas",
			focusable = true,
		},
		draw_canvas,
		app_state,
	)
	app_state.view = canvas_region.rect

	if app_state.editing >= 0 {
		edit_title(ui, app_state, canvas_region)
	} else if canvas_region.focused {
		if canvas_region.hovered && dui.key_pressed(ui, .Space) {
			app_state.hand = true
		}
		if dui.key_pressed(ui, .Escape) {
			app_state.hand = false
			app_state.selected = -1
		}
		if app_state.selected >= 0 && dui.key_pressed(ui, .Enter) {
			start_edit(app_state, app_state.selected)
		}
	}

	if canvas_region.went_down[.Middle] || (canvas_region.went_down[.Left] && app_state.hand) {
		app_state.panning = true
	} else if canvas_region.went_down[.Left] {
		hit := card_at(app_state, to_world(app_state, canvas_region.pointer))

		if hit != app_state.editing do app_state.editing = -1
		app_state.selected = -1
		if hit >= 0 {
			card := app_state.cards[hit]
			ordered_remove(&app_state.cards, hit)
			append(&app_state.cards, card)
			app_state.selected = len(app_state.cards) - 1
			if app_state.editing == hit do app_state.editing = app_state.selected
			app_state.dragging = app_state.editing < 0
			if ui.pointer.clicks == 2 {
				start_edit(app_state, app_state.selected)
				app_state.dragging = false
			}
		}
	}

	paths, drop_at := dui.region_dropped_files(ui, canvas_region)
	for path, path_idx in paths {
		pos := to_world(app_state, drop_at) + {f32(path_idx) * 24, f32(path_idx) * 24}
		add_card(
			app_state,
			pos,
			{220, 110},
			filepath.base(path),
			"Dropped file",
			dui.rgb(0x8b5cf6),
		)
		app_state.selected = len(app_state.cards) - 1
	}

	if app_state.panning {
		app_state.camera.x -= canvas_region.delta.x / app_state.camera.zoom
		app_state.camera.y -= canvas_region.delta.y / app_state.camera.zoom
	} else if app_state.dragging && app_state.selected >= 0 && canvas_region.held[.Left] {
		app_state.cards[app_state.selected].pos += canvas_region.delta / app_state.camera.zoom
	}

	if canvas_region.went_up[.Middle] || canvas_region.went_up[.Left] {
		if app_state.panning && canvas_region.went_up[.Left] {
			app_state.hand = false
		}

		// held stays true on the release frame, so leave out the button that just went up.
		middle := canvas_region.held[.Middle] && !canvas_region.went_up[.Middle]
		left := canvas_region.held[.Left] && !canvas_region.went_up[.Left]
		app_state.panning = middle || (app_state.hand && left)
		app_state.dragging = app_state.dragging && left
	}

	if canvas_region.wheel != {} {
		if canvas_region.mods & {.Cmd, .Ctrl} != {} {
			zoom_at(app_state, math.exp(canvas_region.wheel.y * WHEEL_ZOOM), canvas_region.pointer)
		} else {
			app_state.camera.x -= canvas_region.wheel.x / app_state.camera.zoom
			app_state.camera.y -= canvas_region.wheel.y / app_state.camera.zoom
		}
	}

	if canvas_region.zoom != 1 {
		zoom_at(app_state, canvas_region.zoom, canvas_region.pointer)
	}
}

start_edit :: proc(app_state: ^State, card_idx: int) {
	app_state.editing = card_idx
	app_state.selected = card_idx
	title := app_state.cards[card_idx].title[:]
	app_state.input = {
		text      = string(title),
		selection = {0, len(title)},
	}
}

// Keys first, then the IME's text, so both apply in the order they were typed.
edit_title :: proc(ui: ^dui.UI, app_state: ^State, canvas_region: dui.Region) {
	card := &app_state.cards[app_state.editing]
	input := &app_state.input
	input.text = string(card.title[:])

	composing := input.marked[0] != input.marked[1]
	if canvas_region.focused && !composing {
		title_keys(ui, app_state, card)
	}

	box := card_box(app_state, canvas_region.rect, card^)
	text_pos := title_pos(app_state, box)
	caret_x := text_pos.x + title_x(ui, app_state, input.selection[1])
	input.caret = {
		caret_x - canvas_region.rect.x,
		text_pos.y - canvas_region.rect.y,
		1,
		TITLE_SIZE * app_state.camera.zoom * 1.25,
	}

	for edit in dui.region_text_input(ui, canvas_region, input^) {
		dui.text_edit_apply(&card.title, input, edit)
	}

	if !canvas_region.focused do app_state.editing = -1
}

title_keys :: proc(ui: ^dui.UI, app_state: ^State, card: ^Card) {
	input := &app_state.input
	title := input.text
	lo := min(input.selection[0], input.selection[1])
	hi := max(input.selection[0], input.selection[1])

	switch {
	case dui.key_pressed(ui, .Escape), dui.key_pressed(ui, .Enter):
		app_state.editing = -1
	case dui.key_pressed(ui, .A, {dui.primary_mod(ui)}):
		input.selection = {0, len(title)}
	case dui.key_pressed(ui, .Left):
		at := lo == hi ? prev_char(title, lo) : lo
		input.selection = {at, at}
	case dui.key_pressed(ui, .Right):
		at := lo == hi ? next_char(title, hi) : hi
		input.selection = {at, at}
	case dui.key_pressed(ui, .Left, {.Shift}):
		input.selection[1] = prev_char(title, input.selection[1])
	case dui.key_pressed(ui, .Right, {.Shift}):
		input.selection[1] = next_char(title, input.selection[1])
	case dui.key_pressed(ui, .Home), dui.key_pressed(ui, .Left, {.Cmd}):
		input.selection = {0, 0}
	case dui.key_pressed(ui, .End), dui.key_pressed(ui, .Right, {.Cmd}):
		input.selection = {len(title), len(title)}
	case dui.key_pressed(ui, .Backspace):
		if lo == hi do lo = prev_char(title, lo)
		dui.text_edit_apply(&card.title, input, {range = {lo, hi}})
	case dui.key_pressed(ui, .Delete):
		if lo == hi do hi = next_char(title, hi)
		dui.text_edit_apply(&card.title, input, {range = {lo, hi}})
	}
}

prev_char :: proc(text: string, at: int) -> int {
	if at <= 0 do return 0
	_, size := utf8.decode_last_rune_in_string(text[:at])
	return at - size
}

next_char :: proc(text: string, at: int) -> int {
	if at >= len(text) do return len(text)
	_, size := utf8.decode_rune_in_string(text[at:])
	return at + size
}

status :: proc(ui: ^dui.UI, app_state: ^State) {
	if app_state.selected < 0 do return

	pill := dui.Box {
		position     = .Absolute,
		anchor       = {0, 1},
		pivot        = {0, 1},
		offset       = {16, -16},
		padding      = {10, 6, 10, 6},
		radius       = RADIUS_LG,
		fill         = POPOVER_BG,
		border       = BORDER,
		border_width = 1,
		label        = "Selection",
	}
	if dui.box(ui, pill) {
		dui.text(ui, string(app_state.cards[app_state.selected].title[:]))
	}
}

toolbar :: proc(ui: ^dui.UI, app_state: ^State) {
	center := dui.Vec2{app_state.view.w / 2, app_state.view.h / 2}

	if dui.box(
		ui,
		{
			position = .Absolute,
			offset = {0, 16},
			width = dui.grow(),
			dir = .Row,
			justify = .Center,
		},
	) {
		panel := dui.Box {
			dir = .Row,
			align = .Center,
			gap = 4,
			padding = dui.all(6),
			radius = RADIUS_LG,
			fill = POPOVER_BG,
			border = BORDER,
			border_width = 1,
			shadow = {color = SHADOW, offset = {0, 4}, blur = 16},
			clickable = true,
			label = "Toolbar",
		}
		if dui.box(ui, panel) {
			if dui.icon_button(ui, .Minus, "Zoom out", {variant = .Ghost}).clicked {
				zoom_at(app_state, 1 / BUTTON_ZOOM, center)
			}

			zoom_percent := int(math.round(app_state.camera.zoom * 100))
			percent := fmt.tprintf("%d%%", zoom_percent)
			if dui.button(ui, percent, {variant = .Ghost, width = dui.fixed(64), label = "Reset zoom"}).clicked {
				zoom_at(app_state, 1 / app_state.camera.zoom, center)
			}
			if dui.icon_button(ui, .Plus, "Zoom in", {variant = .Ghost}).clicked {
				zoom_at(app_state, BUTTON_ZOOM, center)
			}
			if dui.button(ui, "Fit", {variant = .Ghost}).clicked {
				fit(app_state)
			}
		}
	}
}

app :: proc(ui: ^dui.UI, app_state: ^State) {
	camera := app_state.camera
	if dui.box(ui, {width = dui.grow(), height = dui.grow()}) {
		canvas(ui, app_state)
		toolbar(ui, app_state)
		status(ui, app_state)
	}

	if app_state.camera != camera do ui.repaint = true
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
POPOVER_BG :: dui.Color{0xff, 0xff, 0xff, 255}
RADIUS_LG :: 10
SHADOW :: dui.Color{0, 0, 0, 40}
RING :: dui.Color{0x3b, 0x82, 0xf6, 255}
FG :: dui.Color{0x09, 0x09, 0x0b, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}

with_alpha :: dui.with_alpha
