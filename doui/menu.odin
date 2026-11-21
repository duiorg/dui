package doui

import "base:runtime"
import "core:mem/virtual"
import "core:strings"

Menu_State :: struct {
	open:     bool,
	by_key:   bool,
	sub:      Id,
	pending:  Id,
	tri_from: Vec2,
	tri_t:    f64,
	layer:    Id,
	node:     i32,
	point:    Vec2,
}

Menu :: struct {
	side:  Side,
	align: Align,
	width: f32,
	key:   u64,
}

MENU_TAG :: 0x3e9

Native_Item_Kind :: enum u8 {
	Item,
	Separator,
	Label,
	Submenu,
	Submenu_End,
}

Native_Item :: struct {
	kind:     Native_Item_Kind,
	id:       Id,
	label:    string,
	shortcut: string,
	disabled: bool,
	checked:  bool,
	danger:   bool,
}

Native_Menu :: struct {
	menu:  Id,
	point: Vec2,
	items: []Native_Item,
}

@(private)
Native_Build :: struct {
	menu:    Id,
	pick:    Id,
	request: bool,
}

@(private)
native_add :: proc(ui: ^Context, it: Native_Item) {
	if !ui.native.request do return
	a := virtual.arena_allocator(&ui.native_arena)
	x := it
	x.label = strings.clone(it.label, a)
	x.shortcut = strings.clone(it.shortcut, a)
	append(&ui.native_items, x)
}

@(private)
native_menu_begin :: proc(ui: ^Context, id, target: Id, by_key: bool) -> bool {
	if ui.native_pick[0] == id {
		ui.native = {
			menu = id,
			pick = ui.native_pick[1],
		}
		return true
	}
	if target == 0 do return false
	point: Vec2
	if ui.right_target == target {
		point = ui.pointer.pos
	} else if by_key {
		point = rect_center(rect_of(ui, target))
	} else {
		return false
	}
	virtual.arena_free_all(&ui.native_arena)
	clear(&ui.native_items)
	ui.native = {
		menu    = id,
		request = true,
	}
	ui.native_req = {
		menu  = id,
		point = point,
	}
	return true
}

@(private)
menu_state :: proc(ui: ^Context, id: Id) -> ^Menu_State {
	st, _ := get_state(ui, sub_id(id, MENU_TAG), Menu_State)
	return st
}

@(private)
top_menu :: proc(ui: ^Context) -> ^Menu_State {
	if len(ui.menus) == 0 do return nil
	return ui.menus[len(ui.menus) - 1]
}

@(private)
menu_layer_begin :: proc(ui: ^Context, st: ^Menu_State, lid: Id, anchor: Anchor, root: bool, width: f32) {
	b := popover_box(ui, fit(width > 0 ? width : 180), 4, .Menu, "")
	b.gap = 0
	b.focusable = true
	b.focus = {border = ui.theme.border}
	extra: Node_Flags = {.No_Tab}
	if !st.by_key do extra += {.Autofocus}
	st.node = layer_begin(ui, lid, {anchor = anchor, dismissable = true, menu = root, autofocus = true, box = b, extra = extra})
	st.layer = lid
	roving_begin(ui, lid)
	append(&ui.menus, st)
}

@(private)
Menu_Exit :: enum u8 {
	None,
	Close,
	Left,
	Right,
}

@(private)
menu_layer_end :: proc(ui: ^Context, st: ^Menu_State) -> Menu_Exit {
	lid := st.layer
	if ui.focus == lid {
		first, last: Id
		for e in ui.focus_order {
			if e.group != lid do continue
			if first == 0 do first = e.id
			last = e.id
		}
		if key_pressed(ui, .Down) && first != 0 do set_focus(ui, first, true)
		else if key_pressed(ui, .Up) && last != 0 do set_focus(ui, last, true)
		else do menu_typeahead(ui, lid)
	}
	roving_end(ui, lid, {vertical = true, loop = true, typeahead = true, home_end = true})
	inside := ui.focus != 0 && node_in_subtree_open(ui, ui.focus, st.node)
	exit := Menu_Exit.None
	if key_pressed(ui, .Escape) do exit = .Close
	if inside {
		_ = key_pressed(ui, .Tab) || key_pressed(ui, .Tab, {.Shift})
		if key_pressed(ui, .Left) do exit = .Left
		else if key_pressed(ui, .Right) do exit = .Right
	}
	pop(&ui.menus)
	layer_end(ui)
	return exit
}

