#+build !js
package dui

import "base:intrinsics"
import "base:runtime"
import "core:os"
import "core:strings"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import "core:unicode/utf8"
import sdl "libs/sdl3"
import AK "vendor:darwin/AppKit"

@(private = "file")
send :: intrinsics.objc_send

system_prefers_reduced_motion :: proc() -> bool {
	workspace := AK.Workspace.sharedWorkspace()
	if workspace == nil do return false

	return workspace->accessibilityDisplayShouldReduceMotion()
}

foreign import carbon_input "system:Carbon.framework"

@(default_calling_convention = "c")
foreign carbon_input {
	EnableSecureEventInput :: proc() -> i32 ---
	DisableSecureEventInput :: proc() -> i32 ---
}

// Secure event input keeps other processes from reading keystrokes while a password field is focused.
system_secure_input :: proc(on: bool) {
	if on {
		EnableSecureEventInput()
	} else {
		DisableSecureEventInput()
	}
}

@(private = "file")
spell_tag: NS.Integer

@(private = "file")
spell_checker :: proc() -> ^AK.SpellChecker {
	checker := AK.SpellChecker.sharedSpellChecker()
	if spell_tag == 0 && checker != nil {
		spell_tag = AK.SpellChecker.uniqueSpellDocumentTag()
	}

	return checker
}

// Byte ranges of the misspelled words in text.
system_misspelled :: proc(text: string, allocator := context.temp_allocator) -> [][2]int {
	ranges := make([dynamic][2]int, allocator)
	if len(text) == 0 do return ranges[:]

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	checker := spell_checker()
	if checker == nil do return ranges[:]

	ns_text := NS.String.alloc()->initWithOdinString(text)->autorelease()
	// With no language, automatic identification gives up on short texts and finds nothing.
	language := checker->language()
	units := int(ns_text->length())
	search_from := 0
	byte_at := 0
	unit_at := 0
	for search_from < units {
		word_count: NS.Integer
		found := checker->checkSpellingOfString(
			ns_text,
			NS.Integer(search_from),
			language,
			false,
			spell_tag,
			&word_count,
		)
		if found.location == NS.NotFound || found.length == 0 || int(found.location) < search_from {
			break
		}

		found_end := int(found.location + found.length)
		byte_start := utf16_to_byte(text, &byte_at, &unit_at, int(found.location))
		byte_end := utf16_to_byte(text, &byte_at, &unit_at, found_end)
		append(&ranges, [2]int{byte_start, byte_end})
		search_from = found_end
	}

	return ranges[:]
}

@(private = "file")
utf16_to_byte :: proc(text: string, byte_at, unit_at: ^int, unit: int) -> int {
	for byte_at^ < len(text) && unit_at^ < unit {
		codepoint, size := utf8.decode_rune_in_string(text[byte_at^:])
		byte_at^ += size
		unit_count := 1
		if codepoint >= 0x10000 do unit_count = 2
		unit_at^ += unit_count
	}
	return byte_at^
}

// Spelling suggestions for a misspelled word.
system_spell_guesses :: proc(word: string, allocator := context.temp_allocator) -> []string {
	guesses := make([dynamic]string, allocator)
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	checker := spell_checker()
	if checker == nil do return guesses[:]

	ns_word := NS.String.alloc()->initWithOdinString(word)->autorelease()
	units := ns_word->length()
	list := checker->guessesForWordRange({0, units}, ns_word, checker->language(), spell_tag)
	if list == nil do return guesses[:]

	for i in 0 ..< list->count() {
		guess := (^NS.String)(list->objectAtIndex(i))
		append(&guesses, NS.to_odin_string(guess, allocator))
	}
	return guesses[:]
}

// Learn adds the word to the user's dictionary; otherwise it is ignored for this run.
system_spell_accept :: proc(word: string, learn: bool) {
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	checker := spell_checker()
	if checker == nil do return

	ns_word := NS.String.alloc()->initWithOdinString(word)->autorelease()
	if learn {
		checker->learnWord(ns_word)
	} else {
		checker->ignoreWord(ns_word, spell_tag)
	}
}

