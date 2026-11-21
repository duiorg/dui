#+build darwin
package doui_sdl3

import doui "../../doui"
import "core:strings"
import "core:unicode/utf8"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import AK "vendor:darwin/AppKit"
import sdl "vendor:sdl3"

@(private = "file")
picked: int = -1

@(private = "file")
target_cls: objc.Class

@(private = "file")
on_pick :: proc "c" (self: NS.id, cmd: NS.SEL, sender: ^AK.MenuItem) {
	picked = int(sender->tag())
}

@(private = "file")
target_class :: proc() -> objc.Class {
	if target_cls != nil do return target_cls
	cls := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DouiMenuTarget", 0)
	objc.class_addMethod(cls, objc.sel_registerName("douiPick:"), objc.IMP(rawptr(on_pick)), "v@:@")
	objc.objc_registerClassPair(cls)
	target_cls = cls
	return cls
}

@(private = "file")
ns_str :: proc(s: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(s)->autorelease()
}

@(private = "file")
key_equivalent :: proc(shortcut: string) -> (key: string, mods: AK.EventModifierFlags, ok: bool) {
	s := shortcut
	for len(s) > 0 {
		r, n := utf8.decode_rune(s)
		switch r {
		case '⌘':
			mods += {.Command}
		case '⇧':
			mods += {.Shift}
		case '⌥':
			mods += {.Option}
		case '⌃':
			mods += {.Control}
		case:
			if utf8.rune_count(s) != 1 do return "", {}, false
			return strings.to_lower(s, context.temp_allocator), mods, mods != {}
		}
		s = s[n:]
	}
	return "", {}, false
}

@(private = "file")
new_menu :: proc() -> ^AK.Menu {
	m := AK.Menu.alloc()->initWithTitle(ns_str(""))->autorelease()
	m->setAutoenablesItems(false)
	return m
}

menu_popup :: proc(h: ^Host, m: ^doui.Native_Menu) -> doui.Id {
	props := sdl.GetWindowProperties(h.window)
	win := (^AK.Window)(sdl.GetPointerProperty(props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil))
	if win == nil || len(m.items) == 0 do return 0
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()
	target := (^NS.Object)(objc.class_createInstance(target_class(), 0))
	defer target->release()
	action := objc.sel_registerName("douiPick:")
	root := new_menu()
	stack := make([dynamic]^AK.Menu, 0, 4, context.temp_allocator)
	append(&stack, root)
	for it, i in m.items {
		cur := stack[len(stack) - 1]
		switch it.kind {
		case .Separator:
			cur->addItem(AK.MenuItem.separatorItem())
		case .Label:
			item := AK.MenuItem.alloc()->initWithTitle(ns_str(it.label), nil, ns_str(""))->autorelease()
			item->setEnabled(false)
			cur->addItem(item)
		case .Item, .Submenu:
			key, mods, has_key := key_equivalent(it.shortcut)
			item := AK.MenuItem.alloc()->initWithTitle(ns_str(it.label), nil, ns_str(has_key ? key : ""))->autorelease()
			if has_key do item->setKeyEquivalentModifierMask(mods)
			item->setEnabled(!it.disabled)
			if it.checked do item->setState(1)
			cur->addItem(item)
			if it.kind == .Item {
				item->setTag(NS.Integer(i))
				item->setTarget(target)
				item->setAction(action)
			} else {
				sub := new_menu()
				sub->setTitle(ns_str(it.label))
				item->setSubmenu(sub)
				append(&stack, sub)
			}
		case .Submenu_End:
			if len(stack) > 1 do pop(&stack)
		}
	}
	view := win->contentView()
	p := m.point
	if !view->isFlipped() do p.y = f32(view->bounds().size.height) - p.y
	picked = -1
	root->popUpMenuPositioningItem(nil, {NS.Float(p.x), NS.Float(p.y)}, view)
	if picked < 0 || picked >= len(m.items) do return 0
	return m.items[picked].id
}
