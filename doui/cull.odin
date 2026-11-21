package doui

import "base:runtime"

@(private)
focus_within :: proc(ui: ^Context, id: Id) -> bool {
	return within(ui, ui.focus, id)
}

@(private)
within :: proc(ui: ^Context, node, id: Id) -> bool {
	f := node
	for _ in 0 ..< 256 {
		if f == 0 do return false
		if f == id do return true
		p, ok := ui.prev[f]
		if !ok do return false
		f = p.parent
	}
	return false
}

@(private)
try_cull :: proc(ui: ^Context, id: Id, b: Box) -> bool {
	if ui.cull_disabled || ui.no_cull || b.position == .Absolute do return false
	p, ok := ui.prev[id]
	if !ok || .Layer in p.flags do return false
	if id in ui.uncull do return false
	c := p.clip
	m := max(c.h, 200)
	r := p.rect
	if r.y + r.h >= c.y - m && r.y <= c.y + c.h + m && r.x + r.w >= c.x - m && r.x <= c.x + c.w + m do return false
	if ui.focus != 0 && focus_within(ui, id) do return false
	for pin in ui.sel_pins do if within(ui, pin, id) do return false
	pp, pok := ui.prev[p.parent]
	if !pok do return false
	w := b.width
	if w.kind == .Fit do w = fixed(r.w)
	i := add_node(ui, id, .Box, {width = w, height = fixed(r.h), span = b.span}, {.Culled, .Hidden_A11y})
	ui.nodes[i].cull_w = pp.rect.w
	ui.culled[id] = true
	ui.last_id = id
	ui.last_node = i
	return true
}

@(private)
enter_or_cull :: proc(ui: ^Context, b: Box, loc: runtime.Source_Code_Location) -> bool {
	id := make_id(ui, loc, b.key)
	if try_cull(ui, id, b) do return false
	if b.select_text {
		region_begin(ui, id, b)
		return true
	}
	enter_node(ui, id, b)
	return true
}

@(private)
check_culled :: proc(ui: ^Context) {
	clear(&ui.uncull)
	if len(ui.culled) == 0 do return
	for &n in ui.nodes {
		if .Culled not_in n.flags do continue
		r := node_rect(&n)
		v := rect_intersect(r, n.clip_rect)
		pw := n.parent >= 0 ? ui.nodes[n.parent].w : n.w
		if v.w > 0 && v.h > 0 || abs(pw - n.cull_w) > 0.5 {
			ui.uncull[n.id] = true
			ui.dirty = true
		}
	}
}

culled_count :: proc(ui: ^Context) -> int {
	return len(ui.culled)
}