@(private = "file")
ns_class :: proc(name: cstring) -> ^NS.Object {
	return (^NS.Object)(objc.objc_lookUpClass(name))
}

@(private = "file")
ns_str :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
user_default :: proc(key: string) -> ^NS.Object {
	defaults := send(^NS.Object, ns_class("NSUserDefaults"), "standardUserDefaults")
	return send(^NS.Object, defaults, "objectForKey:", ns_str(key))
}

// AppleAccentColor is absent under Multicolor, and AppleHighlightColor ends in the colour's name.
@(private = "file")
read_accent :: proc() -> Accent {
	number := user_default("AppleAccentColor")
	if number == nil do return .App

	switch send(NS.Integer, number, "integerValue") {
	case -1:
		return .Graphite
	case 0:
		return .Red
	case 1:
		return .Orange
	case 2:
		return .Yellow
	case 3:
		return .Green
	case 4:
		return .Blue
	case 5:
		return .Purple
	case 6:
		return .Pink
	}

	return .App
}

@(private = "file")
read_highlight :: proc() -> Accent {
	value := (^NS.String)(user_default("AppleHighlightColor"))
	if value == nil do return .App

	text := value->odinString()
	last_space := strings.last_index_byte(text, ' ')
	name := text[last_space + 1:]
	for accent in Accent {
		if accent != .App && strings.equal_fold(name, ACCENT_NAMES[accent]) {
			return accent
		}
	}
	return .App
}

@(private = "file")
read_hour_cycle :: proc() -> int {
	locale := send(^NS.Object, ns_class("NSLocale"), "currentLocale")
	format := send(
		^NS.String,
		ns_class("NSDateFormatter"),
		"dateFormatFromTemplate:options:locale:",
		ns_str("j"),
		NS.UInteger(0),
		locale,
	)
	if format == nil do return 24

	text := format->odinString()
	if strings.contains_any(text, "Hk") do return 24

	return 12
}

system_settings_read :: proc() -> System_Settings {
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	settings := default_system_settings()
	settings.accent = read_accent()
	settings.highlight = read_highlight()
	if workspace := AK.Workspace.sharedWorkspace(); workspace != nil {
		settings.more_contrast = workspace->accessibilityDisplayShouldIncreaseContrast()
		settings.reduce_transparency = workspace->accessibilityDisplayShouldReduceTransparency()
		settings.differentiate = workspace->accessibilityDisplayShouldDifferentiateWithoutColor()
	}

	if blink_on := user_default("NSTextInsertionPointBlinkPeriodOn"); blink_on != nil {
		ms := send(f64, blink_on, "doubleValue")
		settings.caret_blink = ms / 1000
		if ms >= CARET_NEVER_BLINKS_MS do settings.caret_blink = 0
	}

	settings.double_click = send(f64, ns_class("NSEvent"), "doubleClickInterval")
	settings.full_keyboard_access = send(
		bool,
		(^NS.Object)(AK.Application_sharedApplication()),
		"isFullKeyboardAccessEnabled",
	)

	settings.mouse = send(NS.Integer, ns_class("NSScroller"), "preferredScrollerStyle") == 0
	if show := (^NS.String)(user_default("AppleShowScrollBars")); show != nil {
		switch show->odinString() {
		case "WhenScrolling":
			settings.scrollbars = .When_Scrolling
		case "Always":
			settings.scrollbars = .Always
		}
	}

	if jump := user_default("AppleScrollerPagingBehavior"); jump != nil {
		settings.scroll_jump_to_spot = send(bool, jump, "boolValue")
	}

	settings.hour_cycle = read_hour_cycle()
	if hide := user_default("_HIHideMenuBar"); hide != nil {
		settings.menubar_auto_hide = send(bool, hide, "boolValue")
	}

	return settings
}

@(private = "file")
CARET_NEVER_BLINKS_MS :: 1e6

@(private = "file")
settings_event: u32

@(private = "file")
observer: ^NS.Object

@(private = "file")
on_settings_changed :: proc "c" (self: NS.id, cmd: NS.SEL, note: ^NS.Object) {
	event: sdl.Event
	event.type = sdl.EventType(settings_event)
	_ = sdl.PushEvent(&event)
}

