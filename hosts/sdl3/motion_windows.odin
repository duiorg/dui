#+build windows
package doui_sdl3

import win "core:sys/windows"

system_reduce_motion :: proc() -> bool {
	animate: win.BOOL = true
	if !win.SystemParametersInfoW(win.SPI_GETCLIENTAREAANIMATION, 0, &animate, 0) {
		return false
	}
	return !bool(animate)
}