@(private)
menu_typeahead :: proc(ui: ^Context, lid: Id) {
	members := make([dynamic]Focus_Entry, 0, 16, ui.temp)
	for e in ui.focus_order do if e.group == lid do append(&members, e)
	if len(members) == 0 do return
	for &ev in ui.events {
		if ev.handled || ev.kind != .Text do continue
		ev.handled = true
		if t := typeahead_match(ui, members[:], len(members) - 1, ev.text); t >= 0 {
			set_focus(ui, members[t].id, true)
			return
		}
	}
}

@(private)
in_triangle :: proc(p, a, b, c: Vec2) -> bool {
	s :: proc(p1, p2, p3: Vec2) -> f32 {
		return (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
	}
	d1 := s(p, a, b)
	d2 := s(p, b, c)
	d3 := s(p, c, a)
	neg := d1 < 0 || d2 < 0 || d3 < 0
	pos := d1 > 0 || d2 > 0 || d3 > 0
	return !(neg && pos)
}

@(private)
in_safe_triangle :: proc(ui: ^Context, st: ^Menu_State) -> bool {
	if st.sub == 0 || ui.time - st.tri_t > 0.35 do return false
	r := rect_of(ui, sub_id(st.sub, 0x5b))
	if r.w == 0 do return false
	x := r.x >= st.tri_from.x ? r.x : r.x + r.w
	return in_triangle(ui.pointer.pos, st.tri_from, {x, r.y - 8}, {x, r.y + r.h + 8})
}

@(private)
menu_hover :: proc(ui: ^Context, st: ^Menu_State, id: Id, r: Result) -> bool {
	if !r.hovered {
		if st.pending == id do st.pending = 0
		return false
	}
	if !ui.pointer.moved && st.pending != id do return false
	if st.sub != 0 && st.sub != id && in_safe_triangle(ui, st) {
		st.pending = id
		wake(ui, st.tri_t + 0.36)
		return false
	}
	st.pending = 0
	if ui.focus != id do set_focus(ui, id, false)
	if st.sub != id do st.sub = 0
	return true
}

Menu_Item :: struct {
	shortcut: string,
	icon:     Icon,
	disabled: bool,
	danger:   bool,
	key:      u64,
	checked:  Maybe(bool),
}

@(private)
menu_item_node :: proc(ui: ^Context, id: Id, label: string, o: Menu_Item, r: Result, sub: bool, open: bool) -> i32 {
	t := &ui.theme
	hl := (r.focused && (ui.focus_visible || r.hovered)) || open
	b := Box {
		dir       = .Row,
		align     = .Center,
		gap       = 8,
		width     = grow(),
		height    = fixed(30),
		padding   = {8, 0, 8, 0},
		radius    = t.radius_sm,
		clickable = true,
		focusable = true,
		disabled  = o.disabled,
		role      = .Menu_Item,
		label     = label,
		cursor    = .Default,
		focus     = {border = {1, 1, 1, 0}},
		fill      = hl ? t.hover : {},
		key       = o.key,
	}
	if o.danger do b.text.color = t.danger
	i := enter_node(ui, id, b, {.Roving_Item})
	if sub {
		ui.nodes[i].a11y.states += {.Has_Popup}
		if open do ui.nodes[i].a11y.states += {.Expanded}
	}
	if c, ok := o.checked.?; ok {
		if c do ui.nodes[i].a11y.states += {.Checked}
		icon_child(ui, id, 1, c ? .Check : .None, 16)
	} else if o.icon != .None {
		icon_child(ui, id, 1, o.icon, 16)
	}
	ti := add_node(ui, sub_id(id, 2), .Text, {width = grow()})
	set_text(ui, ti, label)
	ui.nodes[ti].wrap = false
	if len(o.shortcut) > 0 {
		si := add_node(ui, sub_id(id, 3), .Text, {text = {color = t.muted_fg, size = t.small_size}})
		set_text(ui, si, o.shortcut)
		ui.nodes[si].wrap = false
		ui.nodes[i].a11y.shortcut = ui.nodes[si].text
	}
	if sub do icon_child(ui, id, 4, .Chevron_Right, 14, t.muted_fg)
	leave(ui)
	return i
}

menu_item :: proc(ui: ^Context, label: string, o: Menu_Item = {}, loc := #caller_location) -> bool {
	if ui.native.menu != 0 {
		id := make_id(ui, loc, o.key)
		c, has := o.checked.?
		native_add(ui, {kind = .Item, id = id, label = label, shortcut = o.shortcut, disabled = o.disabled, checked = has && c, danger = o.danger})
		return !o.disabled && ui.native.pick == id
	}
	st := top_menu(ui)
	assert(st != nil, "doui: menu_item outside a menu")
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	if !o.disabled do menu_hover(ui, st, id, r)
	menu_item_node(ui, id, label, o, r, false, false)
	if r.clicked && !o.disabled {
		ui.close_menus = true
		ui.dirty = true
		return true
	}
	return false
}

menu_check :: proc(ui: ^Context, label: string, value: ^bool, o: Menu_Item = {}, loc := #caller_location) -> bool {
	oo := o
	oo.checked = value^
	if menu_item(ui, label, oo, loc) {
		value^ = !value^
		return true
	}
	return false
}

menu_separator :: proc(ui: ^Context, loc := #caller_location) {
	id := make_id(ui, loc)
	if ui.native.menu != 0 {
		native_add(ui, {kind = .Separator})
		return
	}
	add_node(ui, id, .Box, {width = grow(), height = fixed(1), fill = ui.theme.border, role = .Separator})
	n := &ui.nodes[len(ui.nodes) - 1]
	n.box.padding = {}
	enter_node(ui, sub_id(id, 1), {height = fixed(4)})
	leave(ui)
}

menu_label :: proc(ui: ^Context, s: string, loc := #caller_location) {
	id := make_id(ui, loc)
	if ui.native.menu != 0 {
		native_add(ui, {kind = .Label, label = s})
		return
	}
	enter_node(ui, id, {padding = {8, 6, 8, 4}, text = {size = ui.theme.small_size, weight = .Medium, color = ui.theme.muted_fg}})
	i := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, i, s)
	leave(ui)
}

