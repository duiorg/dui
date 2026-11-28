#+build !js
#+private
package dui

import "base:intrinsics"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import sdl "libs/sdl3"
import AK "vendor:darwin/AppKit"

@(private = "file")
send :: intrinsics.objc_send

@(private = "file")
services: struct {
	ctx:        runtime.Context,
	registered: bool,
	// The selected text Services read, and the window whose field gets their result.
	text:       string,
	window:     ^sdl.Window,
	speech:     ^NS.Object,
	listed:     bool,
	titles:     [dynamic]string,
}

@(private = "file")
ns_str :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
cls :: proc(name: cstring) -> ^NS.Object {
	return (^NS.Object)(objc.objc_lookUpClass(name))
}

@(private = "file")
ns_app :: proc() -> ^NS.Object {
	return (^NS.Object)(AK.Application_sharedApplication())
}

@(private = "file")
STRING_TYPE :: "public.utf8-plain-text"

// Lets AppKit offer the system Services that take and return text: the app delegate answers for
// the focused field as the first responder would.
@(private = "file")
services_register :: proc() {
	if services.registered do return

	services.registered = true
	services.ctx = context
	delegate := send(^NS.Object, ns_app(), "delegate")
	if delegate == nil do return

	class := objc.object_getClass(auto_cast delegate)
	valid_requestor_sel := objc.sel_registerName("validRequestorForSendType:returnType:")
	objc.class_addMethod(class, valid_requestor_sel, objc.IMP(rawptr(on_valid_requestor)), "@@:@@")
	write_selection_sel := objc.sel_registerName("writeSelectionToPasteboard:types:")
	objc.class_addMethod(class, write_selection_sel, objc.IMP(rawptr(on_write_selection)), "c@:@@")
	read_selection_sel := objc.sel_registerName("readSelectionFromPasteboard:")
	objc.class_addMethod(class, read_selection_sel, objc.IMP(rawptr(on_read_selection)), "c@:@")
	types := send(^NS.Object, cls("NSArray"), "arrayWithObject:", ns_str(STRING_TYPE))
	send(nil, ns_app(), "registerServicesMenuSendTypes:returnTypes:", types, types)
}

@(private = "file")
on_valid_requestor :: proc "c" (self: NS.id, cmd: NS.SEL, send_type, return_type: ^NS.String) -> NS.id {
	context = services.ctx
	if services.text == "" do return nil

	if send_type != nil && send_type->odinString() != STRING_TYPE {
		return nil
	}

	return self
}

@(private = "file")
on_write_selection :: proc "c" (self: NS.id, cmd: NS.SEL, board: ^NS.Object, types: ^NS.Object) -> bool {
	context = services.ctx
	if services.text == "" do return false

	send(NS.Integer, board, "clearContents")
	return send(bool, board, "setString:forType:", ns_str(services.text), ns_str(STRING_TYPE))
}

// A Service that returns text replaces the selection, as typing it would.
@(private = "file")
on_read_selection :: proc "c" (self: NS.id, cmd: NS.SEL, board: ^NS.Object) -> bool {
	context = services.ctx
	text := send(^NS.String, board, "stringForType:", ns_str(STRING_TYPE))
	if text == nil do return false

	post_text(text->odinString())
	return true
}

@(private = "file")
post_text :: proc(text: string) {
	if services.window == nil || text == "" {
		return
	}

	event: sdl.Event
	event.type = .TEXT_INPUT
	event.text.windowID = sdl.GetWindowID(services.window)
	event.text.text = strings.clone_to_cstring(text, context.allocator)
	_ = sdl.PushEvent(&event)
}

// Titles of the Services that take the selected text, as the Services menu lists them.
system_services :: proc(window: ^sdl.Window, selected: string, allocator: mem.Allocator) -> []string {
	services_register()
	delete(services.text)
	services.text = strings.clone(selected)
	services.window = window

	titles := make([dynamic]string, allocator)
	if selected == "" do return titles[:]

	if !services.listed do services_list()

	for title in services.titles {
		append(&titles, title)
	}
	return titles[:]
}

