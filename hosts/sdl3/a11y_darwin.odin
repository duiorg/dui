#+build darwin
package doui_sdl3

import doui "../../doui"
import "base:intrinsics"
import "base:runtime"
import "core:hash"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import AK "vendor:darwin/AppKit"
import sdl "vendor:sdl3"

@(private = "file")
Obj :: ^NS.Object

@(private = "file")
send :: intrinsics.objc_send

@(private = "file")
sel :: intrinsics.objc_find_selector

@(private = "file")
Prev :: struct {
	value:  u64,
	num:    f64,
	states: doui.A11y_States,
	sel:    [2]i32,
	seen:   bool,
}

@(private = "file")
Bridge :: struct {
	h:            ^Host,
	ctx:          runtime.Context,
	win:          Obj,
	view:         Obj,
	elem_cls:     objc.Class,
	elems:        map[u64]Obj,
	of_elem:      map[Obj]u64,
	index:        map[u64]i32,
	keys:         [dynamic]u64,
	first:        [dynamic]i32,
	next:         [dynamic]i32,
	prev:         map[u64]Prev,
	focus_key:    u64,
	win_cls:      objc.Class,
	orig_focused: map[objc.Class]objc.IMP,
	orig_hit:     objc.IMP,
}

@(private = "file")
bridge: ^Bridge

@(private = "file")
post :: proc(e: NS.id, n: ^NS.String) {
	AK.AccessibilityPostNotification(e, AK.AccessibilityNotificationName(n))
}

@(private = "file")
ns_string :: proc(s: string) -> NS.id {
	if len(s) == 0 do return nil
	str := NS.String.alloc()->initWithOdinString(s)
	return NS.id(send(Obj, Obj(str), "autorelease"))
}

@(private = "file")
ns_array :: proc(objs: []Obj) -> NS.id {
	arr := NS.Array.alloc()
	if len(objs) > 0 {
		arr = arr->initWithObjects((^NS.id)(raw_data(objs)), NS.UInteger(len(objs)))
	} else {
		arr = send(^NS.Array, arr, "init")
	}
	return NS.id(send(Obj, Obj(arr), "autorelease"))
}

@(private = "file")
node_of :: proc(self: NS.id) -> (^doui.A11y_Node, i32, bool) {
	if bridge == nil || bridge.h.out == nil do return nil, -1, false
	key, ok := bridge.of_elem[Obj(self)]
	if !ok do return nil, -1, false
	i, found := bridge.index[key]
	if !found || int(i) >= len(bridge.h.out.a11y) do return nil, -1, false
	return &bridge.h.out.a11y[i], i, true
}

@(private = "file")
elem_at :: proc(i: i32) -> Obj {
	if i < 0 || int(i) >= len(bridge.keys) do return nil
	return bridge.elems[bridge.keys[i]]
}

@(private = "file")
screen_frame :: proc(r: doui.Rect) -> NS.Rect {
	if r.w <= 0 || r.h <= 0 do return {}
	local := NS.Rect{{NS.Float(r.x), NS.Float(r.y)}, {NS.Float(r.w), NS.Float(r.h)}}
	return AK.AccessibilityFrameInView((^AK.View)(bridge.view), local)
}

@(private = "file")
role_string :: proc(r: doui.Role) -> NS.id {
	s: ^NS.String
	switch r {
	case .None, .Group, .Tab_Panel, .Dialog, .Tooltip, .Popover:
		s = NS.AT("AXGroup")
	case .Button:
		s = NS.AT("AXButton")
	case .Link:
		s = NS.AT("AXLink")
	case .Checkbox, .Switch:
		s = NS.AT("AXCheckBox")
	case .Radio, .Tab:
		s = NS.AT("AXRadioButton")
	case .Radio_Group:
		s = NS.AT("AXRadioGroup")
	case .Slider:
		s = NS.AT("AXSlider")
	case .Text_Field, .Password_Field:
		s = NS.AT("AXTextField")
	case .Text_Area:
		s = NS.AT("AXTextArea")
	case .Static_Text, .Option:
		s = NS.AT("AXStaticText")
	case .Heading:
		s = NS.AT("AXHeading")
	case .Tab_List:
		s = NS.AT("AXTabGroup")
	case .Menu:
		s = NS.AT("AXMenu")
	case .Menu_Bar:
		s = NS.AT("AXMenuBar")
	case .Menu_Item:
		s = NS.AT("AXMenuItem")
	case .Listbox:
		s = NS.AT("AXList")
	case .Combobox:
		s = NS.AT("AXComboBox")
	case .Scroll_Area:
		s = NS.AT("AXScrollArea")
	case .Separator:
		s = NS.AT("AXSplitter")
	case .Toolbar:
		s = NS.AT("AXToolbar")
	case .Image:
		s = NS.AT("AXImage")
	}
	return NS.id(s)
}

