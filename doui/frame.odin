package doui

import "core:fmt"
import "core:mem/virtual"

begin :: proc(ui: ^Context, size: Vec2, time: f64) {
	assert(!ui.in_frame, "doui: begin called twice")
	ui.frame += 1
	ui.time = time
	ui.size = size
	ui.in_frame = true
	virtual.arena_free_all(&ui.arena)
	clear(&ui.nodes)
	clear(&ui.stack)
	clear(&ui.scopes)
	clear(&ui.seen)
	clear(&ui.traps)
	clear(&ui.groups)
	clear(&ui.layers)
	clear(&ui.focus_order)
	clear(&ui.announce)
	clear(&ui.dismissed)
	ui.dirty = false
	ui.wake_at = 0
	clear(&ui.culled)
	clear(&ui.sel_regions)
	clear(&ui.sel_items)
	clear(&ui.sel_pins)
	ui.cursor = .Default
	ui.ime = {}
	ui.menu_mode = false
	ui.layer_order = 0
	ui.inert = 0
	take_events(ui)
	p := &ui.pointer
	ui.dirty = len(ui.events) > 0 || p.pressed != {} || p.released != {} || p.wheel != {}
	if ui.dirty || p.moved do ui.reruns = 0
	for ev in ui.events {
		if ev.kind != .A11y do continue
		switch ev.action {
		case .None:
		case .Press:
			ui.a11y_press = ev.target
		case .Show_Menu:
			ui.a11y_press = ev.target
			ui.a11y_menu = ev.target
		case .Focus:
			set_focus(ui, ev.target, true)
		case .Increment:
			ui.a11y_step_id = ev.target
			ui.a11y_step = 1
		case .Decrement:
			ui.a11y_step_id = ev.target
			ui.a11y_step = -1
		case .Set_Value:
			ui.a11y_value_id = ev.target
			ui.a11y_value = ev.text
		}
	}
	ui.no_cull = ui.reveal != 0 || ui.focus_by_key || ui.full_next
	ui.full_next = false
	for ev in ui.events do if ev.kind == .Key && ev.key == .Tab do ui.no_cull = true
	compute_chain(ui)
	process_pointer(ui)
	pick_wheel_target(ui)
	drag_frame_begin(ui)
	t := ui.theme
	enter_node(
		ui,
		Id(0x600d),
		{
			width = fixed(size.x),
			height = fixed(size.y),
			text = {font = t.font, size = t.text_size, color = t.fg, weight = .Regular},
		},
	)
	evict_shapes(ui)
}

end :: proc(ui: ^Context) -> ^Output {
	if len(ui.stack) != 1 {
		n := &ui.nodes[ui.stack[len(ui.stack) - 1]]
		fmt.panicf("doui: %d node(s) left open at end of frame (innermost id %x, label %q)", len(ui.stack) - 1, u64(n.id), n.box.label)
	}
	pop(&ui.stack)
	pop(&ui.scopes)
	ui.nodes[0].end = i32(len(ui.nodes) - 1)

	if key_pressed(ui, .Tab) do focus_next(ui, false)
	if key_pressed(ui, .Tab, {.Shift}) do focus_next(ui, true)
	drag_frame_end(ui)
	gc_states(ui)
	fix_focus(ui)

	layout(ui)
	after_layout(ui)
	paint_all(ui)
	check_culled(ui)
	ui.prev, ui.cur = ui.cur, ui.prev
	ui.prev_hits, ui.hits = ui.hits, ui.prev_hits

	clear(&ui.open_layers)
	for l in ui.layers {
		append(&ui.open_layers, Layer_Prev{id = l.id, anchor = l.anchor.to, dismissable = l.dismissable, menu = l.menu})
	}

	a11y_changed := build_a11y(ui)
	tooltip_frame_end(ui)

	out := &ui.out
	out.commands = ui.commands[:]
	h := hash_commands(ui)
	out.changed = h != ui.last_hash || ui.carry_changed
	ui.last_hash = h
	out.cursor = pick_cursor(ui)
	out.ime = ui.ime
	out.a11y = ui.a11y[:]
	out.a11y_changed = a11y_changed || ui.carry_a11y
	out.a11y_focus = ui.focus
	out.announce = ui.announce[:]
	out.clear_color = ui.theme.bg
	out.menu = ui.native_req.menu != 0 ? &ui.native_req : nil

	old_hot := ui.hot
	compute_chain(ui)
	if ui.pointer.inside && ui.hot != old_hot do ui.dirty = true

	if ui.dirty {
		ui.reruns += 1
		out.rerun = ui.reruns <= 4 || len(ui.uncull) > 0 && ui.reruns <= 16
	} else {
		ui.reruns = 0
		out.rerun = false
	}
	ui.carry_changed = out.rerun && out.changed
	ui.carry_a11y = out.rerun && out.a11y_changed
	out.wake_at = ui.wake_at

	p := &ui.pointer
	p.pressed = {}
	p.released = {}
	p.wheel = {}
	p.moved = false
	if ui.active != 0 && !p.down[ui.active_button] do ui.active = 0
	ui.right_target = 0
	ui.right_click = 0
	ui.a11y_press = 0
	ui.a11y_menu = 0
	ui.native_pick = {}
	ui.a11y_step = 0
	ui.a11y_step_id = 0
	ui.a11y_value_id = 0
	ui.in_frame = false
	return out
}

@(private)
fix_focus :: proc(ui: ^Context) {
	if ui.focus != 0 {
		found := false
		for e in ui.focus_order {
			if e.id == ui.focus {
				found = true
				break
			}
		}
		if !found {
			ui.focus = 0
			ui.focus_visible = false
			ui.dirty = true
		}
	}
	if ui.focus == 0 && ui.focus_restore != 0 {
		for e in ui.focus_order {
			if e.id == ui.focus_restore {
				set_focus(ui, e.id, ui.keyboard_mode)
				break
			}
		}
	}
	ui.focus_restore = 0
	for &l in ui.layers {
		if !l.autofocus do continue
		l.autofocus = false
		n := &ui.nodes[l.node]
		first: Id
		auto: Id
		for e in ui.focus_order {
			if e.node < l.node || e.node > n.end do continue
			if !e.tab && .Autofocus not_in ui.nodes[e.node].flags do continue
			if first == 0 do first = e.id
			if .Autofocus in ui.nodes[e.node].flags && auto == 0 do auto = e.id
		}
		target := auto != 0 ? auto : first
		if target != 0 && !(ui.focus != 0 && node_in_subtree(ui, ui.focus, l.node)) {
			set_focus(ui, target, ui.keyboard_mode)
		}
	}
	if ui.pending_focus != 0 {
		for e in ui.focus_order {
			if e.id == ui.pending_focus {
				set_focus(ui, e.id, ui.keyboard_mode)
				break
			}
		}
		ui.pending_focus = 0
	}
}

@(private)
node_in_subtree :: proc(ui: ^Context, id: Id, root: i32) -> bool {
	n := &ui.nodes[root]
	for i in root ..= n.end {
		if ui.nodes[i].id == id do return true
	}
	return false
}

@(private)
pick_cursor :: proc(ui: ^Context) -> Cursor {
	if ui.drag.active do return .Grabbing
	if ui.active != 0 {
		if p, ok := ui.prev[ui.active]; ok && p.cursor != .Default do return p.cursor
	}
	for id in ui.chain {
		p := ui.prev[id]
		if .Disabled in p.flags do return .Default
		if p.cursor != .Default do return p.cursor
	}
	return ui.cursor
}

focus_later :: proc(ui: ^Context, id: Id) {
	ui.pending_focus = id
}
