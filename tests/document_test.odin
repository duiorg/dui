package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Doc_App :: struct {
	line: strings.Builder,
}

doc_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Doc_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &s.line, {label = "Line", width = doui.fixed(300)})
		if doui.box(ui, {select_text = true, label = "A", role = .Group, width = doui.fixed(400)}) {
			doui.text(ui, "Alpha first paragraph")
		}
		if doui.column(ui, {select_text = true, label = "B", role = .Group, width = doui.fixed(400), gap = 16}) {
			doui.text(ui, "Beta second paragraph")
			if doui.row(ui, {gap = 8}) {
				doui.text(ui, "Name")
				doui.text(ui, "Ada")
			}
			doui.text(ui, "One line\nTwo line")
		}
	}
}

doc_start :: proc(h: ^dt.Harness, s: ^Doc_App) {
	s.line = strings.builder_make()
	dt.start(h, doc_app, s)
}

doc_stop :: proc(h: ^dt.Harness, s: ^Doc_App) {
	dt.stop(h)
	strings.builder_destroy(&s.line)
}

doc_node :: proc(h: ^dt.Harness, text: string) -> ^doui.Node {
	for &node in h.ui.nodes {
		if node.kind == .Text && node.text == text {
			return &node
		}
	}
	return nil
}

doc_selected :: proc(h: ^dt.Harness, text: string) -> bool {
	node := doc_node(h, text)
	return node != nil && node.sel_hi > node.sel_lo
}

@(test)
one_document_selection_at_a_time :: proc(t: ^testing.T) {
	s: Doc_App
	h: dt.Harness
	doc_start(&h, &s)
	defer doc_stop(&h, &s)

	alpha := doc_node(&h, "Alpha first paragraph")
	dt.double_click(&h, {alpha.x + 4, alpha.y + 6})
	testing.expect(t, doc_selected(&h, "Alpha first paragraph"))

	h.time += 1
	beta := doc_node(&h, "Beta second paragraph")
	dt.double_click(&h, {beta.x + 4, beta.y + 6})
	testing.expect(t, doc_selected(&h, "Beta second paragraph"))
	testing.expect(t, !doc_selected(&h, "Alpha first paragraph"), "selecting in B should clear A")

	h.time += 1
	dt.click(&h, {700, 550})
	testing.expect(t, !doc_selected(&h, "Beta second paragraph"), "clicking empty space should clear")

	h.time += 1
	beta = doc_node(&h, "Beta second paragraph")
	dt.double_click(&h, {beta.x + 4, beta.y + 6})
	h.time += 1
	dt.click_on(&h, .Text_Field, "Line")
	testing.expect(t, !doc_selected(&h, "Beta second paragraph"), "focusing a field should clear")

	h.time += 1
	beta = doc_node(&h, "Beta second paragraph")
	dt.double_click(&h, {beta.x + 4, beta.y + 6})
	dt.key(&h, .Tab)
	testing.expect(t, !doc_selected(&h, "Beta second paragraph"), "tabbing away should clear")
}

@(test)
document_selection_extends_with_keys :: proc(t: ^testing.T) {
	s: Doc_App
	h: dt.Harness
	doc_start(&h, &s)
	defer doc_stop(&h, &s)

	beta := doc_node(&h, "Beta second paragraph")
	dt.double_click(&h, {beta.x + 4, beta.y + 6})
	dt.key(&h, .Right, {.Shift, .Alt})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second")

	dt.key(&h, .Right, {.Shift, .Cmd})
	dt.key(&h, .Right, {.Shift})
	dt.key(&h, .Right, {.Shift})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second paragraph\n\nN")

	dt.key(&h, .Down, {.Shift})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second paragraph\n\nName\tAda\n\nO")

	dt.key(&h, .Down, {.Shift, .Cmd})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second paragraph\n\nName\tAda\n\nOne line\nTwo line")

	dt.key(&h, .Left, {.Shift})
	dt.key(&h, .Left, {.Shift, .Alt})
	dt.key(&h, .Home, {.Shift})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second paragraph\n\nName\tAda\n\nOne line\n")
}

