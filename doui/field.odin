package doui

import "base:runtime"
import "core:strings"

Field :: struct {
	placeholder: string,
	label:       string,
	width:       Size,
	disabled:    bool,
	read_only:   bool,
	max_len:     int,
	autofocus:   bool,
	rows:        int,
	mono:        bool,
	key:         u64,
	borderless:  bool,
}

Edit_Kind :: enum u8 {
	None,
	Insert,
	Delete,
	Other,
}

Undo_Entry :: struct {
	text:   string,
	anchor: int,
	head:   int,
}

Edit_State :: struct {
	anchor:      int,
	head:        int,
	goal_x:      f32,
	has_goal:    bool,
	scroll:      Vec2,
	compose:     [dynamic]u8,
	compose_at:  int,
	undo:        [dynamic]Undo_Entry,
	redo:        [dynamic]Undo_Entry,
	last_kind:   Edit_Kind,
	last_time:   f64,
	last_head:   int,
	blink:       f64,
	drag_mode:   int,
	drag_a:      int,
	drag_b:      int,
	was_focused: bool,
}

@(private)
edit_destroy :: proc(ui: ^Context, data: rawptr) {
	st := (^Edit_State)(data)
	for u in st.undo do delete(u.text, ui.allocator)
	for u in st.redo do delete(u.text, ui.allocator)
	delete(st.undo)
	delete(st.redo)
	delete(st.compose)
}

@(private)
Edit_Ctx :: struct {
	ui:        ^Context,
	st:        ^Edit_State,
	buf:       ^[dynamic]u8,
	style:     Text_Style,
	wrap_w:    f32,
	multiline: bool,
	max_len:   int,
	changed:   bool,
	read_only: bool,
}

@(private)
ec_text :: proc(e: ^Edit_Ctx) -> string {
	return string(e.buf[:])
}

@(private)
ec_layout :: proc(e: ^Edit_Ctx) -> ^Text_Layout {
	return layout_text(e.ui, ec_text(e), e.style, e.multiline ? e.wrap_w : 0, e.ui.temp)
}

@(private)
push_undo :: proc(e: ^Edit_Ctx, kind: Edit_Kind) {
	st := e.st
	ui := e.ui
	if kind != st.last_kind || ui.time - st.last_time > 1.0 || st.head != st.last_head || st.anchor != st.head || kind == .Other {
		append(&st.undo, Undo_Entry{text = strings.clone(ec_text(e), ui.allocator), anchor = st.anchor, head = st.head})
		if len(st.undo) > 200 {
			delete(st.undo[0].text, ui.allocator)
			ordered_remove(&st.undo, 0)
		}
		for u in st.redo do delete(u.text, ui.allocator)
		clear(&st.redo)
	}
	st.last_kind = kind
	st.last_time = ui.time
}

@(private)
ec_replace :: proc(e: ^Edit_Ctx, lo, hi: int, ins: string, kind: Edit_Kind) {
	if e.read_only do return
	s := ins
	if !e.multiline {
		if strings.contains_rune(s, '\n') || strings.contains_rune(s, '\r') {
			b := make([]u8, len(s), e.ui.temp)
			for i in 0 ..< len(s) do b[i] = (s[i] == '\n' || s[i] == '\r') ? ' ' : s[i]
			s = string(b)
		}
	}
	if e.max_len > 0 {
		room := e.max_len - (len(e.buf) - (hi - lo))
		if room <= 0 do s = ""
		else if len(s) > room {
			cut := room
			for cut > 0 && (s[cut] & 0xC0) == 0x80 do cut -= 1
			s = s[:cut]
		}
	}
	if lo == hi && len(s) == 0 do return
	push_undo(e, kind)
	buf_replace(e.buf, lo, hi, s)
	e.st.anchor = lo + len(s)
	e.st.head = e.st.anchor
	e.st.last_head = e.st.head
	e.st.has_goal = false
	e.changed = true
}

@(private)
sel_range :: proc(st: ^Edit_State) -> (int, int) {
	return min(st.anchor, st.head), max(st.anchor, st.head)
}

@(private)
ec_move :: proc(e: ^Edit_Ctx, to: int, extend: bool) {
	e.st.head = clamp(to, 0, len(e.buf))
	if !extend do e.st.anchor = e.st.head
}

