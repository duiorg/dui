package fo_077

import "libs:dui"

app :: proc(ui: ^dui.UI) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.text(ui, "A focusable element taller than its pane")
		if dui.scroll(
			ui,
			dui.Box {
				width = dui.fixed(300),
				height = dui.fixed(200),
				role = .Scroll_Area,
				label = "Pane",
			},
		) {
			dui.text(ui, "Intro")
			if dui.box(
				ui,
				dui.Box {
					width = dui.grow(),
					height = dui.fixed(600),
					clickable = true,
					focusable = true,
					role = .Button,
					label = "Tall",
				},
			) {
				dui.text(ui, "Tall body")
			}
			dui.button(ui, "After")
		}
	}
}

main :: proc() {
	dui.run({title = "fo-077", size = {600, 500}}, app)
}
