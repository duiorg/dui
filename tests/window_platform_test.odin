package dui_tests

import dui "../dui"
import sdl "../dui/libs/sdl3"
import dt "../dui/testing"
import "core:mem"
import "core:testing"

Wp_App :: struct {
	region:  dui.Region,
	precise: bool,
}

wp_scroll_app :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.scroll(
		ui,
		{width = dui.fixed(240), height = dui.fixed(200), role = .Scroll_Area, label = "List"},
	) {
		for row_idx in 0 ..< 60 {
			dui.scope(ui, row_idx)
			dui.text(ui, "Row")
		}
	}
}

wp_offset :: proc(harness: ^dt.Harness) -> f32 {
	area := dt.find(harness, .Scroll_Area, "List")
	return dui.scroll_state(&harness.ui, area.id).offset.y
}

@(test)
precise_wheel_follows_fingers_notches_glide :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, wp_scroll_app)
	defer dt.stop(&harness)
	harness.ui.styles.motion = 1
	area := dt.center(dt.find(&harness, .Scroll_Area, "List"))

	dt.tick(&harness)
	dui.input_wheel(&harness.ui, {0, -30}, area, precise = true)
	dt.frame(&harness)
	testing.expect_value(t, wp_offset(&harness), 30)

	dt.advance(&harness, 1)
	dui.input_wheel(&harness.ui, {0, -40}, area)
	dt.frame(&harness)
	first := wp_offset(&harness)
	testing.expectf(t, first > 30 && first < 70, "a notch glides, got %v after one frame", first)
	for _ in 0 ..< 40 do dt.advance(&harness, 0.05)
	testing.expect_value(t, wp_offset(&harness), 70)
}

wp_region_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Wp_App)(data)
	region := dui.region(ui, {width = dui.fixed(300), height = dui.fixed(300), label = "Canvas"})
	if region.wheel != {} {
		state.region = region
	}
}

@(test)
region_reports_precise_wheel :: proc(t: ^testing.T) {
	state: Wp_App
	harness: dt.Harness
	dt.start(&harness, wp_region_app, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {150, 150})
	dt.tick(&harness)
	dui.input_wheel(&harness.ui, {0, -12}, {150, 150}, precise = true)
	dt.frame(&harness)
	testing.expect_value(t, state.region.wheel, dui.Vec2{0, -12})
	testing.expect(t, state.region.precise)

	dt.wheel(&harness, {150, 150}, {0, -40})
	testing.expect_value(t, state.region.wheel, dui.Vec2{0, -40})
	testing.expect(t, !state.region.precise)
}

Wp_Drag :: struct {
	mark: bool,
}

wp_drag_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Wp_Drag)(data)
	if state.mark do dui.window_drag_area(ui, {0, 0, 800, 52})
	if dui.row(ui, {width = dui.grow(), height = dui.fixed(52), padding = {left = 80}}) {
		_ = dui.button(ui, "Share")
	}
}

@(test)
drag_areas_leave_controls_to_the_pointer :: proc(t: ^testing.T) {
	state: Wp_Drag
	harness: dt.Harness
	dt.start(&harness, wp_drag_app, &state)
	defer dt.stop(&harness)

	testing.expect(t, !dui.window_drag_at(&harness.ui, {400, 20}))

	state.mark = true
	dt.frame(&harness)
	button := dt.find(&harness, .Button, "Share")
	testing.expect(t, dui.window_drag_at(&harness.ui, {400, 20}))
	testing.expect(t, !dui.window_drag_at(&harness.ui, dt.center(button)))
	testing.expect(t, !dui.window_drag_at(&harness.ui, {400, 200}))

	leading, height := dui.titlebar_inset(&harness.ui)
	testing.expect_value(t, leading, 0)
	testing.expect_value(t, height, 0)
}

Wp_Image_Clip :: struct {
	bytes: [dynamic]u8,
	mime:  string,
	count: int,
}

wp_image_get :: proc(user: rawptr, allocator: mem.Allocator) -> ([]u8, string) {
	clip := (^Wp_Image_Clip)(user)
	out := make([]u8, len(clip.bytes), allocator)
	copy(out, clip.bytes[:])
	return out, clip.mime
}

wp_image_set :: proc(user: rawptr, bytes: []u8, mime: string) {
	clip := (^Wp_Image_Clip)(user)
	clear(&clip.bytes)
	append(&clip.bytes, ..bytes)
	clip.mime = mime
	clip.count += 1
}

