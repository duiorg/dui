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

circles :: proc(ui: ^dui.UI, circles_state: ^Circles) {
	if dui.column(ui, {gap = 8, width = dui.fixed(560)}) {
		if dui.row(ui, {gap = 8, justify = .Center, width = dui.grow()}) {
			if dui.button(ui, "Undo", {disabled = len(circles_state.undo) == 0}).clicked {
				swap_history(circles_state, &circles_state.undo, &circles_state.redo)
			}
			if dui.button(ui, "Redo", {disabled = len(circles_state.redo) == 0}).clicked {
				swap_history(circles_state, &circles_state.redo, &circles_state.undo)
			}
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
		canvas := dui.custom(ui, canvas_box, draw_circles, circles_state)
		mouse: dui.Vec2
		if canvas.hovered || canvas.clicked do mouse = dui.pointer_pos(ui) - {canvas.rect.x, canvas.rect.y}

		if !circles_state.menu_open && !circles_state.adjusting {
			circles_state.hover = -1
			if canvas.hovered do circles_state.hover = nearest(circles_state, mouse)
		}
		if canvas.clicked && circles_state.hover < 0 {
			save_history(circles_state)
			append(&circles_state.circles, Circle{mouse, 30})
		}
		if canvas.right_clicked {
			circles_state.target = circles_state.hover
		}

		circles_state.menu_open = false
		if dui.context_menu(ui, {disabled = circles_state.target < 0}) {
			circles_state.menu_open = true
			if dui.menu_item(ui, "Adjust diameter…") {
				circles_state.adjusting = true
				circles_state.before = circles_state.circles[circles_state.target].diameter
			}
		}
	}

	if !circles_state.adjusting do return

	circle := &circles_state.circles[circles_state.target]
	title := fmt.tprintf(
		"Adjust diameter of circle at (%.0f, %.0f)",
		circle.center.x,
		circle.center.y,
	)
	if dui.dialog(ui, &circles_state.adjusting, {title = title}) {
		dui.slider(ui, &circle.diameter, {min = 4, max = 200, step = 1, label = "Diameter"})
	}

	if !circles_state.adjusting && circle.diameter != circles_state.before {
		after := circle.diameter
		circle.diameter = circles_state.before
		save_history(circles_state)
		circle.diameter = after
	}
}

nearest :: proc(circles_state: ^Circles, point: dui.Vec2) -> int {
	best := -1
	best_dist := f32(max(f32))
	for circle, i in circles_state.circles {
		dist := linalg.distance(circle.center, point)
		if dist < circle.diameter / 2 && dist < best_dist {
			best = i
			best_dist = dist
		}
	}

	return best
}

save_history :: proc(circles_state: ^Circles) {
	append(&circles_state.undo, slice.clone_to_dynamic(circles_state.circles[:]))

	for redo_step in circles_state.redo do delete(redo_step)
	clear(&circles_state.redo)
}

swap_history :: proc(circles_state: ^Circles, from, to: ^[dynamic][dynamic]Circle) {
	append(to, circles_state.circles)
	circles_state.circles = pop(from)
	circles_state.hover = -1
	circles_state.target = -1
}

draw_circles :: proc(ui: ^dui.UI, rect: dui.Rect, circles_state: ^Circles) {
	for circle, circle_idx in circles_state.circles {
		radius := circle.diameter / 2

		fill := dui.Color{}
		if circle_idx == circles_state.hover do fill = MUTED_FG

		dui.draw_rect(
			ui,
			{
				rect.x + circle.center.x - radius,
				rect.y + circle.center.y - radius,
				circle.diameter,
				circle.diameter,
			},
			fill,
			radius,
			FG,
			1,
		)
	}
}