@(private = "file")
subrole_string :: proc(r: doui.Role) -> NS.id {
	#partial switch r {
	case .Switch:
		return NS.id(NS.AT("AXSwitch"))
	case .Tab:
		return NS.id(NS.AT("AXTabButton"))
	case .Dialog:
		return NS.id(NS.AT("AXApplicationDialog"))
	case .Tooltip:
		return NS.id(NS.AT("AXUserInterfaceTooltip"))
	case .Tab_Panel:
		return NS.id(NS.AT("AXTabPanel"))
	case .Password_Field:
		return NS.id(NS.AT("AXSecureTextField"))
	}
	return nil
}

@(private = "file")
is_text :: proc(r: doui.Role) -> bool {
	return r == .Text_Field || r == .Text_Area || r == .Password_Field || r == .Combobox
}

@(private = "file")
is_toggle :: proc(r: doui.Role) -> bool {
	return r == .Checkbox || r == .Switch || r == .Radio || r == .Tab
}

@(private = "file")
ax_role :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return NS.id(NS.AT("AXUnknown"))
	return role_string(n.role)
}

@(private = "file")
ax_subrole :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return nil
	return subrole_string(n.role)
}

@(private = "file")
ax_role_description :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return nil
	#partial switch n.role {
	case .Heading:
		return ns_string("heading")
	case .Dialog:
		return ns_string("dialog")
	case .Option:
		return ns_string("option")
	case .Tab_Panel:
		return ns_string("tab panel")
	}
	return NS.id(AK.AccessibilityRoleDescription(cast(AK.AccessibilityRole)role_string(n.role), cast(AK.AccessibilitySubrole)subrole_string(n.role)))
}

@(private = "file")
ax_label :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok || n.role == .Static_Text do return nil
	return ns_string(n.label)
}

@(private = "file")
ax_value :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return nil
	#partial switch n.role {
	case .Static_Text:
		return ns_string(n.label)
	case .Checkbox, .Switch:
		v := 0
		if .Checked in n.states do v = 1
		if .Mixed in n.states do v = 2
		return NS.id(NS.Number.numberWithInt(i32(v)))
	case .Radio, .Tab:
		on := .Checked in n.states || .Selected in n.states
		return NS.id(NS.Number.numberWithInt(on ? 1 : 0))
	case .Slider:
		return NS.id(NS.Number.numberWithDouble(n.num))
	case .Password_Field:
		return nil
	case .Text_Field, .Text_Area, .Combobox:
		if len(n.value) == 0 do return NS.id(NS.AT(""))
		return ns_string(n.value)
	}
	return ns_string(n.value)
}

@(private = "file")
ax_min :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok || n.role != .Slider do return nil
	return NS.id(NS.Number.numberWithDouble(n.min))
}

@(private = "file")
ax_max :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok || n.role != .Slider do return nil
	return NS.id(NS.Number.numberWithDouble(n.max))
}

@(private = "file")
ax_placeholder :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return nil
	return ns_string(n.placeholder)
}

@(private = "file")
ax_frame :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.Rect {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return {}
	return screen_frame(n.rect)
}

@(private = "file")
ax_parent :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if ok && n.parent >= 0 {
		if e := elem_at(n.parent); e != nil do return NS.id(e)
	}
	return AK.AccessibilityUnignoredAncestor(NS.id(bridge.view))
}

@(private = "file")
children_of :: proc(i: i32) -> NS.id {
	kids := make([dynamic]Obj, 0, 16, context.temp_allocator)
	c := i < 0 ? first_root() : bridge.first[i]
	for ; c >= 0; c = bridge.next[c] {
		if e := elem_at(c); e != nil do append(&kids, e)
	}
	return ns_array(kids[:])
}

@(private = "file")
first_root :: proc() -> i32 {
	for n, i in bridge.h.out.a11y {
		if n.parent < 0 do return i32(i)
	}
	return -1
}