@(private)
submenu_end :: proc(ui: ^Context, label: string, o: Menu_Item, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	if ui.native.menu != 0 {
		native_add(ui, {kind = .Submenu_End})
		return
	}
	st := top_menu(ui)
	parent := ui.menus[len(ui.menus) - 2]
	exit := menu_layer_end(ui, st)
	tid := parent.sub
	switch exit {
	case .None:
	case .Close:
		ui.close_menus = true
		ui.dirty = true
	case .Left:
		parent.sub = 0
		layer_forget_restore(ui, st.layer)
		set_focus(ui, tid, true)
		ui.dirty = true
	case .Right:
		ui.menu_right = true
	}
}

@(require_results, deferred_in_out = submenu_end)
submenu :: proc(ui: ^Context, label: string, o: Menu_Item = {}, loc := #caller_location) -> bool {
	if ui.native.menu != 0 {
		id := make_id(ui, loc, o.key)
		native_add(ui, {kind = .Submenu, id = id, label = label, disabled = o.disabled})
		return true
	}
	parent := top_menu(ui)
	assert(parent != nil, "doui: submenu outside a menu")
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	st := menu_state(ui, id)
	if !o.disabled {
		if r.hovered {
			parent.tri_from = ui.pointer.pos
			parent.tri_t = ui.time
		}
		if menu_hover(ui, parent, id, r) && parent.sub != id {
			parent.sub = id
			st.by_key = false
			ui.dirty = true
		}
		if r.clicked && parent.sub != id {
			parent.sub = id
			st.by_key = r.by_key
			ui.dirty = true
		}
		if r.focused && key_pressed(ui, .Right) {
			parent.sub = id
			st.by_key = true
			ui.dirty = true
		}
	}
	open := parent.sub == id
	if open && layer_dismissed(ui, sub_id(id, 0x5b)) {
		parent.sub = 0
		open = false
	}
	menu_item_node(ui, id, label, o, r, true, open)
	if !open do return false
	menu_layer_begin(ui, st, sub_id(id, 0x5b), {to = id, side = .Right, align = .Start, offset = 2}, false, 0)
	ui.nodes[st.node].box.label = tclone(ui, label)
	ui.nodes[st.node].a11y.label = ui.nodes[st.node].box.label
	return true
}

