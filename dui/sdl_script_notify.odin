#+build darwin
#+private
package dui

import "base:intrinsics"
import "core:fmt"
import "core:strings"
import "core:sync"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"

@(private = "file")
send :: intrinsics.objc_send

// Steps that read the notification centre ask again until it answers as wanted or this passes.
@(private = "file")
NOTIFY_WAIT_SECONDS :: 3

@(private = "file")
wait: struct {
	until: f64,
	gen:   int,
	asked: bool,
}

@(private = "file")
presented: struct {
	options: NS.UInteger,
	got:     bool,
}

@(private = "file")
on_presented :: proc "c" (user: rawptr, options: NS.UInteger) {
	presented = {options, true}
}

@(private = "file")
on_handled :: proc "c" (user: rawptr) {}

@(private = "file")
again :: proc(host: ^Sdl_Host) {
	host.script.at -= 1
	host.script.wait_until = now(host) + 0.05
}

@(private = "file")
waiting :: proc(host: ^Sdl_Host) -> bool {
	return now(host) < wait.until
}

// The app's delivered notifications, fetched again on each call; false while the centre has not
// answered and there is time left.
@(private = "file")
fetch :: proc(host: ^Sdl_Host) -> (list: ^NS.Object, ok: bool) {
	sync.lock(&notify_os.lock)
	gen := notify_os.delivered_gen
	list = notify_os.delivered
	sync.unlock(&notify_os.lock)

	if wait.until == 0 {
		wait.until = now(host) + NOTIFY_WAIT_SECONDS
	}

	if !wait.asked {
		wait.asked = true
		wait.gen = gen
		notify_query_delivered()
		again(host)
		return nil, false
	}

	if gen == wait.gen {
		if waiting(host) {
			again(host)
			return nil, false
		}
		return nil, true
	}

	wait.asked = false
	return list, true
}

@(private = "file")
note_text :: proc(note: ^NS.Object) -> (title, body: string) {
	request := send(^NS.Object, note, "request")
	content := send(^NS.Object, request, "content")
	title = send(^NS.String, content, "title")->odinString()
	body = send(^NS.String, content, "body")->odinString()
	return title, body
}

@(private = "file")
note_count :: proc(list: ^NS.Object) -> int {
	if list == nil do return 0

	return int(send(NS.UInteger, list, "count"))
}

@(private = "file")
note_at :: proc(list: ^NS.Object, at: int) -> ^NS.Object {
	return send(^NS.Object, list, "objectAtIndex:", NS.UInteger(at))
}

@(private = "file")
note_titled :: proc(list: ^NS.Object, want: string) -> ^NS.Object {
	for note_idx in 0 ..< note_count(list) {
		note := note_at(list, note_idx)
		title, _ := note_text(note)
		if title == want do return note
	}

	return nil
}

@(private = "file")
notes_dump :: proc(list: ^NS.Object) -> string {
	if note_count(list) == 0 do return "none"

	parts := make([dynamic]string, context.temp_allocator)
	for note_idx in 0 ..< note_count(list) {
		note := note_at(list, note_idx)
		title, body := note_text(note)
		append(&parts, fmt.tprintf("%s|%s", title, body))
	}

	return strings.join(parts[:], ", ", context.temp_allocator)
}

@(private = "file")
notes_match :: proc(list: ^NS.Object, want: string) -> bool {
	if want == "none" do return note_count(list) == 0

	want_title, _, want_body := strings.partition(want, "|")
	for note_idx in 0 ..< note_count(list) {
		note := note_at(list, note_idx)
		title, body := note_text(note)
		if title == want_title && (want_body == "" || text_matches(body, want_body)) {
			return true
		}
	}

	return false
}

script_notify :: proc(host: ^Sdl_Host, command, arg: string) {
	step := fmt.tprintf("%s:%s", command, arg)
	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	if notify_center() == nil {
		report(host, false, step, "the app has no bundle, so it has no notification centre (set bundle: true)")
		return
	}

	switch command {
	case "notify-remove":
		remove_notifications(&host.ui, arg)
		wake_frame(host)
	case "notify-clear":
		if arg != "all" {
			report(host, false, step, "want notify-clear:all")
			return
		}
		clear_notifications(&host.ui)
		wake_frame(host)
	case "expect-notification":
		list, ok := fetch(host)
		if !ok do return

		matched := notes_match(list, arg)
		if !matched && waiting(host) {
			again(host)
			return
		}

		wait = {}
		report(host, matched, step, notes_dump(list))
	case "notify-click", "expect-banner":
		list, ok := fetch(host)
		if !ok do return

		note: ^NS.Object
		if command == "notify-click" {
			note = note_titled(list, arg)
		} else if note_count(list) > 0 {
			note = note_at(list, note_count(list) - 1)
		}

		if note == nil && waiting(host) {
			again(host)
			return
		}

		wait = {}
		if note == nil {
			report(host, false, step, fmt.tprintf("no delivered notification: %s", notes_dump(list)))
			return
		}

		if command == "notify-click" {
			notify_click(host, note, step)
		} else {
			notify_banner(host, note, arg, step)
		}
	}
}

// What the OS does when the user clicks the notification: tell the app's delegate, then
// activate the app.
@(private = "file")
notify_click :: proc(host: ^Sdl_Host, note: ^NS.Object, step: string) {
	response_class := (^NS.Object)(objc.objc_lookUpClass("UNNotificationResponse"))
	make_response := objc.sel_registerName("responseWithNotification:actionIdentifier:")
	if !send(bool, response_class, "respondsToSelector:", make_response) {
		report(host, false, step, "this macOS has no way to make a notification response")
		return
	}

	action := NS.String.alloc()->initWithOdinString("com.apple.UNNotificationDefaultActionIdentifier")->autorelease()
	response := send(^NS.Object, response_class, "responseWithNotification:actionIdentifier:", note, action)

	@(static) handled: ^NS.Block
	if handled == nil do handled = NS.Block.createGlobal(nil, on_handled)

	send(
		nil,
		notify_os.delegate,
		"userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:",
		notify_os.center,
		response,
		handled,
	)

	inject_at(&host.script.steps, host.script.at, strings.clone("app:activate"))
}

// The OS asks the app's delegate how to present a notification only while the app is active;
// otherwise it shows the banner.
@(private = "file")
notify_banner :: proc(host: ^Sdl_Host, note: ^NS.Object, want, step: string) {
	got := "shown"
	if host.ui.window_focused {
		@(static) capture: ^NS.Block
		if capture == nil do capture = NS.Block.createGlobalWithParam(nil, on_presented)

		presented = {}
		send(
			nil,
			notify_os.delegate,
			"userNotificationCenter:willPresentNotification:withCompletionHandler:",
			notify_os.center,
			note,
			capture,
		)

		if presented.got && presented.options & UN_PRESENT_BANNER == 0 {
			got = "none"
		}
	}

	report(host, got == want, step, got)
}

script_permission :: proc(host: ^Sdl_Host, arg: string) {
	step := fmt.tprintf("permission:%s", arg)
	name, _, state := strings.partition(arg, "=")
	if state != "deny" && state != "allow" {
		report(host, false, step, "want name=deny or name=allow")
		return
	}

	switch name {
	case "notifications":
		// A test can't answer the OS prompt, so it answers for the user.
		notify_os.denied = state == "deny"
		wake_frame(host)
	case "files":
		file_panel_denied = state == "deny"
	case:
		report(host, false, step, fmt.tprintf("dui has no %s permission", name))
	}
}
