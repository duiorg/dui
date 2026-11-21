#+build !darwin
package doui_sdl3

a11y_attach :: proc(h: ^Host) {}
a11y_detach :: proc(h: ^Host) {}
a11y_update :: proc(h: ^Host) {}
a11y_window_focus :: proc(h: ^Host, focused: bool) {}
