package doui

import "base:runtime"

@(private)
focus_within :: proc(ui: ^Context, id: Id) -> bool {
	return within(ui, ui.focus, id)
}

@(private)
within :: proc(ui: ^Context, node_id, id: Id) -> bool {
	ancestor_id := node_id
	for _ in 0 ..< 256 {
		if ancestor_id == 0 {
			return false
		}
		if ancestor_id == id {
			return true
		}

		previous, ok := ui.previous[ancestor_id]
		if !ok {
			return false
		}
		ancestor_id = previous.parent
	}
	return false
}

@(private)
try_cull :: proc(ui: ^Context, id: Id, box: Box) -> bool {
	if ui.cull_disabled || ui.no_cull || box.position == .Absolute {
		return false
	}

	if previous, ok := ui.previous[id]; ok && .Layer in previous.flags {
		return false
	}
	if id in ui.uncull {
		return false
	}

	remembered, remembered_ok := ui.remembered[id]
	if !remembered_ok {
		return false
	}

	parent_idx := ui.stack[len(ui.stack) - 1]
	parent_id := ui.nodes[parent_idx].id
	parent_remembered, parent_ok := ui.remembered[parent_id]
	if !parent_ok {
		return false
	}

	parent_resized := abs(parent_remembered.rect.w - remembered.parent_width) > 0.5
	if parent_resized {
		return false
	}

	scroller, scroll_offset := current_scroller(ui)
	rect := remembered.rect
	if remembered.scroller == scroller {
		rect.x -= scroll_offset.x - remembered.scroll_offset.x
		rect.y -= scroll_offset.y - remembered.scroll_offset.y
	}

	clip := remembered.clip
	margin := max(clip.h, 200)
	near_y := rect.y + rect.h >= clip.y - margin && rect.y <= clip.y + clip.h + margin
	near_x := rect.x + rect.w >= clip.x - margin && rect.x <= clip.x + clip.w + margin
	if near_y && near_x {
		return false
	}

	if ui.focus != 0 && focus_within(ui, id) {
		return false
	}

	for pin in ui.sel_pins {
		if within(ui, pin, id) {
			return false
		}
	}

	width := box.width
	if width.kind == .Fit {
		width = fixed(rect.w)
	}

	culled_box := Box {
		width  = width,
		height = fixed(rect.h),
		span   = box.span,
	}
	new_node_idx := add_node(ui, id, .Box, culled_box, {.Culled, .Hidden_A11y})
	ui.nodes[new_node_idx].cull_width = remembered.parent_width

	ui.culled[id] = true
	ui.last_id = id
	ui.last_node = new_node_idx
	return true
}

@(private)
current_scroller :: proc(ui: ^Context) -> (Id, Vec2) {
	for stack_pos := len(ui.stack) - 1; stack_pos >= 0; stack_pos -= 1 {
		node := &ui.nodes[ui.stack[stack_pos]]
		if .Scroll_Y in node.flags {
			return node.id, node.scroll
		}
	}
	return 0, {}
}

@(private)
enter_or_cull :: proc(ui: ^Context, box: Box, loc: runtime.Source_Code_Location) -> bool {
	id := make_id(ui, loc, box.key)
	if try_cull(ui, id, box) {
		return false
	}

	if box.select_text {
		region_begin(ui, id, box)
		return true
	}

	enter_node(ui, id, box)
	return true
}

@(private)
check_culled :: proc(ui: ^Context) {
	zone(.Cull_Check)

	clear(&ui.uncull)
	if len(ui.culled) == 0 {
		return
	}

	for &node in ui.nodes {
		if .Culled not_in node.flags {
			continue
		}

		rect := node_rect(&node)
		visible := rect_intersect(rect, node.clip_rect)

		parent_width := node.w
		if node.parent >= 0 {
			parent_width = ui.nodes[node.parent].w
		}

		is_visible := visible.w > 0 && visible.h > 0
		parent_resized := abs(parent_width - node.cull_width) > 0.5
		if is_visible || parent_resized {
			ui.uncull[node.id] = true
			ui.dirty = true
		}
	}
	count(.Uncull, len(ui.uncull))
}

culled_count :: proc(ui: ^Context) -> int {
	return len(ui.culled)
}
