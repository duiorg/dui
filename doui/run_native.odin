#+build !js
package doui

import "core:mem"
import sdl "vendor/sdl3"

App_Proc :: proc(ui: ^Context, data: rawptr)

Config :: struct {
	title:            cstring,
	size:             [2]i32,
	font:             cstring,
	font_medium:      cstring,
	font_bold:        cstring,
	font_mono:        cstring,
	font_italic:      cstring,
	font_bold_italic: cstring,
	fallbacks:        []cstring,
	dark:             bool,
	image_source:     proc(src: string, allocator: mem.Allocator) -> ([]u8, bool),
	draw_host:        Draw_Host,
}

Stats :: struct {
	build_ms:   f64,
	end_ms:     f64,
	render_ms:  f64,
	present_ms: f64,
	builds:     int,
	paints:     int,
	nodes:      int,
	commands:   int,
}

stats :: proc(ui: ^Context) -> Stats {
	host := (^Sdl_Host)(ui.host.user)
	return host.stats
}

run :: proc(config: Config, app: App_Proc, data: rawptr = nil) -> int {
	host := new(Sdl_Host)
	defer free(host)

	host.app = app
	host.data = data
	if !open(host, config) {
		return 1
	}
	defer close(host)

	trace_work_start(host)
	frame(host)
	trace_work_end(host)

	event: sdl.Event
	for !host.quit {
		timeout: i32 = -1
		if host.out.rerun || host.more_frames {
			timeout = 0
		}

		if host.out.wake_at > 0 {
			wake_ms := i32((host.out.wake_at - now(host)) * 1000) + 1
			wake_timeout := max(wake_ms, 0)
			if timeout < 0 {
				timeout = wake_timeout
			} else {
				timeout = min(timeout, wake_timeout)
			}
		}

		if host.script.active {
			script_wait := script_timeout(host)
			if timeout < 0 {
				timeout = script_wait
			} else {
				timeout = min(timeout, script_wait)
			}
		}

		got_event := sdl.WaitEventTimeout(&event, timeout)
		trace_work_start(host)
		if got_event {
			handle(host, &event)
			for sdl.PollEvent(&event) {
				handle(host, &event)
			}
		}

		if host.quit {
			break
		}

		frame(host)
		trace_work_end(host)
		if host.script.active {
			script_step(host)
		}
		free_all(context.temp_allocator)
	}

	if host.script.fails > 0 {
		return 1
	}
	return 0
}