@(private = "file")
ax_children :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	_, i, ok := node_of(self)
	if !ok do return ns_array(nil)
	return children_of(i)
}

@(private = "file")
ax_window :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	return NS.id(bridge.win)
}

@(private = "file")
ax_yes :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	return true
}

@(private = "file")
ax_enabled :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	return ok && .Disabled not_in n.states
}

@(private = "file")
ax_focused :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	return ok && .Focused in n.states
}

@(private = "file")
ax_selected :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	return ok && .Selected in n.states
}

@(private = "file")
ax_expanded :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	return ok && .Expanded in n.states
}

@(private = "file")
ax_modal :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	return ok && .Modal in n.states
}

@(private = "file")
ax_chars :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.Integer {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return 0
	return NS.Integer(len(n.value))
}

@(private = "file")
ax_sel_range :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.Range {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return {}
	a, b := min(n.sel_start, n.sel_end), max(n.sel_start, n.sel_end)
	return {NS.UInteger(max(a, 0)), NS.UInteger(max(b - a, 0))}
}

@(private = "file")
ax_selector_allowed :: proc "c" (self: NS.id, cmd: NS.SEL, s: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	n, _, ok := node_of(self)
	if !ok do return false
	r := n.role
	switch s {
	case sel("accessibilityPerformPress"):
		#partial switch r {
		case .Button, .Link, .Checkbox, .Switch, .Radio, .Tab, .Menu_Item, .Option, .Combobox, .Text_Field, .Text_Area, .Password_Field:
			return .Disabled not_in n.states
		}
		return false
	case sel("accessibilityPerformIncrement"), sel("accessibilityPerformDecrement"):
		return r == .Slider
	case sel("accessibilityPerformShowMenu"):
		return r == .Combobox
	case sel("setAccessibilityValue:"):
		return is_text(r) || r == .Slider
	case sel("setAccessibilityFocused:"):
		return .Focusable in n.states
	case sel("accessibilitySelectedTextRange"), sel("accessibilityNumberOfCharacters"), sel("accessibilityPlaceholderValue"):
		return is_text(r)
	case sel("accessibilityMinValue"), sel("accessibilityMaxValue"):
		return r == .Slider
	case sel("isAccessibilityExpanded"):
		return .Has_Popup in n.states || .Expanded in n.states || .Collapsed in n.states
	case sel("isAccessibilitySelected"):
		return r == .Option || r == .Tab || r == .Menu_Item
	case sel("isAccessibilityModal"):
		return r == .Dialog
	}
	return true
}

@(private = "file")
post_action :: proc(self: NS.id, action: doui.A11y_Action, text: string = "") -> NS.BOOL {
	n, _, ok := node_of(self)
	if !ok do return false
	doui.input_a11y(&bridge.h.ui, n.id, action, text)
	wake_frame(bridge.h)
	return true
}

@(private = "file")
ax_press :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	return post_action(self, .Press)
}

@(private = "file")
ax_increment :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	return post_action(self, .Increment)
}

@(private = "file")
ax_decrement :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	return post_action(self, .Decrement)
}

@(private = "file")
ax_show_menu :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	context = bridge.ctx
	return post_action(self, .Show_Menu)
}

@(private = "file")
ax_set_focused :: proc "c" (self: NS.id, cmd: NS.SEL, v: NS.BOOL) {
	context = bridge.ctx
	if v do post_action(self, .Focus)
}

@(private = "file")
ax_set_value :: proc "c" (self: NS.id, cmd: NS.SEL, v: NS.id) {
	context = bridge.ctx
	if v == nil do return
	desc := send(^NS.String, Obj(v), "description")
	post_action(self, .Set_Value, desc->odinString())
}

@(private = "file")
hit :: proc(p: NS.Point) -> NS.id {
	out := bridge.h.out
	if out == nil do return nil
	for i := len(out.a11y) - 1; i >= 0; i -= 1 {
		f := screen_frame(out.a11y[i].rect)
		if f.size.width <= 0 do continue
		if p.x >= f.origin.x && p.x < f.origin.x + f.size.width && p.y >= f.origin.y && p.y < f.origin.y + f.size.height {
			if e := elem_at(i32(i)); e != nil do return NS.id(e)
		}
	}
	return nil
}

@(private = "file")
focused_elem :: proc() -> NS.id {
	if bridge.focus_key == 0 do return nil
	return NS.id(bridge.elems[bridge.focus_key])
}

