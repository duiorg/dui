#+build !darwin
package doui_sdl3

a11y_attach :: proc(host: ^Host) {}
a11y_detach :: proc(host: ^Host) {}
a11y_update :: proc(host: ^Host) {}
a11y_window_focus :: proc(host: ^Host, focused: bool) {}
