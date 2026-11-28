#+build darwin
#+private
package dui

import "base:intrinsics"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import NS "core:sys/darwin/Foundation"
import objc "core:sys/darwin/ObjectiveC"
import "core:sys/posix"
import AK "vendor:darwin/AppKit"

@(private = "file")
send :: intrinsics.objc_send

// macOS runs one instance of an app and hands it what a second launch was asked to open. An
// unbundled binary gets none of that from LaunchServices, so dui does it: the first instance
// holds a lock keyed by the app's state folder, and later ones post their files to it and quit.
@(private = "file")
instance: struct {
	key:      string,
	win:      ^Window,
	observer: ^NS.Object,
	ctx:      runtime.Context,
	lock:     posix.FD,
}

@(private = "file")
ns_text :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
notification_name :: proc() -> ^NS.String {
	return ns_text(fmt.tprintf("dui.instance.%s.open", instance.key))
}

// False when another instance runs and got this launch's files; this one should then quit.
instance_claim :: proc() -> bool {
	instance.key = fmt.aprintf("%x", hash_string(state_dir()))

	temp_dir, _ := os.temp_directory(context.temp_allocator)
	lock_path := fmt.tprintf("%s/dui-%s.lock", temp_dir, instance.key)
	path := strings.clone_to_cstring(lock_path, context.temp_allocator)
	lock_fd := posix.open(path, {.CREAT, .RDWR}, {.IRUSR, .IWUSR})
	if lock_fd < 0 do return true

	lock := posix.flock {
		l_type   = .WRLCK,
		l_whence = i16(posix.Whence.SET),
	}
	if posix.fcntl(lock_fd, .SETLK, &lock) != -1 {
		instance.lock = lock_fd
		return true
	}

	posix.close(lock_fd)

	pool := NS.AutoreleasePool.alloc()->init()
	defer pool->drain()

	paths := send(^NS.Object, objc_class("NSMutableArray"), "array")
	for arg in os.args[1:] {
		if strings.has_prefix(arg, "-") do continue

		full, _ := filepath.abs(arg, context.temp_allocator)
		send(nil, paths, "addObject:", ns_text(full))
	}

	info := send(^NS.Object, objc_class("NSDictionary"), "dictionaryWithObject:forKey:", paths, ns_text("paths"))
	center := send(^NS.Object, objc_class("NSDistributedNotificationCenter"), "defaultCenter")
	send(
		nil,
		center,
		"postNotificationName:object:userInfo:deliverImmediately:",
		notification_name(),
		rawptr(nil),
		info,
		NS.BOOL(true),
	)
	return false
}

@(private = "file")
objc_class :: proc(name: cstring) -> ^NS.Object {
	return (^NS.Object)(objc.objc_lookUpClass(name))
}

@(private = "file")
on_instance_open :: proc "c" (self: NS.id, cmd: NS.SEL, note: ^NS.Object) {
	context = instance.ctx
	win := instance.win
	if win == nil do return

	info := send(^NS.Object, note, "userInfo")
	paths: ^NS.Object
	if info != nil {
		paths = send(^NS.Object, info, "objectForKey:", ns_text("paths"))
	}

	count := 0
	if paths != nil {
		count = int(send(NS.UInteger, paths, "count"))
	}

	for path_idx in 0 ..< count {
		path := (^NS.String)(send(^NS.Object, paths, "objectAtIndex:", NS.UInteger(path_idx)))
		shell_receive(win.ui, path->odinString(), false, {})
	}
	if count > 0 do shell_complete(win.ui)

	window_bring_back(win)
	if !win.fixed_prefs {
		shared_app := (^NS.Object)(AK.Application_sharedApplication())
		send(nil, shared_app, "activateIgnoringOtherApps:", NS.BOOL(true))
	}
	window_wake(win)
}

// The first instance opens the files it was launched with and listens for later launches.
instance_listen :: proc(win: ^Window) {
	instance.win = win
	instance.ctx = context
	if instance.observer != nil || instance.key == "" {
		return
	}

	opened := false
	for arg in os.args[1:] {
		if strings.has_prefix(arg, "-") || !os.is_file(arg) {
			continue
		}

		full, _ := filepath.abs(arg, context.temp_allocator)
		shell_receive(win.ui, full, false, {})
		opened = true
	}
	if opened do shell_complete(win.ui)

	class := objc.objc_allocateClassPair(objc.objc_lookUpClass("NSObject"), "DuiInstanceObserver", 0)
	open_sel := objc.sel_registerName("duiOpen:")
	objc.class_addMethod(class, open_sel, objc.IMP(rawptr(on_instance_open)), "v@:@")
	objc.objc_registerClassPair(class)
	instance.observer = (^NS.Object)(objc.class_createInstance(class, 0))

	center := send(^NS.Object, objc_class("NSDistributedNotificationCenter"), "defaultCenter")
	send(
		nil,
		center,
		"addObserver:selector:name:object:",
		instance.observer,
		open_sel,
		notification_name(),
		rawptr(nil),
	)
}
