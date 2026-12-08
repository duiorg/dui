package video

import sdl "../dui/libs/sdl3"

@(private)
show_above :: proc(window: ^sdl.Window) {
	_ = sdl.RaiseWindow(window)
}