wp_count :: proc(user: rawptr) -> int {
	return (^Wp_Image_Clip)(user).count
}

wp_empty_app :: proc(ui: ^dui.UI, data: rawptr) {}

@(test)
clipboard_images_round_trip :: proc(t: ^testing.T) {
	clip: Wp_Image_Clip
	defer delete(clip.bytes)
	harness: dt.Harness
	dt.start(&harness, wp_empty_app)
	defer dt.stop(&harness)

	bytes, mime := dui.clipboard_image(&harness.ui)
	testing.expect(t, bytes == nil && mime == "")

	harness.ui.host.user = &clip
	harness.ui.host.clipboard_image = wp_image_get
	harness.ui.host.clipboard_set_image = wp_image_set
	harness.ui.host.clipboard_count = wp_count
	png := []u8{0x89, 'P', 'N', 'G'}
	dui.set_clipboard_image(&harness.ui, png, "image/png")
	bytes, mime = dui.clipboard_image(&harness.ui)
	testing.expect_value(t, len(bytes), 4)
	testing.expect_value(t, mime, "image/png")
	testing.expect_value(t, clip.count, 1)
	harness.ui.host.user = &harness
}

@(test)
window_visibility_events_and_focus :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, wp_empty_app)
	defer dt.stop(&harness)

	testing.expect(t, harness.ui.window_visible)

	// Losing focus leaves a visible window visible.
	dui.input_window_focus(&harness.ui, false)
	testing.expect(t, !harness.ui.window_focused)
	testing.expect(t, harness.ui.window_visible)

	win := new(dui.Window)
	defer free(win)
	win.ui = &harness.ui

	pairs := [?][2]sdl.EventType {
		{.WINDOW_OCCLUDED, .WINDOW_EXPOSED},
		{.WINDOW_MINIMIZED, .WINDOW_RESTORED},
		{.WINDOW_MINIMIZED, .WINDOW_MAXIMIZED},
		{.WINDOW_HIDDEN, .WINDOW_SHOWN},
	}
	for pair in pairs {
		ev: sdl.Event
		ev.type = pair[0]
		testing.expect_value(t, dui.window_event(win, &ev), dui.Window_Changes{})
		testing.expect(t, !harness.ui.window_visible)

		ev.type = pair[1]
		testing.expect(t, .Repaint in dui.window_event(win, &ev))
		testing.expect(t, harness.ui.window_visible)
	}
}

@(test)
window_close_quits_only_with_the_last :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, wp_empty_app)
	defer dt.stop(&harness)

	Case :: struct {
		platform:      dui.Platform,
		quit_on_close: bool,
		extra:         bool,
		open_windows:  int,
		quits:         bool,
	}
	cases := [?]Case {
		{.Mac, false, false, 1, false},
		{.Mac, false, true, 1, false},
		{.Mac, true, false, 1, true},
		{.Mac, true, false, 2, false},
		{.Mac, true, true, 1, true},
		{.Linux, false, false, 1, true},
		{.Linux, false, false, 2, false},
		{.Linux, false, true, 1, true},
		{.Windows, false, true, 2, false},
		// An app with its own loop doesn't count its windows.
		{.Linux, false, false, 0, true},
		{.Linux, false, true, 0, false},
	}

	win := new(dui.Window)
	defer free(win)

	event: sdl.Event
	event.type = .WINDOW_CLOSE_REQUESTED
	for test_case in cases {
		harness.ui.host.platform = test_case.platform
		win^ = {
			ui            = &harness.ui,
			quit_on_close = test_case.quit_on_close,
			extra         = test_case.extra,
			open_windows  = test_case.open_windows,
		}

		changes := dui.window_event(win, &event)
		testing.expectf(t, (.Quit in changes) == test_case.quits, "%v", test_case)
		testing.expectf(t, win.closed == !test_case.quits, "%v", test_case)
	}

	// An app that watches quit_requested is asked first, and the window stays.
	_ = dui.quit_requested(&harness.ui)
	win^ = {
		ui            = &harness.ui,
		quit_on_close = true,
		open_windows  = 1,
	}
	harness.ui.host.platform = .Mac
	testing.expect(t, .Quit not_in dui.window_event(win, &event))
	testing.expect(t, !win.closed)
	testing.expect(t, dui.quit_requested(&harness.ui))
}
