package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"
import "core:unicode/utf8"

BIDI_GLYPH :: 6
MIXED :: "abc אבג 123"

bidi_style :: proc() -> dui.Text_Style {
	return {size = 10}
}

bidi_layout :: proc(
	harness: ^dt.Harness,
	text: string,
	max_w: f32 = 0,
	dir := dui.Text_Dir.Auto,
) -> ^dui.Text_Layout {
	style := bidi_style()
	style.dir = dir
	return dui.layout_text(&harness.ui, text, style, max_w, context.temp_allocator)
}

bidi_empty_app :: proc(ui: ^dui.UI, data: rawptr) {}

@(test)
bidi_levels_follow_uax9 :: proc(t: ^testing.T) {
	levels := make([]u8, len(MIXED), context.temp_allocator)
	base := dui.bidi_levels(MIXED, .Auto, levels)
	testing.expect_value(t, base, 0)

	want := []u8{0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2}
	testing.expectf(t, slice_equal(levels, want), "levels %v, want %v", levels, want)

	arabic := "عربي 12"
	arabic_levels := make([]u8, len(arabic), context.temp_allocator)
	testing.expect_value(t, dui.bidi_levels(arabic, .Auto, arabic_levels), 1)
	testing.expect_value(t, arabic_levels[0], 1)
	testing.expect_value(t, arabic_levels[len(arabic) - 1], 2)

	forced := make([]u8, 3, context.temp_allocator)
	testing.expect_value(t, dui.bidi_levels("abc", .RTL, forced), 1)
	testing.expect_value(t, forced[0], 2)

	testing.expect(t, !dui.has_rtl("plain café 日本 ✓"))
	testing.expect(t, dui.has_rtl("x אבג"))
	testing.expect(t, dui.has_rtl("مرحبا"))
	testing.expect(t, dui.has_rtl("a‏b"))
}

slice_equal :: proc(a, b: []u8) -> bool {
	if len(a) != len(b) do return false

	for value, idx in a {
		if value != b[idx] do return false
	}

	return true
}

@(test)
pure_rtl_is_reversed_and_right_aligned :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	text_layout := bidi_layout(&harness, "אבג")
	line := text_layout.lines[0]
	testing.expect(t, line.rtl)
	testing.expect_value(t, len(line.runs), 1)
	testing.expect_value(t, text_layout.width, 3 * BIDI_GLYPH)

	dui.align_text(text_layout, 100, .Start)
	testing.expect_value(t, text_layout.lines[0].x, 100 - 3 * BIDI_GLYPH)
	testing.expect_value(t, dui.caret_pos(text_layout, 0).x, 100)
	testing.expect_value(t, dui.caret_pos(text_layout, 2).x, 100 - BIDI_GLYPH)
	testing.expect_value(t, dui.caret_pos(text_layout, 6).x, 100 - 3 * BIDI_GLYPH)

	dui.align_text(text_layout, 100, .End)
	testing.expect_value(t, dui.caret_pos(text_layout, 6).x, 0)
}

@(test)
rtl_text_node_draws_right_aligned :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		if dui.column(ui, {width = dui.fixed(200)}) {
			dui.text(ui, "אבג", {width = dui.fixed(120), size = 10})
			dui.text(ui, "abc", {width = dui.fixed(120), size = 10, dir = .RTL})
			if dui.box(ui, {width = dui.fixed(120), text = {dir = .RTL}}) {
				dui.text(ui, "xyz", {width = dui.fixed(120), size = 10})
			}
		}
	})
	defer dt.stop(&harness)

	found := 0
	for command in harness.out.commands {
		if command.kind != .Text do continue

		switch command.text {
		case "אבג":
			testing.expect(t, command.rtl)
			testing.expect_value(t, command.rect.x, 120 - 3 * BIDI_GLYPH)
			found += 1
		case "abc", "xyz":
			testing.expect(t, !command.rtl)
			testing.expect_value(t, command.rect.x, 120 - 3 * BIDI_GLYPH)
			found += 1
		}
	}
	testing.expect_value(t, found, 3)
}

