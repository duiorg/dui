package bench

import dui "../../dui"
import "core:fmt"
import "core:math"
import "core:strings"

// Screens as real apps have, most of them ported from mygo's benchmarks (ui/stress_bench_test.go,
// ui/bench_test.go and benchmarks/mygo). state.changes is the frame they are at.

PARAGRAPHS :: 40
PARAGRAPH_WORDS :: 70
COMMITS :: 200
DIFF_LINES :: 400
NUMBER_COLUMNS :: 20
SHADOW_COLUMNS :: 30

MUTED :: dui.Color{110, 110, 120, 255}
WHITE :: dui.Color{255, 255, 255, 255}

WORDS := [?]string {
	"window",
	"button",
	"layout",
	"render",
	"scroll",
	"update",
	"shadow",
	"cursor",
	"memory",
	"thread",
	"signal",
	"bitmap",
	"stroke",
	"column",
	"editor",
	"kernel",
	"packet",
	"vector",
	"syntax",
	"buffer",
	"format",
	"cipher",
	"socket",
	"module",
	"branch",
	"commit",
	"server",
	"client",
	"screen",
	"pointer",
	"display",
	"palette",
}

DIFF_TOKENS := [?]string {
	"func",
	" ",
	"(w",
	" *window)",
	" diffRow",
	"(c",
	" *ui.Context,",
	" pal",
	" *palette,",
	" i",
	" int)",
	" {",
	"\t",
	"return",
	" nil",
	"//",
	" comment",
}

DIFF_COLORS := [?]dui.Color {
	{207, 34, 46, 255},
	{5, 80, 174, 255},
	{130, 80, 223, 255},
	{17, 99, 41, 255},
	{149, 56, 0, 255},
	{36, 41, 47, 255},
}

CHOICES := [?]string{"Small", "Medium", "Large"}

Commit :: struct {
	hash:    string,
	subject: string,
	author:  string,
	ago:     string,
}

Diff_Line :: struct {
	old_number: string,
	new_number: string,
	spans:      []dui.Span,
}

Section :: struct {
	name:    strings.Builder,
	notify:  bool,
	volume:  f32,
	size:    int,
	density: int,
}

Usual :: struct {
	paragraphs: [PARAGRAPHS]string,
	commits:    [COMMITS]Commit,
	diff_lines: [DIFF_LINES]Diff_Line,
	sections:   []Section,
	code:       strings.Builder,
	code_lines: int,
}

words :: proc(seed, count: int, allocator := context.allocator) -> string {
	out := strings.builder_make(allocator)
	random := u32(seed)
	for i in 0 ..< count {
		random = random * 1103515245 + 12345
		if i > 0 do strings.write_byte(&out, ' ')
		strings.write_string(&out, WORDS[(random >> 16) % len(WORDS)])
	}
	return strings.to_string(out)
}

usual_init :: proc(usual: ^Usual, section_count: int) {
	for &paragraph, i in usual.paragraphs {
		paragraph = words(i + 1, PARAGRAPH_WORDS)
	}

	authors := [?]string{"Ada Lovelace", "Alan Turing", "Grace Hopper"}
	for &commit, i in usual.commits {
		commit.hash = fmt.aprintf("%07x", i * 7919)
		commit.subject = words(i + 1, 4 + i % 7)
		commit.author = authors[i % len(authors)]
		commit.ago = fmt.aprintf("%dd ago", i + 1)
	}

	for &line, i in usual.diff_lines {
		line.old_number = fmt.aprint(i + 1)
		line.new_number = fmt.aprint(i + 3)
		line.spans = make([]dui.Span, 5 + i % 16)
		for &span, j in line.spans {
			span.text = DIFF_TOKENS[(i + j) % len(DIFF_TOKENS)]
			span.style.color = DIFF_COLORS[(i * 5 + j) % len(DIFF_COLORS)]
			if j == 3 && i % 4 == 1 do span.fill = {46, 160, 67, 102}
		}
	}

	usual.sections = make([]Section, section_count)
}

// 12 cards casting shadows, whose numbers and bars all change every frame.
dashboard :: proc(ui: ^dui.UI, state: ^State, count: int) {
	screen := dui.Box {
		width    = dui.grow(),
		padding  = {16, 16, 16, 16},
		gap      = 16,
		row_gap  = 16,
		fill     = {242, 243, 246, 255},
		fill_min = 300,
	}
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.grid(ui, screen) {
			for metric_idx in 0 ..< count {
				dashboard_card(ui, state.changes, metric_idx)
			}
		}
	}
}