@(private = "file")
view_children :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	if bridge.h.out == nil do return ns_array(nil)
	return children_of(-1)
}

@(private = "file")
view_no :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.BOOL {
	return false
}

@(private = "file")
view_hit_test :: proc "c" (self: NS.id, cmd: NS.SEL, p: NS.Point) -> NS.id {
	return nil
}

@(private = "file")
view_ax_hit :: proc "c" (self: NS.id, cmd: NS.SEL, p: NS.Point) -> NS.id {
	context = bridge.ctx
	if e := hit(p); e != nil do return e
	return self
}

@(private = "file")
view_focused :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	if e := focused_elem(); e != nil do return e
	return self
}

@(private = "file")
win_focused :: proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id {
	context = bridge.ctx
	if owns(self) {
		if e := focused_elem(); e != nil do return e
	}
	for c := objc.object_getClass(self); c != nil; c = objc.class_getSuperclass(c) {
		if imp, ok := bridge.orig_focused[c]; ok {
			f := (proc "c" (self: NS.id, cmd: NS.SEL) -> NS.id)(imp)
			return f(self, cmd)
		}
	}
	return nil
}

@(private = "file")
owns :: proc(o: NS.id) -> bool {
	if o == nil do return false
	if Obj(o) == bridge.win do return true
	if o == NS.id(send(Obj, AK.Application, "sharedApplication")) {
		key := send(Obj, Obj(o), "keyWindow")
		return key == nil || key == bridge.win
	}
	if send(NS.BOOL, Obj(o), "respondsToSelector:", sel("window")) {
		return send(Obj, Obj(o), "window") == bridge.win
	}
	return false
}

@(private = "file")
patch_focused :: proc(o: Obj) {
	if o == nil do return
	cls := objc.object_getClass(NS.id(o))
	if cls == nil || cls in bridge.orig_focused do return
	fs := objc.sel_registerName("accessibilityFocusedUIElement")
	bridge.orig_focused[cls] = objc.class_getMethodImplementation(cls, fs)
	add(cls, "accessibilityFocusedUIElement", rawptr(win_focused), "@@:")
}

@(private = "file")
win_hit :: proc "c" (self: NS.id, cmd: NS.SEL, p: NS.Point) -> NS.id {
	context = bridge.ctx
	if bridge != nil && Obj(self) == bridge.win {
		if e := hit(p); e != nil do return e
	}
	f := (proc "c" (self: NS.id, cmd: NS.SEL, p: NS.Point) -> NS.id)(bridge.orig_hit)
	return f(self, cmd, p)
}

@(private = "file")
add :: proc(cls: objc.Class, name: cstring, imp: rawptr, types: cstring) {
	_ = objc.class_replaceMethod(cls, objc.sel_registerName(name), objc.IMP(imp), types)
}

@(private = "file")
RECT_T :: "{CGRect={CGPoint=dd}{CGSize=dd}}@:"

