package sy_336

import "core:fmt"
import "libs:dui"

State :: struct {
	asked: int,
}

PNG := [?]u8{0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n'}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.quit_requested(ui) {
		state.asked += 1
	}

	if dui.column(ui, {padding = dui.all(12), gap = 10}) {
		dui.text(ui, fmt.tprintf("Asked to quit: %d", state.asked))
		bytes, mime := dui.clipboard_image(ui)
		dui.text(ui, fmt.tprintf("Clipboard image: %s", mime if bytes != nil else "none"))
		if dui.button(ui, "Copy image").clicked {
			dui.set_clipboard_image(ui, PNG[:], "image/png")
		}
		if dui.button(ui, "Quit now").clicked {
			dui.quit(ui)
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "sy-336", size = {420, 260}}, app, &state)
}
