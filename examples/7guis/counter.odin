package sevenguis

import "core:fmt"
import "libs:dui"

Counter :: struct {
	count: int,
}

counter :: proc(ui: ^dui.Context, s: ^Counter) {
	if dui.row(ui, {gap = 12, align = .Center}) {
		dui.text(ui, fmt.tprint(s.count), {width = dui.fixed(48)})
		if dui.button(ui, "Count").clicked do s.count += 1
	}
}
