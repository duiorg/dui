#+build !darwin
#+build !windows
package doui_sdl3

system_reduce_motion :: proc() -> bool {
	return false
}
