package sevenguis

import doui "../../doui"
import "core:fmt"
import "core:math/linalg"
import "core:slice"

Circle :: struct {
	center:   doui.Vec2,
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

circles :: proc(ui: ^doui.Context, s: ^Circles) {
	if doui.column(ui, {gap = 8, width = doui.fixed(560)}) {
		if doui.row(ui, {gap = 8, justify = .Center, width = doui.grow()}) {
			if doui.button(ui, "Undo", {disabled = len(s.undo) == 0}).clicked do swap_history(s, &s.undo, &s.redo)
			if doui.button(ui, "Redo", {disabled = len(s.redo) == 0}).clicked do swap_history(s, &s.redo, &s.undo)
		}

		canvas_box := doui.Box {
			width        = doui.grow(),
			height       = doui.fixed(380),
			fill         = ui.theme.bg,
			border       = ui.theme.border,
			border_width = 1,
			clip         = true,
			clickable    = true,
			label        = "Canvas",
		}
		canvas := doui.custom(ui, canvas_box, draw_circles, s)
		mouse := doui.pointer_pos(ui) - {canvas.rect.x, canvas.rect.y}
		if !s.menu_open && !s.adjusting do s.hover = canvas.hovered ? nearest(s, mouse) : -1
		if canvas.clicked && s.hover < 0 {
			save_history(s)
			append(&s.circles, Circle{mouse, 30})
		}
		if canvas.right_clicked do s.target = s.hover

		s.menu_open = false
		if doui.context_menu(ui, {disabled = s.target < 0}) {
			s.menu_open = true
			if doui.menu_item(ui, "Adjust diameter…") {
				s.adjusting = true
				s.before = s.circles[s.target].diameter
			}
		}
	}

	if !s.adjusting do return
	circle := &s.circles[s.target]
	title := fmt.tprintf("Adjust diameter of circle at (%.0f, %.0f)", circle.center.x, circle.center.y)
	if doui.dialog(ui, &s.adjusting, {title = title}) {
		doui.slider(ui, &circle.diameter, {min = 4, max = 200, step = 1, label = "Diameter"})
	}
	if !s.adjusting && circle.diameter != s.before {
		after := circle.diameter
		circle.diameter = s.before
		save_history(s)
		circle.diameter = after
	}
}

nearest :: proc(s: ^Circles, p: doui.Vec2) -> int {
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

draw_circles :: proc(ui: ^doui.Context, rect: doui.Rect, data: rawptr) {
	s := (^Circles)(data)
	for c, i in s.circles {
		r := c.diameter / 2
		fill := i == s.hover ? ui.theme.muted_fg : doui.Color{}
		doui.draw_rect(
			ui,
			{rect.x + c.center.x - r, rect.y + c.center.y - r, c.diameter, c.diameter},
			fill,
			r,
			ui.theme.fg,
			1,
		)
	}
}
