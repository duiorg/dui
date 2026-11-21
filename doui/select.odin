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

@(private)
region_state :: proc(ui: ^Context, id: Id) -> ^Region_Sel {
	st, _ := get_state(ui, sub_id(id, 0x5e1ec), Region_Sel)
	return st
}

@(private)
region_begin :: proc(ui: ^Context, id: Id, b: Box) {
	bb := b
	bb.clickable = true
	bb.focusable = true
	if bb.cursor == .Default do bb.cursor = .Text
	i := enter_node(ui, id, bb, {.Selectable, .No_Tab})
	st := region_state(ui, id)
	if st.anchor.id != 0 {
		append(&ui.sel_pins, st.anchor.id)
		append(&ui.sel_pins, st.head.id)
	}
	append(&ui.sel_regions, Sel_Frame{node = i, items = len(ui.sel_items)})
}

@(private)
sel_register :: proc(ui: ^Context, i: i32) {
	if len(ui.sel_regions) > 0 do append(&ui.sel_items, i)
}

@(private)
sel_index :: proc(ui: ^Context, items: []i32, id: Id) -> int {
	for k, j in items do if ui.nodes[k].id == id do return j
	return -1
}

@(private)
sel_before :: proc(ui: ^Context, items: []i32, a, b: Sel_Pt) -> bool {
	ia := sel_index(ui, items, a.id)
	ib := sel_index(ui, items, b.id)
	if ia != ib do return ia < ib
	return a.off < b.off
}

@(private)
sel_text_w :: proc(n: ^Node, r: Rect) -> f32 {
	return r.w - n.box.padding.left - n.box.padding.right
}

@(private)
sel_offset :: proc(ui: ^Context, n: ^Node, r: Rect, p: Vec2) -> int {
	w := sel_text_w(n, r)
	local := p - Vec2{r.x + n.box.padding.left, r.y + n.box.padding.top}
	if n.spans != nil {
		rl := layout_rich(ui, n.spans, n.style, n.wrap ? max(w, 1) : 0, ui.temp)
		return rich_offset_at(ui, rl, local, w, n.text_align)
	}
	tl := layout_text(ui, n.text, n.style, n.wrap ? w : 0, ui.temp)
	return offset_at(tl, local)
}

@(private)
sel_hit :: proc(ui: ^Context, items: []i32, p: Vec2) -> (Sel_Pt, bool) {
	best: i32 = -1
	bd := max(f32)
	br: Rect
	for k in items {
		pr, ok := ui.prev[ui.nodes[k].id]
		if !ok do continue
		r := pr.rect
		dy := p.y < r.y ? r.y - p.y : p.y > r.y + r.h ? p.y - r.y - r.h : 0
		dx := p.x < r.x ? r.x - p.x : p.x > r.x + r.w ? p.x - r.x - r.w : 0
		d := dy * 100000 + dx
		if d < bd {
			bd = d
			best = k
			br = r
		}
	}
	if best < 0 do return {}, false
	n := &ui.nodes[best]
	if p.y < br.y do return {n.id, 0}, true
	if p.y > br.y + br.h do return {n.id, len(n.text)}, true
	return {n.id, sel_offset(ui, n, br, p)}, true
}

@(private)
sel_word :: proc(ui: ^Context, items: []i32, pt: Sel_Pt, mode: int) -> (Sel_Pt, Sel_Pt) {
	j := sel_index(ui, items, pt.id)
	if j < 0 do return pt, pt
	s := ui.nodes[items[j]].text
	if mode == 3 do return {pt.id, 0}, {pt.id, len(s)}
	a, b := word_at(s, min(pt.off, len(s)))
	return {pt.id, a}, {pt.id, b}
}

