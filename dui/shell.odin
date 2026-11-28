package dui

import "core:strings"

// What the OS hands the app outside its window's input: files and URLs to open (Finder, the
// Dock, `open`, URL schemes) and files dropped on the window.
@(private)
Shell :: struct {
	incoming:        [dynamic]Shell_Item,
	pending:         [dynamic]Shell_Item,
	opened:          [dynamic]string,
	urls:            [dynamic]string,
	dropped:         [dynamic]string,
	drop_at:         Vec2,
	doc:             Doc_State,
	shown_path:      string,
	shown_edited:    bool,
	close_requested: bool,
	close_now:       bool,
	badge:           string,
	shown_badge:     string,
	attention:       Attention,
	attention_id:    int,
	attention_on:    bool,
	dock:            Shell_Menu,
	status:          Shell_Menu,
	status_title:    string,
	shown_status:    string,
	recent:          [dynamic]string,
	recent_loaded:   bool,
	recent_changed:  bool,
	panel_open:      bool,
	panel_done:      bool,
	panel_closed:    bool,
	panel_pending:   [dynamic]string,
	panel_paths:     [dynamic]string,
	panel_error:     string,
	notify:          Notify_State,
	drag_out:        Drag_Out,
	drop:            Drop_State,
	hot_keys:        Hot_Keys,
}

// The system-wide shortcuts the app asks for each frame, and the presses the OS reported.
@(private)
Hot_Keys :: struct {
	keys:    [dynamic]Hot_Key,
	next:    [dynamic]Hot_Key,
	pressed: [dynamic]Hot_Key,
	now:     [dynamic]Hot_Key,
	changed: bool,
}

@(private)
Hot_Key :: struct {
	mods: Mods,
	key:  Key,
}

// The items of a menu the OS shows for the app, like the Dock icon's, as the app declared them
// last frame.
@(private)
Shell_Menu :: struct {
	items:  [dynamic]string,
	next:   [dynamic]string,
	picked: string,
	now:    string,
}

@(private)
Attention :: enum u8 {
	None,
	Informational,
	Critical,
}

// The Dock icon's badge this frame, a count or short text; none when not called.
dock_badge :: proc(ui: ^Context, text: string) {
	ui.shell.badge = tclone(ui, text)
}

// Bounces the Dock icon while the app is in the background: once, or until the user switches
// to the app when critical. Switching to the app cancels it.
request_attention :: proc(ui: ^Context, critical := false) {
	ui.shell.attention = .Informational
	if critical do ui.shell.attention = .Critical
}

// An item of the Dock icon's menu; true in the frame the user picks it.
dock_menu_item :: proc(ui: ^Context, label: string) -> bool {
	return shell_menu_item(ui, &ui.shell.dock, label)
}

// A status item in the menu bar showing title, while called each frame. Clicking it opens a
// menu of its status_menu_item items and Quit.
status_item :: proc(ui: ^Context, title: string) {
	ui.shell.status_title = tclone(ui, title)
}

// An item of the status item's menu; true in the frame the user picks it.
status_menu_item :: proc(ui: ^Context, label: string) -> bool {
	return shell_menu_item(ui, &ui.shell.status, label)
}

// A system-wide shortcut, registered with the OS while called each frame. It fires while
// another app is active too; true in the frame it is pressed.
global_shortcut :: proc(ui: ^Context, mods: Mods, key: Key) -> bool {
	hot := &ui.shell.hot_keys
	append(&hot.next, Hot_Key{mods, key})

	for pressed, pressed_idx in hot.now {
		if pressed == {mods, key} {
			unordered_remove(&hot.now, pressed_idx)
			return true
		}
	}
	return false
}

// Called by the host when the OS reports a registered global shortcut.
@(private)
hot_key_pressed :: proc(ui: ^Context, hot: Hot_Key) {
	append(&ui.shell.hot_keys.pressed, hot)
	ui.dirty = true
}

@(private)
shell_menu_item :: proc(ui: ^Context, menu: ^Shell_Menu, label: string) -> bool {
	append(&menu.next, tclone(ui, label))
	if menu.now != "" && menu.now == label {
		delete(menu.now, ui.allocator)
		menu.now = ""
		return true
	}

	return false
}

