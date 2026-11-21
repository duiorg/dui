package doui

import "base:runtime"

Text_Options :: struct {
	size:            f32,
	color:           Color,
	weight:          Weight,
	font:            Font,
	mono:            bool,
	line_height:     f32,
	nowrap:          bool,
	ellipsis:        bool,
	align:           Align,
	selectable:      bool,
	no_context_menu: bool,
	width:           Size,
	role:            Role,
	key:             u64,
}

@(private)
parent_index :: proc(ui: ^Context) -> i32 {
	if len(ui.stack) == 0 do return -1
	return ui.stack[len(ui.stack) - 1]
}

current_node :: proc(ui: ^Context) -> ^Node {
	i := parent_index(ui)
	if i < 0 do return nil
	return &ui.nodes[i]
}

current_id :: proc(ui: ^Context) -> Id {
	n := current_node(ui)
	return n == nil ? 0 : n.id
}

@(private)
link_node :: proc(ui: ^Context, n: Node, parent: i32) -> i32 {
	idx := i32(len(ui.nodes))
	append(&ui.nodes, n)
	nn := &ui.nodes[idx]
	nn.parent = parent
	nn.first = -1
	nn.last = -1
	nn.next = -1
	nn.end = idx
	if parent >= 0 {
		p := &ui.nodes[parent]
		if p.last >= 0 {
			ui.nodes[p.last].next = idx
		} else {
			p.first = idx
		}
		p.last = idx
	}
	return idx
}

add_node :: proc(ui: ^Context, id: Id, kind: Node_Kind, b: Box, extra: Node_Flags = {}) -> i32 {
	assert(ui.in_frame, "doui: add nodes between begin and end")
	parent := parent_index(ui)
	n: Node
	n.id = id
	n.kind = kind
	n.box = b
	n.flags = extra
	if parent >= 0 {
		n.style = merge_style(ui.nodes[parent].style, b.text)
		n.trap = ui.nodes[parent].trap
	} else {
		n.style = b.text
	}
	if len(ui.traps) > 0 do n.trap = ui.traps[len(ui.traps) - 1]
	if b.clickable do n.flags += {.Clickable, .Hit}
	if b.focusable do n.flags += {.Focusable}
	if b.disabled {
		n.flags += {.Disabled}
		n.flags -= {.Clickable}
	}
	if b.clip do n.flags += {.Clip}
	if b.hover != {} || b.pressed != {} do n.flags += {.Hit}
	if len(b.columns) > 0 || b.fill_min > 0 {
		n.flags += {.Grid}
		if len(b.columns) > 0 {
			cols := make([]Size, len(b.columns), ui.temp)
			copy(cols, b.columns)
			n.box.columns = cols
		}
	}
	n.box.label = tclone(ui, b.label)
	n.a11y.role = b.role
	n.a11y.label = n.box.label
	if .Disabled in n.flags do n.a11y.states += {.Disabled}

	look := Look{fill = b.fill, border = b.border}
	if .Disabled not_in n.flags {
		hovered := is_hovered(ui, id) && ui.inert == 0
		pressed := hovered && ui.active == id && ui.pointer.down[.Left]
		if b.hover != {} do look = mix_look(look, b.hover, n.style.color, presence(ui, sub_id(id, 0x40e5), hovered))
		if b.pressed != {} do look = mix_look(look, b.pressed, n.style.color, presence(ui, sub_id(id, 0x9e55), pressed))
		if ui.focus == id && b.focus.fill.a > 0 do look.fill = b.focus.fill
		if ui.focus == id && b.focus.border.a > 0 do look.border = b.focus.border
		if ui.focus == id && b.focus.text.a > 0 do look.text = b.focus.text
	}
	n.look = look
	if ui.inert > 0 do n.flags -= {.Hit, .Clickable, .Focusable}
	if look.text.a > 0 do n.style.color = look.text

	idx := link_node(ui, n, parent)
	if .Focusable in ui.nodes[idx].flags && .Disabled not_in ui.nodes[idx].flags {
		register_focus(ui, idx)
	}
	return idx
}

enter_node :: proc(ui: ^Context, id: Id, b: Box, extra: Node_Flags = {}) -> i32 {
	i := add_node(ui, id, .Box, b, extra)
	append(&ui.stack, i)
	append(&ui.scopes, id)
	return i
}

enter :: proc(ui: ^Context, b: Box, loc := #caller_location) -> Id {
	id := make_id(ui, loc, b.key)
	enter_node(ui, id, b)
	return id
}

leave :: proc(ui: ^Context) {
	assert(len(ui.stack) > 1, "doui: leave without enter")
	i := pop(&ui.stack)
	pop(&ui.scopes)
	ui.nodes[i].end = i32(len(ui.nodes) - 1)
	ui.last_id = ui.nodes[i].id
	ui.last_node = i
}

@(private)
box_end :: proc(ui: ^Context, b: Box, loc: runtime.Source_Code_Location, ok: bool) {
	if ok && b.select_text do region_end(ui)
	if ok do leave(ui)
}

