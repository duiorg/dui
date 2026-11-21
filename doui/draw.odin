package doui

Command_Kind :: enum u8 {
	Rect,
	Line,
	Text,
	Clip,
	Shadow,
	Host,
}

Command :: struct {
	kind:         Command_Kind,
	rect:         Rect,
	color:        Color,
	border:       Color,
	border_width: f32,
	radius:       f32,
	a, b:         Vec2,
	width:        f32,
	text:         string,
	font:         Font,
	size:         f32,
	user:         rawptr,
}

@(private)
Paint_State :: struct {
	clip:  Rect,
	alpha: f32,
}

@(private)
fade :: proc(ui: ^Context, c: Color) -> Color {
	a := ui_alpha(ui)
	if a >= 1 do return c
	return {c.r, c.g, c.b, u8(f32(c.a) * a)}
}

@(private)
ui_alpha :: proc(ui: ^Context) -> f32 {
	return ui.paint_alpha <= 0 ? 1 : ui.paint_alpha
}

draw_rect :: proc(ui: ^Context, r: Rect, fill: Color, radius: f32 = 0, border: Color = {}, border_width: f32 = 0) {
	if fill.a == 0 && (border.a == 0 || border_width <= 0) do return
	append(&ui.commands, Command{kind = .Rect, rect = r, color = fade(ui, fill), border = fade(ui, border), border_width = border_width, radius = radius})
}

draw_line :: proc(ui: ^Context, a, b: Vec2, width: f32, color: Color) {
	append(&ui.commands, Command{kind = .Line, a = a, b = b, width = width, color = fade(ui, color)})
}

draw_text :: proc(ui: ^Context, pos: Vec2, s: string, font: Font, size: f32, color: Color) {
	if len(s) == 0 do return
	append(&ui.commands, Command{kind = .Text, rect = {pos.x, pos.y, 0, 0}, text = s, font = font, size = size, color = fade(ui, color)})
}

draw_shadow :: proc(ui: ^Context, r: Rect, radius: f32, s: Shadow) {
	if s.color.a == 0 do return
	rr := Rect{r.x + s.offset.x - s.spread, r.y + s.offset.y - s.spread, r.w + 2 * s.spread, r.h + 2 * s.spread}
	append(&ui.commands, Command{kind = .Shadow, rect = rr, radius = radius + s.spread, width = s.blur, color = fade(ui, s.color)})
}

draw_host :: proc(ui: ^Context, r: Rect, user: rawptr) {
	append(&ui.commands, Command{kind = .Host, rect = r, user = user})
}

@(private)
set_clip :: proc(ui: ^Context, r: Rect, on: bool) {
	c := Command{kind = .Clip, rect = r}
	if !on do c.rect = {0, 0, -1, -1}
	if len(ui.commands) > 0 && ui.commands[len(ui.commands) - 1].kind == .Clip {
		ui.commands[len(ui.commands) - 1] = c
		return
	}
	append(&ui.commands, c)
}

text_origin :: proc(tl: ^Text_Layout, l: Line, x, y: f32) -> Vec2 {
	return {x, y + l.y + (tl.line_h - (tl.ascent + tl.descent)) / 2}
}

draw_layout :: proc(ui: ^Context, tl: ^Text_Layout, x, y, w: f32, align: Align, color: Color) {
	for l in tl.lines {
		if l.end <= l.start do continue
		s := tl.text[l.start:l.end]
		lx := x
		switch align {
		case .Start, .Stretch:
		case .Center:
			lx += (w - l.width) / 2
		case .End:
			lx += w - l.width
		}
		draw_text(ui, text_origin(tl, l, lx, y), s, tl.font, tl.size, color)
	}
}

draw_selection :: proc(ui: ^Context, tl: ^Text_Layout, x, y: f32, a, b: int, color: Color) {
	lo := min(a, b)
	hi := max(a, b)
	if lo == hi do return
	for l, li in tl.lines {
		s := max(lo, l.start)
		e := min(hi, l.end)
		if s > e || (s == e && !(hi > l.end && li + 1 < len(tl.lines))) do continue
		x0 := line_x(tl, li, s)
		x1 := line_x(tl, li, e)
		if hi > l.end && li + 1 < len(tl.lines) && !l.soft do x1 += tl.size * 0.35
		if x1 <= x0 do continue
		draw_rect(ui, {x + x0, y + l.y, x1 - x0, tl.line_h}, color)
	}
}

