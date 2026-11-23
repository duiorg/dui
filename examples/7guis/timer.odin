package sevenguis

import doui "../../doui"
import "core:fmt"

Timer :: struct {
	elapsed, duration: f32,
	running:           bool,
	last:              f64,
}

timer :: proc(ui: ^doui.Context, s: ^Timer) {
	if s.running do s.elapsed = min(s.duration, s.elapsed + f32(ui.time - s.last))
	s.last = ui.time

	if doui.column(ui, {gap = 12, width = doui.fixed(320)}) {
		if doui.row(ui, {gap = 12, align = .Center, width = doui.grow()}) {
			doui.text(ui, "Elapsed time", {width = doui.fixed(90)})
			if doui.box(ui, {width = doui.grow()}) do doui.progress(ui, s.elapsed / max(s.duration, 0.001), "Elapsed time")
		}
		doui.text(ui, fmt.tprintf("%.1fs", s.elapsed))
		if doui.row(ui, {gap = 12, align = .Center, width = doui.grow()}) {
			doui.text(ui, "Duration", {width = doui.fixed(90)})
			doui.slider(ui, &s.duration, {min = 0, max = 30, step = 0.1, label = "Duration"})
		}
		if doui.button(ui, "Reset", {width = doui.grow()}).clicked do s.elapsed = 0
	}

	s.running = s.elapsed < s.duration
	if s.running do doui.wake(ui, ui.time + 1.0 / 60)
}
