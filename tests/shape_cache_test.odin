package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

@(test)
shape_eviction_keeps_live_slots :: proc(t: ^testing.T) {
	ui: dui.UI
	dui.ui_init(&ui, {})
	defer dui.ui_destroy(&ui)

	for frame in 0 ..< dui.SHAPE_MAX_AGE + 1 {
		dui.frame_begin(&ui, {400, 300}, f64(frame))
		if frame == 0 do _ = dui.shape(&ui, 0, 14, "old")
		_ = dui.shape(&ui, 0, 14, "current")
		dui.frame_end(&ui)
	}

	dui.frame_begin(&ui, {400, 300}, f64(ui.frame))
	slots := 0
	for slot in ui.shape_fast {
		if slot.entry == nil do continue
		testing.expect(t, slot.entry == ui.shapes[slot.key])
		slots += 1
	}
	testing.expect_value(t, slots, 1)
	testing.expect_value(t, len(ui.shapes), 1)
	dui.frame_end(&ui)
}

Long_Note :: struct {
	text: strings.Builder,
}

long_note_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Long_Note)(data)
	dui.text_area(ui, &state.text, {label = "Note", rows = 10, width = dui.fixed(400)})
}

// Each keystroke makes a new paragraph; the old one's shape must go, or one long paragraph
// grows the cache by its size on every key.
@(test)
shape_cache_drops_edited_paragraphs :: proc(t: ^testing.T) {
	state: Long_Note
	state.text = strings.builder_make()
	defer strings.builder_destroy(&state.text)
	for _ in 0 ..< 2000 do strings.write_string(&state.text, "word ")

	harness: dt.Harness
	dt.start(&harness, long_note_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Text_Area, "Note")
	before := len(harness.ui.shapes)
	dt.type(&harness, "abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz")

	testing.expect_value(t, strings.builder_len(state.text), 10_000 + 52)
	testing.expectf(
		t,
		len(harness.ui.shapes) <= before + 4,
		"shapes grew from %d to %d",
		before,
		len(harness.ui.shapes),
	)
}
