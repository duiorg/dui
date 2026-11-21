package doui

import "base:runtime"
import "core:strings"

Field :: struct {
	placeholder:     string,
	label:           string,
	width:           Size,
	disabled:        bool,
	read_only:       bool,
	max_len:         int,
	autofocus:       bool,
	rows:            int,
	mono:            bool,
	key:             u64,
	borderless:      bool,
	password:        bool,
	no_context_menu: bool,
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
	menu_open:   bool,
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
	password:  bool,
}

@(private)
ec_text :: proc(e: ^Edit_Ctx) -> string {
	return string(e.buf[:])
}

@(private)
ec_display :: proc(e: ^Edit_Ctx, s: string) -> string {
	if !e.password do return s
	return mask_text(e.ui, s)
}

@(private)
ec_mask :: proc(e: ^Edit_Ctx, i: int) -> int {
	if !e.password do return i
	return mask_offset(ec_text(e), i)
}

@(private)
ec_unmask :: proc(e: ^Edit_Ctx, m: int) -> int {
	if !e.password do return m
	return unmask_offset(ec_text(e), m)
}

@(private)
ec_layout :: proc(e: ^Edit_Ctx) -> ^Text_Layout {
	return layout_text(e.ui, ec_display(e, ec_text(e)), e.style, e.multiline ? e.wrap_w : 0, e.ui.temp)
}

@(private)
ec_line_bounds :: proc(e: ^Edit_Ctx, head: int) -> (int, int) {
	a, b := visual_line_bounds(ec_layout(e), ec_mask(e, head))
	return ec_unmask(e, a), ec_unmask(e, b)
}

@(private)
ec_offset_at :: proc(e: ^Edit_Ctx, p: Vec2) -> int {
	return ec_unmask(e, offset_at(ec_layout(e), p))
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
	if e.password do return
	lo, hi := sel_range(e.st)
	if lo == hi do return
	if e.ui.host.clipboard_set != nil do e.ui.host.clipboard_set(e.ui.host.user, ec_text(e)[lo:hi])
}

@(private)
ec_cut :: proc(e: ^Edit_Ctx) {
	if e.password do return
	lo, hi := sel_range(e.st)
	ec_copy(e)
	if lo != hi && !e.read_only do ec_replace(e, lo, hi, "", .Other)
}

@(private)
ec_paste :: proc(e: ^Edit_Ctx) {
	if e.ui.host.clipboard_get == nil || e.read_only do return
	lo, hi := sel_range(e.st)
	clip := e.ui.host.clipboard_get(e.ui.host.user, e.ui.temp)
	if len(clip) > 0 do ec_replace(e, lo, hi, clip, .Other)
}

@(private)
ec_select_all :: proc(e: ^Edit_Ctx) {
	e.st.anchor = 0
	e.st.head = len(ec_text(e))
}

