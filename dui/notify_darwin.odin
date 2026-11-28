#+build darwin
#+private
package dui

import "base:intrinsics"
import "base:runtime"
import "core:strings"
import "core:sync"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import "core:time"
import sdl "libs/sdl3"

@(require) foreign import un_lib "system:UserNotifications.framework"

@(private = "file")
send :: intrinsics.objc_send

// UNAuthorizationOption and UNNotificationPresentationOption bits.
@(private = "file")
UN_BADGE :: 1 << 0
@(private = "file")
UN_SOUND :: 1 << 1
@(private = "file")
UN_ALERT :: 1 << 2
@(private = "file")
UN_PROVISIONAL :: 1 << 6
UN_PRESENT_LIST :: 1 << 3
UN_PRESENT_BANNER :: 1 << 4

// UserNotifications answers on its own threads; those fields are under lock.
Notify_Os :: struct {
	lock:          sync.Mutex,
	center:        ^NS.Object,
	delegate:      ^NS.Object,
	win:           ^Window,
	answer:        int,
	clicked:       [dynamic]string,
	delivered:     ^NS.Object,
	delivered_gen: int,
	// What dui asked the OS for, and a denial set by tests, as the user would answer.
	asked:         string,
	denied:        bool,
}

notify_os: Notify_Os

@(private = "file")
class_of :: proc(name: cstring) -> ^NS.Object {
	return (^NS.Object)(objc.objc_lookUpClass(name))
}

@(private = "file")
nsstr :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
block_invoke :: proc(block: ^NS.Object, arg: NS.UInteger) {
	Literal :: struct {
		isa:      rawptr,
		flags:    u32,
		reserved: u32,
		invoke:   proc "c" (block: ^NS.Object, arg: NS.UInteger),
	}
	if block != nil {
		(^Literal)(block).invoke(block, arg)
	}
}

@(private = "file")
on_auth :: proc "c" (user: rawptr, granted: NS.BOOL) {
	context = runtime.default_context()
	sync.guard(&notify_os.lock)
	notify_os.answer = 2
	if bool(granted) do notify_os.answer = 1
	if notify_os.win != nil do window_wake(notify_os.win)
}

@(private = "file")
on_delivered :: proc "c" (user: rawptr, list: ^NS.Object) {
	context = runtime.default_context()
	sync.guard(&notify_os.lock)
	if list != nil do send(nil, list, "retain")
	if notify_os.delivered != nil {
		send(nil, notify_os.delivered, "release")
	}
	notify_os.delivered = list
	notify_os.delivered_gen += 1
}

@(private = "file")
auth_block, delivered_block: ^NS.Block

// The app shows its own notifications while focused only when they asked to be shown.
@(private = "file")
on_will_present :: proc "c" (self: NS.id, cmd: NS.SEL, center, notification: ^NS.Object, handler: ^NS.Object) {
	context = runtime.default_context()
	request := send(^NS.Object, notification, "request")
	content := send(^NS.Object, request, "content")
	user_info := send(^NS.Object, content, "userInfo")
	show := send(^NS.Object, user_info, "objectForKey:", nsstr("dui.show"))
	options: NS.UInteger = UN_PRESENT_LIST
	if show != nil && send(bool, show, "boolValue") {
		options |= UN_PRESENT_BANNER | UN_SOUND
	}
	block_invoke(handler, options)
}

@(private = "file")
on_response :: proc "c" (self: NS.id, cmd: NS.SEL, center, response: ^NS.Object, handler: ^NS.Object) {
	context = runtime.default_context()
	notification := send(^NS.Object, response, "notification")
	request := send(^NS.Object, notification, "request")
	id := send(^NS.String, request, "identifier")
	{
		sync.guard(&notify_os.lock)
		append(&notify_os.clicked, strings.clone(id->odinString()))
		if notify_os.win != nil do window_wake(notify_os.win)
	}
	block_invoke(handler, 0)
}

// The notification centre, or nil when the app has no bundle: UserNotifications aborts then.
notify_center :: proc() -> ^NS.Object {
	if notify_os.center != nil do return notify_os.center

	bundle := send(^NS.Object, class_of("NSBundle"), "mainBundle")
	if send(^NS.String, bundle, "bundleIdentifier") == nil {
		return nil
	}

	class := class_of("UNUserNotificationCenter")
	if class == nil do return nil

	delegate_class := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DuiNotifyDelegate", 0)
	objc.class_addMethod(
		delegate_class,
		objc.sel_registerName("userNotificationCenter:willPresentNotification:withCompletionHandler:"),
		objc.IMP(rawptr(on_will_present)),
		"v@:@@@?",
	)
	objc.class_addMethod(
		delegate_class,
		objc.sel_registerName("userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:"),
		objc.IMP(rawptr(on_response)),
		"v@:@@@?",
	)
	objc.class_addProtocol(delegate_class, objc.objc_getProtocol("UNUserNotificationCenterDelegate"))
	objc.objc_registerClassPair(delegate_class)
	notify_os.delegate = (^NS.Object)(objc.class_createInstance(delegate_class, 0))

	notify_os.center = send(^NS.Object, class, "currentNotificationCenter")
	send(nil, notify_os.center, "retain")
	send(nil, notify_os.center, "setDelegate:", notify_os.delegate)
	auth_block = NS.Block.createGlobalWithParam(nil, on_auth)
	delivered_block = NS.Block.createGlobalWithParam(nil, on_delivered)
	return notify_os.center
}

