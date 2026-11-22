package doui

import "core:unicode/utf8"

SHAPE_CACHE_LIMIT :: 4096
SHAPE_EVICT_EVERY :: 64
SHAPE_MAX_AGE :: 120

Shape_Entry :: struct {
	shaped: Shaped,
	frame:  u64,
}

shape :: proc(ui: ^Context, font: Font, size: f32, text: string) -> ^Shaped {
	font_size_hash := mix(u64(font) + 7, u64(transmute(u32)size))
	key := mix(font_size_hash, hash_string(text)) ~ u64(len(text))

	if cached, ok := ui.shapes[key]; ok {
		cached.frame = ui.frame
		return &cached.shaped
	}

	zone(.Shape)
	count(.Shape_Misses)
	count(.Shaped_Bytes, len(text))

	entry := new(Shape_Entry, ui.allocator)
	entry.shaped.clusters = make([dynamic]Cluster, 0, len(text), ui.allocator)
	if ui.host.shape != nil {
		ui.host.shape(ui.host.user, font, size, text, &entry.shaped)
	} else {
		fallback_shape(size, text, &entry.shaped)
	}

	entry.frame = ui.frame
	ui.shapes[key] = entry
	return &entry.shaped
}

fallback_shape :: proc(size: f32, text: string, out: ^Shaped) {
	advance := size * 0.55
	x: f32
	for _, offset in text {
		append(&out.clusters, Cluster{offset = i32(offset), x = x, w = advance})
		x += advance
	}

	out.width = x
	out.ascent = size * 0.8
	out.descent = size * 0.2
}

@(private)
evict_shapes :: proc(ui: ^Context) {
	if len(ui.shapes) < SHAPE_CACHE_LIMIT || ui.frame % SHAPE_EVICT_EVERY != 0 {
		return
	}

	dead_keys := make([dynamic]u64, 0, 64, ui.temp)
	for key, entry in ui.shapes {
		if entry.frame + SHAPE_MAX_AGE < ui.frame {
			append(&dead_keys, key)
		}
	}

	for key in dead_keys {
		entry := ui.shapes[key]
		delete(entry.shaped.clusters)
		free(entry, ui.allocator)
		delete_key(&ui.shapes, key)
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
		(r >= 0x3000 && r <= 0x30ff) ||
		(r >= 0x3400 && r <= 0x4dbf) ||
		(r >= 0x4e00 && r <= 0x9fff) ||
		(r >= 0xac00 && r <= 0xd7af) ||
		(r >= 0xf900 && r <= 0xfaff) ||
		(r >= 0xff00 && r <= 0xffef) \
	)
}

@(private)
no_line_start :: proc(r: rune) -> bool {
	switch r {
	case ')', ']', '}', ',', '.', ':', ';', '!', '?', '/':
		return true
	case '、',
	     '。',
	     '，',
	     '．',
	     '：',
	     '；',
	     '？',
	     '！',
	     '」',
	     '』',
	     '）',
	     '〕',
	     '］',
	     '｝',
	     '〉',
	     '》',
	     '】',
	     '〙',
	     '〗',
	     '〟':
		return true
	case '’', '”', 'ゝ', 'ゞ', 'ヽ', 'ヾ', '々', '〻', '・', '‥', '…', '％', '\u200b':
		return true
	}
	return false
}

@(private)
no_line_end :: proc(r: rune) -> bool {
	switch r {
	case '(',
	     '[',
	     '{',
	     '「',
	     '『',
	     '（',
	     '〔',
	     '［',
	     '｛',
	     '〈',
	     '《',
	     '【',
	     '〘',
	     '〖',
	     '〝',
	     '‘',
	     '“':
		return true
	}
	return false
}

@(private)
can_break_between :: proc(before, after: rune) -> bool {
	if before == 0 || after == 0 || after == ' ' || after == '\t' {
		return false
	}
	if before == ' ' || before == '\t' || before == '\u200b' {
		return true
	}
	if no_line_start(after) || no_line_end(before) {
		return false
	}
	switch before {
	case '-', '\u2010', '\u2013', '\u2014':
		return true
	case '/':
		return after != '/' && !(after >= '0' && after <= '9')
	}
	if after == '\u2014' {
		return true
	}
	return is_cjk(before) || is_cjk(after)
}

