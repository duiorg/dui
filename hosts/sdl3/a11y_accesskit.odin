#+build darwin
package doui_sdl3

import doui "../../doui"
import ak "accesskit"
import "base:runtime"
import "core:fmt"
import "core:strings"
import "core:unicode/utf8"
import sdl "vendor:sdl3"

@(private = "file")
ROOT :: ak.Node_Id(0xd0e1_0000_0000_0001)

@(private = "file")
LIVE :: ak.Node_Id(0xd0e1_0000_0000_0002)

@(private = "file")
Adapter :: struct {
	h:        ^Host,
	ctx:      runtime.Context,
	mac:      ^ak.Macos_Subclassing_Adapter,
	ids:      map[ak.Node_Id]doui.Id,
	live:     string,
	live_off: bool,
}

@(private = "file")
mix :: proc(a, b: u64) -> u64 {
	x := a ~ (b + 0x9e3779b97f4a7c15 + (a << 6) + (a >> 2))
	return x * 0xff51afd7ed558ccd
}

@(private = "file")
ak_role :: proc(r: doui.Role) -> ak.Role {
	switch r {
	case .None, .Group, .Popover, .Scroll_Area:
		return .Group
	case .Button:
		return .Button
	case .Link:
		return .Link
	case .Checkbox:
		return .Check_Box
	case .Switch:
		return .Switch
	case .Radio:
		return .Radio_Button
	case .Radio_Group:
		return .Radio_Group
	case .Slider:
		return .Slider
	case .Text_Field:
		return .Text_Input
	case .Text_Area:
		return .Multiline_Text_Input
	case .Password_Field:
		return .Password_Input
	case .Static_Text:
		return .Label
	case .Heading:
		return .Heading
	case .Tab_List:
		return .Tab_List
	case .Tab:
		return .Tab
	case .Tab_Panel:
		return .Tab_Panel
	case .Menu:
		return .Menu
	case .Menu_Bar:
		return .Menu_Bar
	case .Menu_Item:
		return .Menu_Item
	case .Listbox:
		return .List_Box
	case .Option:
		return .List_Box_Option
	case .Combobox:
		return .Combo_Box
	case .Dialog:
		return .Dialog
	case .Tooltip:
		return .Tooltip
	case .Separator:
		return .Splitter
	case .Toolbar:
		return .Toolbar
	case .Image:
		return .Image
	}
	return .Unknown
}

@(private = "file")
is_text :: proc(r: doui.Role) -> bool {
	return r == .Text_Field || r == .Text_Area || r == .Combobox
}

@(private = "file")
clickable :: proc(r: doui.Role) -> bool {
	#partial switch r {
	case .Button, .Link, .Checkbox, .Switch, .Radio, .Tab, .Menu_Item, .Option, .Combobox, .Text_Field, .Text_Area, .Password_Field:
		return true
	}
	return false
}

@(private = "file")
ak_rect :: proc(r: doui.Rect) -> ak.Rect {
	return {f64(r.x), f64(r.y), f64(r.x + r.w), f64(r.y + r.h)}
}

@(private = "file")
Run :: struct {
	id:    ak.Node_Id,
	start: int,
	text:  string,
}

@(private = "file")
text_runs :: proc(key: ak.Node_Id, value: string) -> []Run {
	runs := make([dynamic]Run, 0, 4, context.temp_allocator)
	start := 0
	for i := 0; i < len(value); i += 1 {
		if value[i] != '\n' do continue
		append(&runs, Run{ak.Node_Id(mix(u64(key), u64(len(runs) + 1))), start, value[start:i + 1]})
		start = i + 1
	}
	append(&runs, Run{ak.Node_Id(mix(u64(key), u64(len(runs) + 1))), start, value[start:]})
	return runs[:]
}

@(private = "file")
text_pos :: proc(runs: []Run, byte_off: int) -> ak.Text_Position {
	for r, i in runs {
		end := r.start + len(r.text)
		if byte_off < end || i == len(runs) - 1 {
			off := clamp(byte_off - r.start, 0, len(r.text))
			return {r.id, uint(utf8.rune_count(r.text[:off]))}
		}
	}
	return {}
}

