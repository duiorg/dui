package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Doc_App :: struct {
	line: strings.Builder,
}

doc_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Doc_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.field(ui, &state.line, {label = "Line", width = dui.fixed(300)})
		if dui.box(ui, {select_text = true, label = "A", role = .Group, width = dui.fixed(400)}) {
			dui.text(ui, "Alpha first paragraph")
		}
		if dui.column(
			ui,
			{select_text = true, label = "B", role = .Group, width = dui.fixed(400), gap = 16},
		) {
			dui.text(ui, "Beta second paragraph")
			if dui.row(ui, {gap = 8}) {
				dui.text(ui, "Name")
				dui.text(ui, "Ada")
			}
			dui.text(ui, "One line\nTwo line")
		}
	}
}

doc_start :: proc(harness: ^dt.Harness, state: ^Doc_App) {
	state.line = strings.builder_make()
	dt.start(harness, doc_app, state)
}

doc_stop :: proc(harness: ^dt.Harness, state: ^Doc_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.line)
}

doc_node :: proc(harness: ^dt.Harness, text: string) -> ^dui.Node {
	for &node in harness.ui.nodes {
		if node.kind == .Text &&
		   node.text_idx >= 0 &&
		   harness.ui.node_texts[node.text_idx].text == text {
			return &node
		}
	}
	return nil
}

doc_selected :: proc(harness: ^dt.Harness, text: string) -> bool {
	node := doc_node(harness, text)
	if node == nil || node.text_idx < 0 do return false
	nt := &harness.ui.node_texts[node.text_idx]
	return nt.sel_hi > nt.sel_lo
}

@(test)
one_document_selection_at_a_time :: proc(t: ^testing.T) {
	state: Doc_App
	harness: dt.Harness
	doc_start(&harness, &state)
	defer doc_stop(&harness, &state)

	alpha := doc_node(&harness, "Alpha first paragraph")
	dt.double_click(&harness, {alpha.x + 4, alpha.y + 6})
	testing.expect(t, doc_selected(&harness, "Alpha first paragraph"))

	harness.time += 1
	beta := doc_node(&harness, "Beta second paragraph")
	dt.double_click(&harness, {beta.x + 4, beta.y + 6})
	testing.expect(t, doc_selected(&harness, "Beta second paragraph"))
	testing.expect(
		t,
		!doc_selected(&harness, "Alpha first paragraph"),
		"selecting in B should clear A",
	)

	harness.time += 1
	dt.click(&harness, {700, 550})
	testing.expect(
		t,
		!doc_selected(&harness, "Beta second paragraph"),
		"clicking empty space should clear",
	)

	harness.time += 1
	beta = doc_node(&harness, "Beta second paragraph")
	dt.double_click(&harness, {beta.x + 4, beta.y + 6})
	harness.time += 1
	dt.click_on(&harness, .Text_Field, "Line")
	testing.expect(
		t,
		!doc_selected(&harness, "Beta second paragraph"),
		"focusing a field should clear",
	)

	harness.time += 1
	beta = doc_node(&harness, "Beta second paragraph")
	dt.double_click(&harness, {beta.x + 4, beta.y + 6})
	dt.key(&harness, .Tab)
	testing.expect(
		t,
		!doc_selected(&harness, "Beta second paragraph"),
		"tabbing away should clear",
	)
}

@(test)
document_selection_extends_with_keys :: proc(t: ^testing.T) {
	state: Doc_App
	harness: dt.Harness
	doc_start(&harness, &state)
	defer doc_stop(&harness, &state)

	beta := doc_node(&harness, "Beta second paragraph")
	dt.double_click(&harness, {beta.x + 4, beta.y + 6})
	dt.key(&harness, .Right, {.Shift, .Alt})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "Beta second")

	dt.key(&harness, .Right, {.Shift, .Cmd})
	dt.key(&harness, .Right, {.Shift})
	dt.key(&harness, .Right, {.Shift})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "Beta second paragraph\n\nN")

	dt.key(&harness, .Down, {.Shift})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "Beta second paragraph\n\nName\tAda\n\nO")

	dt.key(&harness, .Down, {.Shift, .Cmd})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(
		t,
		dt.clipboard(&harness),
		"Beta second paragraph\n\nName\tAda\n\nOne line\nTwo line",
	)

	dt.key(&harness, .Left, {.Shift})
	dt.key(&harness, .Left, {.Shift, .Alt})
	dt.key(&harness, .Home, {.Shift})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(
		t,
		dt.clipboard(&harness),
		"Beta second paragraph\n\nName\tAda\n\nOne line\n",
	)
}

