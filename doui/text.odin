package doui

import "core:unicode/utf8"

Shape_Entry :: struct {
	shaped: Shaped,
	frame:  u64,
}

shape :: proc(ui: ^Context, font: Font, size: f32, text: string) -> ^Shaped {
	key := mix(mix(u64(font) + 7, u64(transmute(u32)size)), hash_string(text)) ~ u64(len(text))
	if e, ok := ui.shapes[key]; ok {
		e.frame = ui.frame
		return &e.shaped
	}
	e := new(Shape_Entry, ui.allocator)
	e.shaped.clusters = make([dynamic]Cluster, 0, len(text), ui.allocator)
	if ui.host.shape != nil {
		ui.host.shape(ui.host.user, font, size, text, &e.shaped)
	} else {
		fallback_shape(size, text, &e.shaped)
	}
	e.frame = ui.frame
	ui.shapes[key] = e
	return &e.shaped
}

fallback_shape :: proc(size: f32, text: string, out: ^Shaped) {
	adv := size * 0.55
	x: f32
	for r, i in text {
		_ = r
		append(&out.clusters, Cluster{offset = i32(i), x = x, w = adv})
		x += adv
	}
	out.width = x
	out.ascent = size * 0.8
	out.descent = size * 0.2
}

@(private)
evict_shapes :: proc(ui: ^Context) {
	if len(ui.shapes) < 4096 || ui.frame % 64 != 0 do return
	dead := make([dynamic]u64, 0, 64, ui.temp)
	for k, e in ui.shapes {
		if e.frame + 120 < ui.frame do append(&dead, k)
	}
	for k in dead {
		e := ui.shapes[k]
		delete(e.shaped.clusters)
		free(e, ui.allocator)
		delete_key(&ui.shapes, k)
	}
}

Line :: struct {
	start:      int,
	end:        int,
	para_start: int,
	shape:      ^Shaped,
	x0:         f32,
	width:      f32,
	y:          f32,
	soft:       bool,
}

Text_Layout :: struct {
	text:     string,
	font:     Font,
	size:     f32,
	line_h:   f32,
	ascent:   f32,
	descent:  f32,
	lines:    []Line,
	width:    f32,
	height:   f32,
	max_word: f32,
}

@(private)
is_break_space :: proc(b: u8) -> bool {
	return b == ' ' || b == '\t'
}

@(private)
is_cjk :: proc(r: rune) -> bool {
	return(
		(r >= 0x3040 && r <= 0x30ff) ||
		(r >= 0x3400 && r <= 0x4dbf) ||
		(r >= 0x4e00 && r <= 0x9fff) ||
		(r >= 0xac00 && r <= 0xd7af) ||
		(r >= 0xf900 && r <= 0xfaff) ||
		(r >= 0xff00 && r <= 0xffef) \
	)
}

layout_text :: proc(ui: ^Context, text: string, style: Text_Style, max_w: f32, allocator := context.allocator) -> ^Text_Layout {
	tl := new(Text_Layout, allocator)
	tl.text = text
	tl.font = resolve_font(ui, style)
	tl.size = style.size
	tl.line_h = line_height_of(style)
	lines := make([dynamic]Line, 0, 4, allocator)
	para_start := 0
	for {
		nl := -1
		for i in para_start ..< len(text) {
			if text[i] == '\n' {
				nl = i
				break
			}
		}
		para_end := nl < 0 ? len(text) : nl
		para := text[para_start:para_end]
		sh := shape(ui, tl.font, tl.size, para)
		if tl.ascent == 0 {
			tl.ascent = sh.ascent
			tl.descent = sh.descent
		}
		wrap_para(tl, &lines, para, para_start, sh, max_w)
		if nl < 0 do break
		para_start = nl + 1
	}
	if tl.ascent == 0 {
		sh := shape(ui, tl.font, tl.size, "")
		tl.ascent = sh.ascent
		tl.descent = sh.descent
	}
	for &l, i in lines {
		l.y = f32(i) * tl.line_h
		tl.width = max(tl.width, l.width)
	}
	tl.lines = lines[:]
	tl.height = f32(len(lines)) * tl.line_h
	return tl
}

