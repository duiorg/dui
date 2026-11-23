package doui

import "base:runtime"
import "core:strings"

Menu_State :: struct {
	open:          bool,
	by_key:        bool,
	sub:           Id,
	pending:       Id,
	triangle_from: Vec2,
	triangle_time: f64,
	layer:         Id,
	node:          i32,
	point:         Vec2,
}

Menu :: struct {
	side:     Side,
	align:    Align,
	width:    f32,
	key:      u64,
	disabled: bool,
}

MENU_TAG :: 0x3e9
MENU_LAYER_TAG :: 0x1a
SUBMENU_LAYER_TAG :: 0x5b
SAFE_TRIANGLE_TIME :: 0.35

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
native_add :: proc(ui: ^Context, item: Native_Item) {
	if !ui.native.request {
		return
	}

	allocator := arena_allocator(&ui.native_arena)
	stored := item
	stored.label = strings.clone(item.label, allocator)
	stored.shortcut = strings.clone(item.shortcut, allocator)
	append(&ui.native_items, stored)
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

	if target == 0 {
		return false
	}

	point: Vec2
	if ui.right_target == target {
		point = ui.pointer.pos
	} else if by_key {
		point = rect_center(rect_of(ui, target))
	} else {
		return false
	}

	arena_free_all(&ui.native_arena)
	clear(&ui.native_items)
	ui.native = {
		menu    = id,
		request = true,
	}
	ui.native_request = {
		menu  = id,
		point = point,
	}
	return true
}

@(private)
menu_state :: proc(ui: ^Context, id: Id) -> ^Menu_State {
	menu_state, _ := get_state(ui, sub_id(id, MENU_TAG), Menu_State)
	return menu_state
}

@(private)
top_menu :: proc(ui: ^Context) -> ^Menu_State {
	if len(ui.menus) == 0 {
		return nil
	}
	return ui.menus[len(ui.menus) - 1]
}

@(private)
menu_layer_begin :: proc(ui: ^Context, menu_state: ^Menu_State, layer_id: Id, anchor: Anchor, root: bool, width: f32) {
	menu_width: f32 = 180
	if width > 0 {
		menu_width = width
	}

	menu_box := popover_box(ui, fit(menu_width), 4, .Menu, "")
	menu_box.gap = 0
	menu_box.focusable = true
	menu_box.focus = {
		border = ui.theme.border,
	}

	extra: Node_Flags = {.No_Tab}
	if !menu_state.by_key {
		extra += {.Autofocus}
	}

	layer_options := Layer_Options {
		anchor      = anchor,
		dismissable = true,
		menu        = root,
		autofocus   = true,
		box         = menu_box,
		extra       = extra,
		enter       = true,
	}
	menu_state.node = layer_begin(ui, layer_id, layer_options)
	menu_state.layer = layer_id

	roving_begin(ui, layer_id)
	append(&ui.menus, menu_state)
}

@(private)
Menu_Exit :: enum u8 {
	None,
	Close,
	Left,
	Right,
}

@(private)
menu_layer_end :: proc(ui: ^Context, menu_state: ^Menu_State) -> Menu_Exit {
	layer_id := menu_state.layer

	if ui.focus == layer_id {
		first, last: Id
		for entry in ui.focus_order {
			if entry.group != layer_id {
				continue
			}
			if first == 0 {
				first = entry.id
			}
			last = entry.id
		}

		if key_pressed(ui, .Down) && first != 0 {
			set_focus(ui, first, true)
		} else if key_pressed(ui, .Up) && last != 0 {
			set_focus(ui, last, true)
		} else {
			menu_typeahead(ui, layer_id)
		}
	}

	roving_end(ui, layer_id, {vertical = true, loop = true, typeahead = true, home_end = true})
	inside := ui.focus != 0 && node_in_subtree_open(ui, ui.focus, menu_state.node)

	exit := Menu_Exit.None
	if key_pressed(ui, .Escape) {
		exit = .Close
	}

	if inside {
		_ = key_pressed(ui, .Tab) || key_pressed(ui, .Tab, {.Shift})
		if key_pressed(ui, .Left) {
			exit = .Left
		} else if key_pressed(ui, .Right) {
			exit = .Right
		}
	}

	pop(&ui.menus)
	layer_end(ui)
	return exit
}

