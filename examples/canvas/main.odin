package canvas

import "core:fmt"
import "core:math"
import "libs:doui"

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
	pos:   doui.Vec2,
	size:  doui.Vec2,
	title: string,
	body:  string,
	color: doui.Color,
}

State :: struct {
	camera:   Camera,
	cards:    [dynamic]Card,
	selected: int,
	dragging: bool,
	panning:  bool,
	hand:     bool,
	view:     doui.Rect,
}

state_init :: proc(s: ^State) {
	s.camera = {-80, -100, 1}
	s.selected = -1
	append(
		&s.cards,
		Card{{0, 0}, {220, 130}, "Research", "Interview five users", doui.rgb(0x6366f1)},
		Card{{280, 40}, {200, 150}, "Wireframes", "Sketch the main flows", doui.rgb(0x0ea5e9)},
		Card{{80, 220}, {240, 120}, "Prototype", "Clickable in Figma", doui.rgb(0x10b981)},
		Card{{540, -20}, {200, 120}, "Review", "Share with the team", doui.rgb(0xf59e0b)},
		Card{{380, 260}, {220, 140}, "Ship", "Release on Friday", doui.rgb(0xef4444)},
	)
}

to_world :: proc(s: ^State, local: doui.Vec2) -> doui.Vec2 {
	return {s.camera.x, s.camera.y} + local / s.camera.zoom
}

to_screen :: proc(s: ^State, rect: doui.Rect, world: doui.Vec2) -> doui.Vec2 {
	return {rect.x, rect.y} + (world - {s.camera.x, s.camera.y}) * s.camera.zoom
}

zoom_at :: proc(s: ^State, factor: f32, local: doui.Vec2) {
	anchor := to_world(s, local)
	s.camera.zoom = clamp(s.camera.zoom * factor, MIN_ZOOM, MAX_ZOOM)
	s.camera.x = anchor.x - local.x / s.camera.zoom
	s.camera.y = anchor.y - local.y / s.camera.zoom
}

card_at :: proc(s: ^State, world: doui.Vec2) -> int {
	for card_idx := len(s.cards) - 1; card_idx >= 0; card_idx -= 1 {
		card := s.cards[card_idx]
		if world.x >= card.pos.x &&
		   world.y >= card.pos.y &&
		   world.x < card.pos.x + card.size.x &&
		   world.y < card.pos.y + card.size.y {
			return card_idx
		}
	}
	return -1
}

fit :: proc(s: ^State) {
	if len(s.cards) == 0 || s.view.w <= 0 || s.view.h <= 0 do return

	lo := s.cards[0].pos
	hi := lo + s.cards[0].size
	for card in s.cards {
		lo = {min(lo.x, card.pos.x), min(lo.y, card.pos.y)}
		hi = {max(hi.x, card.pos.x + card.size.x), max(hi.y, card.pos.y + card.size.y)}
	}

	size := hi - lo
	s.camera.zoom = clamp(min(s.view.w / size.x, s.view.h / size.y) * 0.85, MIN_ZOOM, MAX_ZOOM)
	center := (lo + hi) / 2
	s.camera.x = center.x - s.view.w / 2 / s.camera.zoom
	s.camera.y = center.y - s.view.h / 2 / s.camera.zoom
}

draw_canvas :: proc(ui: ^doui.Context, rect: doui.Rect, s: ^State) {
	zoom := s.camera.zoom

	for card, card_idx in s.cards {
		pos := to_screen(s, rect, card.pos)
		box := doui.Rect{pos.x, pos.y, card.size.x * zoom, card.size.y * zoom}
		radius := CARD_RADIUS * zoom

		doui.draw_shadow(ui, box, radius, {color = SHADOW, offset = {0, 2 * zoom}, blur = 12 * zoom})
		doui.draw_rect(ui, box, POPOVER_BG, radius, BORDER, 1)
		doui.draw_rect(ui, {box.x, box.y, 6 * zoom, box.h}, card.color, radius)

		if card_idx == s.selected {
			outline := doui.Rect{box.x - 3, box.y - 3, box.w + 6, box.h + 6}
			doui.draw_rect(ui, outline, {}, radius + 3, RING, 2)
		}

		if TITLE_SIZE * zoom < 4 do continue

		text_pos := doui.Vec2{box.x + 20 * zoom, box.y + 16 * zoom}
		doui.draw_text(ui, text_pos, card.title, ui.fonts.bold, TITLE_SIZE * zoom, FG)
		doui.draw_text(ui, text_pos + {0, 26 * zoom}, card.body, ui.fonts.regular, BODY_SIZE * zoom, MUTED_FG)
	}
}