@(private)
paint_node :: proc(ui: ^Context, i: i32, clip: Rect, parent: Id) {
	n := &ui.nodes[i]
	r := node_rect(n)
	n.clip_rect = clip
	saved_alpha := ui.paint_alpha
	if .Disabled in n.flags do ui.paint_alpha = ui_alpha(ui) * 0.5
	if n.box.opacity > 0 && n.box.opacity < 1 do ui.paint_alpha = ui_alpha(ui) * n.box.opacity
	if .Hit in n.flags {
		hr := rect_intersect(r, clip)
		append(&ui.hits, Hit{id = n.id, rect = hr, flags = n.flags})
	}
	ui.cur[n.id] = Prev {
		rect   = r,
		clip   = clip,
		parent = parent,
		flags  = n.flags,
		cursor = n.box.cursor,
	}
	if n.id == ui.drag.source && ui.drag.active do ui.drag_cmd_start = len(ui.commands)
	visible := rect_intersect(r, clip).w > 0 && rect_intersect(r, clip).h > 0
	if visible || .Layer in n.flags {
		if n.box.shadow.color.a > 0 do draw_shadow(ui, r, n.box.radius, n.box.shadow)
		draw_rect(ui, r, n.look.fill, n.box.radius, n.look.border, n.box.border_width)
		if n.look.tint.a > 0 do draw_rect(ui, r, n.look.tint, n.box.radius)
		if n.kind == .Text && n.layout != nil {
			px := n.x + n.box.padding.left
			py := n.y + n.box.padding.top
			if n.selectable do paint_text_selection(ui, n, px, py)
			if n.sel_hi > n.sel_lo do draw_selection(ui, n.layout, px, py, int(n.sel_lo), int(n.sel_hi), ui.theme.selection)
			draw_layout(ui, n.layout, px, py, n.w - n.box.padding.left - n.box.padding.right, n.text_align, n.style.color)
		}
		if n.kind == .Text && n.rich != nil {
			if n.sel_hi > n.sel_lo do draw_rich_selection(ui, n.rich, n.x + n.box.padding.left, n.y + n.box.padding.top, n.w - n.box.padding.left - n.box.padding.right, n.text_align, n.sel_lo, n.sel_hi, ui.theme.selection)
			draw_rich(ui, n.rich, n.x + n.box.padding.left, n.y + n.box.padding.top, n.w - n.box.padding.left - n.box.padding.right, n.text_align, clip)
		}
		if n.draw != nil do n.draw(ui, n)
	}
	cclip := clip
	clipped := .Clip in n.flags
	if clipped {
		cclip = rect_intersect(clip, r)
		set_clip(ui, cclip, true)
	}
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if .Layer in ui.nodes[c].flags do continue
		paint_node(ui, c, cclip, n.id)
	}
	n = &ui.nodes[i]
	if clipped {
		set_clip(ui, clip, clip != ui.full_clip)
	}
	if n.id == ui.focus && ui.focus_visible && .Focusable in n.flags && .Text_Input not_in n.flags && .Selectable not_in n.flags && n.box.focus == {} {
		draw_rect(ui, {r.x - 3, r.y - 3, r.w + 6, r.h + 6}, {}, n.box.radius + 3, ui.theme.ring, 2)
	}
	if n.id == ui.drag.source && ui.drag.active do ui.drag_cmd_end = len(ui.commands)
	ui.paint_alpha = saved_alpha
}

@(private)
layer_parent :: proc(ui: ^Context, i: i32) -> Id {
	p := ui.nodes[i].parent
	if p < 0 do return 0
	return ui.nodes[p].id
}

paint_all :: proc(ui: ^Context) {
	clear(&ui.commands)
	clear(&ui.hits)
	clear(&ui.cur)
	ui.paint_alpha = 1
	ui.full_clip = {0, 0, ui.size.x, ui.size.y}
	ui.drag_cmd_start = -1
	ui.drag_cmd_end = -1
	if len(ui.nodes) == 0 do return
	paint_node(ui, 0, ui.full_clip, 0)
	order := make([dynamic]Layer, 0, len(ui.layers), ui.temp)
	for l in ui.layers do append(&order, l)
	for a in 1 ..< len(order) {
		for b := a; b > 0 && order[b].order < order[b - 1].order; b -= 1 {
			order[b], order[b - 1] = order[b - 1], order[b]
		}
	}
	for l in order {
		paint_node(ui, l.node, ui.full_clip, layer_parent(ui, l.node))
	}
	paint_drag_preview(ui)
}

@(private)
hash_commands :: proc(ui: ^Context) -> u64 {
	h: u64 = 1469598103934665603
	for c in ui.commands {
		h = mix(h, u64(c.kind))
		h = mix(h, u64(transmute(u32)c.rect.x) | u64(transmute(u32)c.rect.y) << 32)
		h = mix(h, u64(transmute(u32)c.rect.w) | u64(transmute(u32)c.rect.h) << 32)
		h = mix(h, u64(transmute(u32)c.color) | u64(transmute(u32)c.border) << 32)
		h = mix(h, u64(transmute(u32)c.radius) | u64(transmute(u32)c.width) << 32)
		h = mix(h, u64(transmute(u32)c.a.x) | u64(transmute(u32)c.b.y) << 32)
		h = mix(h, u64(transmute(u32)c.a.y) | u64(transmute(u32)c.b.x) << 32)
		h = mix(h, u64(c.font) | u64(transmute(u32)c.size) << 32)
		h = mix(h, hash_string(c.text))
		h = mix(h, u64(uintptr(c.user)))
	}
	return h
}