@(private)
sel_autoscroll :: proc(ui: ^Context) -> bool {
	for k := len(ui.stack) - 1; k >= 0; k -= 1 {
		n := &ui.nodes[ui.stack[k]]
		if .Scroll_Y not_in n.flags do continue
		pr, ok := ui.prev[n.id]
		st := scroll_state(ui, n.id)
		if !ok || st == nil do return false
		y := ui.pointer.pos.y
		d: f32
		if y < pr.rect.y do d = y - pr.rect.y
		if y > pr.rect.y + pr.rect.h do d = y - pr.rect.y - pr.rect.h
		if d == 0 do return false
		mo := max_offset(st)
		no := clamp(st.offset.y + clamp(d, -80, 80) * 0.5, 0, mo.y)
		if no == st.offset.y do return false
		st.offset.y = no
		st.last_active = ui.time
		wake(ui, ui.time + 0.016)
		return true
	}
	return false
}

@(private)
region_end :: proc(ui: ^Context) {
	fr := pop(&ui.sel_regions)
	ri := fr.node
	items := ui.sel_items[fr.items:]
	id := ui.nodes[ri].id
	st := region_state(ui, id)
	ui.last_id = id
	ui.last_node = ri
	r := interact(ui, id)
	if r.right_clicked {
		set_focus(ui, id, false)
		r.focused = true
	}
	if st.anchor.id != 0 && (sel_index(ui, items, st.anchor.id) < 0 || sel_index(ui, items, st.head.id) < 0) {
		st.anchor = {}
		st.head = {}
	}
	p := ui.pointer.pos
	if r.pressed && ui.pointer.pressed[.Left] {
		if pt, ok := sel_hit(ui, items, p); ok {
			switch {
			case ui.pointer.clicks >= 3:
				st.anchor, st.head = sel_word(ui, items, pt, 3)
				st.mode = 3
			case ui.pointer.clicks == 2:
				st.anchor, st.head = sel_word(ui, items, pt, 2)
				st.mode = 2
			case:
				if .Shift in ui.mods && st.anchor.id != 0 {
					st.head = pt
				} else {
					st.anchor = pt
					st.head = pt
				}
				st.mode = 1
			}
			st.drag_a, st.drag_b = st.anchor, st.head
		}
	} else if ui.active == id && ui.pointer.down[.Left] && st.mode != 0 {
		scrolled := sel_autoscroll(ui)
		if ui.pointer.moved || scrolled {
			if pt, ok := sel_hit(ui, items, p); ok {
				if st.mode == 1 {
					st.head = pt
				} else {
					a, b := sel_word(ui, items, pt, st.mode)
					if sel_before(ui, items, a, st.drag_a) {
						st.anchor = st.drag_b
						st.head = a
					} else {
						st.anchor = st.drag_a
						st.head = b
					}
				}
				ui.dirty = true
			}
		}
	}
	if !ui.pointer.down[.Left] do st.mode = 0
	has := st.anchor.id != 0 && st.anchor != st.head
	if r.focused || ui.focus == 0 {
		prim := primary_mod(ui)
		if key_pressed(ui, .C, {prim}) && has do st.pending = .Copy
		if key_pressed(ui, .A, {prim}) do st.pending = .All
	}
	act, open := text_menu(ui, false, false, has, false, len(items) > 0)
	st.menu_open = open
	#partial switch act {
	case .Copy:
		st.pending = .Copy
	case .Select_All:
		st.pending = .All
	}
	if st.pending != .None {
		if ui.no_cull || ui.cull_disabled {
			if st.pending == .All && len(items) > 0 {
				st.anchor = {ui.nodes[items[0]].id, 0}
				last := &ui.nodes[items[len(items) - 1]]
				st.head = {last.id, len(last.text)}
			}
			if st.pending == .Copy do sel_copy_region(ui, items, st)
			st.pending = .None
			ui.dirty = true
		} else {
			ui.full_next = true
			ui.dirty = true
		}
	}
	sel_mark(ui, items, st)
}

@(private)
region_range :: proc(ui: ^Context, items: []i32, st: ^Region_Sel) -> (int, int, Sel_Pt, Sel_Pt) {
	if st.anchor.id == 0 || st.anchor == st.head do return -1, -1, {}, {}
	a, b := st.anchor, st.head
	if sel_before(ui, items, b, a) do a, b = b, a
	return sel_index(ui, items, a.id), sel_index(ui, items, b.id), a, b
}

