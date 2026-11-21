package doui

import "core:math/linalg"

A11y_Action :: enum u8 {
	None,
	Press,
	Focus,
	Increment,
	Decrement,
	Set_Value,
	Show_Menu,
}

input_mods :: proc(ui: ^Context, mods: Mods) {
	ui.mods = mods
}

input_key :: proc(ui: ^Context, key: Key, mods: Mods, down := true, repeat := false) {
	ui.mods = mods
	if !down do return
	ui.keyboard_mode = true
	append(&ui.pending, Event{kind = .Key, key = key, mods = mods, repeat = repeat})
}

input_text :: proc(ui: ^Context, text: string) {
	if len(text) == 0 do return
	start := len(ui.pending_text)
	append(&ui.pending_text, text)
	append(&ui.pending, Event{kind = .Text, cursor = start, value = f64(len(text))})
}

input_compose :: proc(ui: ^Context, text: string, cursor: int) {
	start := len(ui.pending_text)
	append(&ui.pending_text, text)
	append(&ui.pending, Event{kind = .Compose, cursor = cursor, value = f64(len(text)), target = Id(start)})
}

input_pointer_move :: proc(ui: ^Context, pos: Vec2) {
	if pos != ui.pointer.pos do ui.pointer.moved = true
	ui.pointer.pos = pos
	ui.pointer.inside = true
}

input_pointer_leave :: proc(ui: ^Context) {
	ui.pointer.inside = false
	ui.pointer.moved = true
}

input_pointer_button :: proc(ui: ^Context, button: Mouse_Button, down: bool, pos: Vec2) {
	input_pointer_move(ui, pos)
	if down {
		p := &ui.pointer
		if !p.down[button] {
			p.pressed[button] = true
			p.press_pos = pos
			if button == .Left {
				if ui.time - p.last_press_t < 0.45 && linalg.length(pos - p.last_press_p) < 5 {
					p.clicks += 1
				} else {
					p.clicks = 1
				}
				p.last_press_t = ui.time
				p.last_press_p = pos
			}
		}
		p.down[button] = true
		ui.keyboard_mode = false
	} else {
		if ui.pointer.down[button] do ui.pointer.released[button] = true
		ui.pointer.down[button] = false
	}
}

input_wheel :: proc(ui: ^Context, delta: Vec2, pos: Vec2) {
	input_pointer_move(ui, pos)
	ui.pointer.wheel += delta
}

input_window_focus :: proc(ui: ^Context, focused: bool) {
	ui.window_focused = focused
	if !focused {
		for b in Mouse_Button {
			if ui.pointer.down[b] {
				ui.pointer.down[b] = false
				ui.pointer.released[b] = true
			}
		}
	}
}

input_menu_result :: proc(ui: ^Context, item: Id) {
	if item != 0 do ui.native_pick = {ui.native_req.menu, item}
	ui.native_req = {}
}

input_a11y :: proc(ui: ^Context, target: Id, action: A11y_Action, text: string = "", value: f64 = 0) {
	start := len(ui.pending_text)
	append(&ui.pending_text, text)
	append(&ui.pending, Event{kind = .A11y, target = target, action = action, cursor = start, value = f64(len(text))})
}

has_input :: proc(ui: ^Context) -> bool {
	p := ui.pointer
	return(
		len(ui.pending) > 0 ||
		p.moved ||
		p.wheel != {} ||
		p.pressed[.Left] ||
		p.pressed[.Right] ||
		p.released[.Left] ||
		p.released[.Right] \
	)
}

@(private)
take_events :: proc(ui: ^Context) {
	clear(&ui.events)
	text := tclone(ui, string(ui.pending_text[:]))
	for e in ui.pending {
		ev := e
		switch e.kind {
		case .Text:
			ev.text = text[e.cursor:][:int(e.value)]
			ev.cursor = 0
		case .Compose:
			start := int(e.target)
			ev.text = text[start:][:int(e.value)]
			ev.target = 0
		case .A11y:
			ev.text = text[e.cursor:][:int(e.value)]
		case .Key:
		}
		append(&ui.events, ev)
	}
	clear(&ui.pending)
	clear(&ui.pending_text)
}

key_pressed :: proc(ui: ^Context, key: Key, mods: Mods = {}) -> bool {
	for &e in ui.events {
		if e.kind == .Key && !e.handled && e.key == key && e.mods == mods {
			e.handled = true
			return true
		}
	}
	return false
}

key_peek :: proc(ui: ^Context, key: Key, mods: Mods = {}) -> bool {
	for e in ui.events {
		if e.kind == .Key && !e.handled && e.key == key && e.mods == mods do return true
	}
	return false
}

primary_mod :: proc(ui: ^Context) -> Mod {
	return ui.host.platform == .Mac ? .Cmd : .Ctrl
}

word_mod :: proc(ui: ^Context) -> Mod {
	return ui.host.platform == .Mac ? .Alt : .Ctrl
}

text_input_keys :: proc(ui: ^Context, e: Event) -> bool {
	if e.mods == {} || e.mods == {.Shift} do return true
	prim := primary_mod(ui)
	mac := ui.host.platform == .Mac
	#partial switch e.key {
	case .Left, .Right, .Up, .Down, .Home, .End, .Backspace, .Delete:
		return true
	case .A, .C, .X, .V, .Z, .Y:
		return e.mods == {prim} || e.mods == {prim, .Shift} || (mac && e.mods == {.Ctrl})
	case .E, .K, .H, .D, .B, .F, .N, .P:
		return mac && e.mods == {.Ctrl}
	}
	return false
}

shortcut :: proc(ui: ^Context, mods: Mods, key: Key) -> bool {
	in_text := false
	if p, ok := ui.prev[ui.focus]; ok && .Text_Input in p.flags do in_text = true
	for &e in ui.events {
		if e.kind != .Key || e.handled || e.key != key || e.mods != mods do continue
		if in_text && text_input_keys(ui, e) do continue
		e.handled = true
		return true
	}
	return false
}

pointer_pos :: proc(ui: ^Context) -> Vec2 {
	return ui.pointer.pos
}