@(private)
wrap_para :: proc(tl: ^Text_Layout, lines: ^[dynamic]Line, para: string, para_start: int, sh: ^Shaped, max_w: f32) {
	cl := sh.clusters[:]
	if len(cl) == 0 {
		append(lines, Line{start = para_start, end = para_start, para_start = para_start, shape = sh})
		return
	}
	word_start := 0
	for ci in 0 ..< len(cl) {
		b := para[cl[ci].offset]
		if is_break_space(b) {
			w := cl[ci].x - cl[word_start].x
			tl.max_word = max(tl.max_word, w)
			word_start = ci + 1
		} else if ci == len(cl) - 1 {
			w := cl[ci].x + cl[ci].w - cl[word_start].x
			tl.max_word = max(tl.max_word, w)
		}
	}
	start := 0
	brk := -1
	ci := 0
	for ci < len(cl) {
		c := cl[ci]
		b := para[c.offset]
		space := is_break_space(b)
		r, _ := utf8.decode_rune_in_string(para[c.offset:])
		cjk := is_cjk(r)
		if cjk && ci > start do brk = ci - 1
		right := c.x + c.w - cl[start].x
		if max_w > 0 && !space && right > max_w + 0.01 && ci > start {
			at := brk >= start ? brk + 1 : ci
			emit_line(lines, para, para_start, sh, start, at, true)
			start = at
			brk = -1
			ci = at
			continue
		}
		if space || b == '-' || cjk do brk = ci
		ci += 1
	}
	emit_line(lines, para, para_start, sh, start, len(cl), false)
}

@(private)
emit_line :: proc(lines: ^[dynamic]Line, para: string, para_start: int, sh: ^Shaped, a, b: int, soft: bool) {
	cl := sh.clusters[:]
	start := int(cl[a].offset)
	end := b < len(cl) ? int(cl[b].offset) : len(para)
	last := b - 1
	for last >= a && is_break_space(para[cl[last].offset]) do last -= 1
	w: f32 = 0
	if last >= a do w = cl[last].x + cl[last].w - cl[a].x
	append(
		lines,
		Line {
			start = para_start + start,
			end = para_start + end,
			para_start = para_start,
			shape = sh,
			x0 = cl[a].x,
			width = w,
			soft = soft,
		},
	)
}

cluster_x :: proc(sh: ^Shaped, rel: int) -> f32 {
	cl := sh.clusters[:]
	for c, i in cl {
		if int(c.offset) == rel do return c.x
		if int(c.offset) > rel {
			if i == 0 do return 0
			p := cl[i - 1]
			span := int(c.offset - p.offset)
			if span <= 0 do return p.x
			return p.x + p.w * f32(rel - int(p.offset)) / f32(span)
		}
	}
	if len(cl) == 0 do return 0
	last := cl[len(cl) - 1]
	return last.x + last.w
}

line_of :: proc(tl: ^Text_Layout, offset: int) -> int {
	n := len(tl.lines)
	for i in 0 ..< n {
		if i + 1 < n && offset >= tl.lines[i + 1].start do continue
		return i
	}
	return max(0, n - 1)
}

caret_pos :: proc(tl: ^Text_Layout, offset: int) -> Vec2 {
	if len(tl.lines) == 0 do return {}
	li := line_of(tl, offset)
	l := tl.lines[li]
	x := cluster_x(l.shape, offset - l.para_start) - l.x0
	return {x, l.y}
}

line_x :: proc(tl: ^Text_Layout, li: int, offset: int) -> f32 {
	l := tl.lines[li]
	return cluster_x(l.shape, offset - l.para_start) - l.x0
}

offset_at :: proc(tl: ^Text_Layout, p: Vec2) -> int {
	if len(tl.lines) == 0 do return 0
	li := clamp(int(p.y / tl.line_h), 0, len(tl.lines) - 1)
	if p.y < 0 do li = 0
	return offset_in_line(tl, li, p.x)
}

offset_in_line :: proc(tl: ^Text_Layout, li: int, x: f32) -> int {
	l := tl.lines[li]
	cl := l.shape.clusters[:]
	rel_start := l.start - l.para_start
	rel_end := l.end - l.para_start
	gx := x + l.x0
	last := -1
	for c in cl {
		o := int(c.offset)
		if o < rel_start || o >= rel_end do continue
		if gx < c.x + c.w / 2 do return l.para_start + o
		last = o
	}
	if l.soft && last >= 0 {
		if is_break_space(tl.text[l.para_start + last]) do return l.para_start + last
		return l.end
	}
	return l.end
}