@(private)
menu_typeahead :: proc(ui: ^Context, layer_id: Id) {
	members := make([dynamic]Focus_Entry, 0, 16, ui.temp)
	for entry in ui.focus_order {
		if entry.group == layer_id {
			append(&members, entry)
		}
	}

	if len(members) == 0 {
		return
	}

	for &event in ui.events {
		if event.handled || event.kind != .Text {
			continue
		}

		event.handled = true
		match := typeahead_match(ui, members[:], len(members) - 1, event.text)
		if match >= 0 {
			set_focus(ui, members[match].id, true)
			return
		}
	}
}

@(private)
in_triangle :: proc(p, a, b, c: Vec2) -> bool {
	side :: proc(p1, p2, p3: Vec2) -> f32 {
		return (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
	}

	d1 := side(p, a, b)
	d2 := side(p, b, c)
	d3 := side(p, c, a)
	has_negative := d1 < 0 || d2 < 0 || d3 < 0
	has_positive := d1 > 0 || d2 > 0 || d3 > 0
	return !(has_negative && has_positive)
}

@(private)
in_safe_triangle :: proc(ui: ^Context, menu_state: ^Menu_State) -> bool {
	if menu_state.sub == 0 || ui.time - menu_state.triangle_time > SAFE_TRIANGLE_TIME {
		return false
	}

	submenu_rect := rect_of(ui, sub_id(menu_state.sub, SUBMENU_LAYER_TAG))
	if submenu_rect.w == 0 {
		return false
	}

	edge_x := submenu_rect.x + submenu_rect.w
	if submenu_rect.x >= menu_state.triangle_from.x {
		edge_x = submenu_rect.x
	}

	top := Vec2{edge_x, submenu_rect.y - 8}
	bottom := Vec2{edge_x, submenu_rect.y + submenu_rect.h + 8}
	return in_triangle(ui.pointer.pos, menu_state.triangle_from, top, bottom)
}

@(private)
menu_hover :: proc(ui: ^Context, menu_state: ^Menu_State, id: Id, result: Result) -> bool {
	if !result.hovered {
		if menu_state.pending == id {
			menu_state.pending = 0
		}
		return false
	}

	if !ui.pointer.moved && menu_state.pending != id {
		return false
	}

	other_sub_open := menu_state.sub != 0 && menu_state.sub != id
	if other_sub_open && in_safe_triangle(ui, menu_state) {
		menu_state.pending = id
		wake(ui, menu_state.triangle_time + 0.36)
		return false
	}

	menu_state.pending = 0
	if ui.focus != id {
		set_focus(ui, id, false)
	}
	if menu_state.sub != id {
		menu_state.sub = 0
	}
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
menu_item_node :: proc(
	ui: ^Context,
	id: Id,
	label: string,
	options: Menu_Item,
	result: Result,
	sub: bool,
	open: bool,
) -> i32 {
	theme := &ui.theme

	highlighted := (result.focused && (ui.focus_visible || result.hovered)) || open
	fill: Color
	if highlighted {
		fill = theme.hover
	}

	item_box := Box {
		dir = .Row,
		align = .Center,
		gap = 8,
		width = grow(),
		height = fixed(30),
		padding = {8, 0, 8, 0},
		radius = theme.radius_sm,
		clickable = true,
		focusable = true,
		disabled = options.disabled,
		role = .Menu_Item,
		label = label,
		cursor = .Default,
		focus = {border = {1, 1, 1, 0}},
		fill = fill,
		key = options.key,
	}
	if options.danger {
		item_box.text.color = theme.danger
	}

	item_idx := enter_node(ui, id, item_box, {.Roving_Item})
	if sub {
		ui.nodes[item_idx].a11y.states += {.Has_Popup}
		if open {
			ui.nodes[item_idx].a11y.states += {.Expanded}
		}
	}

	if checked, ok := options.checked.?; ok {
		if checked {
			ui.nodes[item_idx].a11y.states += {.Checked}
		}

		check_icon := Icon.None
		if checked {
			check_icon = .Check
		}
		icon_child(ui, id, 1, check_icon, 16)
	} else if options.icon != .None {
		icon_child(ui, id, 1, options.icon, 16)
	}

	label_idx := add_node(ui, sub_id(id, 2), .Text, {width = grow()})
	set_text(ui, label_idx, label)
	ui.nodes[label_idx].wrap = false

	if len(options.shortcut) > 0 {
		shortcut_box := Box {
			text = {color = theme.muted_fg, size = theme.small_size},
		}
		shortcut_idx := add_node(ui, sub_id(id, 3), .Text, shortcut_box)
		set_text(ui, shortcut_idx, options.shortcut)
		ui.nodes[shortcut_idx].wrap = false
		ui.nodes[item_idx].a11y.shortcut = ui.nodes[shortcut_idx].text
	}

	if sub {
		icon_child(ui, id, 4, .Chevron_Right, 14, theme.muted_fg)
	}

	leave(ui)
	return item_idx
}

menu_item :: proc(ui: ^Context, label: string, options: Menu_Item = {}, loc := #caller_location) -> bool {
	if ui.native.menu != 0 {
		id := make_id(ui, loc, options.key)
		checked, has_checked := options.checked.?
		native_item := Native_Item {
			kind     = .Item,
			id       = id,
			label    = label,
			shortcut = options.shortcut,
			disabled = options.disabled,
			checked  = has_checked && checked,
			danger   = options.danger,
		}
		native_add(ui, native_item)
		return !options.disabled && ui.native.pick == id
	}

	menu_state := top_menu(ui)
	assert(menu_state != nil, "doui: menu_item outside a menu")

	id := make_id(ui, loc, options.key)
	result := interact(ui, id)
	if !options.disabled {
		menu_hover(ui, menu_state, id, result)
	}
	menu_item_node(ui, id, label, options, result, false, false)

	if result.clicked && !options.disabled {
		ui.close_menus = true
		ui.dirty = true
		return true
	}
	return false
}

menu_check :: proc(
	ui: ^Context,
	label: string,
	value: ^bool,
	options: Menu_Item = {},
	loc := #caller_location,
) -> bool {
	check_options := options
	check_options.checked = value^
	if menu_item(ui, label, check_options, loc) {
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

	separator_box := Box {
		width  = grow(),
		height = fixed(1),
		fill   = ui.theme.border,
		role   = .Separator,
	}
	add_node(ui, id, .Box, separator_box)

	separator := &ui.nodes[len(ui.nodes) - 1]
	separator.box.padding = {}

	enter_node(ui, sub_id(id, 1), {height = fixed(4)})
	leave(ui)
}

menu_label :: proc(ui: ^Context, label: string, loc := #caller_location) {
	id := make_id(ui, loc)
	if ui.native.menu != 0 {
		native_add(ui, {kind = .Label, label = label})
		return
	}

	label_box := Box {
		padding = {8, 6, 8, 4},
		text = {size = ui.theme.small_size, weight = .Medium, color = ui.theme.muted_fg},
	}
	enter_node(ui, id, label_box)
	text_idx := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, text_idx, label)
	leave(ui)
}

@(private)
submenu_end :: proc(ui: ^Context, label: string, options: Menu_Item, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok {
		return
	}

	if ui.native.menu != 0 {
		native_add(ui, {kind = .Submenu_End})
		return
	}

	sub_menu := top_menu(ui)
	parent_menu := ui.menus[len(ui.menus) - 2]
	exit := menu_layer_end(ui, sub_menu)
	trigger_id := parent_menu.sub

	switch exit {
	case .None:
	case .Close:
		ui.close_menus = true
		ui.dirty = true
	case .Left:
		parent_menu.sub = 0
		layer_forget_restore(ui, sub_menu.layer)
		set_focus(ui, trigger_id, true)
		ui.dirty = true
	case .Right:
		ui.menu_right = true
	}
}

@(require_results, deferred_in_out = submenu_end)
submenu :: proc(ui: ^Context, label: string, options: Menu_Item = {}, loc := #caller_location) -> bool {
	if ui.native.menu != 0 {
		id := make_id(ui, loc, options.key)
		native_add(ui, {kind = .Submenu, id = id, label = label, disabled = options.disabled})
		return true
	}

	parent_menu := top_menu(ui)
	assert(parent_menu != nil, "doui: submenu outside a menu")

	id := make_id(ui, loc, options.key)
	result := interact(ui, id)
	sub_menu := menu_state(ui, id)

	if !options.disabled {
		if result.hovered {
			parent_menu.triangle_from = ui.pointer.pos
			parent_menu.triangle_time = ui.time
		}

		if menu_hover(ui, parent_menu, id, result) && parent_menu.sub != id {
			parent_menu.sub = id
			sub_menu.by_key = false
			ui.dirty = true
		}

		if result.clicked && parent_menu.sub != id {
			parent_menu.sub = id
			sub_menu.by_key = result.by_key
			ui.dirty = true
		}

		if result.focused && key_pressed(ui, .Right) {
			parent_menu.sub = id
			sub_menu.by_key = true
			ui.dirty = true
		}
	}

	layer_id := sub_id(id, SUBMENU_LAYER_TAG)
	open := parent_menu.sub == id
	if open && layer_dismissed(ui, layer_id) {
		parent_menu.sub = 0
		open = false
	}

	menu_item_node(ui, id, label, options, result, true, open)
	if !open {
		return false
	}

	anchor := Anchor {
		to     = id,
		side   = .Right,
		align  = .Start,
		offset = 2,
	}
	menu_layer_begin(ui, sub_menu, layer_id, anchor, false, 0)

	menu_node := &ui.nodes[sub_menu.node]
	menu_node.box.label = tclone(ui, label)
	menu_node.a11y.label = menu_node.box.label
	return true
}

@(private)
find_node_back :: proc(ui: ^Context, id: Id) -> i32 {
	for node_idx := len(ui.nodes) - 1; node_idx >= 0; node_idx -= 1 {
		if ui.nodes[node_idx].id == id {
			return i32(node_idx)
		}
	}
	return -1
}

@(private)
root_menu_end :: proc(ui: ^Context, menu_state: ^Menu_State) {
	exit := menu_layer_end(ui, menu_state)
	if exit == .Close || ui.close_menus {
		menu_state.open = false
		menu_state.sub = 0
		ui.dirty = true
	}

	ui.close_menus = false
	ui.menu_right = false
}

@(private)
menu_end :: proc(ui: ^Context, trigger: Result, options: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok {
		return
	}
	root_menu_end(ui, top_menu(ui))
}

@(require_results, deferred_in_out = menu_end)
menu :: proc(ui: ^Context, trigger: Result, options: Menu = {}, loc := #caller_location) -> bool {
	id := make_id(ui, loc, options.key)
	menu_state := menu_state(ui, id)
	layer_id := sub_id(id, MENU_LAYER_TAG)

	if trigger.clicked {
		menu_state.open = !menu_state.open
		menu_state.by_key = trigger.by_key
		menu_state.sub = 0
		ui.dirty = true
	}

	if trigger.focused && !menu_state.open && (key_pressed(ui, .Down) || key_pressed(ui, .Up)) {
		menu_state.open = true
		menu_state.by_key = true
		ui.dirty = true
	}

	if menu_state.open && layer_dismissed(ui, layer_id) {
		menu_state.open = false
		menu_state.sub = 0
	}

	if trigger_idx := find_node_back(ui, trigger.id); trigger_idx >= 0 {
		ui.nodes[trigger_idx].a11y.states += {.Has_Popup}
		if menu_state.open {
			ui.nodes[trigger_idx].a11y.states += {.Expanded}
		}
	}

	if !menu_state.open {
		return false
	}

	anchor := Anchor {
		to     = trigger.id,
		side   = options.side,
		align  = options.align,
		offset = 4,
	}
	menu_layer_begin(ui, menu_state, layer_id, anchor, true, options.width)
	return true
}

menu_button :: proc(ui: ^Context, label: string, options: Button = {}, loc := #caller_location) -> Result {
	button_options := options
	if button_options.icon_right == .None && button_options.size != .Icon {
		button_options.icon_right = .Chevron_Down
	}
	return button(ui, label, button_options, loc)
}

@(private)
context_menu_end :: proc(ui: ^Context, options: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok {
		return
	}

	if ui.native.menu != 0 {
		if ui.native.request {
			ui.native_request.items = ui.native_items[:]
		}
		ui.native = {}
		return
	}

	root_menu_end(ui, top_menu(ui))
}

@(require_results, deferred_in_out = context_menu_end)
context_menu :: proc(ui: ^Context, options: Menu = {}, loc := #caller_location) -> bool {
	target := ui.last_id
	id := make_id(ui, loc, options.key)
	menu_state := menu_state(ui, id)
	layer_id := sub_id(id, MENU_LAYER_TAG)

	last_node_valid := ui.last_node >= 0 && int(ui.last_node) < len(ui.nodes)
	if last_node_valid && ui.nodes[ui.last_node].id == target {
		ui.nodes[ui.last_node].flags += {.Context_Target, .Hit}
		if !options.disabled {
			ui.nodes[ui.last_node].a11y.states += {.Has_Menu}
		}
	}

	if options.disabled {
		menu_state.open = false
		return false
	}

	by_key := target != 0 && ui.focus == target && (key_pressed(ui, .F10, {.Shift}) || key_pressed(ui, .Menu))
	by_a11y := target != 0 && ui.a11y_menu == target
	by_key = by_key || by_a11y

	if ui.host.native_menus {
		return native_menu_begin(ui, id, target, by_key)
	}

	if menu_state.open && layer_dismissed(ui, layer_id) {
		menu_state.open = false
		menu_state.sub = 0
	}

	if target != 0 && ui.right_target == target {
		menu_state.open = true
		menu_state.by_key = false
		menu_state.point = ui.pointer.pos
		menu_state.sub = 0
		ui.dirty = true
	}

	if by_key {
		menu_state.open = true
		menu_state.by_key = true
		menu_state.point = rect_center(rect_of(ui, target))
		ui.dirty = true
	}

	if !menu_state.open {
		return false
	}

	anchor := Anchor {
		mode   = .Point,
		rect   = {menu_state.point.x, menu_state.point.y, 0, 0},
		side   = .Bottom,
		align  = .Start,
		offset = 2,
	}
	menu_layer_begin(ui, menu_state, layer_id, anchor, true, options.width)
	return true
}

Menubar_State :: struct {
	open:     Id,
	by_key:   bool,
	triggers: [dynamic]Id,
	current:  [dynamic]Id,
	move:     int,
	from:     Id,
	group:    Id,
}

@(private)
menubar_destroy :: proc(ui: ^Context, data: rawptr) {
	menubar_state := (^Menubar_State)(data)
	delete(menubar_state.triggers)
	delete(menubar_state.current)
}

@(private)
menubar_end_proc :: proc(ui: ^Context, box: Box, loc: runtime.Source_Code_Location) {
	bar := ui.menubar
	roving_end(ui, bar.group, {horizontal = true, loop = true, home_end = true})

	if bar.move != 0 && len(bar.current) > 0 {
		from_idx := 0
		for trigger, trigger_idx in bar.current {
			if trigger == bar.from {
				from_idx = trigger_idx
			}
		}

		next_idx := (from_idx + bar.move + len(bar.current)) % len(bar.current)
		bar.open = bar.current[next_idx]
		bar.by_key = true
		set_focus(ui, bar.open, true)
		ui.dirty = true
	}

	bar.move = 0
	clear(&bar.triggers)
	append(&bar.triggers, ..bar.current[:])

	leave(ui)
	ui.menubar = nil
}

@(require_results, deferred_in = menubar_end_proc)
menubar :: proc(ui: ^Context, box: Box = {}, loc := #caller_location) -> bool {
	theme := &ui.theme
	id := make_id(ui, loc, box.key)
	bar, _ := get_state(ui, sub_id(id, 0xba2), Menubar_State, menubar_destroy)
	clear(&bar.current)
	bar.group = id
	ui.menubar = bar

	bar_box := box
	bar_box.dir = .Row
	if bar_box.gap == 0 {
		bar_box.gap = 2
	}
	if bar_box.padding == {} {
		bar_box.padding = all(4)
	}
	if bar_box.border.a == 0 {
		bar_box.border = theme.border
	}
	if bar_box.border_width == 0 {
		bar_box.border_width = 1
	}
	if bar_box.radius == 0 {
		bar_box.radius = theme.radius
	}
	bar_box.role = .Menu_Bar
	bar_box.align = .Center

	enter_node(ui, id, bar_box)
	roving_begin(ui, id)
	return true
}

@(private)
menubar_menu_end :: proc(ui: ^Context, label: string, options: Menu, loc: runtime.Source_Code_Location, ok: bool) {
	if !ok {
		return
	}

	bar := ui.menubar
	menu_state := top_menu(ui)
	exit := menu_layer_end(ui, menu_state)
	trigger_id := bar.open

	if exit == .Close || ui.close_menus {
		bar.open = 0
		ui.dirty = true
		if exit == .Close {
			set_focus(ui, trigger_id, true)
		}
	} else if exit == .Left {
		bar.move = -1
		bar.from = trigger_id
		layer_forget_restore(ui, menu_state.layer)
	} else if exit == .Right || ui.menu_right {
		bar.move = 1
		bar.from = trigger_id
		layer_forget_restore(ui, menu_state.layer)
	}

	ui.close_menus = false
	ui.menu_right = false
}

@(require_results, deferred_in_out = menubar_menu_end)
menubar_menu :: proc(ui: ^Context, label: string, options: Menu = {}, loc := #caller_location) -> bool {
	bar := ui.menubar
	assert(bar != nil, "doui: menubar_menu outside a menubar")

	theme := &ui.theme
	id := make_id(ui, loc, options.key)
	append(&bar.current, id)

	result := interact(ui, id)
	if result.clicked {
		if bar.open == id {
			bar.open = 0
		} else {
			bar.open = id
		}
		bar.by_key = result.by_key
		ui.dirty = true
	}

	if result.hovered && ui.pointer.moved && bar.open != 0 && bar.open != id {
		bar.open = id
		bar.by_key = false
		set_focus(ui, id, false)
		ui.dirty = true
	}

	if result.focused && bar.open == 0 && key_pressed(ui, .Down) {
		bar.open = id
		bar.by_key = true
		ui.dirty = true
	}

	layer_id := sub_id(id, MENU_LAYER_TAG)
	if bar.open == id && layer_dismissed(ui, layer_id) {
		bar.open = 0
	}
	open := bar.open == id

	fill: Color
	if open {
		fill = theme.hover
	}

	trigger_idx := enter_node(
		ui,
		id,
		{
			padding = {10, 4, 10, 4},
			radius = theme.radius_sm,
			clickable = true,
			focusable = true,
			role = .Menu_Item,
			fill = fill,
			hover = {fill = theme.hover},
			text = {weight = .Medium},
		},
		{.Roving_Item},
	)
	ui.nodes[trigger_idx].a11y.states += {.Has_Popup}
	if open {
		ui.nodes[trigger_idx].a11y.states += {.Expanded}
	}

	label_idx := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, label_idx, label)
	ui.nodes[label_idx].wrap = false
	leave(ui)

	if !open {
		return false
	}

	menu_state := menu_state(ui, id)
	menu_state.by_key = bar.by_key

	anchor := Anchor {
		to     = id,
		side   = .Bottom,
		align  = .Start,
		offset = 4,
	}
	menu_layer_begin(ui, menu_state, layer_id, anchor, true, options.width)
	return true
}