@(test)
document_triple_click_and_shift_click :: proc(t: ^testing.T) {
	s: Doc_App
	h: dt.Harness
	doc_start(&h, &s)
	defer doc_stop(&h, &s)

	lines := doc_node(&h, "One line\nTwo line")
	line_h := lines.h / 2
	dt.triple_click(&h, {lines.x + 4, lines.y + line_h * 1.5})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Two line")

	h.time += 1
	beta := doc_node(&h, "Beta second paragraph")
	dt.double_click(&h, {beta.x + 2, beta.y + 6})
	h.time += 1
	h.ui.mods = {.Shift}
	dt.click(&h, {beta.x + FAKE_CHAR_WIDTH * 13.5, beta.y + 6})
	h.ui.mods = {}
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Beta second paragraph")
}

@(test)
line_breaks_follow_punctuation_rules :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {})
	defer dt.stop(&h)

	style := doui.Text_Style {
		size = 10,
	}
	cjk := doui.layout_text(&h.ui, "你好你好。", style, 6 * 4 + 1, context.temp_allocator)
	testing.expect(t, len(cjk.lines) == 2)
	for line in cjk.lines[1:] {
		testing.expectf(t, !strings.has_prefix(cjk.text[line.start:], "。"), "line starts with 。")
	}

	url := doui.layout_text(&h.ui, "example.com/docs/page", style, 6 * 14, context.temp_allocator)
	testing.expect_value(t, url.text[url.lines[0].start:url.lines[0].end], "example.com/")

	dash := doui.layout_text(&h.ui, "wordword—nextword", style, 6 * 12, context.temp_allocator)
	testing.expect_value(t, dash.text[dash.lines[0].start:dash.lines[0].end], "wordword—")

	spans := []doui.Span{{text = "你好你好"}, {text = "你好。"}}
	rich := doui.layout_rich(&h.ui, spans, style, 6 * 4 + 1, context.temp_allocator)
	testing.expectf(t, len(rich.lines) == 2, "rich CJK should wrap into 2 lines, got %v", len(rich.lines))
	if len(rich.lines) == 2 {
		first := rich.frags[rich.lines[1].first]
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

doc_scroll_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Doc_Scroll_App)(data)
	if doui.row(ui, {gap = 10}) {
		if doui.column(ui, {}) {
			doui.field(ui, &s.line, {label = "Line", width = doui.fixed(200)})
		}
		if doui.scroll(
			ui,
			{width = doui.fixed(300), height = doui.fixed(200), label = "Doc", role = .Group},
			keys = .Page,
		) {
			for i in 0 ..< 200 {
				doui.text(ui, "Line of the document", {key = u64(i)})
			}
		}
		if doui.scroll(ui, {width = doui.fixed(200), height = doui.fixed(200), label = "Side", role = .Group}) {
			for i in 0 ..< 50 {
				doui.text(ui, "Side line", {key = u64(i)})
			}
		}
	}
}

doc_offset :: proc(h: ^dt.Harness, label: string) -> f32 {
	node := dt.find(h, .Group, label)
	return doui.scroll_state(&h.ui, node.id).offset.y
}

@(test)
keys_scroll_document_without_focus :: proc(t: ^testing.T) {
	s: Doc_Scroll_App
	s.line = strings.builder_make()
	defer strings.builder_destroy(&s.line)
	h: dt.Harness
	dt.start(&h, doc_scroll_app, &s)
	defer dt.stop(&h)

	doc := dt.find(&h, .Group, "Doc")
	dt.move(&h, dt.center(doc))
	dt.key(&h, .Down)
	testing.expect_value(t, doc_offset(&h, "Doc"), 40)
	dt.key(&h, .Page_Down)
	dt.key(&h, .Space)
	testing.expect_value(t, doc_offset(&h, "Doc"), 360)
	dt.key(&h, .Space, {.Shift})
	testing.expect_value(t, doc_offset(&h, "Doc"), 200)
	dt.key(&h, .Home)
	testing.expect_value(t, doc_offset(&h, "Doc"), 0)

	side := dt.find(&h, .Group, "Side")
	h.time += 1
	dt.click(&h, dt.center(doc))
	dt.move(&h, dt.center(side))
	dt.key(&h, .Down)
	testing.expect_value(t, doc_offset(&h, "Doc"), 40)
	testing.expect_value(t, doc_offset(&h, "Side"), 0)

	h.time += 1
	dt.click_on(&h, .Text_Field, "Line")
	dt.move(&h, dt.center(doc))
	dt.key(&h, .Down)
	dt.key(&h, .Space)
	testing.expect_value(t, doc_offset(&h, "Doc"), 40)
}

