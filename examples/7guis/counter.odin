package sevenguis

import "core:fmt"
import "libs:doui"

Counter :: struct {
	count: int,
}

counter :: proc(ui: ^doui.Context, s: ^Counter) {
	if doui.row(ui, {gap = 12, align = .Center}) {
		doui.text(ui, fmt.tprint(s.count), {width = doui.fixed(48)})
		if doui.button(ui, "Count").clicked do s.count += 1
	}
}