@(test)
document_triple_click_and_shift_click :: proc(t: ^testing.T) {
	state: Doc_App
	harness: dt.Harness
	doc_start(&harness, &state)
	defer doc_stop(&harness, &state)

	lines := doc_node(&harness, "One line\nTwo line")
	line_h := lines.h / 2
	dt.triple_click(&harness, {lines.x + 4, lines.y + line_h * 1.5})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "Two line")

	harness.time += 1
	beta := doc_node(&harness, "Beta second paragraph")
	dt.double_click(&harness, {beta.x + 2, beta.y + 6})
	harness.time += 1
	harness.ui.mods = {.Shift}
	dt.click(&harness, {beta.x + FAKE_CHAR_WIDTH * 13.5, beta.y + 6})
	harness.ui.mods = {}
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "Beta second paragraph")
}

@(test)
line_breaks_follow_punctuation_rules :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {})
	defer dt.stop(&harness)

	style := dui.Text_Style {
		size = 10,
	}
	cjk := dui.layout_text(
		&harness.ui,
		"你好你好。",
		style,
		6 * 4 + 1,
		context.temp_allocator,
	)
	testing.expect(t, len(cjk.lines) == 2)
	for line in cjk.lines[1:] {
		testing.expectf(
			t,
			!strings.has_prefix(cjk.text[line.start:], "。"),
			"line starts with 。",
		)
	}

	url := dui.layout_text(
		&harness.ui,
		"example.com/docs/page",
		style,
		6 * 14,
		context.temp_allocator,
	)
	url_first_line := url.lines[0]
	testing.expect_value(t, url.text[url_first_line.start:url_first_line.end], "example.com/")

	dash := dui.layout_text(
		&harness.ui,
		"wordword—nextword",
		style,
		6 * 12,
		context.temp_allocator,
	)
	dash_first_line := dash.lines[0]
	testing.expect_value(t, dash.text[dash_first_line.start:dash_first_line.end], "wordword—")

	spans := []dui.Span{{text = "你好你好"}, {text = "你好。"}}
	rich := dui.layout_rich(&harness.ui, spans, style, 6 * 4 + 1, context.temp_allocator)
	testing.expectf(
		t,
		len(rich.lines) == 2,
		"rich CJK should wrap into 2 lines, got %v",
		len(rich.lines),
	)
	if len(rich.lines) == 2 {
		second_line := rich.lines[1]
		first := rich.frags[second_line.first]
		testing.expectf(
			t,
			first.span == 1 && first.start == 0,
			"second line should start at 你好。, got span %v at %v",
			first.span,
			first.start,
		)
	}
}

Doc_Scroll_App :: struct {
	line: strings.Builder,
}

doc_scroll_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Doc_Scroll_App)(data)
	if dui.row(ui, {gap = 10}) {
		if dui.column(ui, {}) {
			dui.field(ui, &state.line, {label = "Line", width = dui.fixed(200)})
		}
		if dui.scroll(
			ui,
			{width = dui.fixed(300), height = dui.fixed(200), label = "Doc", role = .Group},
			keys = .Page,
		) {
			for i in 0 ..< 200 {
				dui.text(ui, "Line of the document", {key = u64(i)})
			}
		}
		if dui.scroll(
			ui,
			{width = dui.fixed(200), height = dui.fixed(200), label = "Side", role = .Group},
		) {
			for i in 0 ..< 50 {
				dui.text(ui, "Side line", {key = u64(i)})
			}
		}
	}
}

doc_offset :: proc(harness: ^dt.Harness, label: string) -> f32 {
	node := dt.find(harness, .Group, label)
	return dui.scroll_state(&harness.ui, node.id).offset.y
}

@(test)
keys_scroll_document_without_focus :: proc(t: ^testing.T) {
	state: Doc_Scroll_App
	state.line = strings.builder_make()
	defer strings.builder_destroy(&state.line)
	harness: dt.Harness
	dt.start(&harness, doc_scroll_app, &state)
	defer dt.stop(&harness)

	doc := dt.find(&harness, .Group, "Doc")
	dt.move(&harness, dt.center(doc))
	dt.key(&harness, .Down)
	testing.expect_value(t, doc_offset(&harness, "Doc"), 40)
	dt.key(&harness, .Page_Down)
	dt.key(&harness, .Space)
	testing.expect_value(t, doc_offset(&harness, "Doc"), 390)
	dt.key(&harness, .Space, {.Shift})
	testing.expect_value(t, doc_offset(&harness, "Doc"), 215)
	dt.key(&harness, .Home)
	testing.expect_value(t, doc_offset(&harness, "Doc"), 0)

	side := dt.find(&harness, .Group, "Side")
	harness.time += 1
	dt.click(&harness, dt.center(doc))
	dt.move(&harness, dt.center(side))
	dt.key(&harness, .Down)
	testing.expect_value(t, doc_offset(&harness, "Doc"), 40)
	testing.expect_value(t, doc_offset(&harness, "Side"), 0)

	harness.time += 1
	dt.click_on(&harness, .Text_Field, "Line")
	dt.move(&harness, dt.center(doc))
	dt.key(&harness, .Down)
	dt.key(&harness, .Space)
	testing.expect_value(t, doc_offset(&harness, "Doc"), 40)
}