@(private)
find_node_back :: proc(ui: ^Context, id: Id) -> i32 {
	for i := len(ui.nodes) - 1; i >= 0; i -= 1 {
		if ui.nodes[i].id == id do return i32(i)
	}
	return -1
}

@(private)
root_menu_end :: proc(ui: ^Context, st: ^Menu_State) {
	exit := menu_layer_end(ui, st)
	if exit == .Close || ui.close_menus {
		st.open = false
		st.sub = 0
		ui.dirty = true
	}
	ui.close_menus = false
	ui.menu_right = false
}

@(private)
menu_end :: proc(ui: ^Context, trigger: Result, o: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	root_menu_end(ui, top_menu(ui))
}

@(require_results, deferred_in_out = menu_end)
menu :: proc(ui: ^Context, trigger: Result, o: Menu = {}, loc := #caller_location) -> bool {
	id := make_id(ui, loc, o.key)
	st := menu_state(ui, id)
	lid := sub_id(id, 0x1a)
	if trigger.clicked {
		st.open = !st.open
		st.by_key = trigger.by_key
		st.sub = 0
		ui.dirty = true
	}
	if trigger.focused && !st.open && (key_pressed(ui, .Down) || key_pressed(ui, .Up)) {
		st.open = true
		st.by_key = true
		ui.dirty = true
	}
	if st.open && layer_dismissed(ui, lid) {
		st.open = false
		st.sub = 0
	}
	if k := find_node_back(ui, trigger.id); k >= 0 {
		ui.nodes[k].a11y.states += {.Has_Popup}
		if st.open do ui.nodes[k].a11y.states += {.Expanded}
	}
	if !st.open do return false
	menu_layer_begin(ui, st, lid, {to = trigger.id, side = o.side, align = o.align, offset = 4}, true, o.width)
	return true
}

menu_button :: proc(ui: ^Context, label: string, o: Button = {}, loc := #caller_location) -> Result {
	oo := o
	if oo.icon_right == .None && oo.size != .Icon do oo.icon_right = .Chevron_Down
	return button(ui, label, oo, loc)
}

@(private)
context_menu_end :: proc(ui: ^Context, o: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	if ui.native.menu != 0 {
		if ui.native.request do ui.native_req.items = ui.native_items[:]
		ui.native = {}
		return
	}
	root_menu_end(ui, top_menu(ui))
}

@(require_results, deferred_in_out = context_menu_end)
context_menu :: proc(ui: ^Context, o: Menu = {}, loc := #caller_location) -> bool {
	target := ui.last_id
	id := make_id(ui, loc, o.key)
	st := menu_state(ui, id)
	lid := sub_id(id, 0x1a)
	if ui.last_node >= 0 && int(ui.last_node) < len(ui.nodes) && ui.nodes[ui.last_node].id == target {
		ui.nodes[ui.last_node].flags += {.Context_Target, .Hit}
		ui.nodes[ui.last_node].a11y.states += {.Has_Menu}
	}
	by_key := target != 0 && ui.focus == target && (key_pressed(ui, .F10, {.Shift}) || key_pressed(ui, .Menu))
	by_key ||= target != 0 && ui.a11y_menu == target
	if ui.host.native_menus do return native_menu_begin(ui, id, target, by_key)
	if st.open && layer_dismissed(ui, lid) {
		st.open = false
		st.sub = 0
	}
	if target != 0 && ui.right_target == target {
		st.open = true
		st.by_key = false
		st.point = ui.pointer.pos
		st.sub = 0
		ui.dirty = true
	}
	if by_key {
		st.open = true
		st.by_key = true
		st.point = rect_center(rect_of(ui, target))
		ui.dirty = true
	}
	if !st.open do return false
	menu_layer_begin(ui, st, lid, {mode = .Point, rect = {st.point.x, st.point.y, 0, 0}, side = .Bottom, align = .Start, offset = 2}, true, o.width)
	return true
}

Menubar_State :: struct {
	open:     Id,
	by_key:   bool,
	triggers: [dynamic]Id,
	cur:      [dynamic]Id,
	move:     int,
	from:     Id,
	group:    Id,
}

