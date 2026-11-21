package doui

import "core:strings"

Span :: struct {
	text:      string,
	style:     Text_Style,
	fill:      Color,
	underline: Color,
}

Rich_Run :: struct {
	font:      Font,
	size:      f32,
	color:     Color,
	fill:      Color,
	underline: Color,
	line_h:    f32,
	ascent:    f32,
	descent:   f32,
}

Rich_Frag :: struct {
	span:  i32,
	start: i32,
	end:   i32,
	x:     f32,
	w:     f32,
}

Rich_Line :: struct {
	first:   i32,
	count:   i32,
	y:       f32,
	h:       f32,
	ascent:  f32,
	descent: f32,
	width:   f32,
}

Rich_Layout :: struct {
	spans:    []Span,
	base:     []i32,
	runs:     []Rich_Run,
	frags:    []Rich_Frag,
	lines:    []Rich_Line,
	width:    f32,
	height:   f32,
	max_word: f32,
}

@(private)
Rich_Break :: struct {
	frag:  int,
	at:    i32,
	x:     f32,
	width: f32,
}

@(private)
Rich_Builder :: struct {
	rl:         ^Rich_Layout,
	frags:      [dynamic]Rich_Frag,
	lines:      [dynamic]Rich_Line,
	tail:       [dynamic]Rich_Frag,
	line_first: int,
	x:          f32,
	solid_x:    f32,
	brk:        Rich_Break,
	has_brk:    bool,
	word:       f32,
}

@(private)
rich_emit :: proc(b: ^Rich_Builder, width: f32, fallback: int) {
	l := Rich_Line {
		first = i32(b.line_first),
		count = i32(len(b.frags) - b.line_first),
		width = width,
	}
	for f in b.frags[b.line_first:] {
		r := b.rl.runs[f.span]
		l.h = max(l.h, r.line_h)
		l.ascent = max(l.ascent, r.ascent)
		l.descent = max(l.descent, r.descent)
	}
	if l.count == 0 && fallback >= 0 {
		r := b.rl.runs[fallback]
		l.h = r.line_h
		l.ascent = r.ascent
		l.descent = r.descent
	}
	append(&b.lines, l)
	b.line_first = len(b.frags)
	b.has_brk = false
}

@(private)
rich_break :: proc(b: ^Rich_Builder, bp: Rich_Break) {
	clear(&b.tail)
	f := b.frags[bp.frag]
	if bp.at < f.end {
		append(&b.tail, Rich_Frag{span = f.span, start = bp.at, end = f.end, x = bp.x, w = f.x + f.w - bp.x})
	}
	for k in bp.frag + 1 ..< len(b.frags) do append(&b.tail, b.frags[k])
	b.frags[bp.frag].end = bp.at
	b.frags[bp.frag].w = bp.x - f.x
	resize(&b.frags, bp.frag + 1)
	rich_emit(b, bp.width, int(f.span))
	for t in b.tail {
		tt := t
		tt.x -= bp.x
		append(&b.frags, tt)
	}
	b.x -= bp.x
	b.solid_x = max(0, b.solid_x - bp.x)
}