// AppKit fills its Services menu only while tracking it, so the list comes from the pasteboard
// server's registry, once: the services that take plain text, as the menu would offer them.
@(private = "file")
services_list :: proc() {
	services.listed = true
	_, out, _, err := os.process_exec(
		{command = {"/System/Library/CoreServices/pbs", "-dump"}},
		context.temp_allocator,
	)
	if err != nil || len(out) == 0 {
		return
	}

	// The dump is an old-style plist, except for data written as {length = …, bytes = …}.
	cleaned := strings.builder_make(context.temp_allocator)
	text := string(out)
	for line in strings.split_lines_iterator(&text) {
		if !strings.contains(line, "{length = ") {
			fmt.sbprintln(&cleaned, line)
		}
	}

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	plain := strings.to_string(cleaned)
	data := send(^NS.Object, cls("NSData"), "dataWithBytes:length:", raw_data(plain), NS.UInteger(len(plain)))
	list := send(
		^NS.Object,
		cls("NSPropertyListSerialization"),
		"propertyListWithData:options:format:error:",
		data,
		NS.UInteger(0),
		rawptr(nil),
		rawptr(nil),
	)
	if list == nil || !send(bool, list, "isKindOfClass:", cls("NSArray")) {
		return
	}

	TEXT_TYPES :: [?]string {
		"NSStringPboardType",
		"public.utf8-plain-text",
		"public.plain-text",
		"NSPasteboardTypeString",
	}
	for entry_idx in 0 ..< send(NS.UInteger, list, "count") {
		entry := send(^NS.Object, list, "objectAtIndex:", entry_idx)
		item := send(^NS.Object, entry, "objectForKey:", ns_str("NSMenuItem"))
		types := send(^NS.Object, entry, "objectForKey:", ns_str("NSSendTypes"))
		if item == nil || types == nil {
			continue
		}

		takes_text := false
		for type in TEXT_TYPES {
			if send(bool, types, "containsObject:", ns_str(type)) {
				takes_text = true
			}
		}
		if !takes_text do continue

		title := send(^NS.String, item, "objectForKey:", ns_str("default"))
		if title == nil do continue

		name := title->odinString()
		// Untranslated keys and placeholders are not titles a menu shows.
		if strings.contains_any(name, "%_") || strings.to_upper(name, context.temp_allocator) == name {
			continue
		}

		append(&services.titles, strings.clone(name))
	}
}

// Runs a Mac text service on text, which sits at rect in the window.
system_text_service :: proc(window: ^sdl.Window, service: Text_Service, name, text: string, rect: Rect) {
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	services.window = window
	props := sdl.GetWindowProperties(window)
	nswindow := (^NS.Object)(sdl.GetPointerProperty(props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil))
	view: ^NS.Object
	if nswindow != nil {
		view = send(^NS.Object, nswindow, "contentView")
	}

	switch service {
	case .Look_Up:
		if view == nil do return

		attributed_alloc := send(^NS.Object, cls("NSAttributedString"), "alloc")
		attributed := send(^NS.Object, attributed_alloc, "initWithString:", ns_str(text))
		defer send(nil, attributed, "release")
		anchor_point := view_point(view, {rect.x, rect.y + rect.h})
		send(nil, view, "showDefinitionForAttributedString:atPoint:", attributed, anchor_point)
	case .Speak:
		if services.speech == nil {
			speech_alloc := send(^NS.Object, cls("NSSpeechSynthesizer"), "alloc")
			services.speech = send(^NS.Object, speech_alloc, "init")
		}
		send(bool, services.speech, "startSpeakingString:", ns_str(text))
	case .Stop_Speaking:
		if services.speech != nil {
			send(nil, services.speech, "stopSpeaking")
		}
	case .Spelling_Panel:
		checker := send(^NS.Object, cls("NSSpellChecker"), "sharedSpellChecker")
		panel := send(^NS.Object, checker, "spellingPanel")
		send(nil, panel, "orderFront:", rawptr(nil))
	case .Substitutions_Panel:
		checker := send(^NS.Object, cls("NSSpellChecker"), "sharedSpellChecker")
		panel := send(^NS.Object, checker, "substitutionsPanel")
		send(nil, panel, "orderFront:", rawptr(nil))
	case .Service:
		delete(services.text)
		services.text = strings.clone(text)
		board := send(^NS.Object, cls("NSPasteboard"), "pasteboardWithUniqueName")
		send(NS.Integer, board, "clearContents")
		send(bool, board, "setString:forType:", ns_str(text), ns_str(STRING_TYPE))
		NSPerformService(ns_str(name), board)
		result := send(^NS.String, board, "stringForType:", ns_str(STRING_TYPE))
		if result != nil && result->odinString() != text {
			post_text(result->odinString())
		}
		send(nil, board, "releaseGlobally")
	}
}

foreign import appkit "system:AppKit.framework"

@(default_calling_convention = "c")
@(private = "file")
foreign appkit {
	NSPerformService :: proc(item_name: ^NS.String, board: ^NS.Object) -> bool ---
}

@(private = "file")
view_point :: proc(view: ^NS.Object, point: Vec2) -> NS.Point {
	if send(bool, view, "isFlipped") {
		return {NS.Float(point.x), NS.Float(point.y)}
	}

	bounds := send(NS.Rect, view, "bounds")
	return {NS.Float(point.x), bounds.size.height - NS.Float(point.y)}
}