@(test)
selectable_text_extends_by_line :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		if dui.column(ui, {padding = dui.all(20), width = dui.fixed(200)}) {
			dui.text(ui, "first line\nsecond line\nthird line", {selectable = true})
		}
	})
	defer dt.stop(&harness)

	node := doc_node(&harness, "first line\nsecond line\nthird line")
	dt.click(&harness, {node.x + 2, node.y + 4})
	dt.key(&harness, .Down, {.Shift})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "first line\n")

	dt.key(&harness, .Down, {.Shift, .Cmd})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "first line\nsecond line\nthird line")

	dt.key(&harness, .Up, {.Shift})
	dt.key(&harness, .Left, {.Shift, .Cmd})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "first line\n")
}

@(test)
narrow_box_wraps_cjk_and_urls :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		if dui.column(ui, {padding = dui.all(20), gap = 10}) {
			if dui.box(ui, {width = dui.fixed(100)}) {
				dui.text(ui, "日本語の文章は、句読点で行を始めません。")
			}
			if dui.box(ui, {width = dui.fixed(150)}) {
				dui.text(ui, "example.com/docs/guides/page")
			}
		}
	})
	defer dt.stop(&harness)

	cjk := doc_node(&harness, "日本語の文章は、句読点で行を始めません。")
	url := doc_node(&harness, "example.com/docs/guides/page")
	testing.expectf(t, cjk.w <= 100, "CJK text is %v wide in a 100 wide box", cjk.w)
	testing.expectf(t, url.w <= 150, "URL is %v wide in a 150 wide box", url.w)
	testing.expectf(
		t,
		cjk.h > 30 && url.h > 30,
		"both should wrap: heights %v and %v",
		cjk.h,
		url.h,
	)
}

@(test)
copy_keeps_spacing_of_skipped_paragraphs :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		if dui.scroll(ui, {width = dui.fixed(400), height = dui.fixed(300)}) {
			if dui.column(ui, {gap = 16, select_text = true, width = dui.grow()}) {
				for i in 0 ..< 300 {
					dui.text(ui, "Paragraph", {key = u64(i)})
				}
			}
		}
	})
	defer dt.stop(&harness)

	first := doc_node(&harness, "Paragraph")
	dt.click(&harness, {first.x + 2, first.y + 4})
	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .C, {.Cmd})
	copied := dt.clipboard(&harness)
	testing.expect_value(t, strings.count(copied, "Paragraph\n\nParagraph"), 150)
	testing.expect_value(t, strings.count(copied, "\n\n"), 299)
}

@(test)
long_word_moves_to_next_line_before_breaking :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {})
	defer dt.stop(&harness)

	style := dui.Text_Style {
		size = 10,
	}
	plain := dui.layout_text(
		&harness.ui,
		"hi abcdefghijkl mn",
		style,
		6 * 8,
		context.temp_allocator,
	)
	want := []string{"hi ", "abcdefgh", "ijkl mn"}
	testing.expect_value(t, len(plain.lines), len(want))
	for line, line_idx in plain.lines {
		if line_idx < len(want) {
			testing.expect_value(t, plain.text[line.start:line.end], want[line_idx])
		}
	}

	spans := []dui.Span{{text = "hi "}, {text = "abcdefghijkl"}, {text = " mn"}}
	rich := dui.layout_rich(&harness.ui, spans, style, 6 * 8, context.temp_allocator)
	testing.expect_value(t, len(rich.lines), 3)
	if len(rich.lines) == 3 {
		second_line := rich.lines[1]
		second := rich.frags[second_line.first]
		testing.expect_value(t, second.span, 1)
		testing.expect_value(t, second.start, 0)
		testing.expect_value(t, second.end, 8)
		testing.expect_value(t, rich.lines[0].width, 12)
	}
}