@(private)
visual_line_bounds :: proc(tl: ^Text_Layout, head: int) -> (int, int) {
	li := line_of(tl, head)
	l := tl.lines[li]
	end := l.end
	if l.soft && end > l.start && is_break_space(tl.text[end - 1]) do end -= 1
	return l.start, end
}

@(private)
ec_vertical :: proc(e: ^Edit_Ctx, dir: int, extend: bool) {
	st := e.st
	if !e.multiline {
		ec_move(e, dir < 0 ? 0 : len(e.buf), extend)
		return
	}
	tl := ec_layout(e)
	li := line_of(tl, st.head)
	if !st.has_goal {
		st.goal_x = line_x(tl, li, st.head)
		st.has_goal = true
	}
	nl := li + dir
	goal := st.goal_x
	if nl < 0 {
		ec_move(e, 0, extend)
	} else if nl >= len(tl.lines) {
		ec_move(e, len(e.buf), extend)
	} else {
		ec_move(e, offset_in_line(tl, nl, goal), extend)
	}
	st.has_goal = true
	st.goal_x = goal
}

@(private)
ec_copy :: proc(e: ^Edit_Ctx) {
	lo, hi := sel_range(e.st)
	if lo == hi do return
	if e.ui.host.clipboard_set != nil do e.ui.host.clipboard_set(e.ui.host.user, ec_text(e)[lo:hi])
}

@(private)
ec_key :: proc(e: ^Edit_Ctx, ev: ^Event) -> bool {
	st := e.st
	s := ec_text(e)
	m := ev.mods
	shift := .Shift in m
	base := m - {.Shift}
	lo, hi := sel_range(st)
	has_sel := lo != hi
	keep_goal := false
	defer if !keep_goal do st.has_goal = false
	#partial switch ev.key {
	case .Left, .Right:
		left := ev.key == .Left
		switch base {
		case {}:
			if has_sel && !shift {
				ec_move(e, left ? lo : hi, false)
			} else {
				ec_move(e, left ? prev_grapheme(s, st.head) : next_grapheme(s, st.head), shift)
			}
		case {.Alt}:
			ec_move(e, left ? word_left(s, st.head) : word_right(s, st.head), shift)
		case {.Cmd}:
			a, b := visual_line_bounds(ec_layout(e), st.head)
			ec_move(e, left ? a : b, shift)
		case:
			return false
		}
	case .Home, .End:
		if base != {} do return false
		a, b := visual_line_bounds(ec_layout(e), st.head)
		ec_move(e, ev.key == .Home ? a : b, shift)
	case .Up, .Down:
		dir := ev.key == .Up ? -1 : 1
		switch base {
		case {}:
			if has_sel && !shift && !e.multiline {
				ec_move(e, dir < 0 ? lo : hi, false)
			} else {
				ec_vertical(e, dir, shift)
				keep_goal = true
			}
		case {.Cmd}:
			ec_move(e, dir < 0 ? 0 : len(s), shift)
		case {.Alt}:
			if dir < 0 {
				p := para_start(s, st.head)
				if p == st.head && p > 0 do p = para_start(s, p - 1)
				ec_move(e, p, shift)
			} else {
				p := para_end(s, st.head)
				if p == st.head && p < len(s) do p = para_end(s, p + 1)
				ec_move(e, p, shift)
			}
		case:
			return false
		}
	case .Backspace:
		if e.read_only do return true
		if has_sel && (base == {} || base == {.Alt} || base == {.Cmd}) {
			ec_replace(e, lo, hi, "", .Other)
			return true
		}
		switch base {
		case {}:
			ec_replace(e, prev_grapheme(s, st.head), st.head, "", .Delete)
		case {.Alt}:
			ec_replace(e, word_left(s, st.head), st.head, "", .Other)
		case {.Cmd}:
			a, _ := visual_line_bounds(ec_layout(e), st.head)
			if a == st.head && a > 0 do a = prev_grapheme(s, a)
			ec_replace(e, a, st.head, "", .Other)
		case:
			return false
		}
	case .Delete:
		if e.read_only do return true
		if has_sel && (base == {} || base == {.Alt}) {
			ec_replace(e, lo, hi, "", .Other)
			return true
		}
		switch base {
		case {}:
			ec_replace(e, st.head, next_grapheme(s, st.head), "", .Delete)
		case {.Alt}:
			ec_replace(e, st.head, word_right(s, st.head), "", .Other)
		case:
			return false
		}
	case .Enter:
		if base != {} do return false
		if e.multiline {
			ec_replace(e, lo, hi, "\n", .Other)
			return true
		}
		return false
	case .A, .C, .X, .V, .Z, .Y:
		if base == {.Ctrl} && ev.key == .A && !shift {
			ec_move(e, para_start(s, st.head), false)
			return true
		}
		if base != {.Cmd} do return false
		#partial switch ev.key {
		case .A:
			if shift do return false
			st.anchor = 0
			st.head = len(s)
		case .C:
			ec_copy(e)
		case .X:
			ec_copy(e)
			if has_sel && !e.read_only do ec_replace(e, lo, hi, "", .Other)
		case .V:
			if e.ui.host.clipboard_get != nil && !e.read_only {
				clip := e.ui.host.clipboard_get(e.ui.host.user, e.ui.temp)
				if len(clip) > 0 do ec_replace(e, lo, hi, clip, .Other)
			}
		case .Z:
			if shift do ec_redo(e)
			else do ec_undo(e)
		case .Y:
			ec_redo(e)
		}
	case .E, .K, .H, .D, .B, .F, .N, .P:
		if m != {.Ctrl} do return false
		#partial switch ev.key {
		case .E:
			ec_move(e, para_end(s, st.head), false)
		case .K:
			if e.read_only do return true
			end := para_end(s, st.head)
			if end == st.head && end < len(s) do end += 1
			ec_replace(e, st.head, end, "", .Other)
		case .H:
			if has_sel do ec_replace(e, lo, hi, "", .Other)
			else do ec_replace(e, prev_grapheme(s, st.head), st.head, "", .Delete)
		case .D:
			if has_sel do ec_replace(e, lo, hi, "", .Other)
			else do ec_replace(e, st.head, next_grapheme(s, st.head), "", .Delete)
		case .B:
			ec_move(e, prev_grapheme(s, st.head), false)
		case .F:
			ec_move(e, next_grapheme(s, st.head), false)
		case .N:
			ec_vertical(e, 1, false)
			keep_goal = true
		case .P:
			ec_vertical(e, -1, false)
			keep_goal = true
		}
	case:
		return false
	}
	return true
}