// Pushes an SDL event of type event_type whenever macOS reports a display, colour, scroller,
// locale or keyboard setting change.
system_settings_watch :: proc(event_type: u32) {
	settings_event = event_type
	if observer != nil do return

	class := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DuiSettingsObserver", 0)
	action := objc.sel_registerName("duiSettingsChanged:")
	objc.class_addMethod(class, action, objc.IMP(rawptr(on_settings_changed)), "v@:@")
	objc.objc_registerClassPair(class)
	observer = (^NS.Object)(objc.class_createInstance(class, 0))

	add :: proc(center: ^NS.Object, name: string, action: objc.SEL) {
		send(nil, center, "addObserver:selector:name:object:", observer, action, ns_str(name), rawptr(nil))
	}

	workspace := send(^NS.Object, ns_class("NSWorkspace"), "sharedWorkspace")
	workspace_center := send(^NS.Object, workspace, "notificationCenter")
	add(workspace_center, "NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification", action)

	local := send(^NS.Object, ns_class("NSNotificationCenter"), "defaultCenter")
	add(local, "NSSystemColorsDidChangeNotification", action)
	add(local, "NSPreferredScrollerStyleDidChangeNotification", action)
	add(local, "NSCurrentLocaleDidChangeNotification", action)

	distributed := send(^NS.Object, ns_class("NSDistributedNotificationCenter"), "defaultCenter")
	add(distributed, "AppleColorPreferencesChangedNotification", action)
	add(distributed, "AppleInterfaceMenuBarHidingChangedNotification", action)
	add(distributed, "AppleShowScrollBarsSettingChanged", action)
	add(distributed, "com.apple.KeyboardUIModeDidChange", action)
}

system_hide_app :: proc(others: bool) {
	app := (^NS.Object)(AK.Application_sharedApplication())
	if others {
		send(nil, app, "hideOtherApplications:", app)
	} else {
		send(nil, app, "hide:", app)
	}
}

@(private = "file")
reopen_window: ^sdl.Window

@(private = "file")
on_reopen :: proc "c" (self: NS.id, cmd: NS.SEL, app: ^NS.Object, visible: bool) -> bool {
	window := reopen_window
	if window == nil do return true

	flags := sdl.GetWindowFlags(window)
	if .HIDDEN in flags do _ = sdl.ShowWindow(window)
	if .MINIMIZED in flags do _ = sdl.RestoreWindow(window)

	return false
}

// A Dock click with the window closed or minimized brings it back (applicationShouldHandleReopen).
system_watch_reopen :: proc(window: ^sdl.Window) {
	reopen_window = window
	delegate := send(^NS.Object, (^NS.Object)(AK.Application_sharedApplication()), "delegate")
	if delegate == nil do return

	class := objc.object_getClass(delegate)
	selector := objc.sel_registerName("applicationShouldHandleReopen:hasVisibleWindows:")
	objc.class_replaceMethod(class, selector, objc.IMP(rawptr(on_reopen)), "c@:@c")
}

// Zoom fills the screen but stops at the window's maximum size, keeping its top-left corner
// where the screen allows (windowWillUseStandardFrame:defaultFrame:).
@(private = "file")
on_standard_frame :: proc "c" (self: NS.id, cmd: NS.SEL, window: ^NS.Object, screen: NS.Rect) -> NS.Rect {
	frame := send(NS.Rect, window, "frame")
	content := send(NS.Rect, window, "contentRectForFrameRect:", screen)
	limit := send(NS.Size, window, "contentMaxSize")
	if limit.width > 0 {
		content.size.width = min(content.size.width, limit.width)
	}
	if limit.height > 0 {
		content.size.height = min(content.size.height, limit.height)
	}

	zoomed := send(NS.Rect, window, "frameRectForContentRect:", content)
	top := frame.origin.y + frame.size.height
	zoomed.origin.x = clamp(frame.origin.x, screen.origin.x, screen.origin.x + screen.size.width - zoomed.size.width)
	zoomed.origin.y = clamp(
		top - zoomed.size.height,
		screen.origin.y,
		screen.origin.y + screen.size.height - zoomed.size.height,
	)
	return zoomed
}

