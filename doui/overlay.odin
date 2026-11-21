package doui

import "base:runtime"

Layer_Options :: struct {
	anchor:      Anchor,
	modal:       bool,
	dismissable: bool,
	menu:        bool,
	autofocus:   bool,
	passthrough: bool,
	box:         Box,
	extra:       Node_Flags,
	closing:     bool,
}

Layer_State :: struct {
	restore: Id,
}

LAYER_TAG :: 0x1a7e

@(private)
layer_state_destroy :: proc(ui: ^Context, data: rawptr) {
	st := (^Layer_State)(data)
	if st.restore == 0 do return
	for e in ui.focus_order {
		if e.id == st.restore {
			ui.focus_restore = st.restore
			return
		}
	}
}

layer_dismissed :: proc(ui: ^Context, id: Id) -> bool {
	for d in ui.dismissed {
		if d == id do return true
	}
	return false
}

layer_begin :: proc(ui: ^Context, id: Id, o: Layer_Options) -> i32 {
	o := o
	fresh := false
	if o.closing {
		o.modal = false
		o.dismissable = false
		o.autofocus = false
		o.passthrough = true
		o.extra += {.Inert, .Hidden_A11y}
	} else {
		st: ^Layer_State
		st, fresh = get_state(ui, sub_id(id, LAYER_TAG), Layer_State, layer_state_destroy)
		if fresh do st.restore = ui.focus
	}
	if o.modal do append(&ui.traps, id)
	flags: Node_Flags = {.Layer} + o.extra
	if !o.passthrough do flags += {.Hit}
	if o.modal do flags += {.Modal}
	i := enter_node(ui, id, o.box, flags)
	if o.closing do ui.inert += 1
	ui.layer_order += 1
	append(
		&ui.layers,
		Layer {
			node = i,
			id = id,
			anchor = o.anchor,
			modal = o.modal,
			dismissable = o.dismissable,
			menu = o.menu,
			autofocus = fresh && o.autofocus,
			order = ui.layer_order,
		},
	)
	if o.modal do ui.nodes[i].a11y.states += {.Modal}
	return i
}

layer_end :: proc(ui: ^Context) {
	i := ui.stack[len(ui.stack) - 1]
	if .Modal in ui.nodes[i].flags && len(ui.traps) > 0 do pop(&ui.traps)
	if .Inert in ui.nodes[i].flags do ui.inert -= 1
	leave(ui)
}

layer_forget_restore :: proc(ui: ^Context, id: Id) {
	st := peek_state(ui, sub_id(id, LAYER_TAG), Layer_State)
	if st != nil do st.restore = 0
}

@(private)
layer_escape :: proc(ui: ^Context, id: Id) -> bool {
	return key_pressed(ui, .Escape)
}

dismiss_outside :: proc(ui: ^Context) {
	for l in ui.open_layers {
		if !l.dismissable do continue
		if is_hovered(ui, l.id) do continue
		if l.anchor != 0 && is_hovered(ui, l.anchor) do continue
		append(&ui.dismissed, l.id)
		if l.menu do ui.menu_mode = true
	}
}

Popover :: struct {
	side:   Side,
	align:  Align,
	width:  Size,
	anchor: Id,
	label:  string,
	modal:  bool,
	pad:    f32,
}

@(private)
popover_box :: proc(ui: ^Context, w: Size, p: f32, role: Role, label: string) -> Box {
	t := &ui.theme
	return {
		width = w,
		padding = all(p),
		gap = 8,
		fill = t.popover,
		border = t.border,
		border_width = 1,
		radius = t.radius,
		shadow = {color = t.shadow, offset = {0, 4}, blur = 16},
		role = role,
		label = label,
	}
}

@(private)
popover_end :: proc(ui: ^Context, open: ^bool, o: Popover, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	id := ui.nodes[ui.stack[len(ui.stack) - 1]].id
	if layer_escape(ui, id) {
		open^ = false
		ui.dirty = true
	}
	layer_end(ui)
}

@(require_results, deferred_in_out = popover_end)
popover :: proc(ui: ^Context, open: ^bool, o: Popover = {}, loc := #caller_location) -> bool {
	id := make_id(ui, loc)
	anchor := o.anchor != 0 ? o.anchor : ui.last_id
	if open^ && layer_dismissed(ui, id) {
		open^ = false
		ui.dirty = true
	}
	shown := presence(ui, id, open^)
	if !open^ && shown <= 0 do return false
	w := o.width
	if w == {} do w = fit()
	p := o.pad != 0 ? o.pad : 16
	b := popover_box(ui, w, p, .Popover, o.label)
	b.opacity = max(shown, 0.01)
	layer_begin(
		ui,
		id,
		{
			anchor = {to = anchor, side = o.side, align = o.align, offset = 6 - 6 * (1 - shown)},
			dismissable = true,
			autofocus = true,
			modal = o.modal,
			box = b,
			closing = !open^,
		},
	)
	return true
}

Dialog :: struct {
	title:       string,
	description: string,
	width:       f32,
	no_close:    bool,
	alert:       bool,
}

@(private)
dialog_end :: proc(ui: ^Context, open: ^bool, o: Dialog, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	leave(ui)
	id := ui.nodes[ui.stack[len(ui.stack) - 1]].id
	if layer_escape(ui, id) {
		open^ = false
		ui.dirty = true
	}
	layer_end(ui)
}

