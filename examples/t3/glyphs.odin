package t3

import "core:math"
import "libs:dui"

Glyph :: enum u8 {
	Folder,
	File,
	Terminal,
	Pencil,
	Branch,
	Gear,
	Lock,
	Lock_Open,
	Monitor,
	Sidebar,
	List,
	Send,
	Stop,
	Spinner,
	Ring,
	Dot,
	Pulse,
}

Glyph_Draw :: struct {
	glyph: Glyph,
	color: dui.Color,
}

glyph :: proc(
	ui: ^dui.UI,
	kind: Glyph,
	size: f32,
	color: dui.Color,
	key: u64 = 0,
	loc := #caller_location,
) {
	data := new(Glyph_Draw, ui.temp)
	data^ = {kind, color}
	if kind == .Spinner || kind == .Pulse {
		dui.next_frame(ui)
	}
	dui.custom(
		ui,
		{width = dui.fixed(size), height = dui.fixed(size), key = key},
		draw_glyph,
		data,
		loc,
	)
}

@(private = "file")
line :: proc(ui: ^dui.UI, from, to: dui.Vec2, width: f32, color: dui.Color) {
	dui.draw_line(ui, from, to, width, color)
}

@(private = "file")
poly :: proc(ui: ^dui.UI, points: []dui.Vec2, width: f32, color: dui.Color, closed := false) {
	for i in 0 ..< len(points) - 1 {
		line(ui, points[i], points[i + 1], width, color)
	}
	if closed {
		line(ui, points[len(points) - 1], points[0], width, color)
	}
}

@(private = "file")
ring :: proc(ui: ^dui.UI, center: dui.Vec2, radius, width: f32, color: dui.Color) {
	dui.draw_rect(
		ui,
		{center.x - radius, center.y - radius, 2 * radius, 2 * radius},
		{},
		radius,
		color,
		width,
	)
}

@(private = "file")
disc :: proc(ui: ^dui.UI, center: dui.Vec2, radius: f32, color: dui.Color) {
	dui.draw_rect(
		ui,
		{center.x - radius, center.y - radius, 2 * radius, 2 * radius},
		color,
		radius,
	)
}

@(private = "file")
arc :: proc(
	ui: ^dui.UI,
	center: dui.Vec2,
	radius, start_angle, end_angle, width: f32,
	color: dui.Color,
) {
	steps :: 12
	prev := center + radius * dui.Vec2{math.cos(start_angle), math.sin(start_angle)}
	for i in 1 ..= steps {
		angle := start_angle + (end_angle - start_angle) * f32(i) / steps
		next := center + radius * dui.Vec2{math.cos(angle), math.sin(angle)}
		line(ui, prev, next, width, color)
		prev = next
	}
}