dashboard_card :: proc(ui: ^dui.UI, frame, metric_idx: int) {
	value := (frame * (metric_idx + 3) + metric_idx * 17) % 1000
	card := dui.Box {
		key = u64(metric_idx),
		width = dui.grow(),
		padding = {14, 14, 14, 14},
		gap = 8,
		radius = 10,
		fill = WHITE,
		shadow = {color = {0, 0, 0, 31}, offset = {0, 4}, blur = 16},
	}
	if dui.column(ui, card) {
		dui.text(ui, fmt.tprintf("Metric %d", metric_idx + 1), {size = 12, color = MUTED})
		dui.text(ui, fmt.tprintf("%d.%d%%", value / 10, value % 10), {size = 28, weight = .Bold})
		dui.progress(ui, f32(value) / 1000)
		dui.text(ui, fmt.tprintf("%d requests, %d errors", value * 13, value % 7), {size = 12})
	}
}

// Small cells, each with a number and a color that change every frame.
numbers :: proc(ui: ^dui.UI, state: ^State, count: int) {
	for row_idx in 0 ..< count / NUMBER_COLUMNS {
		if dui.row(ui, {key = u64(row_idx)}) {
			for column_idx in 0 ..< NUMBER_COLUMNS {
				cell_idx := row_idx * NUMBER_COLUMNS + column_idx
				value := (cell_idx * 7919 + state.changes * 31) % 100000
				fill := dui.Color{198, 233, 200, 255}
				if value < 66600 do fill = {244, 232, 184, 255}
				if value < 33300 do fill = {246, 201, 196, 255}

				cell := dui.Box {
					key     = u64(column_idx),
					width   = dui.fixed(40),
					height  = dui.fixed(20),
					align   = .Center,
					justify = .Center,
					fill    = fill,
				}
				if dui.row(ui, cell) {
					number := fmt.tprintf("%d.%02d", value / 100, value % 100)
					dui.text(ui, number, {size = 11, nowrap = true})
				}
			}
		}
	}
}

// Paragraphs that wrap to another width every frame, as when a window of text is resized.
document :: proc(ui: ^dui.UI, state: ^State, count: int) {
	width := math.round(600 + 150 * math.sin(f32(state.changes) / 30))
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {width = dui.fixed(width), gap = 8, padding = {12, 12, 12, 12}}) {
			for i in 0 ..< count {
				paragraph := state.usual.paragraphs[i % PARAGRAPHS]
				dui.text(ui, paragraph, {size = 13, width = dui.grow(), key = u64(i + 1)})
			}
		}
	}
}

// Moving rounded boxes, each with a shadow.
shadows :: proc(ui: ^dui.UI, state: ^State, count: int) {
	if dui.box(ui, {width = dui.grow(), height = dui.grow(), fill = {246, 247, 249, 255}}) {
		for i in 0 ..< count {
			tick := state.changes + i
			column_x := f32(i % SHADOW_COLUMNS) * 29
			row_y := f32(i / SHADOW_COLUMNS % 25) * 31
			moving := dui.Box {
				key = u64(i),
				position = .Absolute,
				offset = {
					8 + column_x + f32(state.changes % 40) / 4,
					8 + row_y + f32(tick % 20) / 2,
				},
				width = dui.fixed(24),
				height = dui.fixed(24),
				radius = 6,
				fill = {
					u8(40 + tick * 7 % 180),
					u8(80 + i * 13 % 150),
					u8(120 + state.changes * 3 % 120),
					255,
				},
				shadow = {color = {0, 0, 0, 69}, offset = {0, 2}, blur = 8},
			}
			if dui.box(ui, moving) {}
		}
	}
}

// A long virtual list, as a log viewer.
log :: proc(ui: ^dui.UI, count: int) {
	list, ok := dui.rows(ui, count, {estimate = 40})
	if !ok do return

	for i in dui.rows_next(ui, &list) {
		line := dui.Box {
			key     = u64(i),
			width   = dui.grow(),
			height  = dui.fixed(40),
			padding = {12, 0, 12, 0},
			gap     = 12,
			align   = .Center,
		}
		if dui.row(ui, line) {
			if dui.column(ui, {width = dui.grow()}) {
				dui.text(ui, fmt.tprintf("Item %d", i), {size = 13, nowrap = true})
				description := words(i + 1, 6, context.temp_allocator)
				dui.text(ui, description, {size = 11, color = MUTED, nowrap = true})
			}
			dui.text(ui, fmt.tprintf("%d", i * 7919 % 100000), {size = 13, nowrap = true})
		}
	}
}