@(private)
sel_mark :: proc(ui: ^Context, items: []i32, st: ^Region_Sel) {
	ia, ib, a, b := region_range(ui, items, st)
	if ia < 0 || ib < 0 do return
	for j in ia ..= ib {
		n := &ui.nodes[items[j]]
		lo := j == ia ? a.off : 0
		hi := j == ib ? b.off : len(n.text)
		n.sel_lo = i32(clamp(lo, 0, len(n.text)))
		n.sel_hi = i32(clamp(hi, 0, len(n.text)))
	}
}

@(private)
sel_copy_region :: proc(ui: ^Context, items: []i32, st: ^Region_Sel) {
	ia, ib, a, b := region_range(ui, items, st)
	if ia < 0 || ib < 0 || ui.host.clipboard_set == nil do return
	sb := strings.builder_make(ui.temp)
	for j in ia ..= ib {
		s := ui.nodes[items[j]].text
		lo := j == ia ? a.off : 0
		hi := j == ib ? b.off : len(s)
		lo = clamp(lo, 0, len(s))
		hi = clamp(hi, lo, len(s))
		if j > ia do strings.write_byte(&sb, '\n')
		strings.write_string(&sb, s[lo:hi])
	}
	ui.host.clipboard_set(ui.host.user, strings.to_string(sb))
}

@(private)
rich_line_x :: proc(rl: ^Rich_Layout, l: Rich_Line, w: f32, align: Align) -> f32 {
	#partial switch align {
	case .Center:
		return (w - l.width) / 2
	case .End:
		return w - l.width
	}
	return 0
}

@(private)
rich_frag_x :: proc(ui: ^Context, rl: ^Rich_Layout, f: Rich_Frag, at: i32) -> f32 {
	if at <= f.start do return 0
	if at >= f.end do return f.w
	r := rl.runs[f.span]
	return shape(ui, r.font, r.size, rl.spans[f.span].text[f.start:at]).width
}

rich_offset_at :: proc(ui: ^Context, rl: ^Rich_Layout, p: Vec2, w: f32, align: Align) -> int {
	if len(rl.lines) == 0 do return 0
	li := len(rl.lines) - 1
	for l, k in rl.lines {
		if p.y < l.y + l.h {
			li = k
			break
		}
	}
	l := rl.lines[li]
	if l.count == 0 {
		for k := int(l.first) - 1; k >= 0; k -= 1 {
			f := rl.frags[k]
			return int(rl.base[f.span] + f.end)
		}
		return 0
	}
	x := p.x - rich_line_x(rl, l, w, align)
	frags := rl.frags[l.first:l.first + l.count]
	if x <= frags[0].x do return int(rl.base[frags[0].span] + frags[0].start)
	for f in frags {
		if x >= f.x + f.w do continue
		r := rl.runs[f.span]
		sh := shape(ui, r.font, r.size, rl.spans[f.span].text[f.start:f.end])
		for c in sh.clusters {
			if x - f.x < c.x + c.w / 2 do return int(rl.base[f.span] + f.start + c.offset)
		}
		return int(rl.base[f.span] + f.end)
	}
	last := frags[len(frags) - 1]
	return int(rl.base[last.span] + last.end)
}

draw_rich_selection :: proc(ui: ^Context, rl: ^Rich_Layout, x, y, w: f32, align: Align, lo, hi: i32, color: Color) {
	for l in rl.lines {
		lx := x + rich_line_x(rl, l, w, align)
		for f in rl.frags[l.first:l.first + l.count] {
			b := rl.base[f.span]
			s := max(lo, b + f.start)
			e := min(hi, b + f.end)
			if s >= e do continue
			x0 := rich_frag_x(ui, rl, f, s - b)
			x1 := rich_frag_x(ui, rl, f, e - b)
			draw_rect(ui, {lx + f.x + x0, y + l.y, x1 - x0, l.h}, color)
		}
	}
}
