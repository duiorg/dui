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
	if len(ui.stack) == 0 {
		return -1
	}
	return ui.stack[len(ui.stack) - 1]
}

current_node :: proc(ui: ^Context) -> ^Node {
	node_idx := parent_index(ui)
	if node_idx < 0 {
		return nil
	}
	return &ui.nodes[node_idx]
}

current_id :: proc(ui: ^Context) -> Id {
	node := current_node(ui)
	if node == nil {
		return 0
	}
	return node.id
}

@(private)
link_node :: proc(ui: ^Context, node: Node, parent: i32) -> i32 {
	if parent >= 0 {
		split_grid_run(ui, parent)
	}

	new_node_idx := append_child(ui, node, parent)
	if parent >= 0 {
		advance_grid_column(ui, parent, new_node_idx)
	}
	return new_node_idx
}

@(private)
append_child :: proc(ui: ^Context, node: Node, parent: i32) -> i32 {
	new_node_idx := i32(len(ui.nodes))
	append(&ui.nodes, node)

	new_node := &ui.nodes[new_node_idx]
	new_node.parent = parent
	new_node.first = -1
	new_node.last = -1
	new_node.next = -1
	new_node.end = new_node_idx

	if parent >= 0 {
		parent_node := &ui.nodes[parent]
		if parent_node.last >= 0 {
			ui.nodes[parent_node.last].next = new_node_idx
		} else {
			parent_node.first = new_node_idx
		}
		parent_node.last = new_node_idx
	}
	return new_node_idx
}

add_node :: proc(ui: ^Context, id: Id, kind: Node_Kind, box: Box, extra: Node_Flags = {}) -> i32 {
	assert(ui.in_frame, "doui: add nodes between begin and end")
	parent := parent_index(ui)

	node: Node
	node.id = id
	node.kind = kind
	node.box = box
	node.flags = extra

	if parent >= 0 {
		node.style = merge_style(ui.nodes[parent].style, box.text)
		node.trap = ui.nodes[parent].trap
	} else {
		node.style = box.text
	}

	if len(ui.traps) > 0 {
		node.trap = ui.traps[len(ui.traps) - 1]
	}

	if box.clickable {
		node.flags += {.Clickable, .Hit}
	}
	if box.focusable {
		node.flags += {.Focusable}
	}
	if box.disabled {
		node.flags += {.Disabled}
		node.flags -= {.Clickable}
	}
	if box.clip {
		node.flags += {.Clip}
	}
	if box.hover != {} || box.pressed != {} {
		node.flags += {.Hit}
	}

	if len(box.columns) > 0 || box.fill_min > 0 {
		node.flags += {.Grid}
		if len(box.columns) > 0 {
			columns := make([]Size, len(box.columns), ui.temp)
			copy(columns, box.columns)
			node.box.columns = columns
		}
	}

	node.box.label = tclone(ui, box.label)
	node.a11y.role = box.role
	node.a11y.label = node.box.label
	if .Disabled in node.flags {
		node.a11y.states += {.Disabled}
	}

	look := Look {
		fill   = box.fill,
		border = box.border,
	}
	if .Disabled not_in node.flags {
		hovered := is_hovered(ui, id) && ui.inert == 0
		pressed := hovered && ui.active == id && ui.pointer.down[.Left]

		if box.hover != {} {
			hover_amount := presence(ui, sub_id(id, 0x40e5), hovered)
			look = mix_look(look, box.hover, node.style.color, hover_amount)
		}
		if box.pressed != {} {
			press_amount := presence(ui, sub_id(id, 0x9e55), pressed)
			look = mix_look(look, box.pressed, node.style.color, press_amount)
		}

		is_focused := ui.focus == id
		if is_focused && box.focus.fill.a > 0 {
			look.fill = box.focus.fill
		}
		if is_focused && box.focus.border.a > 0 {
			look.border = box.focus.border
		}
		if is_focused && box.focus.text.a > 0 {
			look.text = box.focus.text
		}
	}
	node.look = look

	if ui.inert > 0 {
		node.flags -= {.Hit, .Clickable, .Focusable}
	}
	if look.text.a > 0 {
		node.style.color = look.text
	}

	new_node_idx := link_node(ui, node, parent)
	new_flags := ui.nodes[new_node_idx].flags
	if .Focusable in new_flags && .Disabled not_in new_flags {
		register_focus(ui, new_node_idx)
	}
	return new_node_idx
}

enter_node :: proc(ui: ^Context, id: Id, box: Box, extra: Node_Flags = {}) -> i32 {
	new_node_idx := add_node(ui, id, .Box, box, extra)
	append(&ui.stack, new_node_idx)
	append(&ui.scopes, id)
	return new_node_idx
}

enter :: proc(ui: ^Context, box: Box, loc := #caller_location) -> Id {
	id := make_id(ui, loc, box.key)
	enter_node(ui, id, box)
	return id
}

leave :: proc(ui: ^Context) {
	assert(len(ui.stack) > 1, "doui: leave without enter")

	node_idx := pop(&ui.stack)
	pop(&ui.scopes)

	ui.nodes[node_idx].end = i32(len(ui.nodes) - 1)
	ui.last_id = ui.nodes[node_idx].id
	ui.last_node = node_idx
}

@(private)
box_end :: proc(ui: ^Context, box: Box, loc: runtime.Source_Code_Location, ok: bool) {
	if ok && box.select_text {
		region_end(ui)
	}
	if ok {
		leave(ui)
	}
}