@(test)
mixed_text_runs_are_reordered :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	text_layout := bidi_layout(&harness, MIXED)
	line := text_layout.lines[0]
	testing.expect(t, !line.rtl)
	testing.expect_value(t, len(line.runs), 3)
	if len(line.runs) != 3 do return

	want := [3]struct {
		text:  string,
		level: u8,
		x:     f32,
	}{{"abc ", 0, 0}, {"123", 2, 24}, {"אבג ", 1, 42}}
	for run, run_idx in line.runs {
		testing.expect_value(t, text_layout.text[run.start:run.end], want[run_idx].text)
		testing.expect_value(t, run.level, want[run_idx].level)
		testing.expect_value(t, run.x, want[run_idx].x)
	}
	testing.expect_value(t, line.width, 11 * BIDI_GLYPH)

	caret := [?][2]f32 {
		{0, 0},
		{3, 18},
		{4, 24},
		{6, 60},
		{8, 54},
		{10, 48},
		{11, 42},
		{12, 30},
		{14, 42},
	}
	for pair in caret {
		caret_x := dui.caret_pos(text_layout, int(pair[0])).x
		testing.expectf(
			t,
			caret_x == pair[1],
			"caret at %v: %v, want %v",
			pair[0],
			caret_x,
			pair[1],
		)
	}

	plain := bidi_layout(&harness, "abc def 123")
	plain_line := plain.lines[0]
	testing.expect(t, len(plain_line.runs) == 0 && !plain_line.rtl)
}

@(test)
bidi_hit_test_round_trips :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	texts := []string{MIXED, "אבג abc", "שלום world 42!", "مرحبا بالعالم 2024"}
	for text in texts {
		for dir in ([]dui.Text_Dir{.Auto, .LTR, .RTL}) {
			text_layout := bidi_layout(&harness, text, 0, dir)
			dui.align_text(text_layout, 300, .Start)
			for offset := 0; offset <= len(text); offset = next_rune(text, offset) {
				x := dui.caret_pos(text_layout, offset).x
				back := dui.offset_at(text_layout, {x, 1})
				back_x := dui.caret_pos(text_layout, back).x
				testing.expectf(
					t,
					abs(back_x - x) < 0.01,
					"%q %v: %v -> x %v -> %v at x %v",
					text,
					dir,
					offset,
					x,
					back,
					back_x,
				)

				shared := 0
				for other := 0; other <= len(text); other = next_rune(text, other) {
					if abs(dui.caret_pos(text_layout, other).x - x) < 0.01 {
						shared += 1
					}
					if other == len(text) {
						break
					}
				}
				if shared == 1 {
					testing.expectf(t, back == offset, "%q %v: %v -> %v", text, dir, offset, back)
				}
				if offset == len(text) do break
			}
		}
	}
}

next_rune :: proc(text: string, offset: int) -> int {
	if offset >= len(text) do return len(text)

	_, size := utf8.decode_rune_in_string(text[offset:])
	return offset + size
}

@(test)
selection_across_direction_boundary :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	text_layout := bidi_layout(&harness, MIXED)
	spans := dui.range_spans(text_layout, 0, 2, 8)
	testing.expect_value(t, len(spans), 2)
	if len(spans) == 2 {
		testing.expect_value(t, spans[0], [2]f32{12, 24})
		testing.expect_value(t, spans[1], [2]f32{54, 66})
	}

	whole := dui.range_spans(text_layout, 0, 0, len(MIXED))
	testing.expect_value(t, len(whole), 1)
	if len(whole) == 1 {
		testing.expect_value(t, whole[0], [2]f32{0, 66})
	}
}

Bidi_Doc :: struct {
	field: strings.Builder,
}

