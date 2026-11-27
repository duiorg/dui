package sevenguis

import "core:fmt"
import "libs:dui"

Timer :: struct {
	elapsed, duration: f32,
	running:           bool,
	last:              f64,
}

timer :: proc(ui: ^dui.Context, s: ^Timer) {
	if s.running do s.elapsed = min(s.duration, s.elapsed + f32(ui.time - s.last))
	s.last = ui.time

	if dui.column(ui, {gap = 12, width = dui.fixed(320)}) {
		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Elapsed time", {width = dui.fixed(90)})
			if dui.box(ui, {width = dui.grow()}) do dui.progress(ui, s.elapsed / max(s.duration, 0.001), "Elapsed time")
		}
		dui.text(ui, fmt.tprintf("%.1fs", s.elapsed))
		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Duration", {width = dui.fixed(90)})
			dui.slider(ui, &s.duration, {min = 0, max = 30, step = 0.1, label = "Duration"})
		}
		if dui.button(ui, "Reset", {width = dui.grow()}).clicked do s.elapsed = 0
	}

	s.running = s.elapsed < s.duration
	if s.running do dui.wake(ui, ui.time + 1.0 / 60)
}
