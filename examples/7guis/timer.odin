package sevenguis

import "core:fmt"
import "libs:dui"

Timer :: struct {
	elapsed, duration: f32,
	running:           bool,
	last:              f64,
}

timer :: proc(ui: ^dui.UI, timer_state: ^Timer) {
	if timer_state.running {
		timer_state.elapsed = min(
			timer_state.duration,
			timer_state.elapsed + f32(ui.time - timer_state.last),
		)
	}
	timer_state.last = ui.time

	if dui.column(ui, {gap = 12, width = dui.fixed(320)}) {
		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Elapsed time", {width = dui.fixed(90)})
			if dui.box(ui, {width = dui.grow()}) {
				dui.progress(
					ui,
					timer_state.elapsed / max(timer_state.duration, 0.001),
					"Elapsed time",
				)
			}
		}

		dui.text(ui, fmt.tprintf("%.1fs", timer_state.elapsed))

		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Duration", {width = dui.fixed(90)})
			dui.slider(
				ui,
				&timer_state.duration,
				{min = 0, max = 30, step = 0.1, label = "Duration"},
			)
		}

		if dui.button(ui, "Reset", {width = dui.grow()}).clicked {
			timer_state.elapsed = 0
		}
	}

	timer_state.running = timer_state.elapsed < timer_state.duration
	if timer_state.running {
		dui.wake(ui, ui.time + 1.0 / 60)
	}
}