layout_text :: proc(
	ui: ^Context,
	text: string,
	style: Text_Style,
	max_w: f32,
	allocator := context.allocator,
) -> ^Text_Layout {
	text_layout := new(Text_Layout, allocator)
	text_layout.text = text
	text_layout.font = resolve_font(ui, style)
	text_layout.size = style.size
	text_layout.line_h = line_height_of(style)

	lines := make([dynamic]Line, 0, 4, allocator)
	para_start := 0
	for {
		newline := -1
		for offset in para_start ..< len(text) {
			if text[offset] == '\n' {
				newline = offset
				break
			}
		}

		para_end := newline
		if newline < 0 {
			para_end = len(text)
		}

		para := text[para_start:para_end]
		shaped := shape(ui, text_layout.font, text_layout.size, para)
		if text_layout.ascent == 0 {
			text_layout.ascent = shaped.ascent
			text_layout.descent = shaped.descent
		}

		wrap_para(text_layout, &lines, para, para_start, shaped, max_w)
		if newline < 0 {
			break
		}
		para_start = newline + 1
	}

	if text_layout.ascent == 0 {
		shaped := shape(ui, text_layout.font, text_layout.size, "")
		text_layout.ascent = shaped.ascent
		text_layout.descent = shaped.descent
	}

	for &line, line_idx in lines {
		line.y = f32(line_idx) * text_layout.line_h
		text_layout.width = max(text_layout.width, line.width)
	}

	text_layout.lines = lines[:]
	text_layout.height = f32(len(lines)) * text_layout.line_h
	return text_layout
}

@(private)
wrap_para :: proc(
	text_layout: ^Text_Layout,
	lines: ^[dynamic]Line,
	para: string,
	para_start: int,
	shaped: ^Shaped,
	max_w: f32,
) {
	clusters := shaped.clusters[:]
	if len(clusters) == 0 {
		empty_line := Line {
			start      = para_start,
			end        = para_start,
			para_start = para_start,
			shape      = shaped,
		}
		append(lines, empty_line)
		return
	}

	word_start := 0
	for cluster_idx in 0 ..< len(clusters) {
		cluster := clusters[cluster_idx]
		if is_break_space(para[cluster.offset]) {
			word_width := cluster.x - clusters[word_start].x
			text_layout.max_word = max(text_layout.max_word, word_width)
			word_start = cluster_idx + 1
			continue
		}

		if cluster_idx > word_start {
			before, _ := utf8.decode_rune_in_string(para[clusters[cluster_idx - 1].offset:])
			after, _ := utf8.decode_rune_in_string(para[cluster.offset:])
			if can_break_between(before, after) {
				word_width := cluster.x - clusters[word_start].x
				text_layout.max_word = max(text_layout.max_word, word_width)
				word_start = cluster_idx
			}
		}

		if cluster_idx == len(clusters) - 1 {
			word_width := cluster.x + cluster.w - clusters[word_start].x
			text_layout.max_word = max(text_layout.max_word, word_width)
		}
	}

	line_start := 0
	break_at := -1
	cluster_idx := 0
	for cluster_idx < len(clusters) {
		cluster := clusters[cluster_idx]
		cluster_byte := para[cluster.offset]
		is_space := is_break_space(cluster_byte)
		if cluster_idx > line_start {
			before, _ := utf8.decode_rune_in_string(para[clusters[cluster_idx - 1].offset:])
			after, _ := utf8.decode_rune_in_string(para[cluster.offset:])
			if can_break_between(before, after) {
				break_at = cluster_idx - 1
			}
		}

		right := cluster.x + cluster.w - clusters[line_start].x
		overflows := max_w > 0 && !is_space && right > max_w + 0.01
		if overflows && cluster_idx > line_start {
			wrap_at := cluster_idx
			if break_at >= line_start {
				wrap_at = break_at + 1
			}

			emit_line(lines, para, para_start, shaped, line_start, wrap_at, true)
			line_start = wrap_at
			break_at = -1
			cluster_idx = wrap_at
			continue
		}

		cluster_idx += 1
	}

	emit_line(lines, para, para_start, shaped, line_start, len(clusters), false)
}