system_watch_zoom :: proc(window: ^sdl.Window) {
	nswindow := ns_window_of(window)
	if nswindow == nil do return

	delegate := send(^NS.Object, nswindow, "delegate")
	if delegate == nil do return

	selector := objc.sel_registerName("windowWillUseStandardFrame:defaultFrame:")
	types :: "{CGRect={CGPoint=dd}{CGSize=dd}}@:@{CGRect={CGPoint=dd}{CGSize=dd}}"
	objc.class_replaceMethod(objc.object_getClass(delegate), selector, objc.IMP(rawptr(on_standard_frame)), types)
}

// Puts the sidebar material behind the window's content, where its see-through parts show it.
// SDL's GPU API refuses SDL_WINDOW_TRANSPARENT, so the window and its Metal layer are made
// see-through here.
system_vibrancy :: proc(window: ^sdl.Window) -> bool {
	nswindow := ns_window_of(window)
	if nswindow == nil do return false

	content := send(^NS.Object, nswindow, "contentView")
	metal := objc.objc_lookUpClass("CAMetalLayer")
	views := send(^NS.Object, content, "subviews")
	for view_idx in 0 ..< send(NS.UInteger, views, "count") {
		view := send(^NS.Object, views, "objectAtIndex:", view_idx)
		layer := send(^NS.Object, view, "layer")
		if layer != nil && send(bool, layer, "isKindOfClass:", metal) {
			send(nil, layer, "setOpaque:", NS.BOOL(false))
		}
	}

	layer := send(^NS.Object, content, "layer")
	if layer != nil && send(bool, layer, "isKindOfClass:", metal) {
		send(nil, layer, "setOpaque:", NS.BOOL(false))
	}

	send(nil, nswindow, "setOpaque:", NS.BOOL(false))
	clear_color := send(^NS.Object, ns_class("NSColor"), "clearColor")
	send(nil, nswindow, "setBackgroundColor:", clear_color)

	effect := send(^NS.Object, ns_class("NSVisualEffectView"), "alloc")
	bounds := send(NS.Rect, content, "bounds")
	effect = send(^NS.Object, effect, "initWithFrame:", bounds)
	send(nil, effect, "setMaterial:", NS.Integer(7))
	send(nil, effect, "setBlendingMode:", NS.Integer(0))
	send(nil, effect, "setAutoresizingMask:", NS.UInteger(2 | 16))
	send(nil, content, "addSubview:positioned:relativeTo:", effect, NS.Integer(-1), rawptr(nil))
	send(nil, effect, "release")
	return true
}

// The window background colour in the window's appearance, which the sidebar material turns
// into under Reduce Transparency, when the window is see-through.
window_backdrop :: proc(window: ^sdl.Window) -> (color: [3]u8, see_through: bool) {
	nswindow := ns_window_of(window)
	if nswindow == nil || send(bool, nswindow, "isOpaque") {
		return {}, false
	}

	appearance_class := ns_class("NSAppearance")
	saved := send(^NS.Object, appearance_class, "currentAppearance")
	window_appearance := send(^NS.Object, nswindow, "effectiveAppearance")
	send(nil, appearance_class, "setCurrentAppearance:", window_appearance)
	defer send(nil, appearance_class, "setCurrentAppearance:", saved)

	background := send(^NS.Object, ns_class("NSColor"), "windowBackgroundColor")
	srgb := send(^NS.Object, ns_class("NSColorSpace"), "sRGBColorSpace")
	background = send(^NS.Object, background, "colorUsingColorSpace:", srgb)
	if background == nil do return {}, true

	r, g, b, a: NS.Float
	send(nil, background, "getRed:green:blue:alpha:", &r, &g, &b, &a)
	return {u8(r * 255 + 0.5), u8(g * 255 + 0.5), u8(b * 255 + 0.5)}, true
}

