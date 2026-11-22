package doui

import "core:strings"

Sel_Frame :: struct {
	node:  i32,
	items: int,
}

Sel_Pt :: struct {
	id:  Id,
	off: int,
}

@(private)
Sel_Pending :: enum {
	None,
	Copy,
	All,
}

@(private)
Region_Sel :: struct {
	anchor:    Sel_Pt,
	head:      Sel_Pt,
	mode:      int,
	drag_a:    Sel_Pt,
	drag_b:    Sel_Pt,
	pending:   Sel_Pending,
	menu_open: bool,
}

REGION_TAG :: 0x5e1ec
SEL_MODE_CHAR :: 1
SEL_MODE_WORD :: 2
SEL_MODE_LINE :: 3
SEL_ROW_WEIGHT :: 100000
AUTOSCROLL_MAX_STEP :: 80
AUTOSCROLL_SPEED :: 0.5
AUTOSCROLL_WAKE :: 0.016

@(private)
region_state :: proc(ui: ^Context, id: Id) -> ^Region_Sel {
	region, _ := get_state(ui, sub_id(id, REGION_TAG), Region_Sel)
	return region
}

@(private)
region_begin :: proc(ui: ^Context, id: Id, box: Box) {
	region_box := box
	region_box.clickable = true
	region_box.focusable = true
	new_node_idx := enter_node(ui, id, region_box, {.Selectable, .No_Tab})

	region := region_state(ui, id)
	if region.anchor.id != 0 {
		append(&ui.sel_pins, region.anchor.id)
		append(&ui.sel_pins, region.head.id)
	}

	append(&ui.sel_regions, Sel_Frame{node = new_node_idx, items = len(ui.sel_items)})
}

@(private)
sel_register :: proc(ui: ^Context, node_idx: i32) {
	if len(ui.sel_regions) > 0 {
		append(&ui.sel_items, node_idx)
	}
}

@(private)
sel_index :: proc(ui: ^Context, items: []i32, id: Id) -> int {
	for node_idx, item_idx in items {
		if ui.nodes[node_idx].id == id {
			return item_idx
		}
	}
	return -1
}

@(private)
sel_before :: proc(ui: ^Context, items: []i32, a, b: Sel_Pt) -> bool {
	a_idx := sel_index(ui, items, a.id)
	b_idx := sel_index(ui, items, b.id)
	if a_idx != b_idx {
		return a_idx < b_idx
	}
	return a.off < b.off
}

@(private)
sel_text_w :: proc(node: ^Node, rect: Rect) -> f32 {
	return rect.w - node.box.padding.left - node.box.padding.right
}

@(private)
sel_offset :: proc(ui: ^Context, node: ^Node, rect: Rect, pos: Vec2) -> int {
	text_w := sel_text_w(node, rect)
	text_origin := Vec2{rect.x + node.box.padding.left, rect.y + node.box.padding.top}
	local := pos - text_origin

	if node.spans != nil {
		wrap_w: f32 = 0
		if node.wrap {
			wrap_w = max(text_w, 1)
		}
		rich_layout := layout_rich(ui, node.spans, node.style, wrap_w, ui.temp)
		return rich_offset_at(ui, rich_layout, local, text_w, node.text_align)
	}

	wrap_w: f32 = 0
	if node.wrap {
		wrap_w = text_w
	}
	text_layout := layout_text(ui, node.text, node.style, wrap_w, ui.temp)
	return offset_at(text_layout, local)
}

@(private)
distance_outside :: proc(value, start, size: f32) -> f32 {
	if value < start {
		return start - value
	}
	if value > start + size {
		return value - start - size
	}
	return 0
}

@(private)
sel_hit :: proc(ui: ^Context, items: []i32, pos: Vec2) -> (Sel_Pt, bool) {
	best_idx: i32 = -1
	best_distance := max(f32)
	best_rect: Rect

	for node_idx in items {
		previous := ui.previous[ui.nodes[node_idx].id] or_continue
		rect := previous.rect

		distance_y := distance_outside(pos.y, rect.y, rect.h)
		distance_x := distance_outside(pos.x, rect.x, rect.w)
		distance := distance_y * SEL_ROW_WEIGHT + distance_x
		if distance < best_distance {
			best_distance = distance
			best_idx = node_idx
			best_rect = rect
		}
	}

	if best_idx < 0 {
		return {}, false
	}

	node := &ui.nodes[best_idx]
	if pos.y < best_rect.y {
		return {node.id, 0}, true
	}
	if pos.y > best_rect.y + best_rect.h {
		return {node.id, len(node.text)}, true
	}
	return {node.id, sel_offset(ui, node, best_rect, pos)}, true
}

