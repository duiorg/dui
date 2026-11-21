package doui

import "core:strings"

Role :: enum u8 {
	None,
	Group,
	Button,
	Link,
	Checkbox,
	Switch,
	Radio,
	Radio_Group,
	Slider,
	Text_Field,
	Text_Area,
	Password_Field,
	Static_Text,
	Heading,
	Tab_List,
	Tab,
	Tab_Panel,
	Menu,
	Menu_Bar,
	Menu_Item,
	Listbox,
	Option,
	Combobox,
	Dialog,
	Tooltip,
	Scroll_Area,
	Separator,
	Toolbar,
	Image,
	Popover,
}

A11y_State :: enum u8 {
	Focused,
	Selected,
	Checked,
	Mixed,
	Expanded,
	Disabled,
	Has_Popup,
	Modal,
	Read_Only,
	Multiline,
	Focusable,
	Collapsed,
	Has_Menu,
}

A11y_States :: bit_set[A11y_State;u16]

A11y_Info :: struct {
	role:        Role,
	label:       string,
	value:       string,
	placeholder: string,
	states:      A11y_States,
	num:         f64,
	min:         f64,
	max:         f64,
	sel_start:   i32,
	sel_end:     i32,
	active:      Id,
	shortcut:    string,
}

A11y_Node :: struct {
	id:          Id,
	parent:      i32,
	role:        Role,
	label:       string,
	value:       string,
	placeholder: string,
	states:      A11y_States,
	num:         f64,
	min:         f64,
	max:         f64,
	sel_start:   i32,
	sel_end:     i32,
	active:      Id,
	rect:        Rect,
	shortcut:    string,
}

@(private)
labels_from_children :: proc(r: Role) -> bool {
	#partial switch r {
	case .Button, .Link, .Checkbox, .Switch, .Radio, .Tab, .Menu_Item, .Option, .Heading, .Tooltip:
		return true
	}
	return false
}

@(private)
collect_text :: proc(ui: ^Context, i: i32, b: ^strings.Builder) {
	n := &ui.nodes[i]
	if n.kind == .Text {
		if strings.builder_len(b^) > 0 do strings.write_byte(b, ' ')
		strings.write_string(b, n.text)
	}
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if .Layer in ui.nodes[c].flags do continue
		collect_text(ui, c, b)
	}
}

@(private)
a11y_walk :: proc(ui: ^Context, i: i32, parent: i32, hidden: bool) {
	n := &ui.nodes[i]
	me := parent
	hide := hidden
	if .Hidden_A11y in n.flags do return
	include := false
	role := n.a11y.role
	if n.kind == .Text && !hidden && role == .None && len(n.text) > 0 do role = .Static_Text
	if role != .None && !hidden do include = true
	if include {
		an := A11y_Node {
			id          = n.id,
			parent      = parent,
			role        = role,
			label       = n.a11y.label,
			value       = n.a11y.value,
			placeholder = n.a11y.placeholder,
			states      = n.a11y.states,
			num         = n.a11y.num,
			min         = n.a11y.min,
			max         = n.a11y.max,
			sel_start   = n.a11y.sel_start,
			sel_end     = n.a11y.sel_end,
			active      = n.a11y.active,
			rect        = rect_intersect(node_rect(n), n.clip_rect),
			shortcut    = n.a11y.shortcut,
		}
		if n.kind == .Text && role == .Static_Text do an.label = n.text
		if .Focusable in n.flags && .Disabled not_in n.flags do an.states += {.Focusable}
		if n.id == ui.focus do an.states += {.Focused}
		if labels_from_children(role) {
			if len(an.label) == 0 {
				b := strings.builder_make(ui.temp)
				collect_text(ui, i, &b)
				an.label = strings.to_string(b)
			}
			hide = true
		}
		me = i32(len(ui.a11y))
		append(&ui.a11y, an)
	}
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		a11y_walk(ui, c, me, hide)
	}
}