@(private)
ec_undo :: proc(e: ^Edit_Ctx) {
	st := e.st
	if len(st.undo) == 0 do return
	u := pop(&st.undo)
	append(&st.redo, Undo_Entry{text = strings.clone(ec_text(e), e.ui.allocator), anchor = st.anchor, head = st.head})
	clear(e.buf)
	append(e.buf, u.text)
	st.anchor = u.anchor
	st.head = u.head
	delete(u.text, e.ui.allocator)
	st.last_kind = .None
	e.changed = true
}

@(private)
ec_redo :: proc(e: ^Edit_Ctx) {
	st := e.st
	if len(st.redo) == 0 do return
	u := pop(&st.redo)
	append(&st.undo, Undo_Entry{text = strings.clone(ec_text(e), e.ui.allocator), anchor = st.anchor, head = st.head})
	clear(e.buf)
	append(e.buf, u.text)
	st.anchor = u.anchor
	st.head = u.head
	delete(u.text, e.ui.allocator)
	st.last_kind = .None
	e.changed = true
}

@(private)
Field_Draw :: struct {
	tl:          ^Text_Layout,
	anchor:      int,
	head:        int,
	comp_lo:     int,
	comp_hi:     int,
	scroll:      Vec2,
	pad:         Pad,
	placeholder: string,
	focused:     bool,
	caret:       bool,
	empty:       bool,
	multiline:   bool,
}