@(private)
sel_over_text :: proc(ui: ^Context, items: []i32, pos: Vec2) -> bool {
	for node_idx in items {
		node := &ui.nodes[node_idx]
		previous := ui.previous[node.id] or_continue
		if !rect_contains(previous.rect, pos) {
			continue
		}

		text_w := sel_text_w(node, previous.rect)
		local := pos - Vec2{previous.rect.x + node.box.padding.left, previous.rect.y + node.box.padding.top}

		if node.spans != nil {
			wrap_w: f32 = 0
			if node.wrap {
				wrap_w = max(text_w, 1)
			}
			rich_layout := layout_rich(ui, node.spans, node.style, wrap_w, ui.temp)
			for line in rich_layout.lines {
				line_x := rich_line_x(rich_layout, line, text_w, node.text_align)
				inside_y := local.y >= line.y && local.y < line.y + line.h
				inside_x := local.x >= line_x && local.x < line_x + line.width
				if inside_y && inside_x {
					return true
				}
			}
			continue
		}

		wrap_w: f32 = 0
		if node.wrap {
			wrap_w = text_w
		}
		text_layout := layout_text(ui, node.text, node.style, wrap_w, ui.temp)
		for line in text_layout.lines {
			line_x: f32 = 0
			#partial switch node.text_align {
			case .Center:
				line_x = (text_w - line.width) / 2
			case .End:
				line_x = text_w - line.width
			}
			inside_y := local.y >= line.y && local.y < line.y + text_layout.line_h
			inside_x := local.x >= line_x && local.x < line_x + line.width
			if inside_y && inside_x {
				return true
			}
		}
	}
	return false
}

@(private)
sel_word :: proc(ui: ^Context, items: []i32, point: Sel_Pt, mode: int) -> (Sel_Pt, Sel_Pt) {
	item_idx := sel_index(ui, items, point.id)
	if item_idx < 0 {
		return point, point
	}

	text := ui.nodes[items[item_idx]].text
	if mode == SEL_MODE_LINE {
		return {point.id, 0}, {point.id, len(text)}
	}

	word_start, word_end := word_at(text, min(point.off, len(text)))
	return {point.id, word_start}, {point.id, word_end}
}

@(private)
sel_autoscroll :: proc(ui: ^Context) -> bool {
	for stack_idx := len(ui.stack) - 1; stack_idx >= 0; stack_idx -= 1 {
		node := &ui.nodes[ui.stack[stack_idx]]
		if .Scroll_Y not_in node.flags {
			continue
		}

		previous, ok := ui.previous[node.id]
		scroll := scroll_state(ui, node.id)
		if !ok || scroll == nil {
			return false
		}

		pointer_y := ui.pointer.pos.y
		overshoot: f32
		if pointer_y < previous.rect.y {
			overshoot = pointer_y - previous.rect.y
		}
		if pointer_y > previous.rect.y + previous.rect.h {
			overshoot = pointer_y - previous.rect.y - previous.rect.h
		}
		if overshoot == 0 {
			return false
		}

		max_scroll := max_offset(scroll)
		step := clamp(overshoot, -AUTOSCROLL_MAX_STEP, AUTOSCROLL_MAX_STEP) * AUTOSCROLL_SPEED
		new_offset := clamp(scroll.offset.y + step, 0, max_scroll.y)
		if new_offset == scroll.offset.y {
			return false
		}

		scroll.offset.y = new_offset
		scroll.last_active = ui.time
		wake(ui, ui.time + AUTOSCROLL_WAKE)
		return true
	}
	return false
}

