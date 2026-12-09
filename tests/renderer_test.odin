package dui_tests

import dui "../dui"
import "core:testing"

INTER :: cstring("examples/gallery/assets/Inter-Regular.ttf")

@(test)
shaper_paragraph :: proc(t: ^testing.T) {
	renderer: dui.Renderer
	_ = dui.offscreen_init(&renderer)
	defer dui.offscreen_destroy(&renderer)

	font := dui.font_load(&renderer, INTER)

	ligated := dui.shaped_glyphs(&renderer, dui.shape_plain(&renderer, font, "fi fi"))
	plain := dui.shaped_glyphs(
		&renderer,
		dui.shape_plain(&renderer, font, "fi fi", {no_ligatures = true}),
	)
	testing.expect(t, len(plain) == 5)
	testing.expect(t, len(ligated) <= len(plain))

	words := dui.shaped_glyphs(&renderer, dui.shape_plain(&renderer, font, "hello world"))
	breaks := 0
	for glyph in words {
		if .Break_Before in glyph.flags {
			breaks += 1
			testing.expect_value(t, glyph.cluster, 6)
		}
	}
	testing.expect_value(t, breaks, 1)
	testing.expect(t, .Space in words[5].flags)
	testing.expect(t, dui.glyphs_width(words) > 4)

	// Hebrew in a left to right paragraph sits at level 1 even without a font for it.
	mixed := dui.shape_plain(&renderer, font, "ab שלום")
	mixed_glyphs := dui.shaped_glyphs(&renderer, mixed)
	testing.expect_value(t, mixed.base_level, 0)
	testing.expect_value(t, mixed_glyphs[0].level, 0)
	testing.expect_value(t, mixed_glyphs[len(mixed_glyphs) - 1].level, 1)

	levels := []u8{0, 0, 1, 1, 1}
	order: [5]int
	dui.bidi_visual_order(levels, order[:])
	testing.expect_value(t, order, [5]int{0, 1, 4, 3, 2})

	ascent, descent, _ := dui.font_line_metrics(&renderer, font)
	testing.expect(t, ascent > 0.5 && descent > 0.1)
}

@(test)
scheduler_refuses_past_budget :: proc(t: ^testing.T) {
	sched: dui.Scheduler
	kind := dui.sched_kind("test work")
	dui.sched_set_rate(&sched, 60)
	dui.sched_begin(&sched, false)
	testing.expect(t, dui.sched_room(&sched, kind))
	dui.sched_note(&sched, kind, 1000, 1)
	testing.expect(t, dui.sched_room(&sched, kind))
	dui.sched_unit_begin(&sched, kind)
	dui.sched_unit_end(&sched)
	testing.expect(t, !dui.sched_room(&sched, kind))
	testing.expect(t, dui.sched_end(&sched))
}

// A frame whose own work fills the period still runs one unit, even after a room check that
// found nothing to do, as the image poll does at the start of each frame.
@(test)
scheduler_force_waits_for_a_unit :: proc(t: ^testing.T) {
	sched: dui.Scheduler
	kind := dui.sched_kind("forced work")
	dui.sched_set_rate(&sched, 60)
	sched.history[0] = sched.period
	dui.sched_begin(&sched, false)
	dui.sched_note(&sched, kind, 5, 1)
	testing.expect(t, dui.sched_room(&sched, dui.UNIT_IMAGE))
	testing.expect(t, dui.sched_room(&sched, kind))
	dui.sched_unit_begin(&sched, kind)
	dui.sched_unit_end(&sched)
	testing.expect(t, !dui.sched_room(&sched, kind))
	dui.sched_end(&sched)
}

// Frames whose own work runs past the period, as on a loaded machine, keep a slice for small
// units, so text and images keep coming, until the slice is used; a busy frame doesn't.
@(test)
scheduler_floor_on_long_frames :: proc(t: ^testing.T) {
	sched: dui.Scheduler
	kind := dui.sched_kind("small work")
	dui.sched_set_rate(&sched, 60)
	sched.history[0] = sched.period
	dui.sched_begin(&sched, false)
	testing.expect(t, dui.sched_budget(&sched) < 0)
	// Each unit is given its time, as sched_unit_end notes it: timed for real, a test thread
	// preempted on a loaded machine would use the slice up between two clock reads.
	UNIT_MS :: 0.2
	for _ in 0 ..< 3 {
		testing.expect(t, dui.sched_room(&sched, kind))
		sched.spent += UNIT_MS
		sched.ran = true
		dui.sched_note(&sched, kind, UNIT_MS)
	}
	sched.spent = sched.period * dui.SCHED_FLOOR
	testing.expect(t, !dui.sched_room(&sched, kind))
	dui.sched_end(&sched)

	sched.history[0] = sched.period
	dui.sched_begin(&sched, true)
	testing.expect(t, !dui.sched_room(&sched, kind))
	dui.sched_end(&sched)
}