@(private)
field_draw :: proc(ui: ^Context, n: ^Node) {
	d := (^Field_Draw)(n.draw_data)
	t := &ui.theme
	inner := Rect{n.x + d.pad.left, n.y + d.pad.top, n.w - d.pad.left - d.pad.right, n.h - d.pad.top - d.pad.bottom}
	clip := rect_intersect(n.clip_rect, {n.x + 1, n.y + 1, n.w - 2, n.h - 2})
	set_clip(ui, clip, true)
	ox := inner.x - d.scroll.x
	oy := inner.y - d.scroll.y
	if !d.multiline do oy = inner.y + (inner.h - d.tl.line_h) / 2
	if d.focused || d.anchor != d.head {
		col := d.focused ? t.selection : with_alpha(t.selection, 120)
		draw_selection(ui, d.tl, ox, oy, d.anchor, d.head, col)
	}
	if d.empty && len(d.placeholder) > 0 {
		pl := layout_text(ui, d.placeholder, n.style, d.multiline ? inner.w : 0, ui.temp)
		draw_layout(ui, pl, ox, oy, inner.w, .Start, t.muted_fg)
	} else {
		draw_layout(ui, d.tl, ox, oy, inner.w, .Start, n.style.color)
	}
	if d.comp_hi > d.comp_lo {
		for l, li in d.tl.lines {
			s := max(d.comp_lo, l.start)
			e := min(d.comp_hi, l.end)
			if s >= e do continue
			x0 := line_x(d.tl, li, s)
			x1 := line_x(d.tl, li, e)
			y := oy + l.y + d.tl.line_h - 3
			draw_rect(ui, {ox + x0, y, x1 - x0, 1.5}, n.style.color)
		}
	}
	if d.caret {
		p := caret_pos(d.tl, d.head)
		draw_rect(ui, {ox + p.x - 0.75, oy + p.y + 2, 1.5, d.tl.line_h - 4}, t.fg)
	}
	set_clip(ui, n.clip_rect, n.clip_rect != ui.full_clip)
}

field :: proc(ui: ^Context, b: ^strings.Builder, f: Field = {}, loc := #caller_location) -> Result {
	return field_impl(ui, b, f, false, loc)
}

text_area :: proc(ui: ^Context, b: ^strings.Builder, f: Field = {}, loc := #caller_location) -> Result {
	return field_impl(ui, b, f, true, loc)
}