@(private = "file")
make_classes :: proc(b: ^Bridge) -> objc.Class {
	view_cls := objc.objc_lookUpClass("DouiAXView")
	if view_cls == nil {
		view_cls = objc.objc_allocateClassPair(objc.objc_lookUpClass("NSView"), "DouiAXView", 0)
		add(view_cls, "isFlipped", rawptr(ax_yes), "B@:")
		add(view_cls, "hitTest:", rawptr(view_hit_test), "@@:{CGPoint=dd}")
		add(view_cls, "isAccessibilityElement", rawptr(view_no), "B@:")
		add(view_cls, "accessibilityChildren", rawptr(view_children), "@@:")
		add(view_cls, "accessibilityHitTest:", rawptr(view_ax_hit), "@@:{CGPoint=dd}")
		add(view_cls, "accessibilityFocusedUIElement", rawptr(view_focused), "@@:")
		objc.objc_registerClassPair(view_cls)
	}
	cls := objc.objc_lookUpClass("DouiAXElement")
	if cls != nil do return cls
	cls = objc.objc_allocateClassPair(objc.objc_lookUpClass("NSAccessibilityElement"), "DouiAXElement", 0)
	add(cls, "accessibilityRole", rawptr(ax_role), "@@:")
	add(cls, "accessibilitySubrole", rawptr(ax_subrole), "@@:")
	add(cls, "accessibilityRoleDescription", rawptr(ax_role_description), "@@:")
	add(cls, "accessibilityLabel", rawptr(ax_label), "@@:")
	add(cls, "accessibilityValue", rawptr(ax_value), "@@:")
	add(cls, "accessibilityMinValue", rawptr(ax_min), "@@:")
	add(cls, "accessibilityMaxValue", rawptr(ax_max), "@@:")
	add(cls, "accessibilityPlaceholderValue", rawptr(ax_placeholder), "@@:")
	add(cls, "accessibilityFrame", rawptr(ax_frame), RECT_T)
	add(cls, "accessibilityParent", rawptr(ax_parent), "@@:")
	add(cls, "accessibilityChildren", rawptr(ax_children), "@@:")
	add(cls, "accessibilityWindow", rawptr(ax_window), "@@:")
	add(cls, "accessibilityTopLevelUIElement", rawptr(ax_window), "@@:")
	add(cls, "isAccessibilityElement", rawptr(ax_yes), "B@:")
	add(cls, "isAccessibilityEnabled", rawptr(ax_enabled), "B@:")
	add(cls, "isAccessibilityFocused", rawptr(ax_focused), "B@:")
	add(cls, "isAccessibilitySelected", rawptr(ax_selected), "B@:")
	add(cls, "isAccessibilityExpanded", rawptr(ax_expanded), "B@:")
	add(cls, "isAccessibilityModal", rawptr(ax_modal), "B@:")
	add(cls, "accessibilityNumberOfCharacters", rawptr(ax_chars), "q@:")
	add(cls, "accessibilitySelectedTextRange", rawptr(ax_sel_range), "{_NSRange=QQ}@:")
	add(cls, "isAccessibilitySelectorAllowed:", rawptr(ax_selector_allowed), "B@::")
	add(cls, "accessibilityPerformPress", rawptr(ax_press), "B@:")
	add(cls, "accessibilityPerformIncrement", rawptr(ax_increment), "B@:")
	add(cls, "accessibilityPerformDecrement", rawptr(ax_decrement), "B@:")
	add(cls, "accessibilityPerformShowMenu", rawptr(ax_show_menu), "B@:")
	add(cls, "setAccessibilityFocused:", rawptr(ax_set_focused), "v@:B")
	add(cls, "setAccessibilityValue:", rawptr(ax_set_value), "v@:@")
	objc.objc_registerClassPair(cls)
	return cls
}

a11y_attach :: proc(h: ^Host) {
	props := sdl.GetWindowProperties(h.window)
	win := Obj(sdl.GetPointerProperty(props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil))
	if win == nil do return
	b := new(Bridge)
	b.h = h
	b.ctx = context
	b.win = win
	bridge = b
	h.a11y = b
	b.elem_cls = make_classes(b)
	content := send(Obj, win, "contentView")
	bounds := send(NS.Rect, content, "bounds")
	view := Obj(objc.class_createInstance(objc.objc_lookUpClass("DouiAXView"), 0))
	view = send(Obj, view, "initWithFrame:", bounds)
	send(nil, view, "setAutoresizingMask:", NS.UInteger(18))
	send(nil, content, "addSubview:", view)
	b.view = view
	b.win_cls = objc.object_getClass(NS.id(win))
	fs := objc.sel_registerName("accessibilityFocusedUIElement")
	hs := objc.sel_registerName("accessibilityHitTest:")
	_ = fs
	b.orig_hit = objc.class_getMethodImplementation(b.win_cls, hs)
	patch_focused(win)
	patch_focused(content)
	patch_focused(send(Obj, AK.Application, "sharedApplication"))
	add(b.win_cls, "accessibilityHitTest:", rawptr(win_hit), "@@:{CGPoint=dd}")
}

a11y_detach :: proc(h: ^Host) {
	b := (^Bridge)(h.a11y)
	if b == nil do return
	for cls, imp in b.orig_focused {
		_ = objc.class_replaceMethod(cls, objc.sel_registerName("accessibilityFocusedUIElement"), imp, "@@:")
	}
	delete(b.orig_focused)
	_ = objc.class_replaceMethod(b.win_cls, objc.sel_registerName("accessibilityHitTest:"), b.orig_hit, "@@:{CGPoint=dd}")
	for _, e in b.elems {
		post(NS.id(e), AK.AccessibilityUIElementDestroyedNotification)
		send(nil, e, "release")
	}
	send(nil, b.view, "removeFromSuperview")
	send(nil, b.view, "release")
	delete(b.elems)
	delete(b.of_elem)
	delete(b.index)
	delete(b.keys)
	delete(b.first)
	delete(b.next)
	delete(b.prev)
	free(b)
	bridge = nil
	h.a11y = nil
}