@(private = "file")
build_run :: proc(r: Run, bounds: doui.Rect) -> ^ak.Node {
	n := ak.node_new(.Text_Run)
	ak.set_value(n, r.text)
	lens := make([dynamic]u8, 0, len(r.text), context.temp_allocator)
	for i := 0; i < len(r.text); {
		_, size := utf8.decode_rune(r.text[i:])
		append(&lens, u8(size))
		i += size
	}
	ak.node_set_character_lengths(n, len(lens), raw_data(lens))
	if bounds.w > 0 && bounds.h > 0 do ak.node_set_bounds(n, ak_rect(bounds))
	return n
}

@(private = "file")
build_node :: proc(a: ^Adapter, upd: ^ak.Tree_Update, nodes: []doui.A11y_Node, keys: []ak.Node_Id, kids: [][dynamic]ak.Node_Id, i: int) {
	src := &nodes[i]
	key := keys[i]
	r := src.role
	n := ak.node_new(ak_role(r))
	if r == .Static_Text {
		ak.set_value(n, src.label)
	} else {
		ak.set_label(n, src.label)
	}
	ak.set_placeholder(n, src.placeholder)
	ak.set_keyboard_shortcut(n, src.shortcut)
	if src.rect.w > 0 && src.rect.h > 0 do ak.node_set_bounds(n, ak_rect(src.rect))
	st := src.states
	disabled := .Disabled in st
	if disabled do ak.node_set_disabled(n)
	if .Read_Only in st do ak.node_set_read_only(n)
	if .Modal in st do ak.node_set_modal(n)
	if .Focusable in st do ak.node_add_action(n, .Focus)
	if clickable(r) && !disabled do ak.node_add_action(n, .Click)
	#partial switch r {
	case .Checkbox, .Switch, .Radio:
		t: ak.Toggled = .False
		if .Checked in st do t = .True
		if .Mixed in st do t = .Mixed
		ak.node_set_toggled(n, t)
	case .Tab, .Option:
		ak.node_set_selected(n, .Selected in st || .Checked in st)
	case .Slider:
		ak.node_set_numeric_value(n, src.num)
		ak.node_set_min_numeric_value(n, src.min)
		ak.node_set_max_numeric_value(n, src.max)
		if !disabled {
			ak.node_add_action(n, .Increment)
			ak.node_add_action(n, .Decrement)
			ak.node_add_action(n, .Set_Value)
		}
	}
	if .Has_Popup in st {
		ak.node_set_has_popup(n, r == .Combobox ? .Listbox : .Menu)
		if r == .Combobox && !disabled do ak.node_add_action(n, .Show_Context_Menu)
	}
	if .Has_Menu in st && !disabled do ak.node_add_action(n, .Show_Context_Menu)
	if .Expanded in st || .Collapsed in st || .Has_Popup in st {
		ak.node_set_expanded(n, .Expanded in st)
	}
	if src.active != 0 {
		for m, j in nodes {
			if m.id == src.active {
				ak.node_set_active_descendant(n, keys[j])
				break
			}
		}
	}
	if is_text(r) {
		ak.set_value(n, src.value)
		if !disabled && .Read_Only not_in st do ak.node_add_action(n, .Set_Value)
		runs := text_runs(key, src.value)
		for run in runs {
			append(&kids[i], run.id)
			ak.tree_update_push_node(upd, run.id, build_run(run, src.rect))
		}
		lo, hi := int(src.sel_start), int(src.sel_end)
		ak.node_set_text_selection(n, {text_pos(runs, lo), text_pos(runs, hi)})
	}
	if len(kids[i]) > 0 do ak.node_set_children(n, len(kids[i]), raw_data(kids[i]))
	ak.tree_update_push_node(upd, key, n)
}