@(require_results, deferred_in_out = dialog_end)
dialog :: proc(ui: ^Context, open: ^bool, o: Dialog = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	id := make_id(ui, loc)
	if open^ && !o.alert && ui.pointer.pressed[.Left] && ui.hot == id {
		open^ = false
		ui.dirty = true
	}
	shown := presence(ui, id, open^)
	if !open^ && shown <= 0 do return false
	pad := all(16)
	pad.top += 24 * (1 - shown)
	layer_begin(
		ui,
		id,
		{
			anchor = {mode = .Fill},
			modal = true,
			autofocus = true,
			box = {fill = t.overlay, align = .Center, justify = .Center, padding = pad, opacity = max(shown, 0.01)},
			closing = !open^,
		},
	)
	w := o.width > 0 ? o.width : 440
	enter_node(
		ui,
		sub_id(id, 0xd1a),
		{
			width = {kind = .Grow, value = 1, max = w},
			padding = all(24),
			gap = 16,
			fill = t.bg,
			border = t.border,
			border_width = 1,
			radius = t.radius_lg,
			shadow = {color = t.shadow, offset = {0, 10}, blur = 30},
			role = .Dialog,
			label = o.title,
			clickable = false,
		},
		{.Hit},
	)
	ui.nodes[len(ui.nodes) - 1].a11y.states += {.Modal}
	if len(o.title) > 0 || !o.no_close {
		enter_node(ui, sub_id(id, 0x7171e), {dir = .Row, width = grow(), align = .Start, gap = 8})
		if len(o.title) > 0 || len(o.description) > 0 {
			enter_node(ui, sub_id(id, 0x7172), {width = grow(), gap = 6})
			if len(o.title) > 0 {
				i := add_node(ui, sub_id(id, 0x7173), .Text, {text = {size = 18, weight = .Bold}, role = .Heading})
				set_text(ui, i, o.title)
			}
			if len(o.description) > 0 {
				i := add_node(ui, sub_id(id, 0x7174), .Text, {text = {color = t.muted_fg}})
				set_text(ui, i, o.description)
			}
			leave(ui)
		}
		if !o.no_close {
			cid := sub_id(id, 0xc105e)
			r := interact(ui, cid)
			add_node(
				ui,
				cid,
				.Box,
				{
					width = fixed(24),
					height = fixed(24),
					radius = t.radius_sm,
					clickable = true,
					focusable = true,
					hover = {fill = t.hover},
					cursor = .Pointer,
					role = .Button,
					label = "Close",
				},
				{.No_Tab},
			)
			ui.nodes[len(ui.nodes) - 1].draw = close_draw
			if r.clicked {
				open^ = false
				ui.dirty = true
			}
		}
		leave(ui)
	}
	return true
}

@(private)
close_draw :: proc(ui: ^Context, n: ^Node) {
	r := node_rect(n)
	draw_icon(ui, .Close, rect_inset(r, 4), ui.theme.muted_fg)
}

@(private)
set_text :: proc(ui: ^Context, i: i32, s: string) {
	n := &ui.nodes[i]
	n.text = tclone(ui, s)
	n.wrap = true
	n.a11y.label = n.text
}

Tooltip_State :: struct {
	target:     Id,
	since:      f64,
	claimed:    bool,
	last_shown: f64,
	suppressed: Id,
}

Tooltip :: struct {
	below: bool,
	delay: f64,
	key:   u64,
}

tooltip :: proc(ui: ^Context, s: string, o: Tooltip = {}, loc := #caller_location) {
	target := ui.last_id
	if target == 0 do return
	ts := &ui.tooltip
	delay := o.delay > 0 ? o.delay : 0.5
	hovered := is_hovered(ui, target) && !ui.drag.active
	kb := ui.focus == target && ui.focus_visible
	if hovered && (ui.pointer.pressed[.Left] || ui.pointer.down[.Left]) do ts.suppressed = target
	if ts.suppressed == target {
		if !hovered && !kb do ts.suppressed = 0
		return
	}
	if !hovered && !kb do return
	if ts.claimed && ts.target != target do return
	ts.claimed = true
	if ts.target != target {
		ts.target = target
		ts.since = ui.time
		if kb || ui.time - ts.last_shown < 0.4 do ts.since = ui.time - delay
	}
	if ui.time - ts.since < delay {
		wake(ui, ts.since + delay)
		return
	}
	if key_pressed(ui, .Escape) {
		ts.suppressed = target
		ui.dirty = true
		return
	}
	ts.last_shown = ui.time
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	side: Side = o.below ? .Bottom : .Top
	layer_begin(
		ui,
		id,
		{
			anchor = {to = target, side = side, align = .Center, offset = 6},
			passthrough = true,
			box = {
				padding = {8, 5, 8, 5},
				fill = t.primary,
				radius = t.radius_sm,
				role = .Tooltip,
				text = {color = t.primary_fg, size = t.small_size},
				width = {kind = .Fit, max = 280},
			},
		},
	)
	i := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, i, s)
	layer_end(ui)
}

@(private)
tooltip_frame_end :: proc(ui: ^Context) {
	ts := &ui.tooltip
	if !ts.claimed do ts.target = 0
	ts.claimed = false
}