@(private)
field_impl :: proc(ui: ^Context, b: ^strings.Builder, f: Field, multiline: bool, loc: runtime.Source_Code_Location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, f.key)
	st, fresh := get_state(ui, sub_id(id, 0xed17), Edit_State, edit_destroy)
	buf := &b.buf
	if st.anchor > len(buf) do st.anchor = len(buf)
	if st.head > len(buf) do st.head = len(buf)
	if fresh {
		st.anchor = len(buf)
		st.head = len(buf)
	}
	r := interact(ui, id)
	parent := current_node(ui)
	style := parent != nil ? parent.style : Text_Style{}
	if f.mono do style.mono = true
	if style.size == 0 do style.size = t.text_size
	pad := Pad{10, 6, 10, 6}
	if f.borderless do pad = {}
	prev, has_prev := ui.prev[id]
	inner_w := has_prev ? prev.rect.w - pad.left - pad.right : 200
	e := Edit_Ctx {
		ui        = ui,
		st        = st,
		buf       = buf,
		style     = style,
		wrap_w    = max(1, inner_w),
		multiline = multiline,
		max_len   = f.max_len,
		read_only = f.read_only || f.disabled,
	}
	submitted := false
	focused := r.focused && !f.disabled
	if focused && !st.was_focused && !r.pressed {
		st.anchor = 0
		st.head = len(buf)
		if multiline do st.anchor = len(buf)
		st.blink = ui.time
	}
	if !focused && st.was_focused {
		st.anchor = st.head
		clear(&st.compose)
	}
	st.was_focused = focused
	if f.autofocus && fresh do focus_later(ui, id)

	if ui.a11y_value_id == id && !e.read_only {
		ec_replace(&e, 0, len(buf), ui.a11y_value, .Other)
		ui.a11y_value_id = 0
	}

	origin := Vec2{}
	if has_prev {
		lh := line_height_of(style)
		origin = {prev.rect.x + pad.left - st.scroll.x, prev.rect.y + pad.top - st.scroll.y}
		if !multiline do origin.y = prev.rect.y + (prev.rect.h - lh) / 2
	}
	if focused && has_prev {
		if r.pressed && ui.pointer.pressed[.Left] {
			tl := ec_layout(&e)
			off := offset_at(tl, ui.pointer.pos - origin)
			s := ec_text(&e)
			clicks := ui.pointer.clicks
			if clicks >= 3 {
				st.anchor = para_start(s, off)
				st.head = para_end(s, off)
				st.drag_mode = 3
				st.drag_a = st.anchor
				st.drag_b = st.head
			} else if clicks == 2 {
				a, bb := word_at(s, off)
				st.anchor = a
				st.head = bb
				st.drag_mode = 2
				st.drag_a = a
				st.drag_b = bb
			} else {
				if .Shift in current_mods(ui) {
					st.head = off
				} else {
					st.anchor = off
					st.head = off
				}
				st.drag_mode = 1
			}
			st.has_goal = false
			st.blink = ui.time
		} else if ui.active == id && ui.pointer.down[.Left] && st.drag_mode != 0 {
			pp := ui.pointer.pos
			box := prev.rect
			auto: Vec2
			if !multiline {
				if pp.x < box.x + pad.left do auto.x = pp.x - (box.x + pad.left)
				if pp.x > box.x + box.w - pad.right do auto.x = pp.x - (box.x + box.w - pad.right)
			} else {
				if pp.y < box.y do auto.y = pp.y - box.y
				if pp.y > box.y + box.h do auto.y = pp.y - (box.y + box.h)
			}
			if auto != {} {
				st.scroll += auto * 0.25
				st.scroll.x = max(0, st.scroll.x)
				st.scroll.y = max(0, st.scroll.y)
				wake(ui, ui.time + 1.0 / 60)
				origin = {prev.rect.x + pad.left - st.scroll.x, prev.rect.y + pad.top - st.scroll.y}
				if !multiline do origin.y = prev.rect.y + (prev.rect.h - line_height_of(style)) / 2
			}
			if ui.pointer.moved || auto != {} {
				tl := ec_layout(&e)
				off := offset_at(tl, pp - origin)
				s := ec_text(&e)
				switch st.drag_mode {
				case 1:
					st.head = off
				case 2:
					a, bb := word_at(s, off)
					if off < st.drag_a {
						st.anchor = st.drag_b
						st.head = a
					} else {
						st.anchor = st.drag_a
						st.head = bb
					}
				case 3:
					a := para_start(s, off)
					bb := para_end(s, off)
					if off < st.drag_a {
						st.anchor = st.drag_b
						st.head = a
					} else {
						st.anchor = st.drag_a
						st.head = bb
					}
				}
				ui.dirty = true
			}
		}
		if !ui.pointer.down[.Left] do st.drag_mode = 0

		composing_at_start := len(st.compose) > 0
		for &ev in ui.events {
			if ev.handled do continue
			switch ev.kind {
			case .Compose:
				clear(&st.compose)
				append(&st.compose, ev.text)
				st.compose_at = clamp(ev.cursor, 0, len(ev.text))
				ev.handled = true
				st.blink = ui.time
				ui.dirty = true
			case .Text:
				clear(&st.compose)
				lo, hi := sel_range(st)
				kind: Edit_Kind = .Insert
				if len(ev.text) > 1 do kind = .Other
				ec_replace(&e, lo, hi, ev.text, kind)
				ev.handled = true
				st.blink = ui.time
			case .Key:
				if len(st.compose) > 0 || composing_at_start {
					#partial switch ev.key {
					case .Enter, .Backspace, .Left, .Right, .Up, .Down, .Escape, .Delete:
						ev.handled = true
						continue
					}
				}
				if ev.key == .Enter && !multiline && ev.mods == {} {
					submitted = true
					ev.handled = true
					continue
				}
				if ec_key(&e, &ev) {
					ev.handled = true
					st.blink = ui.time
					ui.dirty = true
				}
			case .A11y:
			}
		}
	}

	text := ec_text(&e)
	lo, hi := sel_range(st)
	display := text
	comp_lo, comp_hi := 0, 0
	caret := st.head
	anchor := st.anchor
	if len(st.compose) > 0 && focused {
		comp := string(st.compose[:])
		display = concat3(ui, text[:lo], comp, text[hi:])
		comp_lo = lo
		comp_hi = lo + len(comp)
		caret = lo + st.compose_at
		anchor = caret
	}
	tl := layout_text(ui, display, style, multiline ? max(1, inner_w) : 0, ui.temp)
	lh := tl.line_h
	if has_prev {
		cp := caret_pos(tl, caret)
		if !multiline {
			if cp.x - st.scroll.x > inner_w - 2 do st.scroll.x = cp.x - inner_w + 2
			if cp.x - st.scroll.x < 0 do st.scroll.x = cp.x
			max_sx := max(0, tl.width - inner_w + 2)
			st.scroll.x = clamp(st.scroll.x, 0, max_sx)
			st.scroll.y = 0
		} else {
			inner_h := prev.rect.h - pad.top - pad.bottom
			if focused && (e.changed || r.pressed || ui.pointer.down[.Left] || key_moved(ui)) {
				if cp.y - st.scroll.y + lh > inner_h do st.scroll.y = cp.y + lh - inner_h
				if cp.y - st.scroll.y < 0 do st.scroll.y = cp.y
			}
			st.scroll.y = clamp(st.scroll.y, 0, max(0, tl.height - inner_h))
			st.scroll.x = 0
		}
	}

	if ui.wheel_target == 0 && multiline && is_hovered(ui, id) && ui.pointer.wheel.y != 0 && has_prev {
		inner_h := prev.rect.h - pad.top - pad.bottom
		ns := clamp(st.scroll.y - ui.pointer.wheel.y, 0, max(0, tl.height - inner_h))
		if ns != st.scroll.y {
			st.scroll.y = ns
			ui.pointer.wheel = {}
			ui.dirty = true
		}
	}

	w := f.width
	if w == {} do w = multiline ? grow() : fixed(240)
	rows := f.rows > 0 ? f.rows : 4
	h := multiline ? f32(rows) * lh + pad.top + pad.bottom : t.control_h
	border := t.input
	if focused do border = t.ring
	bx := Box {
		width        = w,
		height       = fixed(h),
		fill         = f.borderless ? {} : t.bg,
		border       = f.borderless ? {} : border,
		border_width = f.borderless ? 0 : 1,
		radius       = t.radius,
		clickable    = true,
		focusable    = !f.disabled,
		disabled     = f.disabled,
		cursor       = .Text,
		role         = multiline ? .Text_Area : .Text_Field,
		label        = f.label,
		text         = {mono = f.mono},
	}
	i := add_node(ui, id, .Box, bx, {.Text_Input})
	n := &ui.nodes[i]
	if focused && !f.borderless {
		n.box.shadow = {
			color  = with_alpha(t.ring, 60),
			spread = 3,
		}
	}
	n.a11y.value = tclone(ui, text)
	n.a11y.placeholder = tclone(ui, f.placeholder)
	n.a11y.sel_start = i32(lo)
	n.a11y.sel_end = i32(hi)
	if multiline do n.a11y.states += {.Multiline}
	if f.read_only do n.a11y.states += {.Read_Only}
	caret_on := false
	if focused && ui.window_focused && lo == hi || (focused && len(st.compose) > 0) {
		phase := ui.time - st.blink
		cycle := phase - f64(int(phase / 1.06)) * 1.06
		caret_on = cycle < 0.53
		next := ui.time + (cycle < 0.53 ? 0.53 - cycle : 1.06 - cycle)
		wake(ui, next + 0.001)
	}
	d := new(Field_Draw, ui.temp)
	d^ = {
		tl          = tl,
		anchor      = anchor,
		head        = caret,
		comp_lo     = comp_lo,
		comp_hi     = comp_hi,
		scroll      = st.scroll,
		pad         = pad,
		placeholder = tclone(ui, f.placeholder),
		focused     = focused,
		caret       = caret_on,
		empty       = len(display) == 0,
		multiline   = multiline,
	}
	if !focused {
		d.anchor = d.head
	}
	n.draw = field_draw
	n.draw_data = d
	if focused && has_prev {
		cp := caret_pos(tl, caret)
		oy := prev.rect.y + pad.top - st.scroll.y
		if !multiline do oy = prev.rect.y + (prev.rect.h - lh) / 2
		ui.ime = {
			active = true,
			rect   = {prev.rect.x + pad.left - st.scroll.x + cp.x, oy + cp.y, 2, lh},
		}
	}
	if e.changed do ui.dirty = true
	ui.last_id = id
	ui.last_node = i
	r.changed = e.changed
	r.submitted = submitted
	return r
}