@(private)
shell_menu_begin :: proc(ui: ^Context, menu: ^Shell_Menu) {
	if menu.next == nil {
		menu.next = make([dynamic]string, 0, 8, ui.allocator)
	}
	clear(&menu.next)

	if menu.picked != "" {
		delete(menu.now, ui.allocator)
		menu.now = menu.picked
		menu.picked = ""
		ui.dirty = true
	}
}

// Keeps the frame's items for the OS to ask for between frames.
@(private)
shell_menu_end :: proc(ui: ^Context, menu: ^Shell_Menu) {
	same := len(menu.items) == len(menu.next)
	for label, label_idx in menu.next {
		if same && menu.items[label_idx] != label {
			same = false
		}
	}

	if same do return

	for label in menu.items {
		delete(label, ui.allocator)
	}
	clear(&menu.items)

	for label in menu.next {
		append(&menu.items, strings.clone(label, ui.allocator))
	}
}

// Called by the host when the user picks an item of the menu.
@(private)
shell_menu_pick :: proc(ui: ^Context, menu: ^Shell_Menu, label: string) {
	delete(menu.picked, ui.allocator)
	menu.picked = strings.clone(label, ui.allocator)
	ui.dirty = true
}

@(private)
shell_menu_destroy :: proc(ui: ^Context, menu: ^Shell_Menu) {
	for label in menu.items {
		delete(label, ui.allocator)
	}
	delete(menu.items)
	delete(menu.next)
	delete(menu.picked, ui.allocator)
	delete(menu.now, ui.allocator)
}

// Documents the app opened recently, newest first, for File > Open Recent and the Dock menu.
// Files the OS asks the app to open are noted by themselves.
recent_documents :: proc(ui: ^Context) -> []string {
	return ui.shell.recent[:]
}

// Notes a document as opened or saved just now.
note_recent :: proc(ui: ^Context, path: string) {
	shell := &ui.shell
	for item, item_idx in shell.recent {
		if item == path {
			delete(item, ui.allocator)
			ordered_remove(&shell.recent, item_idx)
			break
		}
	}

	inject_at(&shell.recent, 0, strings.clone(path, ui.allocator))
	for len(shell.recent) > MAX_RECENT {
		delete(pop(&shell.recent), ui.allocator)
	}
	shell.recent_changed = true
}

// Empties the recent documents, as File > Open Recent > Clear Menu does.
clear_recent :: proc(ui: ^Context) {
	for item in ui.shell.recent {
		delete(item, ui.allocator)
	}
	clear(&ui.shell.recent)
	ui.shell.recent_changed = true
}

@(private)
MAX_RECENT :: 10

@(private)
Shell_Item :: struct {
	kind: Shell_Kind,
	text: string,
	at:   Vec2,
}

@(private)
Shell_Kind :: enum u8 {
	Open,
	Url,
	Drop,
}

// Files the OS asked the app to open this frame: Finder double-clicks, Dock drops, `open`.
opened_files :: proc(ui: ^Context) -> []string {
	return ui.shell.opened[:]
}

// URLs of the app's schemes the OS asked it to open this frame.
opened_urls :: proc(ui: ^Context) -> []string {
	return ui.shell.urls[:]
}

// Files dropped on the window this frame, and where they landed.
dropped_files :: proc(ui: ^Context) -> (paths: []string, at: Vec2) {
	ui.shell.drop.files_read = true
	return ui.shell.dropped[:], ui.shell.drop_at
}

// A URL has a scheme before "://"; anything else the OS hands over is a path.
@(private)
is_url :: proc(text: string) -> bool {
	scheme, _, rest := strings.partition(text, "://")
	if scheme == "" do return false

	if rest == "" && !strings.has_suffix(text, "://") {
		return false
	}

	for char, char_idx in scheme {
		switch char {
		case 'a' ..= 'z', 'A' ..= 'Z':
		case '0' ..= '9', '+', '-', '.':
			if char_idx == 0 {
				return false
			}
		case:
			return false
		}
	}
	return true
}