// The material follows dui's light or dark theme, not the system's, so text stays readable on it.
vibrancy_sync :: proc(win: ^Window) {
	ui := win.ui
	if !ui.vibrancy do return

	background := ui.styles.background
	luminance := 0.2126 * f32(background.r) + 0.7152 * f32(background.g) + 0.0722 * f32(background.b)
	dark := luminance < 128
	if dark == win.vibrancy_dark && win.vibrancy_set {
		return
	}

	win.vibrancy_dark = dark
	win.vibrancy_set = true

	name := "NSAppearanceNameAqua"
	if dark do name = "NSAppearanceNameDarkAqua"

	appearance_class := ns_class("NSAppearance")
	appearance := send(^NS.Object, appearance_class, "appearanceNamed:", ns_str(name))
	nswindow := ns_window_of(win.window)
	send(nil, nswindow, "setAppearance:", appearance)
}

// Places a new window down and right of another, wrapping back to the top-left of the screen
// when it would run off, as AppKit cascades document windows.
@(private)
window_cascade :: proc(window, from: ^sdl.Window) {
	new_window := ns_window_of(window)
	from_window := ns_window_of(from)
	if new_window == nil || from_window == nil {
		return
	}

	top_left := send(NS.Point, from_window, "cascadeTopLeftFromPoint:", NS.Point{})
	_ = send(NS.Point, new_window, "cascadeTopLeftFromPoint:", top_left)
}

@(private = "file")
ns_window_of :: proc(window: ^sdl.Window) -> ^NS.Object {
	props := sdl.GetWindowProperties(window)
	return (^NS.Object)(sdl.GetPointerProperty(props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil))
}

// Shows the window's document as AppKit does: the edited dot and the file's proxy icon.
@(private)
shell_sync :: proc(win: ^Window) {
	dock_sync(win)
	status_sync(win)
	notify_sync(win)
	drag_out_sync(win)
	drop_sync(win)

	shell := &win.ui.shell
	doc := &shell.doc
	edited := doc.used && doc.edited
	path := ""
	if doc.used do path = doc.path
	if edited == shell.shown_edited && path == shell.shown_path {
		return
	}

	nswindow := ns_window_of(win.window)
	if nswindow == nil do return

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	if edited != shell.shown_edited {
		send(nil, nswindow, "setDocumentEdited:", NS.BOOL(edited))
		shell.shown_edited = edited
	}

	if path != shell.shown_path {
		if path == "" {
			send(nil, nswindow, "setRepresentedURL:", rawptr(nil))
		} else {
			send(nil, nswindow, "setRepresentedFilename:", ns_str(path))
		}
		delete(shell.shown_path)
		shell.shown_path = strings.clone(path)
	}
}

@(private = "file")
dock: struct {
	win:    ^Window,
	target: ^NS.Object,
	ctx:    runtime.Context,
	shown:  bool,
}

@(private = "file")
DOCK_RECENT_TAG :: 1000

@(private = "file")
on_dock_menu :: proc "c" (self: NS.id, cmd: NS.SEL, app: ^NS.Object) -> ^NS.Object {
	context = dock.ctx
	win := dock.win
	if win == nil do return nil

	shell := &win.ui.shell
	menu_alloc := send(^NS.Object, ns_class("NSMenu"), "alloc")
	menu := send(^NS.Object, menu_alloc, "initWithTitle:", ns_str(""))
	send(nil, menu, "autorelease")

	add :: proc(menu: ^NS.Object, title: string, tag: int) {
		item := send(^NS.Object, ns_class("NSMenuItem"), "alloc")
		item = send(
			^NS.Object,
			item,
			"initWithTitle:action:keyEquivalent:",
			ns_str(title),
			objc.sel_registerName("duiDock:"),
			ns_str(""),
		)
		send(nil, item, "setTarget:", dock.target)
		send(nil, item, "setTag:", NS.Integer(tag))
		send(nil, menu, "addItem:", item)
		send(nil, item, "release")
	}

	for path, path_idx in shell.recent {
		_, name := os.split_path(path)
		add(menu, name, DOCK_RECENT_TAG + path_idx)
	}

	if len(shell.recent) > 0 && len(shell.dock.items) > 0 {
		separator := send(^NS.Object, ns_class("NSMenuItem"), "separatorItem")
		send(nil, menu, "addItem:", separator)
	}

	for label, label_idx in shell.dock.items {
		add(menu, label, label_idx)
	}
	return menu
}

