#+build !darwin
package doui_sdl3

import doui "../../doui"

menu_popup :: proc(host: ^Host, menu: ^doui.Native_Menu) -> doui.Id {
	return 0
}