// The host calls this for each file, URL or drop the OS delivered, then shell_complete once the
// batch is over; `window` is false for app-level requests.
@(private)
shell_receive :: proc(ui: ^Context, text: string, window: bool, at: Vec2) {
	item := Shell_Item {
		text = strings.clone(text, ui.allocator),
		at   = at,
	}

	switch {
	case window:
		item.kind = .Drop
	case is_url(text) && !strings.has_prefix(text, "file://"):
		item.kind = .Url
	}

	append(&ui.shell.pending, item)
}

@(private)
shell_complete :: proc(ui: ^Context) {
	append(&ui.shell.incoming, ..ui.shell.pending[:])
	clear(&ui.shell.pending)
	ui.dirty = true
}

@(private)
shell_frame_begin :: proc(ui: ^Context) {
	shell := &ui.shell
	clear(&shell.opened)
	clear(&shell.urls)
	clear(&shell.dropped)
	clip_watch_frame(ui)
	shell.doc.used = false
	shell.badge = ""
	shell.status_title = ""
	shell_menu_begin(ui, &shell.dock)
	shell_menu_begin(ui, &shell.status)

	hot := &shell.hot_keys
	if hot.next == nil {
		hot.keys = make([dynamic]Hot_Key, ui.allocator)
		hot.next = make([dynamic]Hot_Key, ui.allocator)
		hot.pressed = make([dynamic]Hot_Key, ui.allocator)
		hot.now = make([dynamic]Hot_Key, ui.allocator)
	}
	clear(&hot.next)
	clear(&hot.now)
	append(&hot.now, ..hot.pressed[:])
	clear(&hot.pressed)

	for item in shell.incoming {
		text := tclone(ui, item.text)
		delete(item.text, ui.allocator)
		switch item.kind {
		case .Open:
			append(&shell.opened, text)
			note_recent(ui, text)
		case .Url:
			append(&shell.urls, text)
		case .Drop:
			append(&shell.dropped, text)
			shell.drop_at = item.at
		}
	}
	clear(&shell.incoming)

	clear(&shell.panel_paths)
	shell.panel_closed = shell.panel_done
	shell.panel_done = false
	for path in shell.panel_pending {
		append(&shell.panel_paths, tclone(ui, path))
		delete(path, ui.allocator)
	}
	clear(&shell.panel_pending)
	notify_frame_begin(ui)

	delivered_count := len(shell.opened) + len(shell.urls) + len(shell.dropped)
	if delivered_count > 0 || shell.panel_closed {
		ui.dirty = true
	}
}

@(private)
shell_destroy :: proc(ui: ^Context) {
	shell := &ui.shell
	for item in shell.incoming {
		delete(item.text, ui.allocator)
	}
	for item in shell.pending {
		delete(item.text, ui.allocator)
	}
	delete(shell.incoming)
	delete(shell.pending)
	delete(shell.shown_path)
	delete(shell.shown_badge)
	shell_menu_destroy(ui, &shell.dock)
	shell_menu_destroy(ui, &shell.status)
	delete(shell.shown_status)
	for item in shell.recent {
		delete(item, ui.allocator)
	}
	delete(shell.recent)
	shell_doc_destroy(ui)
	for path in shell.panel_pending {
		delete(path, ui.allocator)
	}
	delete(shell.panel_pending)
	delete(shell.panel_paths)
	delete(shell.panel_error, ui.allocator)
	delete(shell.opened)
	delete(shell.urls)
	delete(shell.dropped)
	notify_destroy(ui)
	drag_out_destroy(ui)
	delete(shell.hot_keys.keys)
	delete(shell.hot_keys.next)
	delete(shell.hot_keys.pressed)
	delete(shell.hot_keys.now)
}

@(private)
has_modal_layer :: proc(ui: ^Context) -> bool {
	for layer in ui.open_layers {
		if layer.modal do return true
	}
	return false
}

@(private)
shell_frame_end :: proc(ui: ^Context) {
	shell_menu_end(ui, &ui.shell.dock)
	shell_menu_end(ui, &ui.shell.status)
	drop_frame_end(ui)

	hot := &ui.shell.hot_keys
	same := len(hot.keys) == len(hot.next)
	for key, key_idx in hot.next {
		if same && hot.keys[key_idx] != key {
			same = false
		}
	}

	if !same {
		clear(&hot.keys)
		append(&hot.keys, ..hot.next[:])
		hot.changed = true
	}
}
