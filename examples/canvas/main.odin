package canvas

import "core:fmt"
import "core:math"
import "libs:dui"

MIN_ZOOM :: 0.1
MAX_ZOOM :: 8
WHEEL_ZOOM :: 0.008
BUTTON_ZOOM :: 1.25
CARD_RADIUS :: 10
TITLE_SIZE :: 14
BODY_SIZE :: 12

Camera :: struct {
	x, y: f32,
	zoom: f32,
}

Card :: struct {
	pos:   dui.Vec2,
	size:  dui.Vec2,
	title: string,
	body:  string,
	color: dui.Color,
}

State :: struct {
	camera:   Camera,
	cards:    [dynamic]Card,
	selected: int,
	dragging: bool,
	panning:  bool,
	hand:     bool,
	view:     dui.Rect,
}

state_init :: proc(app_state: ^State) {
	app_state.camera = {-80, -100, 1}
	app_state.selected = -1
	append(
		&app_state.cards,
		Card{{0, 0}, {220, 130}, "Research", "Interview five users", dui.rgb(0x6366f1)},
		Card{{280, 40}, {200, 150}, "Wireframes", "Sketch the main flows", dui.rgb(0x0ea5e9)},
		Card{{80, 220}, {240, 120}, "Prototype", "Clickable in Figma", dui.rgb(0x10b981)},
		Card{{540, -20}, {200, 120}, "Review", "Share with the team", dui.rgb(0xf59e0b)},
		Card{{380, 260}, {220, 140}, "Ship", "Release on Friday", dui.rgb(0xef4444)},
	)
}

to_world :: proc(app_state: ^State, local: dui.Vec2) -> dui.Vec2 {
	return {app_state.camera.x, app_state.camera.y} + local / app_state.camera.zoom
}

to_screen :: proc(app_state: ^State, rect: dui.Rect, world: dui.Vec2) -> dui.Vec2 {
	return {rect.x, rect.y} + (world - {app_state.camera.x, app_state.camera.y}) * app_state.camera.zoom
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
	app_state.camera.zoom = clamp(min(app_state.view.w / size.x, app_state.view.h / size.y) * 0.85, MIN_ZOOM, MAX_ZOOM)

	center := (lo + hi) / 2
	app_state.camera.x = center.x - app_state.view.w / 2 / app_state.camera.zoom
	app_state.camera.y = center.y - app_state.view.h / 2 / app_state.camera.zoom
}

draw_canvas :: proc(ui: ^dui.Context, rect: dui.Rect, app_state: ^State) {
	zoom := app_state.camera.zoom

	for card, card_idx in app_state.cards {
		pos := to_screen(app_state, rect, card.pos)
		box := dui.Rect{pos.x, pos.y, card.size.x * zoom, card.size.y * zoom}
		radius := CARD_RADIUS * zoom

		dui.draw_shadow(ui, box, radius, {color = SHADOW, offset = {0, 2 * zoom}, blur = 12 * zoom})
		dui.draw_rect(ui, box, POPOVER_BG, radius, BORDER, 1)
		dui.draw_rect(ui, {box.x, box.y, 6 * zoom, box.h}, card.color, radius)

		if card_idx == app_state.selected {
			outline := dui.Rect{box.x - 3, box.y - 3, box.w + 6, box.h + 6}
			dui.draw_rect(ui, outline, {}, radius + 3, RING, 2)
		}

		if TITLE_SIZE * zoom < 4 do continue

		text_pos := dui.Vec2{box.x + 20 * zoom, box.y + 16 * zoom}
		dui.draw_text(ui, text_pos, card.title, ui.fonts.bold, TITLE_SIZE * zoom, FG)
		dui.draw_text(ui, text_pos + {0, 26 * zoom}, card.body, ui.fonts.regular, BODY_SIZE * zoom, MUTED_FG)
	}
}

canvas :: proc(ui: ^dui.Context, app_state: ^State) {
	cursor := dui.Cursor.Default
	if app_state.panning {
		cursor = .Grabbing
	} else if app_state.hand {
		cursor = .Grab
	}

	canvas_region := dui.region(
		ui,
		{width = dui.grow(), height = dui.grow(), fill = MUTED, cursor = cursor, label = "Canvas"},
		draw_canvas,
		app_state,
	)
	app_state.view = canvas_region.rect

	if canvas_region.hovered && dui.key_pressed(ui, .Space) {
		app_state.hand = true
	}

	if dui.key_pressed(ui, .Escape) {
		app_state.hand = false
		app_state.selected = -1
	}

	if canvas_region.went_down[.Middle] || (canvas_region.went_down[.Left] && app_state.hand) {
		app_state.panning = true
	} else if canvas_region.went_down[.Left] {
		hit := card_at(app_state, to_world(app_state, canvas_region.pointer))

		app_state.selected = -1
		if hit >= 0 {
			card := app_state.cards[hit]
			ordered_remove(&app_state.cards, hit)
			append(&app_state.cards, card)
			app_state.selected = len(app_state.cards) - 1
			app_state.dragging = true
		}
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

toolbar :: proc(ui: ^dui.Context, app_state: ^State) {
	center := dui.Vec2{app_state.view.w / 2, app_state.view.h / 2}

	if dui.box(ui, {position = .Absolute, offset = {0, 16}, width = dui.grow(), dir = .Row, justify = .Center}) {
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

app :: proc(ui: ^dui.Context, app_state: ^State) {
	camera := app_state.camera
	if dui.box(ui, {width = dui.grow(), height = dui.grow()}) {
		canvas(ui, app_state)
		toolbar(ui, app_state)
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
