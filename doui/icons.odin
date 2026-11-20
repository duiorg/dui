package doui

import "core:math"

Icon :: enum u8 {
	None,
	Check,
	Chevron_Down,
	Chevron_Up,
	Chevron_Left,
	Chevron_Right,
	Close,
	Plus,
	Minus,
	More,
	Dot,
	Search,
	Grip,
	Sun,
	Moon,
}

@(private)
Icon_Draw :: struct {
	icon:  Icon,
	color: Color,
}

draw_icon :: proc(ui: ^Context, ic: Icon, r: Rect, color: Color) {
	s := min(r.w, r.h)
	ox := r.x + (r.w - s) / 2
	oy := r.y + (r.h - s) / 2
	P :: proc(ox, oy, s, x, y: f32) -> Vec2 {
		return {ox + x * s, oy + y * s}
	}
	lw := max(1.5, s / 9)
	switch ic {
	case .None:
	case .Check:
		draw_line(ui, P(ox, oy, s, 0.22, 0.52), P(ox, oy, s, 0.42, 0.72), lw, color)
		draw_line(ui, P(ox, oy, s, 0.42, 0.72), P(ox, oy, s, 0.8, 0.3), lw, color)
	case .Chevron_Down:
		draw_line(ui, P(ox, oy, s, 0.28, 0.4), P(ox, oy, s, 0.5, 0.62), lw, color)
		draw_line(ui, P(ox, oy, s, 0.5, 0.62), P(ox, oy, s, 0.72, 0.4), lw, color)
	case .Chevron_Up:
		draw_line(ui, P(ox, oy, s, 0.28, 0.6), P(ox, oy, s, 0.5, 0.38), lw, color)
		draw_line(ui, P(ox, oy, s, 0.5, 0.38), P(ox, oy, s, 0.72, 0.6), lw, color)
	case .Chevron_Right:
		draw_line(ui, P(ox, oy, s, 0.4, 0.28), P(ox, oy, s, 0.62, 0.5), lw, color)
		draw_line(ui, P(ox, oy, s, 0.62, 0.5), P(ox, oy, s, 0.4, 0.72), lw, color)
	case .Chevron_Left:
		draw_line(ui, P(ox, oy, s, 0.6, 0.28), P(ox, oy, s, 0.38, 0.5), lw, color)
		draw_line(ui, P(ox, oy, s, 0.38, 0.5), P(ox, oy, s, 0.6, 0.72), lw, color)
	case .Close:
		draw_line(ui, P(ox, oy, s, 0.28, 0.28), P(ox, oy, s, 0.72, 0.72), lw, color)
		draw_line(ui, P(ox, oy, s, 0.72, 0.28), P(ox, oy, s, 0.28, 0.72), lw, color)
	case .Plus:
		draw_line(ui, P(ox, oy, s, 0.5, 0.22), P(ox, oy, s, 0.5, 0.78), lw, color)
		draw_line(ui, P(ox, oy, s, 0.22, 0.5), P(ox, oy, s, 0.78, 0.5), lw, color)
	case .Minus:
		draw_line(ui, P(ox, oy, s, 0.24, 0.5), P(ox, oy, s, 0.76, 0.5), lw, color)
	case .More:
		d := s * 0.14
		for k in 0 ..< 3 {
			c := P(ox, oy, s, 0.22 + f32(k) * 0.28, 0.5)
			draw_rect(ui, {c.x - d / 2, c.y - d / 2, d, d}, color, d / 2)
		}
	case .Dot:
		d := s * 0.45
		draw_rect(ui, {ox + (s - d) / 2, oy + (s - d) / 2, d, d}, color, d / 2)
	case .Search:
		d := s * 0.5
		draw_rect(ui, {ox + s * 0.16, oy + s * 0.16, d, d}, {}, d / 2, color, lw)
		draw_line(ui, P(ox, oy, s, 0.6, 0.6), P(ox, oy, s, 0.82, 0.82), lw, color)
	case .Grip:
		d := s * 0.12
		for row in 0 ..< 3 {
			for col in 0 ..< 2 {
				c := P(ox, oy, s, 0.38 + f32(col) * 0.24, 0.26 + f32(row) * 0.24)
				draw_rect(ui, {c.x - d / 2, c.y - d / 2, d, d}, color, d / 2)
			}
		}
	case .Sun:
		d := s * 0.36
		draw_rect(ui, {ox + (s - d) / 2, oy + (s - d) / 2, d, d}, {}, d / 2, color, lw)
		for k in 0 ..< 8 {
			a := f32(k) * math.PI / 4
			c := Vec2{ox + s / 2, oy + s / 2}
			dir := Vec2{math.cos(a), math.sin(a)}
			draw_line(ui, c + dir * s * 0.32, c + dir * s * 0.44, lw * 0.8, color)
		}
	case .Moon:
		d := s * 0.6
		draw_rect(ui, {ox + s * 0.2, oy + s * 0.2, d, d}, {}, d / 2, color, lw)
	}
}

@(private)
icon_node_draw :: proc(ui: ^Context, n: ^Node) {
	d := (^Icon_Draw)(n.draw_data)
	col := d.color
	if col.a == 0 do col = n.style.color
	draw_icon(ui, d.icon, node_rect(n), col)
}

icon :: proc(ui: ^Context, ic: Icon, size: f32 = 16, color: Color = {}, loc := #caller_location) {
	id := make_id(ui, loc)
	i := add_node(ui, id, .Box, {width = fixed(size), height = fixed(size)})
	d := new(Icon_Draw, ui.temp)
	d^ = {ic, color}
	ui.nodes[i].draw = icon_node_draw
	ui.nodes[i].draw_data = d
}

@(private)
icon_child :: proc(ui: ^Context, parent: Id, tag: u64, ic: Icon, size: f32, color: Color = {}) {
	i := add_node(ui, sub_id(parent, tag), .Box, {width = fixed(size), height = fixed(size)})
	d := new(Icon_Draw, ui.temp)
	d^ = {ic, color}
	ui.nodes[i].draw = icon_node_draw
	ui.nodes[i].draw_data = d
}