@(require_results, deferred_in_out = box_end)
box :: proc(ui: ^Context, box: Box, loc := #caller_location) -> bool {
	return enter_or_cull(ui, box, loc)
}

@(require_results, deferred_in_out = box_end)
row :: proc(ui: ^Context, box: Box, loc := #caller_location) -> bool {
	row_box := box
	row_box.dir = .Row
	return enter_or_cull(ui, row_box, loc)
}

@(require_results, deferred_in_out = box_end)
column :: proc(ui: ^Context, box: Box, loc := #caller_location) -> bool {
	column_box := box
	column_box.dir = .Column
	return enter_or_cull(ui, column_box, loc)
}

@(require_results, deferred_in_out = box_end)
grid :: proc(ui: ^Context, box: Box, loc := #caller_location) -> bool {
	grid_box := box
	if len(grid_box.columns) == 0 && grid_box.fill_min == 0 {
		grid_box.fill_min = 200
	}
	return enter_or_cull(ui, grid_box, loc)
}

leaf :: proc(ui: ^Context, box: Box, loc := #caller_location) -> Result {
	id := make_id(ui, loc, box.key)
	new_node_idx := add_node(ui, id, .Box, box)
	ui.last_id = id
	ui.last_node = new_node_idx
	return interact(ui, id)
}

text :: proc(ui: ^Context, content: string, options: Text_Options = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, options.key)
	if !options.selectable && try_cull(ui, id, {width = options.width}) {
		return {id = id}
	}

	box := Box {
		width = options.width,
		text = {
			font = options.font,
			size = options.size,
			color = options.color,
			weight = options.weight,
			line_height = options.line_height,
			mono = options.mono,
		},
		role = options.role,
	}
	if options.selectable {
		box.clickable = true
		box.focusable = true
		box.cursor = .Text
	}

	extra: Node_Flags = {}
	if options.selectable {
		extra = {.Selectable, .No_Tab}
	}

	new_node_idx := add_node(ui, id, .Text, box, extra)
	node := &ui.nodes[new_node_idx]
	node.text = tclone(ui, content)
	node.wrap = !options.nowrap && !options.ellipsis
	node.text_align = options.align
	node.selectable = options.selectable
	if options.ellipsis {
		node.box.clip = true
		node.flags += {.Clip}
	}
	node.a11y.label = node.text

	ui.last_id = id
	ui.last_node = new_node_idx
	if !options.selectable {
		sel_register(ui, new_node_idx)
	}

	result := interact(ui, id)
	if options.selectable {
		selectable_text(ui, new_node_idx, result, !options.no_context_menu)
	}
	return result
}

heading :: proc(ui: ^Context, content: string, size: f32 = 20, loc := #caller_location) -> Result {
	return text(ui, content, {size = size, weight = .Bold, role = .Heading}, loc)
}

spacer :: proc(ui: ^Context, loc := #caller_location) {
	parent := current_node(ui)

	spacer_box: Box
	if parent != nil && parent.box.dir == .Row {
		spacer_box.width = grow()
	} else {
		spacer_box.height = grow()
	}
	_ = leaf(ui, spacer_box, loc)
}

gap :: proc(ui: ^Context, size: f32, loc := #caller_location) {
	_ = leaf(ui, {width = fixed(size), height = fixed(size)}, loc)
}

divider :: proc(ui: ^Context, loc := #caller_location) {
	parent := current_node(ui)

	divider_box := Box {
		fill = ui.theme.border,
		role = .Separator,
	}
	if parent != nil && parent.box.dir == .Row {
		divider_box.width = fixed(1)
		divider_box.height = grow()
	} else {
		divider_box.width = grow()
		divider_box.height = fixed(1)
	}
	_ = leaf(ui, divider_box, loc)
}

Draw_Proc :: proc(ui: ^Context, rect: Rect, data: rawptr)

@(private)
custom_trampoline :: proc(ui: ^Context, node: ^Node) {
	draw := (^Draw_Proc)(node.draw_data)
	if draw == nil {
		return
	}

	data := (^rawptr)(uintptr(node.draw_data) + size_of(Draw_Proc))^
	draw^(ui, {node.x, node.y, node.w, node.h}, data)
}

custom :: proc(ui: ^Context, box: Box, draw: Draw_Proc, data: rawptr = nil, loc := #caller_location) -> Result {
	id := make_id(ui, loc, box.key)
	new_node_idx := add_node(ui, id, .Box, box)

	slots := make([]rawptr, 2, ui.temp)
	(^Draw_Proc)(&slots[0])^ = draw
	slots[1] = data

	ui.nodes[new_node_idx].draw = custom_trampoline
	ui.nodes[new_node_idx].draw_data = &slots[0]
	ui.last_id = id
	ui.last_node = new_node_idx
	return interact(ui, id)
}

here :: proc(ui: ^Context) -> Result {
	return interact(ui, current_id(ui))
}

rect_of :: proc(ui: ^Context, id: Id) -> Rect {
	if previous, ok := ui.previous[id]; ok {
		return previous.rect
	}
	return {}
}

width :: proc(ui: ^Context) -> f32 {
	node := current_node(ui)
	if node == nil {
		return ui.size.x
	}

	if previous, ok := ui.previous[node.id]; ok {
		return previous.rect.w - node.box.padding.left - node.box.padding.right
	}
	return ui.size.x
}

last_id :: proc(ui: ^Context) -> Id {
	return ui.last_id
}