@(test)
selection_rects_are_drawn_per_run :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		dui.text(ui, MIXED, {selectable = true, size = 10})
	})
	defer dt.stop(&harness)

	node := dt.find(&harness, .Static_Text, MIXED)
	origin := dui.Vec2{node.rect.x, node.rect.y + 4}
	dt.drag(&harness, origin + {13, 0}, origin + {55, 0})
	dt.tick(&harness)

	rects := 0
	for command in harness.out.commands {
		if command.kind == .Rect && command.color == harness.ui.styles.selection {
			rects += 1
		}
	}
	testing.expect_value(t, rects, 2)
}

@(test)
arrow_keys_move_visually :: proc(t: ^testing.T) {
	doc: Bidi_Doc
	doc.field = strings.builder_make()
	defer strings.builder_destroy(&doc.field)

	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
			doc := (^Bidi_Doc)(data)
			dui.field(ui, &doc.field, {label = "Bidi", width = dui.fixed(300)})
		}, &doc)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Text_Field, "Bidi")
	dt.type(&harness, "abc אבג")
	head :: proc(harness: ^dt.Harness) -> int {
		return int(dt.find(harness, .Text_Field, "Bidi").sel_end)
	}
	testing.expect_value(t, head(&harness), 10)

	steps := []struct {
		key:  dui.Key,
		head: int,
	} {
		{.Right, 8},
		{.Right, 6},
		{.Right, 4},
		{.Right, 4},
		{.Left, 6},
		{.Left, 8},
		{.Left, 10},
		{.Left, 3},
		{.Left, 2},
		{.Right, 3},
		{.Right, 4},
	}
	for step, step_idx in steps {
		before := harness.out.ime.rect.x
		moved := head(&harness) != step.head || step_idx == 2
		dt.key(&harness, step.key)
		testing.expectf(
			t,
			head(&harness) == step.head,
			"step %v %v: head %v, want %v",
			step_idx,
			step.key,
			head(&harness),
			step.head,
		)
		if moved {
			x := harness.out.ime.rect.x
			moved_that_way := x < before
			if step.key == .Right {
				moved_that_way = x > before
			}
			testing.expectf(
				t,
				moved_that_way,
				"step %v %v: caret x %v -> %v",
				step_idx,
				step.key,
				before,
				x,
			)
		}
	}

	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "אבג")
	testing.expect_value(t, head(&harness), 6)
	rtl_steps := []struct {
		key:  dui.Key,
		head: int,
	} {
		{.Left, 6},
		{.Right, 4},
		{.Right, 2},
		{.Right, 0},
		{.Right, 0},
		{.Left, 2},
		{.End, 6},
		{.Home, 0},
	}
	for step, step_idx in rtl_steps {
		dt.key(&harness, step.key)
		testing.expectf(
			t,
			head(&harness) == step.head,
			"rtl step %v %v: head %v, want %v",
			step_idx,
			step.key,
			head(&harness),
			step.head,
		)
	}
}

@(test)
rtl_field_caret_starts_at_right :: proc(t: ^testing.T) {
	doc: Bidi_Doc
	doc.field = strings.builder_make()
	defer strings.builder_destroy(&doc.field)

	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
			doc := (^Bidi_Doc)(data)
			dui.field(ui, &doc.field, {label = "Rtl", width = dui.fixed(200), dir = .RTL})
		}, &doc)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Text_Field, "Rtl")
	field := dt.find(&harness, .Text_Field, "Rtl")
	testing.expectf(
		t,
		harness.out.ime.rect.x > field.rect.x + field.rect.w - 20,
		"caret x %v in %v",
		harness.out.ime.rect.x,
		field.rect,
	)

	dt.type(&harness, "אב")
	right := harness.out.ime.rect.x
	dt.type(&harness, "ג")
	testing.expectf(
		t,
		harness.out.ime.rect.x < right,
		"caret moves left as RTL text grows: %v then %v",
		right,
		harness.out.ime.rect.x,
	)
}

