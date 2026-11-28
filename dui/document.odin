#+build !js
package dui

import "base:intrinsics"
import "core:os"
import "core:strings"
import "core:sys/posix"
import sdl "libs/sdl3"

Document_Change :: enum u8 {
	None,
	// The file was moved or renamed; document_path has where it is now.
	Moved,
	// Another app changed the file.
	Modified,
	// The file was deleted.
	Deleted,
	// With autosave on, the edits are due to be saved to the file.
	Autosave,
}

// The window's document, called every frame with the file it shows ("" while untitled) and
// whether it has unsaved changes. The window shows the edited dot in its close button and the
// file as its proxy icon, and closing an edited document only sets close_requested. Returns what
// happened to the file since the last frame.
document :: proc(ui: ^Context, path: string, edited: bool, autosave := false) -> Document_Change {
	doc := &ui.shell.doc
	doc.used = true
	if path != doc.given {
		doc_open(ui, path)
	}
	if edited && !doc.edited {
		doc.edited_at = ui.time
	}
	doc.edited = edited

	if change := doc_check(ui); change != .None {
		return change
	}

	if autosave && edited && doc.fd > 0 {
		due := doc.edited_at + AUTOSAVE_AFTER
		if ui.time >= due {
			doc.edited_at = ui.time
			return .Autosave
		}
		wake(ui, due)
	}
	return .None
}

// Where the window's document is now; it follows moves and renames in the Finder.
document_path :: proc(ui: ^Context) -> string {
	return ui.shell.doc.path
}

// Writes data to the document's file in place, so it keeps following the file, and notes the
// write as the app's own change.
document_save :: proc(ui: ^Context, data: []u8) -> bool {
	doc := &ui.shell.doc
	if doc.path == "" do return false

	file, err := os.open(doc.path, {.Write, .Create, .Trunc})
	if err != nil do return false

	_, write_err := os.write(file, data)
	os.close(file)
	if doc.fd <= 0 {
		doc_open(ui, doc.given)
	}
	doc_remember(doc)
	return write_err == nil
}

// True once after the user asked to close the window while its document had unsaved changes;
// ask to save, then call close_window or keep the window open.
close_requested :: proc(ui: ^Context) -> bool {
	if ui.shell.close_requested {
		ui.shell.close_requested = false
		return true
	}
	return false
}

// Closes the window as its close button would, without asking about unsaved changes.
close_window :: proc(ui: ^Context) {
	ui.shell.close_now = true
	if ui.host.wake != nil {
		ui.host.wake(ui.host.user)
	}
}

@(private)
AUTOSAVE_AFTER :: 1.0

@(private)
DOC_POLL_MS :: 400

@(private)
Doc_State :: struct {
	given:     string,
	path:      string,
	fd:        posix.FD,
	edited:    bool,
	edited_at: f64,
	used:      bool,
	sig:       u64,
	deleted:   bool,
	timer:     sdl.TimerID,
}

@(private)
doc_open :: proc(ui: ^Context, path: string) {
	doc := &ui.shell.doc
	doc_close(doc)
	doc.given = strings.clone(path)
	doc.path = strings.clone(path)
	doc.deleted = false
	if path == "" do return

	cpath := strings.clone_to_cstring(path, context.temp_allocator)
	doc.fd = posix.open(cpath, transmute(posix.O_Flags)i32(O_EVTONLY))
	if doc.fd <= 0 do return

	if real, ok := fd_path(doc.fd); ok {
		delete(doc.path)
		doc.path = strings.clone(real)
	}
	doc_remember(doc)
	if doc.timer == 0 {
		doc.timer = sdl.AddTimer(DOC_POLL_MS, doc_poll, doc)
	}
}

@(private)
doc_close :: proc(doc: ^Doc_State) {
	if doc.fd > 0 {
		posix.close(doc.fd)
	}
	doc.fd = -1
	delete(doc.given)
	delete(doc.path)
	doc.given = ""
	doc.path = ""
}

@(private)
doc_destroy :: proc(doc: ^Doc_State) {
	if doc.timer != 0 {
		_ = sdl.RemoveTimer(doc.timer)
	}
	doc.timer = 0
	doc_close(doc)
}

@(private = "file")
O_EVTONLY :: 0x8000

@(private = "file")
F_GETPATH :: 50

@(private = "file")
fd_path :: proc(fd: posix.FD) -> (string, bool) {
	buf: [posix.PATH_MAX]u8
	if posix.fcntl(fd, posix.FCNTL_Cmd(F_GETPATH), &buf[0]) < 0 {
		return "", false
	}
	return strings.clone_from_cstring(cstring(&buf[0]), context.temp_allocator), true
}

// What identifies the file's state for spotting changes: content time and size, links, path.
@(private = "file")
fd_sig :: proc "contextless" (fd: posix.FD) -> u64 {
	info: posix.stat_t
	if posix.fstat(fd, &info) != .OK do return 0

	buf: [posix.PATH_MAX]u8
	path_hash: u64
	if posix.fcntl(fd, posix.FCNTL_Cmd(F_GETPATH), &buf[0]) >= 0 {
		path_cstring := cstring(&buf[0])
		path_hash = hash_string(string(path_cstring))
	}
	sig := mix(u64(info.st_mtim.tv_sec), u64(info.st_mtim.tv_nsec))
	sig = mix(sig, u64(info.st_size))
	sig = mix(sig, u64(info.st_nlink))
	return mix(sig, path_hash)
}

@(private = "file")
doc_remember :: proc(doc: ^Doc_State) {
	if doc.fd <= 0 do return

	intrinsics.atomic_store(&doc.sig, fd_sig(doc.fd))
}

// Runs on SDL's timer thread: wakes the loop when the file changed, for doc_check to look.
@(private = "file")
doc_poll :: proc "c" (user: rawptr, timer: sdl.TimerID, interval: u32) -> u32 {
	doc := (^Doc_State)(user)
	fd := intrinsics.atomic_load(&doc.fd)
	if fd > 0 && fd_sig(fd) != intrinsics.atomic_load(&doc.sig) && shell_wake_event != 0 {
		event: sdl.Event
		event.type = sdl.EventType(shell_wake_event)
		_ = sdl.PushEvent(&event)
	}
	return interval
}

@(private = "file")
doc_check :: proc(ui: ^Context) -> Document_Change {
	doc := &ui.shell.doc
	if doc.fd <= 0 || doc.deleted {
		return .None
	}

	sig := fd_sig(doc.fd)
	if sig == intrinsics.atomic_load(&doc.sig) {
		return .None
	}

	intrinsics.atomic_store(&doc.sig, sig)

	// Apps that save by replacing the file leave this one unlinked and a new one at the path.
	info: posix.stat_t
	if posix.fstat(doc.fd, &info) == .OK && info.st_nlink == 0 {
		if os.exists(doc.path) {
			doc_open(ui, strings.clone(doc.path, context.temp_allocator))
			return .Modified
		}
		doc.deleted = true
		return .Deleted
	}
	real, ok := fd_path(doc.fd)
	if ok && real != doc.path {
		delete(doc.path)
		delete(doc.given)
		doc.path = strings.clone(real)
		doc.given = strings.clone(real)
		return .Moved
	}
	return .Modified
}

@(private)
shell_wake_event: u32

@(private)
shell_doc_destroy :: proc(ui: ^Context) {
	doc_destroy(&ui.shell.doc)
}
