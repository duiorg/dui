package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

// A clipping box shows what is in it inside its border, with the border's inner corners.
clip_app :: proc(ui: ^dui.UI, data: rawptr) {
	box := dui.Box {
		width        = dui.fixed(100),
		height       = dui.fixed(100),
		radius       = 10,
		border       = {0, 0, 0, 255},
		border_width = 2,
		clip         = true,
	}
	if dui.column(ui, box) {
		filled := dui.Box {
			width  = dui.grow(),
			height = dui.fixed(40),
			fill   = {255, 0, 0, 255},
		}
		if dui.box(ui, filled) {}
		if dui.box(ui, {width = dui.grow(), height = dui.fixed(60), clip = true}) {
			dui.text(ui, "Cut")
		}
	}
	sides := dui.Box {
		width = dui.fixed(100),
		height = dui.fixed(100),
		border = {0, 0, 0, 255},
		border_sides = {top = 3},
		clip = true,
	}
	if dui.box(ui, sides) {
		dui.text(ui, "Below the line")
	}
}

@(test)
clip_is_inside_the_border :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, clip_app, nil)
	defer dt.stop(&harness)

	clips := make([dynamic]dui.Command, context.temp_allocator)
	for command in harness.out.commands {
		if command.kind == .Clip && command.rect.w >= 0 do append(&clips, command)
	}

	if !testing.expect_value(t, len(clips), 3) do return
	testing.expect_value(t, clips[0].rect, dui.Rect{2, 2, 96, 96})
	testing.expect_value(t, clips[0].clip_radii, [4]f32{8, 8, 8, 8})

	// A square box in the bottom of it keeps the outer box's round bottom corners.
	testing.expect_value(t, clips[1].rect, dui.Rect{2, 40, 96, 58})
	testing.expect_value(t, clips[1].clip_radii, [4]f32{0, 0, 8, 8})

	testing.expect_value(t, clips[2].rect, dui.Rect{0, 103, 100, 97})
	testing.expect_value(t, clips[2].clip_radii, [4]f32{})
}

Clip_Draw :: struct {
	radius: f32,
	gap:    f32,
	builds: int,
}

clip_draw_rounded :: proc(ui: ^dui.UI, rect: dui.Rect, state: ^Clip_Draw) {
	dui.draw_rect(ui, rect, {255, 255, 255, 255})
	dui.draw_clip_begin(ui, {rect.x + 10, rect.y + 10, 100, 60}, state.radius)
	dui.draw_rect(ui, rect, {255, 0, 0, 255})
	// Overflows the clip above, so keeps its bottom right corner.
	dui.draw_clip_begin(ui, {rect.x + 60, rect.y + 40, 100, 100})
	dui.draw_rect(ui, rect, {0, 0, 255, 255})
	dui.draw_clip_end(ui)
	dui.draw_rect(ui, rect, {0, 255, 0, 255})
	dui.draw_clip_end(ui)
	dui.draw_rect(ui, rect, {0, 0, 0, 255})
}

clip_draw_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Clip_Draw)(data)
	dui.region(ui, {width = dui.fixed(200), height = dui.fixed(100)}, clip_draw_rounded, state)
}

clips_of :: proc(commands: []dui.Command) -> [dynamic]dui.Command {
	clips := make([dynamic]dui.Command, context.temp_allocator)
	for command in commands {
		if command.kind == .Clip do append(&clips, command)
	}
	return clips
}

