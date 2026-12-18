package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import "base:runtime"
import "core:fmt"
import "core:sync"

// A wake_from_thread event when Config.poll returns false skips building and painting a frame.
wake_poll_skips_when_false :: proc() {
	Poll_State :: struct {
		polls:          int,
		quiet_polls:    int,
		builds_seen:    int,
		builds:         int,
		builds_at_mark: int,
		builds_after:   int,
		value:          int,
	}
	state: Poll_State
	config := dui.Config {
		title = "dui wake poll test",
		size = {160, 120},
		hidden = true,
		quit_on_close = true,
		poll_every = 0.002,
		poll = proc(ui: ^dui.UI, data: rawptr) -> bool {
			s := (^Poll_State)(data)
			// SDL's window-creation events can come late: start once they stop causing builds.
			if s.quiet_polls < 4 {
				s.quiet_polls += 1
				if s.builds != s.builds_seen do s.quiet_polls = 0
				s.builds_seen = s.builds
				return false
			}

			s.polls += 1
			switch s.polls {
			case 1:
				return false
			case 2:
				s.builds_at_mark = s.builds
				dui.wake_from_thread(ui)
				return false
			case 3, 4, 5:
				// Repeated bare wakes with poll == false must not trigger any UI build.
				dui.wake_from_thread(ui)
				return false
			case 6:
				s.builds_after = s.builds
				s.value = 42
				return true
			case:
				ev := sdl.Event {
					type = .QUIT,
				}
				_ = sdl.PushEvent(&ev)
				return false
			}
		},
	}
	app :: proc(ui: ^dui.UI, s: ^Poll_State) {
		s.builds += 1
		dui.leaf(
			ui,
			{width = dui.fixed(40), height = dui.fixed(40), fill = {u8(s.value), 80, 160, 255}},
		)
	}
	expect(dui.run(config, app, &state) == 0, "wake poll run")
	expect(
		state.builds_after == state.builds_at_mark,
		fmt.tprintf(
			"bare wakes with poll==false ran %d extra builds",
			state.builds_after - state.builds_at_mark,
		),
	)
	expect(
		state.builds == state.builds_after + 1,
		fmt.tprintf("poll==true ran %d builds, want 1", state.builds - state.builds_after),
	)
}

// Drive the loop from outside its own frame and poll timers, so a broken
// restore or a dropped input fails the check instead of hanging the test.
wake_tick :: proc "c" (user: rawptr, timer: sdl.TimerID, interval: u32) -> u32 {
	context = runtime.default_context()
	ev := sdl.Event {
		type = sdl.EventType(uintptr(user)),
	}
	_ = sdl.PushEvent(&ev)
	return 0
}

tick_later :: proc(event: sdl.EventType) {
	if sdl.AddTimer(15, wake_tick, rawptr(uintptr(event))) == 0 {
		expect(false, "start wake timer")
		ev := sdl.Event {
			type = .QUIT,
		}
		_ = sdl.PushEvent(&ev)
	}
}

