package sevenguis

import "core:fmt"
import "core:math/linalg"
import "core:slice"
import "libs:dui"

Circle :: struct {
	center:   dui.Vec2,
	diameter: f32,
}

Circles :: struct {
	circles:    [dynamic]Circle,
	undo, redo: [dynamic][dynamic]Circle,
	hover:      int,
	target:     int,
	menu_open:  bool,
	adjusting:  bool,
	before:     f32,
}

circles :: proc(ui: ^dui.Context, s: ^Circles) {
	if dui.column(ui, {gap = 8, width = dui.fixed(560)}) {
		if dui.row(ui, {gap = 8, justify = .Center, width = dui.grow()}) {
			if dui.button(ui, "Undo", {disabled = len(s.undo) == 0}).clicked do swap_history(s, &s.undo, &s.redo)
			if dui.button(ui, "Redo", {disabled = len(s.redo) == 0}).clicked do swap_history(s, &s.redo, &s.undo)
		}

		canvas_box := dui.Box {
			width        = dui.grow(),
			height       = dui.fixed(380),
			fill         = BG,
			border       = BORDER,
			border_width = 1,
			clip         = true,
			clickable    = true,
			label        = "Canvas",
		}
		canvas := dui.custom(ui, canvas_box, draw_circles, s)
		mouse := ui.pointer.pos - {canvas.rect.x, canvas.rect.y}
		if !s.menu_open && !s.adjusting do s.hover = canvas.hovered ? nearest(s, mouse) : -1
		if canvas.clicked && s.hover < 0 {
			save_history(s)
			append(&s.circles, Circle{mouse, 30})
		}
		if canvas.right_clicked do s.target = s.hover

		s.menu_open = false
		if dui.context_menu(ui, {disabled = s.target < 0}) {
			s.menu_open = true
			if dui.menu_item(ui, "Adjust diameter…") {
				s.adjusting = true
				s.before = s.circles[s.target].diameter
			}
		}
	}

	if !s.adjusting do return
	circle := &s.circles[s.target]
	title := fmt.tprintf("Adjust diameter of circle at (%.0f, %.0f)", circle.center.x, circle.center.y)
	if dui.dialog(ui, &s.adjusting, {title = title}) {
		dui.slider(ui, &circle.diameter, {min = 4, max = 200, step = 1, label = "Diameter"})
	}
	if !s.adjusting && circle.diameter != s.before {
		after := circle.diameter
		circle.diameter = s.before
		save_history(s)
		circle.diameter = after
	}
}

nearest :: proc(s: ^Circles, p: dui.Vec2) -> int {
	best, best_dist := -1, f32(max(f32))
	for c, i in s.circles {
		dist := linalg.distance(c.center, p)
		if dist < c.diameter / 2 && dist < best_dist do best, best_dist = i, dist
	}
	return best
}

save_history :: proc(s: ^Circles) {
	append(&s.undo, slice.clone_to_dynamic(s.circles[:]))
	for r in s.redo do delete(r)
	clear(&s.redo)
}

swap_history :: proc(s: ^Circles, from, to: ^[dynamic][dynamic]Circle) {
	append(to, s.circles)
	s.circles = pop(from)
	s.hover, s.target = -1, -1
}

draw_circles :: proc(ui: ^dui.Context, rect: dui.Rect, s: ^Circles) {
	for c, i in s.circles {
		r := c.diameter / 2
		fill := i == s.hover ? MUTED_FG : dui.Color{}
		dui.draw_rect(
			ui,
			{rect.x + c.center.x - r, rect.y + c.center.y - r, c.diameter, c.diameter},
			fill,
			r,
			FG,
			1,
		)
	}
}