@(private)
key_moved :: proc(ui: ^Context) -> bool {
	for e in ui.events {
		if e.kind == .Key && e.handled do return true
	}
	return false
}

current_mods :: proc(ui: ^Context) -> Mods {
	return ui.mods
}

concat3 :: proc(ui: ^Context, a, b, c: string) -> string {
	buf := make([]u8, len(a) + len(b) + len(c), ui.temp)
	copy(buf, a)
	copy(buf[len(a):], b)
	copy(buf[len(a) + len(b):], c)
	return string(buf)
}

Sel_State :: struct {
	anchor:    int,
	head:      int,
	drag_mode: int,
	drag_a:    int,
	drag_b:    int,
}

@(private)
selectable_text :: proc(ui: ^Context, i: i32, r: Result) {
	n := &ui.nodes[i]
	st, _ := get_state(ui, sub_id(n.id, 0x5e1), Sel_State)
	s := n.text
	st.anchor = min(st.anchor, len(s))
	st.head = min(st.head, len(s))
	prev, ok := ui.prev[n.id]
	if !r.focused {
		st.anchor = st.head
		return
	}
	if ok {
		origin := Vec2{prev.rect.x + n.box.padding.left, prev.rect.y + n.box.padding.top}
		wrap_w := prev.rect.w - n.box.padding.left - n.box.padding.right
		if r.pressed && ui.pointer.pressed[.Left] {
			tl := layout_text(ui, s, n.style, n.wrap ? wrap_w : 0, ui.temp)
			off := offset_at(tl, ui.pointer.pos - origin)
			switch {
			case ui.pointer.clicks >= 3:
				st.anchor = para_start(s, off)
				st.head = para_end(s, off)
				st.drag_mode = 3
			case ui.pointer.clicks == 2:
				st.anchor, st.head = word_at(s, off)
				st.drag_mode = 2
			case:
				if .Shift in ui.mods do st.head = off
				else {
					st.anchor = off
					st.head = off
				}
				st.drag_mode = 1
			}
			st.drag_a = min(st.anchor, st.head)
			st.drag_b = max(st.anchor, st.head)
		} else if ui.active == n.id && ui.pointer.down[.Left] && ui.pointer.moved && st.drag_mode != 0 {
			tl := layout_text(ui, s, n.style, n.wrap ? wrap_w : 0, ui.temp)
			off := offset_at(tl, ui.pointer.pos - origin)
			switch st.drag_mode {
			case 1:
				st.head = off
			case 2:
				a, b := word_at(s, off)
				if off < st.drag_a {
					st.anchor = st.drag_b
					st.head = a
				} else {
					st.anchor = st.drag_a
					st.head = b
				}
			case 3:
				if off < st.drag_a {
					st.anchor = st.drag_b
					st.head = para_start(s, off)
				} else {
					st.anchor = st.drag_a
					st.head = para_end(s, off)
				}
			}
			ui.dirty = true
		}
	}
	if !ui.pointer.down[.Left] do st.drag_mode = 0
	if key_pressed(ui, .A, {.Cmd}) {
		st.anchor = 0
		st.head = len(s)
		ui.dirty = true
	}
	if key_pressed(ui, .C, {.Cmd}) {
		lo, hi := min(st.anchor, st.head), max(st.anchor, st.head)
		if lo < hi && ui.host.clipboard_set != nil do ui.host.clipboard_set(ui.host.user, s[lo:hi])
	}
	n.a11y.sel_start = i32(min(st.anchor, st.head))
	n.a11y.sel_end = i32(max(st.anchor, st.head))
}

@(private)
paint_text_selection :: proc(ui: ^Context, n: ^Node, x, y: f32) {
	st := peek_state(ui, sub_id(n.id, 0x5e1), Sel_State)
	if st == nil || st.anchor == st.head do return
	draw_selection(ui, n.layout, x, y, st.anchor, st.head, ui.theme.selection)
}

text_selection :: proc(ui: ^Context, id: Id) -> (int, int) {
	st := peek_state(ui, sub_id(id, 0x5e1), Sel_State)
	if st == nil do return 0, 0
	return min(st.anchor, st.head), max(st.anchor, st.head)
}

field_selection :: proc(ui: ^Context, id: Id) -> (int, int) {
	st := peek_state(ui, sub_id(id, 0xed17), Edit_State)
	if st == nil do return 0, 0
	return min(st.anchor, st.head), max(st.anchor, st.head)
}

set_field_selection :: proc(ui: ^Context, id: Id, anchor, head: int) {
	st := peek_state(ui, sub_id(id, 0xed17), Edit_State)
	if st == nil do return
	st.anchor = anchor
	st.head = head
}