visibility_loop :: proc(readback := false) {
	State :: struct {
		win:                                              ^dui.Window,
		tick:                                             sdl.EventType,
		stage:                                            int,
		polls, builds, reads, picks:                      int,
		mark_polls, mark_builds, mark_paints, mark_reads: int,
		resumed, readback:                                bool,
	}
	state := State {
		readback = readback,
	}
	config := dui.Config {
		title = "dui visibility loop",
		size = {160, 120},
		hidden = true,
		hz = 120,
		poll_every = 0.005,
		gpu_setup = proc(ui: ^dui.UI, renderer: ^dui.Renderer, data: rawptr) {
			s := (^State)(data)
			s.win = container_of(renderer, dui.Window, "gpu")
			s.tick = sdl.EventType(sdl.RegisterEvents(1))
		},
		poll = proc(ui: ^dui.UI, data: rawptr) -> bool {
			s := (^State)(data)
			s.polls += 1
			return false
		},
		after_frame = proc(ui: ^dui.UI, data: rawptr) {
			s := (^State)(data)
			if s.stage != 0 do return
			s.stage = 1
			expect(dui.stats(ui).paints == 1, "offscreen first paint")
			// Don't let unrelated desktop windows affect the show/hide test.
			s.win.ignore_occlusion = true
			expect(sdl.ShowWindow(s.win.window), "show offscreen window")
			tick_later(s.tick)
		},
		on_event = proc(ui: ^dui.UI, ev: ^sdl.Event, data: rawptr) {
			s := (^State)(data)
			if ev.type != s.tick do return
			switch s.stage {
			case 1:
				expect(!s.win.offscreen && ui.window_visible, "shown window leaves offscreen mode")
				expect(sdl.HideWindow(s.win.window), "hide shown window")
			case 2:
				expect(!ui.window_visible, "hidden window reports invisible")
				s.mark_polls = s.polls
				s.mark_builds = s.builds
				s.mark_paints = dui.stats(ui).paints
				s.mark_reads = s.reads
				dui.wake_from_thread(ui)
			case 3:
				if s.readback {
					expect(s.reads > s.mark_reads, "on_rendered keeps reading hidden frames")
				} else {
					expect(s.polls == s.mark_polls, "hidden poll paused")
					expect(
						s.builds == s.mark_builds,
						"hidden animation, timer and worker wake paused",
					)
				}
				// Native menus record the pick outside the SDL event queue.
				ui.app_menu.picked += {.New}
				ui.dirty = true
				dui.window_wake(s.win)
			case 4:
				expect(s.picks == 1, "hidden menu command handled once")
				s.mark_builds = s.builds
				sync.atomic_store(&s.win.a11y_dirty, true)
				dui.window_wake(s.win)
			case 5:
				expect(
					s.builds > s.mark_builds && !sync.atomic_load(&s.win.a11y_dirty),
					"hidden accessibility request flushed",
				)
				if !s.readback {
					expect(
						dui.stats(ui).paints == s.mark_paints,
						"hidden input runs without GPU paint",
					)
				}
				expect(sdl.ShowWindow(s.win.window), "show hidden window")
			case 6:
				expect(s.resumed && dui.stats(ui).paints > s.mark_paints, "show resumes painting")
				quit := sdl.Event {
					type = .QUIT,
				}
				_ = sdl.PushEvent(&quit)
				return
			}
			s.stage += 1
			tick_later(s.tick)
		},
	}
	if readback {
		config.on_rendered = proc(ui: ^dui.UI, renderer: ^dui.Renderer, data: rawptr) {
			(^State)(data).reads += 1
		}
	}
	app :: proc(ui: ^dui.UI, s: ^State) {
		s.builds += 1
		if dui.app_command(ui, .New) do s.picks += 1
		if s.stage == 6 && ui.window_visible do s.resumed = true
		dui.next_frame(ui)
		dui.wake(ui, ui.time + 0.005)
		dui.leaf(
			ui,
			{
				width = dui.fixed(40),
				height = dui.fixed(40),
				fill = {u8(s.builds % 255), 80, 160, 255},
			},
		)
	}
	expect(dui.run(config, app, &state) == 0 && state.stage == 6, "visibility loop completed")
}

extra_window_wakes :: proc() {
	State :: struct {
		main, extra:                ^dui.Window,
		polls, builds, mark, picks: int,
	}
	state: State
	config := dui.Config {
		title = "dui extra window wakes",
		size = {160, 120},
		hidden = true,
		poll_every = 0.004,
		gpu_setup = proc(ui: ^dui.UI, renderer: ^dui.Renderer, data: rawptr) {
			win := container_of(renderer, dui.Window, "gpu")
			s := (^State)(data)
			if win.extra {
				s.extra = win
			} else {
				s.main = win
			}
		},
		poll = proc(ui: ^dui.UI, data: rawptr) -> bool {
			s := (^State)(data)
			s.polls += 1
			switch s.polls {
			case 1, 2:
				return false
			case 3:
				if s.extra == nil do break
				s.extra.ui.app_menu.picked += {.Open}
				s.extra.ui.dirty = true
				dui.wake_from_thread(s.extra.ui)
			case 4:
				if s.extra == nil do break
				expect(s.picks == 1, "poll false preserves extra window menu input")
				s.mark = s.builds
				sync.atomic_store(&s.extra.a11y_dirty, true)
				dui.window_wake(s.extra)
			case 5:
				if s.extra == nil do break
				expect(s.builds > s.mark, "poll false preserves extra window accessibility work")
				// Leave just the extra window active. As for a decoder completion,
				// only the library wake signals work.
				s.main.offscreen = false
				dui.input_window_visible(ui, false)
				dui.window_wake(s.extra)
			case 6:
				s.mark = s.builds
			case:
				expect(
					s.builds > s.mark,
					"poll false preserves an internal wake from another window",
				)
				quit := sdl.Event {
					type = .QUIT,
				}
				_ = sdl.PushEvent(&quit)
			}
			return false
		},
	}
	app :: proc(ui: ^dui.UI, s: ^State) {
		if dui.window_index(ui) == 0 {
			if ui.frame == 1 {
				// The loop must still poll with only the extra window active.
				_ = sdl.AddTimer(5000, wake_tick, rawptr(uintptr(sdl.EventType.QUIT)))
				dui.open_window(ui)
			}
			return
		}
		s.builds += 1
		if dui.app_command(ui, .Open) do s.picks += 1
	}
	expect(
		dui.run(config, app, &state) == 0 && state.picks == 1 && state.polls >= 7,
		"extra window run",
	)
}