layout_rich :: proc(ui: ^Context, spans: []Span, base: Text_Style, max_w: f32, allocator := context.allocator) -> ^Rich_Layout {
	rl := new(Rich_Layout, allocator)
	rl.spans = spans
	rl.runs = make([]Rich_Run, len(spans), allocator)
	rl.base = make([]i32, len(spans), allocator)
	at: i32
	for sp, k in spans {
		rl.base[k] = at
		at += i32(len(sp.text))
	}
	for sp, k in spans {
		st := merge_style(base, sp.style)
		font := resolve_font(ui, st)
		e := shape(ui, font, st.size, "")
		rl.runs[k] = {font, st.size, st.color, sp.fill, sp.underline, line_height_of(st), e.ascent, e.descent}
	}
	b := Rich_Builder {
		rl    = rl,
		frags = make([dynamic]Rich_Frag, 0, len(spans) + 4, allocator),
		lines = make([dynamic]Rich_Line, 0, 4, allocator),
		tail  = make([dynamic]Rich_Frag, 0, 8, allocator),
	}
	for sp, k in spans {
		r := rl.runs[k]
		s := sp.text
		seg := 0
		for {
			nl := strings.index_byte(s[seg:], '\n')
			seg_end := nl < 0 ? len(s) : seg + nl
			if seg_end > seg {
				sh := shape(ui, r.font, r.size, s[seg:seg_end])
				cl := sh.clusters[:]
				ci := 0
				for ci < len(cl) {
					c := cl[ci]
					off := i32(seg) + c.offset
					next := ci + 1 < len(cl) ? i32(seg) + cl[ci + 1].offset : i32(seg_end)
					ch := s[off]
					space := is_break_space(ch)
					if !space && max_w > 0 && b.x + c.w > max_w + 0.01 && len(b.frags) > b.line_first && b.x > 0 {
						if b.has_brk {
							rich_break(&b, b.brk)
						} else {
							last := len(b.frags) - 1
							rich_break(&b, {frag = last, at = b.frags[last].end, x = b.x, width = b.solid_x})
						}
						continue
					}
					n := len(b.frags)
					if n > b.line_first && b.frags[n - 1].span == i32(k) && b.frags[n - 1].end == off {
						b.frags[n - 1].end = next
						b.frags[n - 1].w += c.w
					} else {
						append(&b.frags, Rich_Frag{span = i32(k), start = off, end = next, x = b.x, w = c.w})
					}
					b.x += c.w
					if space {
						b.brk = {frag = len(b.frags) - 1, at = next, x = b.x, width = b.solid_x}
						b.has_brk = true
						b.word = 0
					} else {
						b.solid_x = b.x
						b.word += c.w
						rl.max_word = max(rl.max_word, b.word)
						if ch == '-' {
							b.brk = {frag = len(b.frags) - 1, at = next, x = b.x, width = b.x}
							b.has_brk = true
							b.word = 0
						}
					}
					ci += 1
				}
			}
			if nl < 0 do break
			rich_emit(&b, b.solid_x, k)
			b.x = 0
			b.solid_x = 0
			b.word = 0
			seg = seg_end + 1
		}
	}
	if len(b.frags) > b.line_first || len(b.lines) == 0 {
		rich_emit(&b, b.solid_x, len(spans) > 0 ? len(spans) - 1 : -1)
	}
	y: f32
	for &l in b.lines {
		if l.h == 0 {
			l.h = line_height_of(base)
			e := shape(ui, resolve_font(ui, base), base.size, "")
			l.ascent = e.ascent
			l.descent = e.descent
		}
		l.y = y
		y += l.h
		rl.width = max(rl.width, l.width)
	}
	rl.frags = b.frags[:]
	rl.lines = b.lines[:]
	rl.height = y
	return rl
}

draw_rich :: proc(ui: ^Context, rl: ^Rich_Layout, x, y, w: f32, align: Align, clip: Rect) {
	for l in rl.lines {
		top := y + l.y
		if top + l.h < clip.y || top > clip.y + clip.h do continue
		lx := x
		#partial switch align {
		case .Center:
			lx += (w - l.width) / 2
		case .End:
			lx += w - l.width
		}
		baseline := top + (l.h - (l.ascent + l.descent)) / 2 + l.ascent
		for f in rl.frags[l.first:l.first + l.count] {
			if f.end <= f.start do continue
			r := rl.runs[f.span]
			ty := baseline - r.ascent
			if r.fill.a > 0 do draw_rect(ui, {lx + f.x, ty, f.w, r.ascent + r.descent}, r.fill)
			draw_text(ui, {lx + f.x, ty}, rl.spans[f.span].text[f.start:f.end], r.font, r.size, r.color)
			if r.underline.a > 0 {
				uy := baseline + max(1, r.size * 0.08)
				draw_line(ui, {lx + f.x, uy}, {lx + f.x + f.w, uy}, 1, r.underline)
			}
		}
	}
}

rich_text :: proc(ui: ^Context, spans: []Span, o: Text_Options = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, o.key)
	if try_cull(ui, id, {width = o.width}) do return {id = id}
	b := Box {
		width = o.width,
		text = {font = o.font, size = o.size, color = o.color, weight = o.weight, line_height = o.line_height, mono = o.mono},
		role = o.role,
	}
	i := add_node(ui, id, .Text, b)
	n := &ui.nodes[i]
	total := 0
	for sp in spans do total += len(sp.text)
	buf := make([]u8, total, ui.temp)
	cp := make([]Span, len(spans), ui.temp)
	at := 0
	for sp, k in spans {
		copy(buf[at:], sp.text)
		cp[k] = sp
		cp[k].text = string(buf[at:at + len(sp.text)])
		at += len(sp.text)
	}
	n.text = string(buf)
	n.spans = cp
	n.wrap = !o.nowrap
	n.text_align = o.align
	n.a11y.label = n.text
	ui.last_id = id
	ui.last_node = i
	sel_register(ui, i)
	return interact(ui, id)
}
