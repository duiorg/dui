package doui

is_hovered :: proc(ui: ^Context, id: Id) -> bool {
	if id == 0 do return false
	for c in ui.chain {
		if c == id do return true
	}
	return false
}

interact :: proc(ui: ^Context, id: Id) -> Result {
	r: Result
	r.id = id
	if p, ok := ui.prev[id]; ok do r.rect = p.rect
	r.hovered = is_hovered(ui, id)
	if ui.active == id && ui.active_button == .Left {
		r.pressed = ui.pointer.down[.Left]
		if ui.pointer.released[.Left] && r.hovered && !ui.drag.active && !ui.drag.cancelled {
			r.clicked = true
			r.double_clicked = ui.pointer.clicks == 2
		}
	}
	if ui.right_click == id do r.right_clicked = true
	r.focused = ui.focus == id
	r.focus_visible = r.focused && ui.focus_visible
	if ui.a11y_press == id && id != 0 {
		r.clicked = true
		ui.a11y_press = 0
		if p, ok := ui.prev[id]; ok && .Focusable in p.flags && .Disabled not_in p.flags && ui.focus != id {
			set_focus(ui, id, true)
			r.focused = true
			r.focus_visible = true
		}
	}
	if r.focused && id != 0 {
		p := ui.prev[id]
		if .Clickable in p.flags && .Focusable in p.flags && p.flags & {.Text_Input, .Selectable, .Disabled} == {} {
			if key_pressed(ui, .Enter) || key_pressed(ui, .Space) {
				r.clicked = true
				r.by_key = true
			}
		}
	}
	return r
}

@(private)
compute_chain :: proc(ui: ^Context) {
	clear(&ui.chain)
	ui.hot = 0
	if !ui.pointer.inside do return
	p := ui.pointer.pos
	for i := len(ui.prev_hits) - 1; i >= 0; i -= 1 {
		h := ui.prev_hits[i]
		if rect_contains(h.rect, p) {
			ui.hot = h.id
			break
		}
	}
	id := ui.hot
	for n := 0; id != 0 && n < 512; n += 1 {
		append(&ui.chain, id)
		pr, ok := ui.prev[id]
		if !ok do break
		id = pr.parent
	}
}

@(private)
chain_first :: proc(ui: ^Context, want: Node_Flags) -> Id {
	for id in ui.chain {
		p := ui.prev[id]
		if .Disabled not_in p.flags && p.flags & want != {} do return id
		if .Layer in p.flags do break
	}
	return 0
}

in_chain_or_inside :: proc(ui: ^Context, id: Id) -> bool {
	return is_hovered(ui, id)
}

is_inside :: proc(ui: ^Context, id: Id, ancestor: Id) -> bool {
	if ancestor == 0 || id == 0 do return false
	x := id
	for n := 0; x != 0 && n < 512; n += 1 {
		if x == ancestor do return true
		pr, ok := ui.prev[x]
		if !ok do return false
		x = pr.parent
	}
	return false
}

@(private)
process_pointer :: proc(ui: ^Context) {
	p := &ui.pointer
	if p.pressed[.Left] || p.pressed[.Right] {
		dismiss_outside(ui)
	}
	if p.pressed[.Left] {
		target := chain_first(ui, {.Clickable})
		ftarget := chain_first(ui, {.Focusable})
		if ui.menu_mode && len(ui.dismissed) > 0 && !inside_any_open_layer(ui) {
			target = 0
			ftarget = 0
		}
		ui.active = target
		ui.active_button = .Left
		if ftarget != 0 {
			set_focus(ui, ftarget, false)
		} else if ui.focus != 0 && !is_hovered(ui, ui.focus) && !chain_has(ui, .No_Blur) {
			set_focus(ui, 0, false)
		}
		if ui.focus != 0 do ui.focus_visible = false
	}
	if p.pressed[.Right] {
		ui.right_target = chain_first(ui, {.Context_Target})
		ui.right_click = chain_first(ui, {.Clickable})
	}
}

@(private)
inside_any_open_layer :: proc(ui: ^Context) -> bool {
	for l in ui.open_layers {
		if is_hovered(ui, l.id) do return true
	}
	return false
}

@(private)
chain_has :: proc(ui: ^Context, f: Node_Flag) -> bool {
	for id in ui.chain {
		if f in ui.prev[id].flags do return true
	}
	return false
}