@(private = "file")
draw_glyph :: proc(ui: ^dui.UI, rect: dui.Rect, glyph_draw: ^Glyph_Draw) {
	color := glyph_draw.color
	size := min(rect.w, rect.h)
	center := dui.rect_center(rect)
	stroke: f32 = 1.3

	switch glyph_draw.glyph {
	case .Folder:
		w := size
		h := size * 0.8
		x0 := center.x - w / 2
		y0 := center.y - h / 2
		poly(
			ui,
			{
				{x0, y0 + h},
				{x0, y0},
				{x0 + w * 0.38, y0},
				{x0 + w * 0.5, y0 + h * 0.18},
				{x0 + w, y0 + h * 0.18},
				{x0 + w, y0 + h},
			},
			stroke,
			color,
			true,
		)
	case .File:
		w := size * 0.74
		h := size
		x0 := center.x - w / 2
		y0 := center.y - h / 2
		poly(
			ui,
			{
				{x0, y0},
				{x0 + w * 0.6, y0},
				{x0 + w, y0 + h * 0.32},
				{x0 + w, y0 + h},
				{x0, y0 + h},
			},
			stroke,
			color,
			true,
		)
	case .Terminal:
		poly(
			ui,
			{
				{center.x - size * 0.42, center.y - size * 0.3},
				{center.x - size * 0.12, center.y},
				{center.x - size * 0.42, center.y + size * 0.3},
			},
			stroke,
			color,
		)
		line(
			ui,
			{center.x + size * 0.02, center.y + size * 0.32},
			{center.x + size * 0.45, center.y + size * 0.32},
			stroke,
			color,
		)
	case .Pencil:
		a := dui.Vec2{center.x - size * 0.4, center.y + size * 0.4}
		b := dui.Vec2{center.x + size * 0.3, center.y - size * 0.3}
		poly(
			ui,
			{
				a,
				{a.x, a.y - size * 0.2},
				{b.x - size * 0.07, b.y - size * 0.07},
				{b.x + size * 0.13, b.y + size * 0.13},
				{a.x + size * 0.2, a.y},
			},
			stroke,
			color,
			true,
		)
	case .Branch:
		r := size * 0.14
		a := dui.Vec2{center.x - size * 0.24, center.y - size * 0.34}
		b := dui.Vec2{center.x - size * 0.24, center.y + size * 0.34}
		d := dui.Vec2{center.x + size * 0.28, center.y - size * 0.2}
		ring(ui, a, r, stroke, color)
		ring(ui, b, r, stroke, color)
		ring(ui, d, r, stroke, color)
		line(ui, {a.x, a.y + r}, {b.x, b.y - r}, stroke, color)
		poly(
			ui,
			{
				{d.x, d.y + r},
				{d.x, center.y + size * 0.02},
				{a.x + size * 0.02, b.y - r - size * 0.08},
			},
			stroke,
			color,
		)
	case .Gear:
		ring(ui, center, size * 0.24, 1.4, color)
		for i in 0 ..< 8 {
			angle := f32(i) * math.PI / 4
			direction := dui.Vec2{math.cos(angle), math.sin(angle)}
			line(
				ui,
				center + direction * (size * 0.3),
				center + direction * (size * 0.47),
				2.2,
				color,
			)
		}
		ring(ui, center, size * 0.37, 1.4, color)
	case .Lock, .Lock_Open:
		open := glyph_draw.glyph == .Lock_Open
		body := dui.Rect{center.x - size * 0.36, center.y - size * 0.04, size * 0.72, size * 0.5}
		dui.draw_rect(ui, body, {}, 2, color, stroke)
		shackle_center := dui.Vec2{center.x, center.y - size * 0.16}
		r := size * 0.2
		if open {
			shackle_center.x += size * 0.3
		}
		arc(ui, shackle_center, r, math.PI, 2 * math.PI, stroke, color)
		bottom := body.y
		if open {
			bottom = shackle_center.y + size * 0.05
		}
		line(
			ui,
			{shackle_center.x - r, shackle_center.y},
			{shackle_center.x - r, bottom},
			stroke,
			color,
		)
		line(
			ui,
			{shackle_center.x + r, shackle_center.y},
			{shackle_center.x + r, body.y},
			stroke,
			color,
		)
	case .Monitor:
		dui.draw_rect(
			ui,
			{center.x - size / 2, center.y - size * 0.42, size, size * 0.64},
			{},
			2,
			color,
			stroke,
		)
		line(
			ui,
			{center.x - size * 0.22, center.y + size * 0.42},
			{center.x + size * 0.22, center.y + size * 0.42},
			stroke,
			color,
		)
	case .Sidebar:
		frame := dui.Rect{center.x - size / 2, center.y - size * 0.4, size, size * 0.8}
		dui.draw_rect(ui, frame, {}, 3, color, stroke)
		line(
			ui,
			{frame.x + size * 0.36, frame.y},
			{frame.x + size * 0.36, frame.y + frame.h},
			stroke,
			color,
		)
	case .List:
		for i in 0 ..< 3 {
			y := center.y - size * 0.32 + f32(i) * size * 0.32
			disc(ui, {center.x - size * 0.4, y}, 1.1, color)
			line(ui, {center.x - size * 0.18, y}, {center.x + size * 0.45, y}, stroke, color)
		}
	case .Send:
		line(ui, {center.x, center.y + size * 0.45}, {center.x, center.y - size * 0.4}, 2, color)
		poly(
			ui,
			{
				{center.x - size * 0.38, center.y - size * 0.02},
				{center.x, center.y - size * 0.42},
				{center.x + size * 0.38, center.y - size * 0.02},
			},
			2,
			color,
		)
	case .Stop:
		dui.draw_rect(
			ui,
			{center.x - size * 0.35, center.y - size * 0.35, size * 0.7, size * 0.7},
			color,
			2,
		)
	case .Spinner:
		r := size * 0.4
		ring(ui, center, r, 1.6, dui.with_alpha(color, color.a / 5))
		a := f32(math.mod(ui.time * 2 * math.PI, 2 * math.PI))
		arc(ui, center, r, a, a + 1.75, 1.6, color)
	case .Ring:
		ring(ui, center, size * 0.24, 1.2, color)
	case .Dot:
		disc(ui, center, size * 0.25, color)
	case .Pulse:
		pulse := 0.4 + 0.6 * (0.5 + 0.5 * math.sin(f32(ui.time) * 5))
		disc(ui, center, size * 0.5, dui.with_alpha(color, u8(f32(color.a) * 0.18 * pulse)))
		disc(ui, center, size * 0.25, dui.with_alpha(color, u8(f32(color.a) * pulse)))
	}
}