@(private)
emit_line :: proc(lines: ^[dynamic]Line, para: string, para_start: int, shaped: ^Shaped, a, b: int, soft: bool) {
	clusters := shaped.clusters[:]
	start := int(clusters[a].offset)

	end := len(para)
	if b < len(clusters) {
		end = int(clusters[b].offset)
	}

	last := b - 1
	for last >= a && is_break_space(para[clusters[last].offset]) {
		last -= 1
	}

	width: f32 = 0
	if last >= a {
		width = clusters[last].x + clusters[last].w - clusters[a].x
	}

	line := Line {
		start      = para_start + start,
		end        = para_start + end,
		para_start = para_start,
		shape      = shaped,
		x0         = clusters[a].x,
		width      = width,
		soft       = soft,
	}
	append(lines, line)
}

cluster_x :: proc(shaped: ^Shaped, rel: int) -> f32 {
	clusters := shaped.clusters[:]
	for cluster, cluster_idx in clusters {
		if int(cluster.offset) == rel {
			return cluster.x
		}

		if int(cluster.offset) > rel {
			if cluster_idx == 0 {
				return 0
			}

			previous := clusters[cluster_idx - 1]
			span := int(cluster.offset - previous.offset)
			if span <= 0 {
				return previous.x
			}
			return previous.x + previous.w * f32(rel - int(previous.offset)) / f32(span)
		}
	}

	if len(clusters) == 0 {
		return 0
	}

	last := clusters[len(clusters) - 1]
	return last.x + last.w
}

line_of :: proc(text_layout: ^Text_Layout, offset: int) -> int {
	line_count := len(text_layout.lines)
	for line_idx in 0 ..< line_count {
		has_next := line_idx + 1 < line_count
		if has_next && offset >= text_layout.lines[line_idx + 1].start {
			continue
		}
		return line_idx
	}
	return max(0, line_count - 1)
}

@(private)
line_of_affine :: proc(text_layout: ^Text_Layout, offset: int, upstream: bool) -> int {
	line_idx := line_of(text_layout, offset)
	if upstream && line_idx > 0 && text_layout.lines[line_idx].start == offset {
		previous := text_layout.lines[line_idx - 1]
		if previous.soft && previous.end == offset {
			return line_idx - 1
		}
	}
	return line_idx
}

caret_pos :: proc(text_layout: ^Text_Layout, offset: int, upstream := false) -> Vec2 {
	if len(text_layout.lines) == 0 {
		return {}
	}

	line_idx := line_of_affine(text_layout, offset, upstream)
	line := text_layout.lines[line_idx]
	x := cluster_x(line.shape, offset - line.para_start) - line.x0
	return {x, line.y}
}

line_x :: proc(text_layout: ^Text_Layout, line_idx: int, offset: int) -> f32 {
	line := text_layout.lines[line_idx]
	return cluster_x(line.shape, offset - line.para_start) - line.x0
}

offset_at :: proc(text_layout: ^Text_Layout, pos: Vec2) -> int {
	offset, _ := offset_at_affine(text_layout, pos)
	return offset
}

@(private)
offset_at_affine :: proc(text_layout: ^Text_Layout, pos: Vec2) -> (int, bool) {
	if len(text_layout.lines) == 0 {
		return 0, false
	}

	line_idx := clamp(int(pos.y / text_layout.line_h), 0, len(text_layout.lines) - 1)
	if pos.y < 0 {
		line_idx = 0
	}
	return offset_in_line_affine(text_layout, line_idx, pos.x)
}

offset_in_line :: proc(text_layout: ^Text_Layout, line_idx: int, x: f32) -> int {
	offset, _ := offset_in_line_affine(text_layout, line_idx, x)
	return offset
}

@(private)
offset_in_line_affine :: proc(text_layout: ^Text_Layout, line_idx: int, x: f32) -> (int, bool) {
	line := text_layout.lines[line_idx]
	clusters := line.shape.clusters[:]
	rel_start := line.start - line.para_start
	rel_end := line.end - line.para_start
	shape_x := x + line.x0

	last := -1
	for cluster in clusters {
		cluster_offset := int(cluster.offset)
		if cluster_offset < rel_start || cluster_offset >= rel_end {
			continue
		}
		if shape_x < cluster.x + cluster.w / 2 {
			return line.para_start + cluster_offset, false
		}
		last = cluster_offset
	}

	if line.soft && last >= 0 {
		if is_break_space(text_layout.text[line.para_start + last]) {
			return line.para_start + last, false
		}
		return line.end, true
	}
	return line.end, false
}