build_a11y :: proc(ui: ^Context) -> bool {
	clear(&ui.a11y)
	if len(ui.nodes) > 0 do a11y_walk(ui, 0, -1, false)
	h: u64 = 7
	for a in ui.a11y {
		h = mix(h, u64(a.id))
		h = mix(h, u64(a.parent) | u64(a.role) << 32 | u64(transmute(u16)a.states) << 40)
		h = mix(h, hash_string(a.label))
		h = mix(h, hash_string(a.value))
		h = mix(h, transmute(u64)a.num)
		h = mix(h, u64(a.sel_start) | u64(a.sel_end) << 32)
		h = mix(h, u64(transmute(u32)a.rect.x) | u64(transmute(u32)a.rect.y) << 32)
		h = mix(h, u64(transmute(u32)a.rect.w) | u64(transmute(u32)a.rect.h) << 32)
		h = mix(h, u64(a.active))
	}
	changed := h != ui.a11y_hash
	ui.a11y_hash = h
	return changed
}

announce :: proc(ui: ^Context, msg: string) {
	append(&ui.announce, tclone(ui, msg))
}

a11y_find :: proc(nodes: []A11y_Node, role: Role, label: string) -> (A11y_Node, bool) {
	for n in nodes {
		if n.role == role && n.label == label do return n, true
	}
	for n in nodes {
		if n.role == role && strings.has_prefix(n.label, label) do return n, true
	}
	return {}, false
}

a11y_dump :: proc(nodes: []A11y_Node, allocator := context.temp_allocator) -> string {
	b := strings.builder_make(allocator)
	depth := make([]int, len(nodes), allocator)
	for n, i in nodes {
		d := n.parent >= 0 ? depth[n.parent] + 1 : 0
		depth[i] = d
		for _ in 0 ..< d do strings.write_string(&b, "  ")
		strings.write_string(&b, role_name(n.role))
		if len(n.label) > 0 {
			strings.write_string(&b, " \"")
			strings.write_string(&b, n.label)
			strings.write_string(&b, "\"")
		}
		if len(n.value) > 0 {
			strings.write_string(&b, " value=\"")
			strings.write_string(&b, n.value)
			strings.write_string(&b, "\"")
		}
		for s in A11y_State {
			if s == .Focusable do continue
			if s in n.states {
				strings.write_byte(&b, ' ')
				strings.write_string(&b, state_name(s))
			}
		}
		strings.write_byte(&b, '\n')
	}
	return strings.to_string(b)
}

role_name :: proc(r: Role) -> string {
	switch r {
	case .None:
		return "none"
	case .Group:
		return "group"
	case .Button:
		return "button"
	case .Link:
		return "link"
	case .Checkbox:
		return "checkbox"
	case .Switch:
		return "switch"
	case .Radio:
		return "radio"
	case .Radio_Group:
		return "radiogroup"
	case .Slider:
		return "slider"
	case .Text_Field:
		return "textbox"
	case .Text_Area:
		return "textarea"
	case .Password_Field:
		return "password"
	case .Static_Text:
		return "text"
	case .Heading:
		return "heading"
	case .Tab_List:
		return "tablist"
	case .Tab:
		return "tab"
	case .Tab_Panel:
		return "tabpanel"
	case .Menu:
		return "menu"
	case .Menu_Bar:
		return "menubar"
	case .Menu_Item:
		return "menuitem"
	case .Listbox:
		return "listbox"
	case .Option:
		return "option"
	case .Combobox:
		return "combobox"
	case .Dialog:
		return "dialog"
	case .Tooltip:
		return "tooltip"
	case .Scroll_Area:
		return "scrollarea"
	case .Separator:
		return "separator"
	case .Toolbar:
		return "toolbar"
	case .Image:
		return "image"
	case .Popover:
		return "popover"
	}
	return "?"
}

state_name :: proc(s: A11y_State) -> string {
	switch s {
	case .Focused:
		return "focused"
	case .Selected:
		return "selected"
	case .Checked:
		return "checked"
	case .Mixed:
		return "mixed"
	case .Expanded:
		return "expanded"
	case .Disabled:
		return "disabled"
	case .Has_Popup:
		return "haspopup"
	case .Modal:
		return "modal"
	case .Read_Only:
		return "readonly"
	case .Multiline:
		return "multiline"
	case .Focusable:
		return "focusable"
	case .Collapsed:
		return "collapsed"
	case .Has_Menu:
		return "hasmenu"
	}
	return "?"
}