@(private = "file")
build_tree :: proc(a: ^Adapter) -> ^ak.Tree_Update {
	nodes: []doui.A11y_Node
	if a.h.out != nil do nodes = a.h.out.a11y
	keys := make([]ak.Node_Id, len(nodes), context.temp_allocator)
	kids := make([][dynamic]ak.Node_Id, len(nodes), context.temp_allocator)
	roots := make([dynamic]ak.Node_Id, 0, 8, context.temp_allocator)
	seen := make(map[ak.Node_Id]bool, len(nodes), context.temp_allocator)
	clear(&a.ids)
	focus := ROOT
	for &n, i in nodes {
		key := ak.Node_Id(n.id)
		if key == 0 || key == ROOT || key == LIVE || key in seen {
			pk: u64 = n.parent >= 0 ? u64(keys[n.parent]) : 1
			key = ak.Node_Id(mix(mix(pk, u64(n.role)), u64(i)))
		}
		keys[i] = key
		seen[key] = true
		a.ids[key] = n.id
		kids[i] = make([dynamic]ak.Node_Id, 0, 0, context.temp_allocator)
		if n.parent >= 0 {
			append(&kids[n.parent], key)
		} else {
			append(&roots, key)
		}
		if .Focused in n.states do focus = key
	}
	append(&roots, LIVE)
	upd := ak.tree_update_with_capacity_and_focus(uint(len(nodes) + 2), focus)
	info := ak.tree_info_new(ROOT)
	name := "doui"
	ak.tree_info_set_toolkit_name_with_length(info, raw_data(name), len(name))
	ak.tree_update_set_tree_info(upd, info)
	root := ak.node_new(.Window)
	ak.node_set_transform(root, ak.affine_scale(f64(sdl.GetWindowDisplayScale(a.h.window))))
	ak.node_set_children(root, len(roots), raw_data(roots))
	ak.tree_update_push_node(upd, ROOT, root)
	live := ak.node_new(.Label)
	ak.node_set_live(live, .Polite)
	ak.set_value(live, a.live_off ? "" : a.live)
	ak.tree_update_push_node(upd, LIVE, live)
	for _, i in nodes do build_node(a, upd, nodes, keys, kids, i)
	return upd
}

@(private = "file")
tree_factory :: proc "c" (data: rawptr) -> ^ak.Tree_Update {
	a := (^Adapter)(data)
	context = a.ctx
	return build_tree(a)
}

@(private = "file")
on_action :: proc "c" (req: ^ak.Action_Request, data: rawptr) {
	a := (^Adapter)(data)
	context = a.ctx
	defer ak.action_request_free(req)
	id, ok := a.ids[req.target_node]
	if !ok do return
	ui := &a.h.ui
	#partial switch req.action {
	case .Click, .Expand, .Collapse:
		doui.input_a11y(ui, id, .Press)
	case .Focus:
		doui.input_a11y(ui, id, .Focus)
	case .Increment:
		doui.input_a11y(ui, id, .Increment)
	case .Decrement:
		doui.input_a11y(ui, id, .Decrement)
	case .Show_Context_Menu:
		doui.input_a11y(ui, id, .Show_Menu)
	case .Set_Value:
		if !req.data.has_value do return
		d := req.data.value
		#partial switch d.tag {
		case .Value:
			doui.input_a11y(ui, id, .Set_Value, string(d.value))
		case .Numeric_Value:
			doui.input_a11y(ui, id, .Set_Value, fmt.tprint(d.numeric_value))
		case:
			return
		}
	case:
		return
	}
	wake_frame(a.h)
}

@(private = "file")
push :: proc(a: ^Adapter) {
	if ev := ak.macos_subclassing_adapter_update_if_active(a.mac, tree_factory, a); ev != nil {
		ak.macos_queued_events_raise(ev)
	}
}

a11y_attach :: proc(h: ^Host) {
	props := sdl.GetWindowProperties(h.window)
	win := sdl.GetPointerProperty(props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil)
	if win == nil do return
	a := new(Adapter)
	a.h = h
	a.ctx = context
	h.a11y = a
	ak.macos_add_focus_forwarder_to_window_class("SDL3Window")
	a.mac = ak.macos_subclassing_adapter_for_window(win, tree_factory, a, on_action, a)
	if .INPUT_FOCUS in sdl.GetWindowFlags(h.window) do a11y_window_focus(h, true)
}

a11y_detach :: proc(h: ^Host) {
	a := (^Adapter)(h.a11y)
	if a == nil do return
	if a.mac != nil do ak.macos_subclassing_adapter_free(a.mac)
	delete(a.ids)
	delete(a.live)
	free(a)
	h.a11y = nil
}

a11y_window_focus :: proc(h: ^Host, focused: bool) {
	a := (^Adapter)(h.a11y)
	if a == nil || a.mac == nil do return
	if ev := ak.macos_subclassing_adapter_update_view_focus_state(a.mac, focused); ev != nil {
		ak.macos_queued_events_raise(ev)
	}
}

a11y_update :: proc(h: ^Host) {
	a := (^Adapter)(h.a11y)
	if a == nil || a.mac == nil || h.out == nil do return
	for msg in h.announce {
		if msg == a.live {
			a.live_off = true
			push(a)
			a.live_off = false
		}
		delete(a.live)
		a.live = strings.clone(msg)
		push(a)
	}
	if len(h.announce) == 0 do push(a)
}
