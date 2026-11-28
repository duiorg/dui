package dui

import "core:strings"

// A notification for the OS notification centre. Posting one with the id of an earlier one
// replaces it.
Notification :: struct {
	id:                string,
	title:             string,
	body:              string,
	// Notifications with the same thread are grouped together.
	thread:            string,
	// Shows the banner even while the app's window is focused, which the OS otherwise skips.
	show_when_focused: bool,
}

Notify_Permission :: enum u8 {
	Not_Asked,
	Asking,
	Granted,
	Denied,
	// The app can't post: it has no bundle, or the platform has no notification centre.
	Unavailable,
}

@(private)
Notify_State :: struct {
	permission:    Notify_Permission,
	ask:           bool,
	provisional:   bool,
	posts:         [dynamic]Notification,
	removes:       [dynamic]string,
	clear:         bool,
	click_pending: string,
	clicked:       string,
	click_fresh:   bool,
}

// Asks the user once for permission to post notifications; call it when the app first has
// something worth notifying about, not at launch. Provisional asks without a dialog: the
// notifications go quietly to the notification centre until the user chooses to keep them.
notify_request :: proc(ui: ^Context, provisional := false) {
	state := &ui.shell.notify
	if state.permission != .Not_Asked do return

	when ODIN_OS != .Darwin {
		state.permission = .Unavailable
		return
	}
	state.permission = .Asking
	state.ask = true
	state.provisional = provisional
}

// What the user allowed. Denied is the user's choice; tell them where to turn notifications on.
notify_permission :: proc(ui: ^Context) -> Notify_Permission {
	return ui.shell.notify.permission
}

// Posts a notification, asking for permission first if the app hasn't. Dropped when denied.
notify :: proc(ui: ^Context, note: Notification) {
	state := &ui.shell.notify
	notify_request(ui)
	if state.permission == .Denied || state.permission == .Unavailable {
		return
	}

	owned_note := Notification {
		id                = clone(ui, note.id),
		title             = clone(ui, note.title),
		body              = clone(ui, note.body),
		thread            = clone(ui, note.thread),
		show_when_focused = note.show_when_focused,
	}
	append(&state.posts, owned_note)
}

// The id of the notification the user clicked, in the frame after; the OS brings the app forward
// and dui its window.
notification_clicked :: proc(ui: ^Context) -> (id: string, clicked: bool) {
	state := &ui.shell.notify
	return state.clicked, state.click_fresh
}

// Takes the app's delivered notifications with these ids out of the notification centre.
remove_notifications :: proc(ui: ^Context, ids: ..string) {
	for id in ids {
		append(&ui.shell.notify.removes, clone(ui, id))
	}
}

// Takes all of the app's delivered notifications out of the notification centre, from earlier
// runs too.
clear_notifications :: proc(ui: ^Context) {
	ui.shell.notify.clear = true
}

@(private = "file")
clone :: proc(ui: ^Context, text: string) -> string {
	if len(text) == 0 do return ""

	return strings.clone(text, ui.allocator)
}

@(private)
notify_frame_begin :: proc(ui: ^Context) {
	state := &ui.shell.notify
	state.click_fresh = false
	state.clicked = ""
	if state.click_pending != "" {
		state.clicked = tclone(ui, state.click_pending)
		delete(state.click_pending, ui.allocator)
		state.click_pending = ""
		state.click_fresh = true
		ui.dirty = true
	}
}

@(private)
notify_free :: proc(ui: ^Context, note: Notification) {
	delete(note.id, ui.allocator)
	delete(note.title, ui.allocator)
	delete(note.body, ui.allocator)
	delete(note.thread, ui.allocator)
}

@(private)
notify_destroy :: proc(ui: ^Context) {
	state := &ui.shell.notify
	for note in state.posts {
		notify_free(ui, note)
	}
	delete(state.posts)
	for id in state.removes {
		delete(id, ui.allocator)
	}
	delete(state.removes)
	delete(state.click_pending, ui.allocator)
}