@(private = "file")
on_dock_pick :: proc "c" (self: NS.id, cmd: NS.SEL, item: ^NS.Object) {
	context = dock.ctx
	win := dock.win
	if win == nil do return

	ui := win.ui
	tag := int(send(NS.Integer, item, "tag"))
	if tag >= DOCK_RECENT_TAG {
		recent_idx := tag - DOCK_RECENT_TAG
		if recent_idx < len(ui.shell.recent) {
			shell_receive(ui, ui.shell.recent[recent_idx], false, {})
			shell_complete(ui)
			window_bring_back(win)
		}
	} else if tag < len(ui.shell.dock.items) {
		shell_menu_pick(ui, &ui.shell.dock, ui.shell.dock.items[tag])
	}

	window_wake(win)
}

@(private = "file")
on_dock_validate :: proc "c" (self: NS.id, cmd: NS.SEL, item: ^NS.Object) -> bool {
	context = dock.ctx
	win := dock.win
	if win == nil do return false

	tag := int(send(NS.Integer, item, "tag"))
	recent_idx := tag - DOCK_RECENT_TAG
	if tag >= DOCK_RECENT_TAG && recent_idx < len(win.ui.shell.recent) {
		return os.exists(win.ui.shell.recent[recent_idx])
	}

	return true
}

// The Dock icon's menu lists recent documents and the app's dock_menu_item items.
@(private = "file")
dock_install :: proc(win: ^Window) {
	dock.win = win
	dock.ctx = context
	if dock.target != nil do return

	delegate := send(^NS.Object, (^NS.Object)(AK.Application_sharedApplication()), "delegate")
	if delegate == nil do return

	class := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DuiDockTarget", 0)
	objc.class_addMethod(class, objc.sel_registerName("duiDock:"), objc.IMP(rawptr(on_dock_pick)), "v@:@")
	objc.class_addMethod(class, objc.sel_registerName("validateMenuItem:"), objc.IMP(rawptr(on_dock_validate)), "c@:@")
	objc.objc_registerClassPair(class)
	dock.target = (^NS.Object)(objc.class_createInstance(class, 0))

	selector := objc.sel_registerName("applicationDockMenu:")
	objc.class_replaceMethod(objc.object_getClass(delegate), selector, objc.IMP(rawptr(on_dock_menu)), "@@:@")
}

@(private = "file")
dock_sync :: proc(win: ^Window) {
	if dock.win != win do dock_install(win)

	shell := &win.ui.shell
	app := (^NS.Object)(AK.Application_sharedApplication())
	if shell.badge != shell.shown_badge {
		pool := NS.AutoreleasePool.alloc()->init()
		defer pool->drain()

		tile := send(^NS.Object, app, "dockTile")
		badge_label: ^NS.String
		if shell.badge != "" do badge_label = ns_str(shell.badge)
		send(nil, tile, "setBadgeLabel:", badge_label)
		delete(shell.shown_badge)
		shell.shown_badge = strings.clone(shell.badge)
	}

	if shell.attention != .None {
		// NSCriticalRequest is 0, NSInformationalRequest 10.
		kind := NS.UInteger(10)
		if shell.attention == .Critical do kind = 0
		shell.attention = .None
		if shell.attention_id != 0 {
			send(nil, app, "cancelUserAttentionRequest:", NS.Integer(shell.attention_id))
		}
		shell.attention_id = 0
		shell.attention_on = false

		if !send(bool, app, "isActive") || !win.ui.window_focused {
			// An informational request bounces once and has no id to cancel.
			shell.attention_id = int(send(NS.Integer, app, "requestUserAttention:", kind))
			shell.attention_on = true
		}
	}
}

@(private = "file")
status: struct {
	win:    ^Window,
	item:   ^NS.Object,
	target: ^NS.Object,
	ctx:    runtime.Context,
}

