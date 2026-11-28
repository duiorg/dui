package sy_214

import "core:fmt"
import "core:os"
import "core:strings"
import "libs:dui"

State :: struct {
	last:         string,
	notes:        strings.Builder,
	sheet:        bool,
	frames:       int,
	tools_at:     f64,
	unread:       int,
	chosen:       int,
	files_denied: bool,
}

DROP_LABELS := [?]string{"Drop 0", "Drop 1", "Drop 2", "Drop 3", "Drop many"}

// The Tools menu gains an item this long after it first opens, as a runtime menu change.
LATE_ITEM_AFTER :: 1.0

app :: proc(ui: ^dui.Context, state: ^State) {
	state.frames += 1
	if len(dui.opened_files(ui)) > 0 {
		state.last = "Open"
	}
	if len(dui.opened_urls(ui)) > 0 {
		state.last = "URL"
	}
	dropped, _ := dui.dropped_files(ui)
	if len(dropped) > 0 {
		label_idx := min(len(dropped), len(DROP_LABELS) - 1)
		state.last = DROP_LABELS[label_idx]
	}
	// Positional game-style keys, only while no field takes typing.
	if ui.focus == 0 && dui.key_code_pressed(ui, .W) do state.last = "Moved up"
	if ui.focus == 0 && dui.key_code_pressed(ui, .A) do state.last = "Moved left"

	if dui.app_command(ui, .New) do state.last = "New"
	if dui.app_command(ui, .Open) do state.last = "Open"

	if paths, closed := dui.file_panel_result(ui); closed {
		state.chosen = len(paths)
		state.files_denied = dui.file_panel_error(ui) != ""
	}
	if _, clicked := dui.notification_clicked(ui); clicked {
		state.last = "Notification"
	}
	if dui.shortcut(ui, {.Alt}, .E) {
		state.last = "Insert Accent"
	}
	if dui.shortcut(ui, {.Cmd}, .Slash) {
		state.last = "Help shortcut"
	}
	if state.unread > 0 {
		dui.dock_badge(ui, fmt.tprint(state.unread))
	}
	if dui.dock_menu_item(ui, "Show Window") {
		state.last = "Show Window"
	}
	dui.status_item(ui, "Status")
	if dui.status_menu_item(ui, "Show Window") {
		state.last = "Show Window"
	}
	if state.unread > 0 {
		_ = dui.dock_menu_item(ui, fmt.tprintf("Unread: %d", state.unread))
	}

	if dui.column(ui, {padding = dui.all(8), gap = 12, width = dui.grow(), height = dui.grow()}) {
		if dui.menubar(ui, auto_hide = true) {
			if dui.menubar_menu(ui, "File") {
				if dui.menu_item(ui, "New", {shortcut = "⌘N"}) {
					state.last = "New"
				}
				if dui.menu_item(ui, "Open…", {shortcut = "⌘O"}) {
					state.last = "Open"
				}
				if dui.submenu(ui, "Open Recent") {
					for path in dui.recent_documents(ui) {
						_, name := os.split_path(path)
						if dui.menu_item(ui, name, {disabled = !os.exists(path)}) {
							state.last = "Open"
						}
					}
					dui.menu_separator(ui)
					if dui.menu_item(ui, "Clear Menu") {
						dui.clear_recent(ui)
						state.last = "Clear Menu"
					}
				}
				dui.menu_separator(ui)
				if dui.menu_item(ui, "Settings", {shortcut = "⌘,"}) {
					state.last = "Settings"
				}
				if dui.menu_item(ui, "Hide", {shortcut = "⌘H"}) {
					state.last = "Hide"
				}
				if dui.menu_item(ui, "Quit", {shortcut = "⌘Q"}) {
					state.last = "Quit"
				}
			}
			if dui.menubar_menu(ui, "Edit") {
				if dui.menu_item(ui, "Undo", {shortcut = "⌘Z"}) {
					state.last = "Undo"
				}
				if dui.menu_item(ui, "Copy", {shortcut = "⌘C"}) {
					state.last = "Copy"
				}
				if dui.menu_item(ui, "Paste", {shortcut = "⌘V"}) {
					state.last = "Paste"
				}
				if dui.menu_item(ui, "Insert Accent", {shortcut = "⌥E"}) {
					state.last = "Insert Accent"
				}
				dui.menu_separator(ui)
				if dui.menu_item(ui, "Emoji & Symbols", {shortcut = "⌃⌘Space"}) {
					state.last = "Emoji"
				}
				if dui.menu_item(ui, "Start Dictation") {
					state.last = "Dictation"
				}
			}
			if dui.menubar_menu(ui, "Tools") {
				if dui.menu_item(ui, "Show more") {
					state.last = "Show more"
				}
				if state.tools_at == 0 {
					state.tools_at = ui.time
				}
				if ui.time < state.tools_at + LATE_ITEM_AFTER {
					dui.wake(ui, state.tools_at + LATE_ITEM_AFTER)
				} else {
					if dui.menu_item(ui, "Late item") {
						state.last = "Late item"
					}
				}
			}
			if dui.menubar_menu(ui, "Window") {
				if dui.menu_item(ui, "Minimise", {shortcut = "⌘M"}) {
					state.last = "Minimise"
				}
			}
			if dui.menubar_menu(ui, "&Help") {
				if dui.menu_item(ui, "Help") {
					state.last = "Help"
				}
			}
		}

		dui.text(ui, fmt.tprintf("Last: %s", state.last))
		if state.chosen > 0 {
			dui.text(ui, fmt.tprintf("Chosen: %d", state.chosen))
		}
		if dui.notify_permission(ui) == .Denied {
			dui.text(ui, "Permission needed: turn on notifications for sy-214 in System Settings › Notifications.")
		}
		if state.files_denied {
			dui.text(ui, "Permission needed: sy-214 is not allowed to open files.")
		}
		dui.field(ui, &state.notes, {label = "Notes", width = dui.grow()})
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Show sheet").clicked {
				state.sheet = true
			}
			if dui.button(ui, "Notify").clicked {
				state.last = "Notify"
				// Provisional: no permission dialog, so test runs don't prompt the user.
				dui.notify_request(ui, provisional = true)
				dui.notify(ui, {id = "notice-1", title = "Notice", body = "Something happened.", thread = "notices"})
			}
			if dui.button(ui, "Unread").clicked {
				state.last = "Unread"
				state.unread = 3
			}
			if dui.button(ui, "Read").clicked {
				state.last = "Read"
				state.unread = 0
			}
			if dui.button(ui, "Request attention").clicked {
				state.last = "Request attention"
				dui.request_attention(ui)
			}
			if dui.button(ui, "Choose file").clicked {
				state.last = "Choose file"
				dui.show_file_panel(ui, {filters = {"txt"}, multiple = true})
			}
		}
	}

	if dui.dialog(ui, &state.sheet, {title = "Share", description = "A sheet over the window."}) {
		if dui.button(ui, "Close").clicked {
			state.sheet = false
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "sy-214", size = {720, 520}}, app, &state)
}
