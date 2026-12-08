package video

import sdl "../dui/libs/sdl3"
import "base:intrinsics"
import NS "core:sys/darwin/Foundation"

// Above other apps' windows without taking the keyboard.
@(private)
show_above :: proc(window: ^sdl.Window) {
	handle := sdl.GetPointerProperty(
		sdl.GetWindowProperties(window),
		sdl.PROP_WINDOW_COCOA_WINDOW_POINTER,
		nil,
	)
	if handle == nil do return

	intrinsics.objc_send(nil, (^NS.Object)(handle), "orderFrontRegardless")
}