// Rebuilds the status item's menu as it opens: the app's items, then Quit.
@(private = "file")
on_status_menu :: proc "c" (self: NS.id, cmd: NS.SEL, menu: ^NS.Object) {
	context = status.ctx
	win := status.win
	if win == nil do return

	send(nil, menu, "removeAllItems")

	add :: proc(menu: ^NS.Object, title: string, action: string, target: ^NS.Object, tag: int) {
		item := send(^NS.Object, ns_class("NSMenuItem"), "alloc")
		selector := objc.sel_registerName(strings.clone_to_cstring(action, context.temp_allocator))
		item = send(^NS.Object, item, "initWithTitle:action:keyEquivalent:", ns_str(title), selector, ns_str(""))
		send(nil, item, "setTarget:", target)
		send(nil, item, "setTag:", NS.Integer(tag))
		send(nil, menu, "addItem:", item)
		send(nil, item, "release")
	}
	items := win.ui.shell.status.items
	for label, label_idx in items {
		add(menu, label, "duiStatus:", status.target, label_idx)
	}

	if len(items) > 0 {
		separator := send(^NS.Object, ns_class("NSMenuItem"), "separatorItem")
		send(nil, menu, "addItem:", separator)
	}
	add(menu, "Quit", "terminate:", nil, 0)
}

@(private = "file")
on_status_pick :: proc "c" (self: NS.id, cmd: NS.SEL, item: ^NS.Object) {
	context = status.ctx
	win := status.win
	if win == nil do return

	tag := int(send(NS.Integer, item, "tag"))
	status_menu := &win.ui.shell.status
	if tag < len(status_menu.items) {
		shell_menu_pick(win.ui, status_menu, status_menu.items[tag])
	}

	window_wake(win)
}

// The app's status item when its title is this.
@(private)
status_item_titled :: proc(title: string) -> ^NS.Object {
	if status.item == nil do return nil

	button := send(^NS.Object, status.item, "button")
	shown := send(^NS.String, button, "title")
	if shown == nil || shown->odinString() != title {
		return nil
	}

	return status.item
}

@(private = "file")
status_sync :: proc(win: ^Window) {
	shell := &win.ui.shell
	status.win = win
	status.ctx = context
	if shell.status_title == shell.shown_status do return

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	bar := send(^NS.Object, ns_class("NSStatusBar"), "systemStatusBar")
	if shell.status_title == "" {
		send(nil, bar, "removeStatusItem:", status.item)
		send(nil, status.item, "release")
		status.item = nil
	} else {
		if status.target == nil {
			class := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DuiStatusTarget", 0)
			objc.class_addMethod(class, objc.sel_registerName("duiStatus:"), objc.IMP(rawptr(on_status_pick)), "v@:@")
			objc.class_addMethod(
				class,
				objc.sel_registerName("menuNeedsUpdate:"),
				objc.IMP(rawptr(on_status_menu)),
				"v@:@",
			)
			objc.objc_registerClassPair(class)
			status.target = (^NS.Object)(objc.class_createInstance(class, 0))
		}
		if status.item == nil {
			// NSVariableStatusItemLength
			status.item = send(^NS.Object, bar, "statusItemWithLength:", f64(-1))
			send(nil, status.item, "retain")
			menu_alloc := send(^NS.Object, ns_class("NSMenu"), "alloc")
			menu := send(^NS.Object, menu_alloc, "initWithTitle:", ns_str(""))
			send(nil, menu, "setDelegate:", status.target)
			send(nil, status.item, "setMenu:", menu)
			send(nil, menu, "release")
		}

		button := send(^NS.Object, status.item, "button")
		send(nil, button, "setTitle:", ns_str(shell.status_title))
	}

	delete(shell.shown_status)
	shell.shown_status = strings.clone(shell.status_title)
}

// Switching to the app ends the Dock icon's bounce.
@(private)
shell_activated :: proc(win: ^Window) {
	shell := &win.ui.shell
	shell.attention_on = false
	if shell.attention_id == 0 do return

	app := (^NS.Object)(AK.Application_sharedApplication())
	send(nil, app, "cancelUserAttentionRequest:", NS.Integer(shell.attention_id))
	shell.attention_id = 0
}

// Names the process after the app, so the menu bar and AT read the app's name, not the binary's.
system_app_name :: proc(name: string) {
	if name == "" do return

	info := NS.ProcessInfo.processInfo()
	info->setProcessName(NS.String.alloc()->initWithOdinString(name))
}