@(test)
draw_clip_nests_and_restores :: proc(t: ^testing.T) {
	state := Clip_Draw {
		radius = 8,
	}
	harness: dt.Harness
	dt.start(&harness, clip_draw_app, &state)
	defer dt.stop(&harness)

	clips := clips_of(harness.out.commands)
	if !testing.expect_value(t, len(clips), 6) do return
	testing.expect_value(t, clips[0].rect, dui.Rect{0, 0, 200, 100})
	testing.expect_value(t, clips[1].rect, dui.Rect{10, 10, 100, 60})
	testing.expect_value(t, clips[1].clip_radii, [4]f32{8, 8, 8, 8})
	testing.expect_value(t, clips[2].rect, dui.Rect{60, 40, 50, 30})
	testing.expect_value(t, clips[2].clip_radii, [4]f32{0, 0, 8, 0})
	testing.expect_value(t, clips[3].rect, clips[1].rect)
	testing.expect_value(t, clips[3].clip_radii, clips[1].clip_radii)
	testing.expect_value(t, clips[4].rect, clips[0].rect)
	testing.expect_value(t, clips[4].clip_radii, [4]f32{})
	testing.expect_value(t, clips[5].rect.w, -1)

	// Only the radius changed: the frame still shows something new.
	state.radius = 4
	dt.frame(&harness)
	testing.expect(t, harness.out.changed, "a new clip radius repaints")
	clips = clips_of(harness.out.commands)
	testing.expect_value(t, clips[1].clip_radii, [4]f32{4, 4, 4, 4})
}

clip_draw_cut :: proc(ui: ^dui.UI, rect: dui.Rect) {
	dui.draw_clip_begin(ui, {rect.x - 20, rect.y - 20, 60, 60}, 30)
	dui.draw_rect(ui, rect, {255, 0, 0, 255})
	dui.draw_clip_end(ui)
	dui.draw_rect(ui, rect, {0, 0, 0, 255})
}

// In a clipping box with round corners, as a canvas in an element with overflow: hidden.
clip_draw_in_box_app :: proc(ui: ^dui.UI, data: rawptr) {
	box := dui.Box {
		width  = dui.fixed(100),
		height = dui.fixed(100),
		radius = 10,
		clip   = true,
	}
	if dui.box(ui, box) {
		dui.custom(ui, {width = dui.grow(), height = dui.grow()}, clip_draw_cut)
	}
}

@(test)
draw_clip_keeps_the_box_corners :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, clip_draw_in_box_app, nil)
	defer dt.stop(&harness)

	clips := clips_of(harness.out.commands)
	if !testing.expect_value(t, len(clips), 3) do return
	// The circle's corner, its centre at 10, 10, rounds the bottom right; the box's the rest.
	testing.expect_value(t, clips[0].rect, dui.Rect{0, 0, 40, 40})
	testing.expect_value(t, clips[0].clip_radii, [4]f32{10, 10, 30, 10})
	testing.expect_value(t, clips[1].rect, dui.Rect{0, 0, 100, 100})
	testing.expect_value(t, clips[1].clip_radii, [4]f32{10, 10, 10, 10})
	testing.expect_value(t, clips[2].rect.w, -1)
}

clip_draw_memo_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Clip_Draw)(data)
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		if state.gap > 0 do dui.gap(ui, state.gap)
		if dui.column(ui, {padding = dui.all(10), radius = 10, clip = true}) {
			dui.region(
				ui,
				{width = dui.fixed(200), height = dui.fixed(100)},
				clip_draw_rounded,
				state,
			)
			if dui.memo(ui, 1, {width = dui.fixed(200), height = dui.fixed(40), clip = true}) {
				state.builds += 1
				dui.text(ui, "Memo")
			}
		}
	}
}

// A memo replayed after a draw that clipped gets the clip around it, not the draw's.
@(test)
draw_clip_with_a_memo :: proc(t: ^testing.T) {
	state := Clip_Draw {
		radius = 8,
	}
	harness: dt.Harness
	dt.start(&harness, clip_draw_memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	before := clips_of(harness.out.commands)
	builds := state.builds

	state.gap = 30
	dt.frame(&harness)
	testing.expect_value(t, state.builds, builds)
	after := clips_of(harness.out.commands)
	if !testing.expect_value(t, len(after), len(before)) do return
	for clip, clip_idx in before {
		moved := clip.rect
		if moved.w >= 0 do moved.y += 30
		testing.expect_value(t, after[clip_idx].rect, moved)
		testing.expect_value(t, after[clip_idx].clip_radii, clip.clip_radii)
	}
}