@(private)
region_end :: proc(ui: ^Context) {
	frame := pop(&ui.sel_regions)
	region_node := frame.node
	items := ui.sel_items[frame.items:]
	id := ui.nodes[region_node].id
	region := region_state(ui, id)

	ui.last_id = id
	ui.last_node = region_node
	result := interact(ui, id)
	if result.right_clicked {
		set_focus(ui, id, false)
		result.focused = true
	}

	anchor_gone := sel_index(ui, items, region.anchor.id) < 0
	head_gone := sel_index(ui, items, region.head.id) < 0
	if region.anchor.id != 0 && (anchor_gone || head_gone) {
		region.anchor = {}
		region.head = {}
	}

	pointer_pos := ui.pointer.pos
	if result.pressed && ui.pointer.pressed[.Left] {
		if point, ok := sel_hit(ui, items, pointer_pos); ok {
			switch {
			case ui.pointer.clicks >= 3:
				region.anchor, region.head = sel_word(ui, items, point, SEL_MODE_LINE)
				region.mode = SEL_MODE_LINE
			case ui.pointer.clicks == 2:
				region.anchor, region.head = sel_word(ui, items, point, SEL_MODE_WORD)
				region.mode = SEL_MODE_WORD
			case:
				if .Shift in ui.mods && region.anchor.id != 0 {
					region.head = point
				} else {
					region.anchor = point
					region.head = point
				}
				region.mode = SEL_MODE_CHAR
			}
			region.drag_a = region.anchor
			region.drag_b = region.head
		}
	} else if ui.active == id && ui.pointer.down[.Left] && region.mode != 0 {
		scrolled := sel_autoscroll(ui)
		if ui.pointer.moved || scrolled {
			if point, ok := sel_hit(ui, items, pointer_pos); ok {
				if region.mode == SEL_MODE_CHAR {
					region.head = point
				} else {
					word_start, word_end := sel_word(ui, items, point, region.mode)
					if sel_before(ui, items, word_start, region.drag_a) {
						region.anchor = region.drag_b
						region.head = word_start
					} else {
						region.anchor = region.drag_a
						region.head = word_end
					}
				}
				ui.dirty = true
			}
		}
	}

	if !ui.pointer.down[.Left] {
		region.mode = 0
	}

	region_node_ptr := &ui.nodes[region_node]
	if region_node_ptr.box.cursor == .Default {
		selecting := ui.active == id && region.mode != 0
		if selecting || (result.hovered && sel_over_text(ui, items, pointer_pos)) {
			region_node_ptr.box.cursor = .Text
		}
	}

	has_selection := region.anchor.id != 0 && region.anchor != region.head
	if result.focused || ui.focus == 0 {
		primary := primary_mod(ui)
		if key_pressed(ui, .C, {primary}) && has_selection {
			region.pending = .Copy
		}
		if key_pressed(ui, .A, {primary}) {
			region.pending = .All
		}
	}

	menu_action, menu_open := text_menu(ui, false, false, has_selection, false, len(items) > 0)
	region.menu_open = menu_open
	#partial switch menu_action {
	case .Copy:
		region.pending = .Copy
	case .Select_All:
		region.pending = .All
	}

	if region.pending != .None {
		if ui.no_cull || ui.cull_disabled {
			if region.pending == .All && len(items) > 0 {
				region.anchor = {ui.nodes[items[0]].id, 0}
				last_node := &ui.nodes[items[len(items) - 1]]
				region.head = {last_node.id, len(last_node.text)}
			}
			if region.pending == .Copy {
				sel_copy_region(ui, items, region)
			}
			region.pending = .None
			ui.dirty = true
		} else {
			ui.full_next = true
			ui.dirty = true
		}
	}

	sel_mark(ui, items, region)
}

@(private)
region_range :: proc(ui: ^Context, items: []i32, region: ^Region_Sel) -> (int, int, Sel_Pt, Sel_Pt) {
	if region.anchor.id == 0 || region.anchor == region.head {
		return -1, -1, {}, {}
	}

	start := region.anchor
	end := region.head
	if sel_before(ui, items, end, start) {
		start, end = end, start
	}

	start_idx := sel_index(ui, items, start.id)
	end_idx := sel_index(ui, items, end.id)
	return start_idx, end_idx, start, end
}

@(private)
item_bounds :: proc(item_idx, start_idx, end_idx: int, start, end: Sel_Pt, text_len: int) -> (int, int) {
	lo := 0
	if item_idx == start_idx {
		lo = start.off
	}

	hi := text_len
	if item_idx == end_idx {
		hi = end.off
	}
	return lo, hi
}

