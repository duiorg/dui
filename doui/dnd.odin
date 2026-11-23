package doui

import "core:math"

DRAG_PREVIEW_FADE :: 0.75

@(private)
drag_frame_begin :: proc(ui: ^Context) {
	drag := &ui.drag
	drag.over = 0
	drag.dropped = false

	if drag.active && !ui.pointer.down[.Left] {
		drag.dropped = true
		ui.dirty = true
	}

	if drag.active && key_pressed(ui, .Escape) {
		drag.active = false
		drag.cancelled = true
		ui.dirty = true
	}
}

@(private)
drag_frame_end :: proc(ui: ^Context) {
	drag := &ui.drag
	pointer_idle := !ui.pointer.down[.Left] && !ui.pointer.released[.Left]

	if drag.active {
		ui.dirty = ui.dirty || ui.pointer.moved
		if drag.dropped {
			drag^ = {}
		}
	} else if drag.cancelled && pointer_idle {
		drag^ = {}
	}
}

@(private)
paint_drag_preview :: proc(ui: ^Context) {
	drag := &ui.drag
	has_commands := ui.drag_command_start >= 0 && ui.drag_command_end > ui.drag_command_start
	if !drag.active || !has_commands {
		return
	}

	offset := ui.pointer.pos - ui.pointer.press_pos
	set_clip(ui, {}, false)

	command_count := ui.drag_command_end - ui.drag_command_start
	for k in 0 ..< command_count {
		command := ui.commands[ui.drag_command_start + k]
		if command.kind == .Clip || command.kind == .Host {
			continue
		}

		command.rect.x += offset.x
		command.rect.y += offset.y
		command.a += offset
		command.b += offset
		command.color.a = u8(f32(command.color.a) * DRAG_PREVIEW_FADE)
		command.border.a = u8(f32(command.border.a) * DRAG_PREVIEW_FADE)
		if command.kind == .Image {
			command.opacity *= DRAG_PREVIEW_FADE
		}
		append(&ui.commands, command)
	}
}

drag_source :: proc(ui: ^Context, payload: $T, threshold: f32 = 4) -> bool {
	#assert(size_of(T) <= 64, "doui: drag payload must be 64 bytes or less")

	id := ui.last_id
	if id == 0 {
		return false
	}

	last_node_valid := ui.last_node >= 0 && int(ui.last_node) < len(ui.nodes)
	if last_node_valid && ui.nodes[ui.last_node].id == id {
		node := &ui.nodes[ui.last_node]
		node.flags += {.Clickable, .Hit}
		if node.box.cursor == .Default {
			node.box.cursor = .Grab
		}
	}

	drag := &ui.drag
	if drag.active {
		return drag.source == id
	}
	if drag.cancelled {
		return false
	}

	pressed_here := ui.active == id && ui.pointer.down[.Left]
	if pressed_here && vlen(ui.pointer.pos - ui.pointer.press_pos) > threshold {
		payload_copy := payload

		drag^ = {}
		drag.source = id
		drag.active = true
		drag.start = ui.pointer.press_pos
		drag.type = T
		drag.size = size_of(T)
		(^T)(&drag.payload[0])^ = payload_copy
		drag.rect = rect_of(ui, id)

		ui.dirty = true
		return true
	}
	return false
}

dragging :: proc(ui: ^Context, $T: typeid) -> (T, bool) {
	drag := &ui.drag
	if !drag.active || drag.type != T {
		return {}, false
	}
	return (^T)(&drag.payload[0])^, true
}

drag_over :: proc(ui: ^Context, id: Id, $T: typeid) -> bool {
	drag := &ui.drag
	return drag.active && drag.type == T && is_hovered(ui, id) && drag.source != id
}

drop_target :: proc(ui: ^Context, $T: typeid) -> (T, bool) {
	id := ui.last_id
	drag := &ui.drag
	if !drag.active || drag.type != T || id == 0 || drag.source == id {
		return {}, false
	}
	if !is_hovered(ui, id) {
		return {}, false
	}

	drag.over = id
	if drag.dropped {
		return (^T)(&drag.payload[0])^, true
	}
	return {}, false
}

drag_cancel :: proc(ui: ^Context) {
	ui.drag = {}
}

vlen :: proc(v: Vec2) -> f32 {
	return math.sqrt(v.x * v.x + v.y * v.y)
}