@(test)
bidi_wrapping_keeps_logical_breaks :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	mixed := "one אבג two דהו three זחט four חטי five 12 34"
	latin := "one abc two def three ghi four jkl five 12 34"
	max_w: f32 = 14 * BIDI_GLYPH
	bidi := bidi_layout(&harness, mixed, max_w)
	plain := bidi_layout(&harness, latin, max_w)
	testing.expect_value(t, len(bidi.lines), len(plain.lines))
	if len(bidi.lines) != len(plain.lines) do return

	for line, line_idx in bidi.lines {
		other := plain.lines[line_idx]
		testing.expect_value(t, utf8.rune_count_in_string(mixed[:line.start]), other.start)
		testing.expect_value(t, utf8.rune_count_in_string(mixed[:line.end]), other.end)
		testing.expect_value(t, line.width, other.width)

		covered := 0
		pen: f32 = 0
		for run in line.runs {
			covered += run.end - run.start
			testing.expect_value(t, run.x, pen)
			pen += run.w
		}
		if len(line.runs) > 0 {
			testing.expect_value(t, covered, line.end - line.start)
		}

		for word in ([]string{"אבג", "דהו", "זחט", "חטי"}) {
			word_offset := strings.index(mixed[line.start:line.end], word)
			if word_offset < 0 do continue

			first := line.start + word_offset
			last := first + len(word)
			head := dui.range_spans(bidi, line_idx, first, first + 2)
			tail := dui.range_spans(bidi, line_idx, last - 2, last)
			testing.expectf(t, head[0][0] > tail[0][0], "%v reversed on line %v", word, line_idx)
			testing.expect(t, tail[0][0] >= 0 && head[0][1] <= line.width)
		}
	}
}

@(test)
rich_text_reorders_frags :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bidi_empty_app)
	defer dt.stop(&harness)

	spans := []dui.Span {
		{text = "abc "},
		{text = "אבג", style = {weight = .Bold}},
		{text = " 123"},
	}
	rich := dui.layout_rich(&harness.ui, spans, bidi_style(), 0, context.temp_allocator)
	line := rich.lines[0]
	testing.expect(t, !line.rtl)
	want := []struct {
		text:  string,
		level: u8,
		x:     f32,
	}{{"abc ", 0, 0}, {"123", 2, 24}, {" ", 1, 42}, {"אבג", 1, 48}}
	frags := rich.frags[line.first:line.first + line.count]
	testing.expect_value(t, len(frags), len(want))
	if len(frags) != len(want) do return

	for frag, frag_idx in frags {
		frag_text := spans[frag.span].text[frag.start:frag.end]
		testing.expect_value(t, frag_text, want[frag_idx].text)
		testing.expect_value(t, frag.level, want[frag_idx].level)
		testing.expect_value(t, frag.x, want[frag_idx].x)
	}

	testing.expect_value(t, dui.rich_offset_at(&harness.ui, rich, {65, 1}, 200, .Start), 4)
	testing.expect_value(t, dui.rich_offset_at(&harness.ui, rich, {61, 1}, 200, .Start), 6)

	rtl := dui.layout_rich(
		&harness.ui,
		[]dui.Span{{text = "שלום"}},
		bidi_style(),
		0,
		context.temp_allocator,
	)
	testing.expect(t, rtl.lines[0].rtl)
	testing.expect_value(t, rtl.frags[0].level, 1)
}

// Deleting, cutting and pasting take what a selection covers, and all of it after a select all.
@(test)
bidi_edits_follow_the_selection :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.type(&harness, "שלוםWord")
	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .X, {.Cmd})
	testing.expect_value(t, strings.to_string(state.area), "")
	testing.expect_value(t, string(harness.clip[:]), "שלוםWord")

	dt.type(&harness, "two wordsשלום")
	dt.key(&harness, .Left, {.Cmd, .Shift})
	dt.key(&harness, .C, {.Cmd})
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.area), "two wordsשלום")
}