@(private = "file")
mix :: proc(a, b: u64) -> u64 {
	x := a ~ (b + 0x9e3779b97f4a7c15 + (a << 6) + (a >> 2))
	return x * 0xff51afd7ed558ccd
}

a11y_update :: proc(h: ^Host) {
	b := (^Bridge)(h.a11y)
	if b == nil || h.out == nil do return
	patch_focused(send(Obj, b.win, "firstResponder"))
	nodes := h.out.a11y
	clear(&b.keys)
	clear(&b.index)
	resize(&b.first, len(nodes))
	resize(&b.next, len(nodes))
	last := make([]i32, len(nodes), context.temp_allocator)
	last_root: i32 = -1
	for &n, i in nodes {
		b.first[i] = -1
		b.next[i] = -1
		last[i] = -1
		key := u64(n.id)
		if key == 0 || key in b.index {
			pk: u64 = n.parent >= 0 ? b.keys[n.parent] : 1
			key = mix(mix(pk, u64(n.role)), u64(i))
		}
		append(&b.keys, key)
		b.index[key] = i32(i)
		p := n.parent
		if p >= 0 {
			if last[p] < 0 do b.first[p] = i32(i)
			else do b.next[last[p]] = i32(i)
			last[p] = i32(i)
		} else {
			if last_root >= 0 do b.next[last_root] = i32(i)
			last_root = i32(i)
		}
	}
	structure := false
	for key, e in b.elems {
		if key in b.index do continue
		post(NS.id(e), AK.AccessibilityUIElementDestroyedNotification)
		delete_key(&b.of_elem, e)
		send(nil, e, "release")
		delete_key(&b.elems, key)
		delete_key(&b.prev, key)
		structure = true
	}
	focus_key: u64
	for &n, i in nodes {
		key := b.keys[i]
		e, ok := b.elems[key]
		if !ok {
			e = Obj(objc.class_createInstance(b.elem_cls, 0))
			e = send(Obj, e, "init")
			b.elems[key] = e
			b.of_elem[e] = key
			structure = true
		}
		if .Focused in n.states do focus_key = key
		vh := hash.fnv64a(transmute([]u8)n.value)
		cur := Prev{value = vh, num = n.num, states = n.states, sel = {n.sel_start, n.sel_end}, seen = true}
		old := b.prev[key]
		if old.seen && ok {
			if old.value != cur.value || old.num != cur.num || (old.states & {.Checked, .Mixed, .Expanded}) != (cur.states & {.Checked, .Mixed, .Expanded}) {
				post(NS.id(e), AK.AccessibilityValueChangedNotification)
			}
			if old.sel != cur.sel && is_text(n.role) {
				post(NS.id(e), AK.AccessibilitySelectedTextChangedNotification)
			}
			if .Selected in (old.states ~ cur.states) && n.parent >= 0 {
				if pe := elem_at(n.parent); pe != nil {
					post(NS.id(pe), AK.AccessibilitySelectedChildrenChangedNotification)
				}
			}
		}
		b.prev[key] = cur
	}
	for &n in nodes {
		if .Focused not_in n.states || n.active == 0 do continue
		for &m, j in nodes {
			if m.id == n.active {
				focus_key = b.keys[j]
				break
			}
		}
	}
	if structure {
		post(NS.id(b.win), AK.AccessibilityLayoutChangedNotification)
	}
	if focus_key != b.focus_key {
		b.focus_key = focus_key
		if e := b.elems[focus_key]; e != nil {
			post(NS.id(e), AK.AccessibilityFocusedUIElementChangedNotification)
		}
	}
	for msg in h.announce {
		app := send(Obj, AK.Application, "sharedApplication")
		keys := [2]NS.id{NS.id(AK.AccessibilityAnnouncementKey), NS.id(AK.AccessibilityPriorityKey)}
		vals := [2]NS.id{ns_string(msg), NS.id(NS.Number.numberWithInt(90))}
		info := NS.Dictionary.dictionaryWithObjects(&vals[0], (^^NS.Copying)(&keys[0]), 2)
		AK.AccessibilityPostNotificationWithUserInfo(NS.id(app), AK.AccessibilityNotificationName(AK.AccessibilityAnnouncementRequestedNotification), info)
	}
}