canvas :: proc(ui: ^doui.Context, s: ^State) {
	cursor := doui.Cursor.Default
	if s.panning {
		cursor = .Grabbing
	} else if s.hand {
		cursor = .Grab
	}

	r := doui.region(
		ui,
		{width = doui.grow(), height = doui.grow(), fill = MUTED, cursor = cursor, label = "Canvas"},
		draw_canvas,
		s,
	)
	s.view = r.rect

	if r.hovered && doui.key_pressed(ui, .Space) {
		s.hand = true
	}
	if doui.key_pressed(ui, .Escape) {
		s.hand = false
		s.selected = -1
	}

	if r.went_down[.Middle] || (r.went_down[.Left] && s.hand) {
		s.panning = true
	} else if r.went_down[.Left] {
		hit := card_at(s, to_world(s, r.pointer))
		s.selected = -1
		if hit >= 0 {
			card := s.cards[hit]
			ordered_remove(&s.cards, hit)
			append(&s.cards, card)
			s.selected = len(s.cards) - 1
			s.dragging = true
		}
	}

	if s.panning {
		s.camera.x -= r.delta.x / s.camera.zoom
		s.camera.y -= r.delta.y / s.camera.zoom
	} else if s.dragging && s.selected >= 0 && r.held[.Left] {
		s.cards[s.selected].pos += r.delta / s.camera.zoom
	}

	if r.went_up[.Middle] || r.went_up[.Left] {
		if s.panning && r.went_up[.Left] {
			s.hand = false
		}
		s.panning = r.held[.Middle] || (s.hand && r.held[.Left])
		s.dragging = s.dragging && r.held[.Left]
	}

	if r.wheel != {} {
		if r.mods & {.Cmd, .Ctrl} != {} {
			zoom_at(s, math.exp(r.wheel.y * WHEEL_ZOOM), r.pointer)
		} else {
			s.camera.x -= r.wheel.x / s.camera.zoom
			s.camera.y -= r.wheel.y / s.camera.zoom
		}
	}
	if r.zoom != 1 {
		zoom_at(s, r.zoom, r.pointer)
	}
}

toolbar :: proc(ui: ^doui.Context, s: ^State) {
	center := doui.Vec2{s.view.w / 2, s.view.h / 2}
	if doui.box(ui, {position = .Absolute, offset = {0, 16}, width = doui.grow(), dir = .Row, justify = .Center}) {
		panel := doui.Box {
			dir = .Row,
			align = .Center,
			gap = 4,
			padding = doui.all(6),
			radius = RADIUS_LG,
			fill = POPOVER_BG,
			border = BORDER,
			border_width = 1,
			shadow = {color = SHADOW, offset = {0, 4}, blur = 16},
			clickable = true,
			label = "Toolbar",
		}
		if doui.box(ui, panel) {
			if doui.icon_button(ui, .Minus, "Zoom out", {variant = .Ghost}).clicked {
				zoom_at(s, 1 / BUTTON_ZOOM, center)
			}
			percent := fmt.tprintf("%d%%", int(math.round(s.camera.zoom * 100)))
			if doui.button(ui, percent, {variant = .Ghost, width = doui.fixed(64), label = "Reset zoom"}).clicked {
				zoom_at(s, 1 / s.camera.zoom, center)
			}
			if doui.icon_button(ui, .Plus, "Zoom in", {variant = .Ghost}).clicked {
				zoom_at(s, BUTTON_ZOOM, center)
			}
			if doui.button(ui, "Fit", {variant = .Ghost}).clicked {
				fit(s)
			}
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	camera := s.camera
	if doui.box(ui, {width = doui.grow(), height = doui.grow()}) {
		canvas(ui, s)
		toolbar(ui, s)
	}
	if s.camera != camera {
		ui.repaint = true
	}
}

BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
POPOVER_BG :: doui.Color{0xff, 0xff, 0xff, 255}
RADIUS_LG :: 10
SHADOW :: doui.Color{0, 0, 0, 40}
RING :: doui.Color{0x3b, 0x82, 0xf6, 255}
FG :: doui.Color{0x09, 0x09, 0x0b, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