// Asks for the delivered notifications; they arrive in notify_os.delivered.
notify_query_delivered :: proc() -> bool {
	center := notify_center()
	if center == nil do return false

	send(nil, center, "getDeliveredNotificationsWithCompletionHandler:", delivered_block)
	return true
}

NOTIFY_CLEAR_TRIES :: 100

// Takes the app's notifications out of the notification centre and waits until it has.
notify_clear_now :: proc() {
	center := notify_center()
	if center == nil do return

	send(nil, center, "removeAllDeliveredNotifications")
	asked_gen := notify_os.delivered_gen
	notify_query_delivered()
	for _ in 0 ..< NOTIFY_CLEAR_TRIES {
		sync.lock(&notify_os.lock)
		done := notify_os.delivered_gen != asked_gen
		sync.unlock(&notify_os.lock)
		if done do return

		time.sleep(10 * time.Millisecond)
	}
}

@(private = "file")
drop_posts :: proc(win: ^Window) {
	state := &win.ui.shell.notify
	for note in state.posts {
		notify_free(win.ui, note)
	}
	clear(&state.posts)
}

notify_sync :: proc(win: ^Window) {
	ui := win.ui
	state := &ui.shell.notify
	notify_os.win = win
	nothing_queued := !state.ask && len(state.posts) == 0 && len(state.removes) == 0 && !state.clear
	if nothing_queued && !notify_os.denied && notify_os.center == nil {
		return
	}

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	if state.ask {
		state.ask = false
		center := notify_center()
		if center == nil {
			state.permission = .Unavailable
		} else {
			options := NS.UInteger(UN_ALERT | UN_SOUND | UN_BADGE)
			if state.provisional do options |= UN_PROVISIONAL
			notify_os.asked = "notifications"
			send(nil, center, "requestAuthorizationWithOptions:completionHandler:", options, auth_block)
		}
	}

	sync.lock(&notify_os.lock)
	answer := notify_os.answer
	notify_os.answer = 0
	clicked := notify_os.clicked
	notify_os.clicked = nil
	sync.unlock(&notify_os.lock)

	if answer != 0 {
		state.permission = .Denied
		if answer == 1 do state.permission = .Granted
		ui.dirty = true
	}
	if notify_os.denied && state.permission != .Denied {
		state.permission = .Denied
		ui.dirty = true
	}
	if state.permission == .Denied || state.permission == .Unavailable {
		drop_posts(win)
	}

	center := notify_os.center
	if state.permission == .Granted && center != nil {
		for note in state.posts {
			alloc_content := send(^NS.Object, class_of("UNMutableNotificationContent"), "alloc")
			content := send(^NS.Object, alloc_content, "init")
			send(nil, content, "setTitle:", nsstr(note.title))
			send(nil, content, "setBody:", nsstr(note.body))
			if note.thread != "" {
				send(nil, content, "setThreadIdentifier:", nsstr(note.thread))
			}
			show := send(^NS.Object, class_of("NSNumber"), "numberWithBool:", NS.BOOL(note.show_when_focused))
			info := send(^NS.Object, class_of("NSDictionary"), "dictionaryWithObject:forKey:", show, nsstr("dui.show"))
			send(nil, content, "setUserInfo:", info)
			id := note.id
			if id == "" {
				uuid := send(^NS.Object, class_of("NSUUID"), "UUID")
				uuid_string := send(^NS.String, uuid, "UUIDString")
				id = uuid_string->odinString()
			}
			request_id := nsstr(id)
			request := send(
				^NS.Object,
				class_of("UNNotificationRequest"),
				"requestWithIdentifier:content:trigger:",
				request_id,
				content,
				rawptr(nil),
			)
			send(nil, center, "addNotificationRequest:withCompletionHandler:", request, rawptr(nil))
			send(nil, content, "release")
		}
		drop_posts(win)
	}

	if (len(state.removes) > 0 || state.clear) && center == nil {
		center = notify_center()
	}
	if len(state.removes) > 0 {
		if center != nil {
			ids := make([]NS.id, len(state.removes), context.temp_allocator)
			for id, id_idx in state.removes {
				ids[id_idx] = nsstr(id)
			}
			list := NS.Array.arrayWithObjects(raw_data(ids), NS.UInteger(len(ids)))
			send(nil, center, "removeDeliveredNotificationsWithIdentifiers:", list)
		}
		for id in state.removes {
			delete(id, ui.allocator)
		}
		clear(&state.removes)
	}
	if state.clear {
		state.clear = false
		if center != nil {
			send(nil, center, "removeAllDeliveredNotifications")
		}
	}

	// Clicking a notification activates the app; dui brings forward the window it belongs to.
	for id in clicked {
		delete(state.click_pending, ui.allocator)
		state.click_pending = strings.clone(id, ui.allocator)
		delete(id)
		window_bring_back(win)
		window_props := sdl.GetWindowProperties(win.window)
		window := (^NS.Object)(sdl.GetPointerProperty(window_props, sdl.PROP_WINDOW_COCOA_WINDOW_POINTER, nil))
		if window != nil {
			send(nil, window, "makeKeyAndOrderFront:", rawptr(nil))
		}
		ui.dirty = true
	}
	delete(clicked)
}
