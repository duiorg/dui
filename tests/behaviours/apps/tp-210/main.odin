package tp210

import "core:fmt"
import "core:strings"
import "libs:dui"

LINES :: 20_000

State :: struct {
	text:   strings.Builder,
	narrow: bool,
}

fill :: proc(state: ^State) {
	strings.builder_reset(&state.text)
	for i in 0 ..< LINES {
		if i > 0 do strings.write_byte(&state.text, '\n')
		fmt.sbprintf(&state.text, "line %d", i)
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .R) do fill(state)
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .L) do state.narrow = !state.narrow
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .J) {
		inject_at(&state.text.buf, 0, "from the app\n")
	}

	text := strings.to_string(state.text)
	first, _, _ := strings.partition(text, "\n")
	last := text[strings.last_index_byte(text, '\n') + 1:]
	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
		dui.text(ui, fmt.tprintf("lines: %d", strings.count(text, "\n") + 1))
		dui.text(ui, fmt.tprintf("first: %s", first))
		dui.text(ui, fmt.tprintf("last: %s", last))

		width := dui.fixed(400)
		if state.narrow do width = dui.fixed(60)
		dui.text_area(
			ui,
			&state.text,
			{label = "File", rows = 10, width = width, substitutions = .Off},
		)
	}
}

main :: proc() {
	state: State
	fill(&state)
	dui.run({title = "Long text", size = {600, 500}}, app, &state)
}