@(private)
menubar_destroy :: proc(ui: ^Context, data: rawptr) {
	st := (^Menubar_State)(data)
	delete(st.triggers)
	delete(st.cur)
}

@(private)
menubar_end_proc :: proc(ui: ^Context, o: Box, loc: runtime.Source_Code_Location) {
	bar := ui.menubar
	roving_end(ui, bar.group, {horizontal = true, loop = true, home_end = true})
	if bar.move != 0 && len(bar.cur) > 0 {
		at := 0
		for t, k in bar.cur {
			if t == bar.from do at = k
		}
		nx := (at + bar.move + len(bar.cur)) % len(bar.cur)
		bar.open = bar.cur[nx]
		bar.by_key = true
		set_focus(ui, bar.open, true)
		ui.dirty = true
	}
	bar.move = 0
	clear(&bar.triggers)
	append(&bar.triggers, ..bar.cur[:])
	leave(ui)
	ui.menubar = nil
}

@(require_results, deferred_in = menubar_end_proc)
menubar :: proc(ui: ^Context, o: Box = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	bar, _ := get_state(ui, sub_id(id, 0xba2), Menubar_State, menubar_destroy)
	clear(&bar.cur)
	bar.group = id
	ui.menubar = bar
	b := o
	b.dir = .Row
	if b.gap == 0 do b.gap = 2
	if b.padding == {} do b.padding = all(4)
	if b.border.a == 0 do b.border = t.border
	if b.border_width == 0 do b.border_width = 1
	if b.radius == 0 do b.radius = t.radius
	b.role = .Menu_Bar
	b.align = .Center
	enter_node(ui, id, b)
	roving_begin(ui, id)
	return true
}

@(private)
menubar_menu_end :: proc(ui: ^Context, label: string, o: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok do return
	bar := ui.menubar
	st := top_menu(ui)
	exit := menu_layer_end(ui, st)
	tid := bar.open
	if exit == .Close || ui.close_menus {
		bar.open = 0
		ui.dirty = true
		if exit == .Close do set_focus(ui, tid, true)
	} else if exit == .Left {
		bar.move = -1
		bar.from = tid
		layer_forget_restore(ui, st.layer)
	} else if exit == .Right || ui.menu_right {
		bar.move = 1
		bar.from = tid
		layer_forget_restore(ui, st.layer)
	}
	ui.close_menus = false
	ui.menu_right = false
}

@(require_results, deferred_in_out = menubar_menu_end)
menubar_menu :: proc(ui: ^Context, label: string, o: Menu = {}, loc := #caller_location) -> bool {
	bar := ui.menubar
	assert(bar != nil, "doui: menubar_menu outside a menubar")
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	append(&bar.cur, id)
	r := interact(ui, id)
	if r.clicked {
		if bar.open == id do bar.open = 0
		else do bar.open = id
		bar.by_key = r.by_key
		ui.dirty = true
	}
	if r.hovered && ui.pointer.moved && bar.open != 0 && bar.open != id {
		bar.open = id
		bar.by_key = false
		set_focus(ui, id, false)
		ui.dirty = true
	}
	if r.focused && bar.open == 0 && key_pressed(ui, .Down) {
		bar.open = id
		bar.by_key = true
		ui.dirty = true
	}
	lid := sub_id(id, 0x1a)
	if bar.open == id && layer_dismissed(ui, lid) do bar.open = 0
	open := bar.open == id
	i := enter_node(
		ui,
		id,
		{
			padding = {10, 4, 10, 4},
			radius = t.radius_sm,
			clickable = true,
			focusable = true,
			role = .Menu_Item,
			fill = open ? t.hover : {},
			hover = {fill = t.hover},
			text = {weight = .Medium},
		},
		{.Roving_Item},
	)
	ui.nodes[i].a11y.states += {.Has_Popup}
	if open do ui.nodes[i].a11y.states += {.Expanded}
	ti := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, ti, label)
	ui.nodes[ti].wrap = false
	leave(ui)
	if !open do return false
	st := menu_state(ui, id)
	st.by_key = bar.by_key
	menu_layer_begin(ui, st, lid, {to = id, side = .Bottom, align = .Start, offset = 4}, true, o.width)
	return true
}
