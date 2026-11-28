#+build !darwin
#+build !js
package dui

import sdl "libs/sdl3"

system_prefers_reduced_motion :: proc() -> bool {
	return false
}

system_secure_input :: proc(on: bool) {}

system_misspelled :: proc(text: string, allocator := context.temp_allocator) -> [][2]int {
	return nil
}

system_spell_guesses :: proc(word: string, allocator := context.temp_allocator) -> []string {
	return nil
}

system_spell_accept :: proc(word: string, learn: bool) {}

system_settings_read :: proc() -> System_Settings {
	return default_system_settings()
}

system_settings_watch :: proc(event_type: u32) {}

system_hide_app :: proc(others: bool) {}

system_watch_reopen :: proc(window: ^sdl.Window) {}

system_watch_pinch :: proc(window: ^sdl.Window) {}

pinch_end_cancelled :: proc() -> bool {
	return false
}

system_watch_zoom :: proc(window: ^sdl.Window) {}

system_vibrancy :: proc(window: ^sdl.Window) -> bool {
	return false
}

window_backdrop :: proc(window: ^sdl.Window) -> ([3]u8, bool) {
	return {}, .TRANSPARENT in sdl.GetWindowFlags(window)
}

vibrancy_sync :: proc(win: ^Window) {}

@(private)
NATIVE_TOOLBAR :: false

@(private)
menubar_install :: proc(win: ^Window) {}

@(private)
menubar_sync :: proc(win: ^Window) {}

@(private)
menubar_focus :: proc(win: ^Window) {}

@(private)
window_cascade :: proc(window, from: ^sdl.Window) {}

@(private)
menubar_forget :: proc(win: ^Window) {}

@(private)
hot_keys_sync :: proc(win: ^Window) {}

@(private)
hot_keys_release :: proc() {}

@(private)
shell_sync :: proc(win: ^Window) {}

@(private)
shell_activated :: proc(win: ^Window) {}

@(private)
drop_forget :: proc(win: ^Window) {}

@(private)
instance_claim :: proc() -> bool {
	return true
}

@(private)
instance_listen :: proc(win: ^Window) {}

system_app_name :: proc(name: string) {}