@(private)
ec_key :: proc(e: ^Edit_Ctx, ev: ^Event) -> bool {
	st := e.st
	s := ec_text(e)
	m := ev.mods
	mac := e.ui.host.platform == .Mac
	prim := primary_mod(e.ui)
	word := word_mod(e.ui)
	shift := .Shift in m
	base := m - {.Shift}
	lo, hi := sel_range(st)
	has_sel := lo != hi
	keep_goal := false
	defer if !keep_goal do st.has_goal = false
	#partial switch ev.key {
	case .Left, .Right:
		left := ev.key == .Left
		switch {
		case base == {}:
			if has_sel && !shift {
				ec_move(e, left ? lo : hi, false)
			} else {
				ec_move(e, left ? prev_grapheme(s, st.head) : next_grapheme(s, st.head), shift)
			}
		case base == {word}:
			ec_move(e, left ? word_left(s, st.head) : word_right(s, st.head), shift)
		case base == {.Cmd} && mac:
			a, b := ec_line_bounds(e, st.head)
			ec_move(e, left ? a : b, shift)
		case:
			return false
		}
	case .Home, .End:
		pos: int
		switch {
		case base == {}:
			a, b := ec_line_bounds(e, st.head)
			pos = ev.key == .Home ? a : b
		case base == {prim} && !mac:
			pos = ev.key == .Home ? 0 : len(s)
		case:
			return false
		}
		ec_move(e, pos, shift)
	case .Up, .Down:
		dir := ev.key == .Up ? -1 : 1
		switch {
		case base == {}:
			if has_sel && !shift && !e.multiline {
				ec_move(e, dir < 0 ? lo : hi, false)
			} else {
				ec_vertical(e, dir, shift)
				keep_goal = true
			}
		case base == {.Cmd} && mac:
			ec_move(e, dir < 0 ? 0 : len(s), shift)
		case base == {.Alt} && mac:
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
		if has_sel && (base == {} || base == {word} || (mac && base == {.Cmd})) {
			ec_replace(e, lo, hi, "", .Other)
			return true
		}
		switch {
		case base == {}:
			ec_replace(e, prev_grapheme(s, st.head), st.head, "", .Delete)
		case base == {word}:
			ec_replace(e, word_left(s, st.head), st.head, "", .Other)
		case base == {.Cmd} && mac:
			a, _ := ec_line_bounds(e, st.head)
			if a == st.head && a > 0 do a = prev_grapheme(s, a)
			ec_replace(e, a, st.head, "", .Other)
		case:
			return false
		}
	case .Delete:
		if e.read_only do return true
		if has_sel && (base == {} || base == {word}) {
			ec_replace(e, lo, hi, "", .Other)
			return true
		}
		switch {
		case base == {}:
			ec_replace(e, st.head, next_grapheme(s, st.head), "", .Delete)
		case base == {word}:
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
		if mac && base == {.Ctrl} && ev.key == .A && !shift {
			ec_move(e, para_start(s, st.head), false)
			return true
		}
		if base != {prim} do return false
		#partial switch ev.key {
		case .A:
			if shift do return false
			ec_select_all(e)
		case .C:
			ec_copy(e)
		case .X:
			ec_cut(e)
		case .V:
			ec_paste(e)
		case .Z:
			if shift do ec_redo(e)
			else do ec_undo(e)
		case .Y:
			ec_redo(e)
		}
	case .E, .K, .H, .D, .B, .F, .N, .P:
		if !mac || m != {.Ctrl} do return false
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
Edit_Action :: enum u8 {
	None,
	Cut,
	Copy,
	Paste,
	Select_All,
}

@(private)
key_hint :: proc(ui: ^Context, key: string) -> string {
	if ui.host.platform == .Mac do return strings.concatenate({"⌘", key}, ui.temp)
	return strings.concatenate({"Ctrl+", key}, ui.temp)
}

@(private)
text_menu :: proc(ui: ^Context, editable, cut, copy, paste, all: bool) -> (Edit_Action, bool) {
	act := Edit_Action.None
	open := false
	if context_menu(ui, {key = u64(ui.last_id)}) {
		open = true
		if editable && menu_item(ui, "Cut", {shortcut = key_hint(ui, "X"), disabled = !cut}) do act = .Cut
		if menu_item(ui, "Copy", {shortcut = key_hint(ui, "C"), disabled = !copy}) do act = .Copy
		can_paste := paste && ui.host.clipboard_get != nil && len(ui.host.clipboard_get(ui.host.user, ui.temp)) > 0
		if editable && menu_item(ui, "Paste", {shortcut = key_hint(ui, "V"), disabled = !can_paste}) do act = .Paste
		if editable do menu_separator(ui)
		if menu_item(ui, "Select All", {shortcut = key_hint(ui, "A"), disabled = !all}) do act = .Select_All
	}
	return act, open
}

@(private)
ec_act :: proc(e: ^Edit_Ctx, act: Edit_Action) {
	switch act {
	case .None:
	case .Cut:
		ec_cut(e)
	case .Copy:
		ec_copy(e)
	case .Paste:
		ec_paste(e)
	case .Select_All:
		ec_select_all(e)
	}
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
	if r.right_clicked && !f.disabled {
		set_focus(ui, id, false)
		r.focused = true
	}
	parent := current_node(ui)
	style := parent != nil ? parent.style : Text_Style{}
	if f.mono do style.mono = true
	if style.size == 0 do style.size = t.text_size
	pad := Pad{10, 6, 10, 6}
	if f.borderless do pad = {}
	prev, has_prev := ui.prev[id]
	inner_w := has_prev ? prev.rect.w - pad.left - pad.right : 200
	password := f.password && !multiline
	e := Edit_Ctx {
		ui        = ui,
		st        = st,
		buf       = buf,
		style     = style,
		wrap_w    = max(1, inner_w),
		multiline = multiline,
		max_len   = f.max_len,
		read_only = f.read_only || f.disabled,
		password  = password,
	}
	submitted := false
	focused := r.focused && !f.disabled
	if focused && !st.was_focused && !r.pressed && !r.right_clicked {
		st.anchor = 0
		st.head = len(buf)
		if multiline do st.anchor = len(buf)
		st.blink = ui.time
	}
	if !focused && st.was_focused && !st.menu_open {
		st.anchor = st.head
		clear(&st.compose)
	}
	st.was_focused = focused || st.menu_open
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
		if r.right_clicked {
			lo0, hi0 := sel_range(st)
			off := ec_offset_at(&e, ui.pointer.pos - origin)
			if off < lo0 || off > hi0 {
				st.anchor = off
				st.head = off
			}
			st.has_goal = false
			st.blink = ui.time
		} else if r.pressed && ui.pointer.pressed[.Left] {
			off := ec_offset_at(&e, ui.pointer.pos - origin)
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
				off := ec_offset_at(&e, pp - origin)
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
	display := ec_display(&e, text)
	comp_lo, comp_hi := 0, 0
	caret := ec_mask(&e, st.head)
	anchor := ec_mask(&e, st.anchor)
	if len(st.compose) > 0 && focused {
		comp := string(st.compose[:])
		pre := ec_display(&e, text[:lo])
		mid := ec_display(&e, comp)
		display = concat3(ui, pre, mid, ec_display(&e, text[hi:]))
		comp_lo = len(pre)
		comp_hi = comp_lo + len(mid)
		caret = comp_lo + len(ec_display(&e, comp[:st.compose_at]))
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
		role         = password ? .Password_Field : (multiline ? .Text_Area : .Text_Field),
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
	if !password do n.a11y.value = tclone(ui, text)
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
	ui.last_id = id
	ui.last_node = i
	st.menu_open = false
	if !f.no_context_menu && !f.disabled {
		slo, shi := sel_range(st)
		act, open := text_menu(ui, true, !password && slo != shi && !e.read_only, !password && slo != shi, !e.read_only, len(ec_text(&e)) > 0)
		st.menu_open = open
		if act != .None {
			ec_act(&e, act)
			ui.dirty = true
		}
	}
	if e.changed do ui.dirty = true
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
	menu_open: bool,
}

@(private)
sel_copy :: proc(ui: ^Context, s: string, st: ^Sel_State) {
	lo, hi := min(st.anchor, st.head), max(st.anchor, st.head)
	if lo < hi && ui.host.clipboard_set != nil do ui.host.clipboard_set(ui.host.user, s[lo:hi])
}

@(private)
sel_keys :: proc(ui: ^Context, n: ^Node, st: ^Sel_State, wrap_w: f32) {
	s := n.text
	prim := primary_mod(ui)
	word := word_mod(ui)
	if key_pressed(ui, .A, {prim}) {
		st.anchor = 0
		st.head = len(s)
	}
	if key_pressed(ui, .C, {prim}) do sel_copy(ui, s, st)
	if key_pressed(ui, .Left, {.Shift}) do st.head = prev_grapheme(s, st.head)
	if key_pressed(ui, .Right, {.Shift}) do st.head = next_grapheme(s, st.head)
	if key_pressed(ui, .Left, {.Shift, word}) do st.head = word_left(s, st.head)
	if key_pressed(ui, .Right, {.Shift, word}) do st.head = word_right(s, st.head)
	if key_pressed(ui, .Home, {.Shift}) {
		a, _ := visual_line_bounds(layout_text(ui, s, n.style, n.wrap ? wrap_w : 0, ui.temp), st.head)
		st.head = a
	}
	if key_pressed(ui, .End, {.Shift}) {
		_, b := visual_line_bounds(layout_text(ui, s, n.style, n.wrap ? wrap_w : 0, ui.temp), st.head)
		st.head = b
	}
}

@(private)
selectable_text :: proc(ui: ^Context, i: i32, r: Result, menu: bool) {
	n := &ui.nodes[i]
	st, _ := get_state(ui, sub_id(n.id, 0x5e1), Sel_State)
	s := n.text
	st.anchor = min(st.anchor, len(s))
	st.head = min(st.head, len(s))
	prev, ok := ui.prev[n.id]
	r := r
	if r.right_clicked {
		set_focus(ui, n.id, false)
		r.focused = true
	}
	wrap_w: f32
	if ok do wrap_w = prev.rect.w - n.box.padding.left - n.box.padding.right
	if ok && r.focused {
		origin := Vec2{prev.rect.x + n.box.padding.left, prev.rect.y + n.box.padding.top}
		if r.right_clicked {
			lo, hi := min(st.anchor, st.head), max(st.anchor, st.head)
			off := offset_at(layout_text(ui, s, n.style, n.wrap ? wrap_w : 0, ui.temp), ui.pointer.pos - origin)
			if off < lo || off > hi {
				st.anchor = off
				st.head = off
			}
		} else if r.pressed && ui.pointer.pressed[.Left] {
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
	if r.focused do sel_keys(ui, n, st, wrap_w)
	keep := st.menu_open
	st.menu_open = false
	if menu {
		lo, hi := min(st.anchor, st.head), max(st.anchor, st.head)
		act, open := text_menu(ui, false, false, lo < hi, false, len(s) > 0)
		st.menu_open = open
		#partial switch act {
		case .Copy:
			sel_copy(ui, s, st)
		case .Select_All:
			st.anchor = 0
			st.head = len(s)
			ui.dirty = true
		}
	}
	if !r.focused && !keep && !st.menu_open do st.anchor = st.head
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