// A Git client: the history beside a diff whose lines are colored spans.
diff :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if history, ok := dui.rows(ui, COMMITS, {width = dui.fixed(300), estimate = 44, gap = 1});
		   ok {
			for i in dui.rows_next(ui, &history) {
				diff_commit(ui, state.usual.commits[i], i)
			}
		}
		if changes, ok := dui.rows(ui, DIFF_LINES, {fill = {246, 248, 250, 255}, estimate = 20});
		   ok {
			for i in dui.rows_next(ui, &changes) {
				diff_line(ui, state.usual.diff_lines[i], i)
			}
		}
	}
}

diff_commit :: proc(ui: ^dui.UI, commit: Commit, commit_idx: int) {
	entry := dui.Box {
		key = u64(commit_idx),
		width = dui.grow(),
		padding = {8, 5, 8, 5},
		gap = 8,
		radius = 6,
		hover = {fill = {127, 127, 127, 20}},
		clickable = true,
		role = .Button,
		label = commit.subject,
	}
	if dui.row(ui, entry) {
		dui.text(
			ui,
			commit.hash,
			{size = 12, mono = true, color = {5, 80, 174, 255}, width = dui.fixed(56)},
		)
		if dui.column(ui, {width = dui.grow(), gap = 2}) {
			dui.text(
				ui,
				commit.subject,
				{size = 12, width = dui.grow(), nowrap = true, ellipsis = true},
			)
			if dui.row(ui, {width = dui.grow(), gap = 6}) {
				dui.text(
					ui,
					commit.author,
					{size = 10, color = MUTED, width = dui.grow(), nowrap = true},
				)
				dui.text(ui, commit.ago, {size = 10, color = MUTED, nowrap = true})
			}
		}
	}
}

diff_line :: proc(ui: ^dui.UI, line: Diff_Line, line_idx: int) {
	fill := WHITE
	bar := dui.Color{}
	switch line_idx % 3 {
	case 1:
		fill = {230, 255, 236, 255}
		bar = {46, 160, 67, 255}
	case 2:
		fill = {255, 235, 233, 255}
		bar = {207, 34, 46, 255}
	}

	changed := dui.Box {
		key = u64(line_idx),
		width = dui.grow(),
		height = dui.fixed(20),
		fill = fill,
		gap = 10,
		hover = {fill = {240, 240, 240, 255}},
		clickable = true,
	}
	if dui.row(ui, changed) {
		if dui.box(ui, {width = dui.fixed(4), height = dui.grow(), fill = bar}) {}
		number := dui.Text_Options {
			size   = 12,
			mono   = true,
			color  = MUTED,
			width  = dui.fixed(40),
			align  = .End,
			nowrap = true,
		}
		dui.text(ui, line.old_number, number)
		dui.text(ui, line.new_number, number)
		dui.rich_text(ui, line.spans, {size = 13, mono = true, nowrap = true})
	}
}

// A text area holding a file of count lines.
code :: proc(ui: ^dui.UI, state: ^State, count: int) {
	usual := &state.usual
	if usual.code_lines != count {
		usual.code_lines = count
		strings.builder_reset(&usual.code)
		for i in 0 ..< count {
			fmt.sbprintf(
				&usual.code,
				"\tif err := step%d(ctx, items[%d]); err != nil {{ return err }} // line %d\n",
				i % 97,
				i % 13,
				i,
			)
		}
	}
	dui.text_area(
		ui,
		&usual.code,
		{label = "Search", mono = true, width = dui.grow(), rows = 40, max_rows = 40},
	)
}

// Settings: cards of the usual controls, under the field that is typed in.
form :: proc(ui: ^dui.UI, state: ^State, count: int) {
	dui.field(ui, &state.query, {label = "Search", width = dui.grow()})
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		for section_idx in 0 ..< count {
			form_section(ui, &state.usual.sections[section_idx], section_idx)
		}
	}
}

form_section :: proc(ui: ^dui.UI, section: ^Section, section_idx: int) {
	dui.scope(ui, section_idx)
	if dui.card(ui, {width = dui.grow(), gap = 12, key = u64(section_idx)}) {
		dui.text(ui, "Notifications", {size = 16, weight = .Bold})
		dui.text(
			ui,
			"Choose what you hear about and how loud it is.",
			{color = MUTED, width = dui.grow()},
		)
		dui.field(ui, &section.name, {label = "Name", placeholder = "Name", width = dui.grow()})
		dui.select(ui, &section.size, CHOICES[:])
		dui.radio_group(ui, &section.density, CHOICES[:])
		dui.checkbox(ui, "Send me an email", &section.notify)
		dui.slider(ui, &section.volume)
		if dui.row(ui, {gap = 8}) {
			dui.button(ui, "Save", {variant = .Primary})
			dui.button(ui, "Cancel")
			dui.badge(ui, "Saved")
		}
	}
}