@(test)
selectable_text_extends_by_line :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {
		if doui.column(ui, {padding = doui.all(20), width = doui.fixed(200)}) {
			doui.text(ui, "first line\nsecond line\nthird line", {selectable = true})
		}
	})
	defer dt.stop(&h)

	node := doc_node(&h, "first line\nsecond line\nthird line")
	dt.click(&h, {node.x + 2, node.y + 4})
	dt.key(&h, .Down, {.Shift})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "first line\n")

	dt.key(&h, .Down, {.Shift, .Cmd})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "first line\nsecond line\nthird line")

	dt.key(&h, .Up, {.Shift})
	dt.key(&h, .Left, {.Shift, .Cmd})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "first line\n")
}

@(test)
narrow_box_wraps_cjk_and_urls :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {
		if doui.column(ui, {padding = doui.all(20), gap = 10}) {
			if doui.box(ui, {width = doui.fixed(100)}) {
				doui.text(ui, "日本語の文章は、句読点で行を始めません。")
			}
			if doui.box(ui, {width = doui.fixed(150)}) {
				doui.text(ui, "example.com/docs/guides/page")
			}
		}
	})
	defer dt.stop(&h)

	cjk := doc_node(&h, "日本語の文章は、句読点で行を始めません。")
	url := doc_node(&h, "example.com/docs/guides/page")
	testing.expectf(t, cjk.w <= 100, "CJK text is %v wide in a 100 wide box", cjk.w)
	testing.expectf(t, url.w <= 150, "URL is %v wide in a 150 wide box", url.w)
	testing.expectf(t, cjk.h > 30 && url.h > 30, "both should wrap: heights %v and %v", cjk.h, url.h)
}

@(test)
copy_keeps_spacing_of_skipped_paragraphs :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {
		if doui.scroll(ui, {width = doui.fixed(400), height = doui.fixed(300)}) {
			if doui.column(ui, {gap = 16, select_text = true, width = doui.grow()}) {
				for i in 0 ..< 300 {
					doui.text(ui, "Paragraph", {key = u64(i)})
				}
			}
		}
	})
	defer dt.stop(&h)

	first := doc_node(&h, "Paragraph")
	dt.click(&h, {first.x + 2, first.y + 4})
	dt.key(&h, .A, {.Cmd})
	dt.key(&h, .C, {.Cmd})
	copied := dt.clipboard(&h)
	testing.expect_value(t, strings.count(copied, "Paragraph\n\nParagraph"), 150)
	testing.expect_value(t, strings.count(copied, "\n\n"), 299)
}

@(test)
long_word_moves_to_next_line_before_breaking :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {})
	defer dt.stop(&h)

	style := doui.Text_Style {
		size = 10,
	}
	plain := doui.layout_text(&h.ui, "hi abcdefghijkl mn", style, 6 * 8, context.temp_allocator)
	want := []string{"hi ", "abcdefgh", "ijkl mn"}
	testing.expect_value(t, len(plain.lines), len(want))
	for line, line_idx in plain.lines {
		if line_idx < len(want) {
			testing.expect_value(t, plain.text[line.start:line.end], want[line_idx])
		}
	}

	spans := []doui.Span{{text = "hi "}, {text = "abcdefghijkl"}, {text = " mn"}}
	rich := doui.layout_rich(&h.ui, spans, style, 6 * 8, context.temp_allocator)
	testing.expect_value(t, len(rich.lines), 3)
	if len(rich.lines) == 3 {
		second := rich.frags[rich.lines[1].first]
		testing.expect_value(t, second.span, 1)
		testing.expect_value(t, second.start, 0)
		testing.expect_value(t, second.end, 8)
		testing.expect_value(t, rich.lines[0].width, 12)
	}
}