@(private)
sel_mark :: proc(ui: ^Context, items: []i32, region: ^Region_Sel) {
	start_idx, end_idx, start, end := region_range(ui, items, region)
	if start_idx < 0 || end_idx < 0 {
		return
	}

	for item_idx in start_idx ..= end_idx {
		node := &ui.nodes[items[item_idx]]
		text_len := len(node.text)
		lo, hi := item_bounds(item_idx, start_idx, end_idx, start, end, text_len)
		node.sel_lo = i32(clamp(lo, 0, text_len))
		node.sel_hi = i32(clamp(hi, 0, text_len))
	}
}

@(private)
sel_copy_region :: proc(ui: ^Context, items: []i32, region: ^Region_Sel) {
	start_idx, end_idx, start, end := region_range(ui, items, region)
	if start_idx < 0 || end_idx < 0 || ui.host.clipboard_set == nil {
		return
	}

	copied := strings.builder_make(ui.temp)
	for item_idx in start_idx ..= end_idx {
		text := ui.nodes[items[item_idx]].text
		lo, hi := item_bounds(item_idx, start_idx, end_idx, start, end, len(text))
		lo = clamp(lo, 0, len(text))
		hi = clamp(hi, lo, len(text))

		if item_idx > start_idx {
			strings.write_byte(&copied, '\n')
		}
		strings.write_string(&copied, text[lo:hi])
	}

	ui.host.clipboard_set(ui.host.user, strings.to_string(copied))
}

@(private)
rich_line_x :: proc(rich_layout: ^Rich_Layout, line: Rich_Line, w: f32, align: Align) -> f32 {
	#partial switch align {
	case .Center:
		return (w - line.width) / 2
	case .End:
		return w - line.width
	}
	return 0
}

@(private)
rich_frag_x :: proc(ui: ^Context, rich_layout: ^Rich_Layout, frag: Rich_Frag, at: i32) -> f32 {
	if at <= frag.start {
		return 0
	}
	if at >= frag.end {
		return frag.w
	}

	run := rich_layout.runs[frag.span]
	prefix := rich_layout.spans[frag.span].text[frag.start:at]
	return shape(ui, run.font, run.size, prefix).width
}

rich_offset_at :: proc(ui: ^Context, rich_layout: ^Rich_Layout, pos: Vec2, w: f32, align: Align) -> int {
	if len(rich_layout.lines) == 0 {
		return 0
	}

	line_idx := len(rich_layout.lines) - 1
	for line, idx in rich_layout.lines {
		if pos.y < line.y + line.h {
			line_idx = idx
			break
		}
	}

	line := rich_layout.lines[line_idx]
	if line.count == 0 {
		if line.first > 0 {
			previous_frag := rich_layout.frags[line.first - 1]
			return int(rich_layout.base[previous_frag.span] + previous_frag.end)
		}
		return 0
	}

	x := pos.x - rich_line_x(rich_layout, line, w, align)
	frags := rich_layout.frags[line.first:line.first + line.count]
	first_frag := frags[0]
	if x <= first_frag.x {
		return int(rich_layout.base[first_frag.span] + first_frag.start)
	}

	for frag in frags {
		if x >= frag.x + frag.w {
			continue
		}

		run := rich_layout.runs[frag.span]
		frag_text := rich_layout.spans[frag.span].text[frag.start:frag.end]
		shaped := shape(ui, run.font, run.size, frag_text)
		span_base := rich_layout.base[frag.span]
		for cluster in shaped.clusters {
			if x - frag.x < cluster.x + cluster.w / 2 {
				return int(span_base + frag.start + cluster.offset)
			}
		}
		return int(span_base + frag.end)
	}

	last_frag := frags[len(frags) - 1]
	return int(rich_layout.base[last_frag.span] + last_frag.end)
}

draw_rich_selection :: proc(
	ui: ^Context,
	rich_layout: ^Rich_Layout,
	x, y, w: f32,
	align: Align,
	lo, hi: i32,
	color: Color,
) {
	for line in rich_layout.lines {
		line_x := x + rich_line_x(rich_layout, line, w, align)
		for frag in rich_layout.frags[line.first:line.first + line.count] {
			span_base := rich_layout.base[frag.span]
			sel_start := max(lo, span_base + frag.start)
			sel_end := min(hi, span_base + frag.end)
			if sel_start >= sel_end {
				continue
			}

			start_x := rich_frag_x(ui, rich_layout, frag, sel_start - span_base)
			end_x := rich_frag_x(ui, rich_layout, frag, sel_end - span_base)
			draw_rect(ui, {line_x + frag.x + start_x, y + line.y, end_x - start_x, line.h}, color)
		}
	}
}
