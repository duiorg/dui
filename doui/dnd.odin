package doui

import "core:math"

@(private)
drag_frame_begin :: proc(ui: ^Context) {
	d := &ui.drag
	d.over = 0
	d.dropped = false
	if d.active && !ui.pointer.down[.Left] {
		d.dropped = true
		ui.dirty = true
	}
	if d.active && key_pressed(ui, .Escape) {
		d.active = false
		d.cancelled = true
		ui.dirty = true
	}
}

@(private)
drag_frame_end :: proc(ui: ^Context) {
	d := &ui.drag
	if d.active {
		ui.dirty = ui.dirty || ui.pointer.moved
		if d.dropped do d^ = {}
	} else if d.cancelled && !ui.pointer.down[.Left] && !ui.pointer.released[.Left] {
		d^ = {}
	}
}

@(private)
paint_drag_preview :: proc(ui: ^Context) {
	d := &ui.drag
	if !d.active || ui.drag_cmd_start < 0 || ui.drag_cmd_end <= ui.drag_cmd_start do return
	off := ui.pointer.pos - ui.pointer.press_pos
	set_clip(ui, {}, false)
	n := ui.drag_cmd_end - ui.drag_cmd_start
	for k in 0 ..< n {
		c := ui.commands[ui.drag_cmd_start + k]
		if c.kind == .Clip || c.kind == .Host do continue
		c.rect.x += off.x
		c.rect.y += off.y
		c.a += off
		c.b += off
		c.color.a = u8(f32(c.color.a) * 0.75)
		c.border.a = u8(f32(c.border.a) * 0.75)
		append(&ui.commands, c)
	}
}

drag_source :: proc(ui: ^Context, payload: $T, threshold: f32 = 4) -> bool {
	#assert(size_of(T) <= 64, "doui: drag payload must be 64 bytes or less")
	id := ui.last_id
	if id == 0 do return false
	if ui.last_node >= 0 && int(ui.last_node) < len(ui.nodes) && ui.nodes[ui.last_node].id == id {
		n := &ui.nodes[ui.last_node]
		n.flags += {.Clickable, .Hit}
		if n.box.cursor == .Default do n.box.cursor = .Grab
	}
	d := &ui.drag
	if d.active do return d.source == id
	if d.cancelled do return false
	if ui.active == id && ui.pointer.down[.Left] && vlen(ui.pointer.pos - ui.pointer.press_pos) > threshold {
		p := payload
		d^ = {}
		d.source = id
		d.active = true
		d.start = ui.pointer.press_pos
		d.type = T
		d.size = size_of(T)
		(^T)(&d.payload[0])^ = p
		d.rect = rect_of(ui, id)
		ui.dirty = true
		return true
	}
	return false
}

dragging :: proc(ui: ^Context, $T: typeid) -> (T, bool) {
	d := &ui.drag
	if !d.active || d.type != T do return {}, false
	return (^T)(&d.payload[0])^, true
}

drag_over :: proc(ui: ^Context, id: Id, $T: typeid) -> bool {
	d := &ui.drag
	return d.active && d.type == T && is_hovered(ui, id) && d.source != id
}

drop_target :: proc(ui: ^Context, $T: typeid) -> (T, bool) {
	id := ui.last_id
	d := &ui.drag
	if !d.active || d.type != T || id == 0 || d.source == id do return {}, false
	if !is_hovered(ui, id) do return {}, false
	d.over = id
	if d.dropped do return (^T)(&d.payload[0])^, true
	return {}, false
}

drag_cancel :: proc(ui: ^Context) {
	ui.drag = {}
}

vlen :: proc(v: Vec2) -> f32 {
	return math.sqrt(v.x * v.x + v.y * v.y)
}