@(require_results, deferred_in_out = box_end)
box :: proc(ui: ^Context, b: Box, loc := #caller_location) -> bool {
	return enter_or_cull(ui, b, loc)
}

@(require_results, deferred_in_out = box_end)
row :: proc(ui: ^Context, b: Box, loc := #caller_location) -> bool {
	bb := b
	bb.dir = .Row
	return enter_or_cull(ui, bb, loc)
}

@(require_results, deferred_in_out = box_end)
column :: proc(ui: ^Context, b: Box, loc := #caller_location) -> bool {
	bb := b
	bb.dir = .Column
	return enter_or_cull(ui, bb, loc)
}

@(require_results, deferred_in_out = box_end)
grid :: proc(ui: ^Context, b: Box, loc := #caller_location) -> bool {
	bb := b
	if len(bb.columns) == 0 && bb.fill_min == 0 do bb.fill_min = 200
	return enter_or_cull(ui, bb, loc)
}

leaf :: proc(ui: ^Context, b: Box, loc := #caller_location) -> Result {
	id := make_id(ui, loc, b.key)
	i := add_node(ui, id, .Box, b)
	ui.last_id = id
	ui.last_node = i
	return interact(ui, id)
}

text :: proc(ui: ^Context, s: string, o: Text_Options = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, o.key)
	if !o.selectable && try_cull(ui, id, {width = o.width}) do return {id = id}
	b := Box {
		width = o.width,
		text = {font = o.font, size = o.size, color = o.color, weight = o.weight, line_height = o.line_height, mono = o.mono},
		role = o.role,
	}
	if o.selectable {
		b.clickable = true
		b.focusable = true
		b.cursor = .Text
	}
	extra: Node_Flags = o.selectable ? {.Selectable, .No_Tab} : {}
	i := add_node(ui, id, .Text, b, extra)
	n := &ui.nodes[i]
	n.text = tclone(ui, s)
	n.wrap = !o.nowrap && !o.ellipsis
	n.text_align = o.align
	n.selectable = o.selectable
	if o.ellipsis do n.box.clip = true
	if o.ellipsis do n.flags += {.Clip}
	n.a11y.label = n.text
	ui.last_id = id
	ui.last_node = i
	if !o.selectable do sel_register(ui, i)
	r := interact(ui, id)
	if o.selectable do selectable_text(ui, i, r, !o.no_context_menu)
	return r
}

heading :: proc(ui: ^Context, s: string, size: f32 = 20, loc := #caller_location) -> Result {
	return text(ui, s, {size = size, weight = .Bold, role = .Heading}, loc)
}

spacer :: proc(ui: ^Context, loc := #caller_location) {
	p := current_node(ui)
	b: Box
	if p != nil && p.box.dir == .Row do b.width = grow()
	else do b.height = grow()
	_ = leaf(ui, b, loc)
}

gap :: proc(ui: ^Context, v: f32, loc := #caller_location) {
	_ = leaf(ui, {width = fixed(v), height = fixed(v)}, loc)
}

divider :: proc(ui: ^Context, loc := #caller_location) {
	p := current_node(ui)
	b := Box {
		fill = ui.theme.border,
		role = .Separator,
	}
	if p != nil && p.box.dir == .Row {
		b.width = fixed(1)
		b.height = grow()
	} else {
		b.width = grow()
		b.height = fixed(1)
	}
	_ = leaf(ui, b, loc)
}

Draw_Proc :: proc(ui: ^Context, r: Rect, data: rawptr)

@(private)
custom_trampoline :: proc(ui: ^Context, n: ^Node) {
	f := (^Draw_Proc)(n.draw_data)
	if f == nil do return
	data := (^rawptr)(uintptr(n.draw_data) + size_of(Draw_Proc))^
	f^(ui, {n.x, n.y, n.w, n.h}, data)
}

custom :: proc(ui: ^Context, b: Box, draw: Draw_Proc, data: rawptr = nil, loc := #caller_location) -> Result {
	id := make_id(ui, loc, b.key)
	i := add_node(ui, id, .Box, b)
	mem := make([]rawptr, 2, ui.temp)
	(^Draw_Proc)(&mem[0])^ = draw
	mem[1] = data
	ui.nodes[i].draw = custom_trampoline
	ui.nodes[i].draw_data = &mem[0]
	ui.last_id = id
	ui.last_node = i
	return interact(ui, id)
}

here :: proc(ui: ^Context) -> Result {
	return interact(ui, current_id(ui))
}

rect_of :: proc(ui: ^Context, id: Id) -> Rect {
	if p, ok := ui.prev[id]; ok do return p.rect
	return {}
}

width :: proc(ui: ^Context) -> f32 {
	n := current_node(ui)
	if n == nil do return ui.size.x
	if p, ok := ui.prev[n.id]; ok do return p.rect.w - n.box.padding.left - n.box.padding.right
	return ui.size.x
}

last_id :: proc(ui: ^Context) -> Id {
	return ui.last_id
}
