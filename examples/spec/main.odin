package spec

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"
import "libs:doui"

Item_Kind :: enum u8 {
	Box,
	Text,
	Space,
}

Item :: struct {
	kind:      Item_Kind,
	end:       int,
	box:       doui.Box,
	badge:     []doui.Span,
	badge_off: doui.Vec2,
	badge_bg:  doui.Color,
	first:     int,
	count:     int,
	spans:     []doui.Span,
	align:     doui.Align,
	heading:   int,
	height:    f32,
}

Doc :: struct {
	data:     []u8,
	items:    [dynamic]Item,
	spans:    [dynamic]doui.Span,
	chapters: [dynamic]int,
	titles:   [dynamic]string,
	load_ms:  f64,
}

State :: struct {
	doc:        Doc,
	chapter:    int,
	auto:       bool,
	speed:      f32,
	scroll_id:  doui.Id,
	last_t:     f64,
	win_t:      f64,
	win_paints: int,
	fps:        f64,
	avg:        [4]f64,
	worst:      f64,
	skipped:    int,
	bench:      f64,
	bench_t0:   f64,
	samples:    [dynamic]f64,
	builds0:    int,
	last_paint: int,
}

hex_color :: proc(hex: string) -> doui.Color {
	if hex == "0" {
		return {}
	}

	value, _ := strconv.parse_u64_of_base(hex, 16)
	return {u8(value >> 24), u8(value >> 16), u8(value >> 8), u8(value)}
}

num :: proc(text: string) -> f32 {
	value, _ := strconv.parse_f32(text)
	return value
}

unescape :: proc(text: string) -> string {
	if strings.index_byte(text, '\\') < 0 {
		return text
	}

	bytes := transmute([]u8)text
	write_idx := 0
	for read_idx := 0; read_idx < len(bytes); read_idx += 1 {
		char := bytes[read_idx]
		if char == '\\' && read_idx + 1 < len(bytes) {
			read_idx += 1
			switch bytes[read_idx] {
			case 'n':
				char = '\n'
			case 't':
				char = '\t'
			case:
				char = bytes[read_idx]
			}
		}
		bytes[write_idx] = char
		write_idx += 1
	}
	return string(bytes[:write_idx])
}

load :: proc(doc: ^Doc, path: string) -> bool {
	start := time.tick_now()

	data, err := os.read_entire_file_from_path(path, context.allocator)
	if err != nil {
		return false
	}
	doc.data = data

	styles := make([dynamic]doui.Span)
	defer delete(styles)
	stack := make([dynamic]int)
	defer delete(stack)

	fields: [24]string
	text := string(data)
	for line in strings.split_lines_iterator(&text) {
		if len(line) == 0 do continue

		field_count := 0
		rest := line
		for field_count < len(fields) - 1 {
			tab_idx := strings.index_byte(rest, '\t')
			if tab_idx < 0 do break

			fields[field_count] = rest[:tab_idx]
			rest = rest[tab_idx + 1:]
			field_count += 1
		}
		fields[field_count] = rest
		field_count += 1
		record := fields[:field_count]

		switch line[0] {
		case 'Y':
			flags := record[7]
			weight := doui.Weight.Regular
			if strings.contains_rune(flags, 'b') {
				weight = .Bold
			}

			style_span := doui.Span {
				style = {
					size = num(record[2]),
					line_height = num(record[3]),
					color = hex_color(record[4]),
					weight = weight,
					italic = strings.contains_rune(flags, 'i'),
					mono = strings.contains_rune(flags, 'm'),
				},
				fill = hex_color(record[5]),
				underline = hex_color(record[6]),
			}
			append(&styles, style_span)

		case 'T':
			text_item := Item {
				kind    = .Text,
				first   = len(doc.spans),
				heading = int(num(record[2])),
			}
			switch record[1] {
			case "e":
				text_item.align = .End
			case "c":
				text_item.align = .Center
			}
			append(&doc.items, text_item)

		case 'R':
			run_span := styles[int(num(record[1]))]
			run_span.text = unescape(record[2])
			append(&doc.spans, run_span)
			doc.items[len(doc.items) - 1].count += 1

		case 'S':
			append(&doc.items, Item{kind = .Space, height = num(record[1])})

		case 'C':
			box: doui.Box
			switch record[1] {
			case "r":
				box.dir = .Row
			case "g":
				columns := make([]doui.Size, int(num(record[2])))
				for &column in columns {
					column = doui.fit()
				}
				box.columns = columns
			case:
				box.dir = .Column
			}

			box.span = int(num(record[3]))
			padding := strings.split(record[4], ",", context.temp_allocator)
			box.padding = {num(padding[0]), num(padding[1]), num(padding[2]), num(padding[3])}
			box.fill = hex_color(record[5])
			box.border = hex_color(record[6])
			box.border_width = num(record[7])
			box.radius = num(record[8])
			box.gap = num(record[9])
			box.row_gap = num(record[10])

			switch record[11] {
			case "e":
				box.align = .End
			case "c":
				box.align = .Center
			case "x":
				box.align = .Stretch
			}
			if record[12] == "c" {
				box.justify = .Center
			}
			box.wrap = record[13] == "1"

			switch record[14] {
			case "g":
				box.width = doui.grow()
			case "f":
				box.width = doui.fit()
			case:
				box.width = doui.fixed(num(record[14]))
			}

			box_item := Item {
				kind = .Box,
				box  = box,
			}
			if len(record[19]) > 0 {
				badge := make([]doui.Span, 1)
				badge[0] = {
					text = record[19],
					style = {size = 13, line_height = 18, color = hex_color(record[15]), weight = .Bold},
				}
				box_item.badge = badge
				box_item.badge_bg = hex_color(record[16])
				box_item.badge_off = {num(record[17]), num(record[18])}
			}
			append(&stack, len(doc.items))
			append(&doc.items, box_item)

		case 'E':
			open_idx := pop(&stack)
			doc.items[open_idx].end = len(doc.items)
		}
		free_all(context.temp_allocator)
	}

	for &item in doc.items {
		if item.kind == .Text {
			item.spans = doc.spans[item.first:item.first + item.count]
		}
	}

	if len(doc.items) > 0 {
		item_idx := 1
		for item_idx < doc.items[0].end {
			item := &doc.items[item_idx]

			next_idx := item_idx + 1
			for next_idx < item.end && doc.items[next_idx].kind == .Space {
				next_idx += 1
			}

			next_is_heading :=
				next_idx < item.end && doc.items[next_idx].kind == .Text && doc.items[next_idx].heading == 2
			if item.kind == .Box && next_is_heading {
				append(&doc.chapters, item_idx)

				title := strings.builder_make()
				for span in doc.items[next_idx].spans {
					strings.write_string(&title, span.text)
				}
				append(&doc.titles, strings.to_string(title))
			}

			if item.kind == .Box {
				item_idx = item.end
			} else {
				item_idx += 1
			}
		}
	}

	doc.load_ms = time.duration_milliseconds(time.tick_since(start))
	return len(doc.items) > 0
}

render :: proc(ui: ^doui.Context, doc: ^Doc, item_idx: int) -> int {
	item := &doc.items[item_idx]
	switch item.kind {
	case .Text:
		doui.rich_text(ui, item.spans, {key = u64(item_idx), width = doui.grow(), align = item.align})
		return item_idx + 1

	case .Space:
		if doui.box(ui, {key = u64(item_idx), height = doui.fixed(item.height)}) {}
		return item_idx + 1

	case .Box:
		box := item.box
		box.key = u64(item_idx)
		if doui.box(ui, box) {
			if item.badge != nil {
				if doui.box(
					ui,
					{
						key = u64(item_idx),
						position = .Absolute,
						offset = item.badge_off,
						fill = item.badge_bg,
						padding = {4, 2, 4, 2},
					},
				) {
					doui.rich_text(ui, item.badge, {key = u64(item_idx), nowrap = true})
				}
			}

			child_idx := item_idx + 1
			for child_idx < item.end {
				child_idx = render(ui, doc, child_idx)
			}
		}
		return item.end
	}
	return item_idx + 1
}

render_range :: proc(ui: ^doui.Context, doc: ^Doc, from, to: int) {
	item_idx := from
	for item_idx < to {
		item_idx = render(ui, doc, item_idx)
	}
}

update_stats :: proc(ui: ^doui.Context, state: ^State) {
	stats := doui.stats(ui)
	timings := [4]f64{stats.build_ms, stats.end_ms, stats.render_ms, stats.present_ms}

	if state.avg == {} {
		state.avg = timings
	} else {
		state.avg = state.avg * 0.8 + timings * 0.2
	}
	state.worst = max(state.worst, stats.build_ms + stats.end_ms + stats.render_ms)

	if ui.time - state.win_t >= 0.5 {
		state.fps = f64(stats.paints - state.win_paints) / (ui.time - state.win_t)
		state.win_t = ui.time
		state.win_paints = stats.paints
	}
}

auto_scroll :: proc(ui: ^doui.Context, state: ^State) {
	elapsed := f32(ui.time - state.last_t)
	state.last_t = ui.time
	if !state.auto || state.scroll_id == 0 do return

	doui.wake(ui, ui.time + 0.001)
	scroll_state := doui.scroll_state(ui, state.scroll_id)
	if scroll_state == nil do return

	limit := max(0, scroll_state.content.y - scroll_state.view.y)
	scroll_state.offset.y += state.speed * min(elapsed, 0.1)
	if scroll_state.offset.y >= limit {
		scroll_state.offset.y = 0
	}
}

stat :: proc(ui: ^doui.Context, name, value: string) {
	if doui.row(ui, {gap = 4, align = .Center}) {
		doui.text(ui, name, {color = MUTED_FG, size = 12})
		doui.text(ui, value, {mono = true, size = 12})
	}
}

toolbar :: proc(ui: ^doui.Context, state: ^State) {
	doc := &state.doc
	stats := doui.stats(ui)
	if doui.column(
		ui,
		{width = doui.grow(), padding = doui.pad(12, 8), gap = 8, fill = MUTED, text = {size = 13}},
	) {
		if doui.row(ui, {gap = 16, align = .Center, width = doui.grow()}) {
			doui.text(ui, "HTML Standard in doui", {weight = .Bold})

			options := make([]string, len(doc.titles) + 1, context.temp_allocator)
			options[0] = "Whole spec"
			for title, title_idx in doc.titles {
				options[title_idx + 1] = title
			}

			chapter_before := state.chapter
			doui.select(ui, &state.chapter, options, {label = "Chapter", width = doui.fixed(340)})
			if state.chapter != chapter_before {
				state.worst = 0
				if scroll_state := doui.scroll_state(ui, state.scroll_id); scroll_state != nil {
					scroll_state.offset = {}
					scroll_state.pending = {}
				}
			}

			virtualize := !ui.cull_disabled
			if doui.toggle_switch(ui, "Virtualize", &virtualize).changed {
				ui.cull_disabled = !virtualize
				state.worst = 0
			}
		}

		if doui.row(ui, {gap = 16, align = .Center, wrap = true, width = doui.grow()}) {
			stat(ui, "FPS", fmt.tprintf("%5.1f", state.fps))
			stat(ui, "build", fmt.tprintf("%6.1f ms", state.avg[0]))
			stat(ui, "layout+paint", fmt.tprintf("%6.1f ms", state.avg[1]))
			stat(ui, "render", fmt.tprintf("%5.1f ms", state.avg[2]))
			stat(ui, "present", fmt.tprintf("%5.1f ms", state.avg[3]))
			stat(ui, "worst cpu", fmt.tprintf("%6.0f ms", state.worst))
			stat(ui, "nodes", fmt.tprintf("%d", stats.nodes))
			stat(ui, "skipped", fmt.tprintf("%d", state.skipped))
			stat(ui, "commands", fmt.tprintf("%d", stats.commands))
			stat(ui, "builds/paints", fmt.tprintf("%d/%d", stats.builds, stats.paints))
			stat(ui, "load", fmt.tprintf("%.0f ms", doc.load_ms))
		}
	}
}

cull_off := false

NARROW_WINDOW :: 1600
MAX_TEXT_WIDTH :: 1280

app :: proc(ui: ^doui.Context, state: ^State) {
	if cull_off {
		ui.cull_disabled = true
		cull_off = false
	}

	doc := &state.doc
	update_stats(ui, state)
	bench(ui, state)
	auto_scroll(ui, state)

	right_padding: f32 = 40
	if ui.size.x < NARROW_WINDOW {
		right_padding = 160
	}

	if doui.column(ui, {width = doui.grow(), height = doui.grow()}) {
		toolbar(ui, state)
		doui.divider(ui)

		if doui.scroll(
			ui,
			{width = doui.grow(), height = doui.grow(), align = .Center, role = .Scroll_Area, label = "HTML Standard"},
			keys = .Page,
		) {
			state.scroll_id = doui.current_id(ui)

			max_width := MAX_TEXT_WIDTH + 40 + right_padding
			if doui.column(
				ui,
				{
					width = doui.grow(max = max_width),
					padding = {40, 0, right_padding, 32},
					text = {size = 16, color = {0, 0, 0, 255}},
					select_text = true,
				},
			) {
				root := doc.items[0]
				if state.chapter == 0 {
					render_range(ui, doc, 1, root.end)
				} else {
					chapter_idx := state.chapter - 1
					from := doc.chapters[chapter_idx]

					to := root.end
					if chapter_idx + 1 < len(doc.chapters) {
						to = doc.chapters[chapter_idx + 1]
					}
					render_range(ui, doc, from, to)
				}
			}
		}
	}

	state.skipped = doui.culled_count(ui)
}

bench :: proc(ui: ^doui.Context, state: ^State) {
	if state.bench <= 0 do return

	stats := doui.stats(ui)
	if state.bench_t0 == 0 {
		if stats.paints < 3 do return

		state.bench_t0 = ui.time
		state.auto = true
		state.builds0 = stats.builds
		state.last_paint = stats.paints
		return
	}

	if stats.paints != state.last_paint {
		state.last_paint = stats.paints
		append(&state.samples, stats.build_ms + stats.end_ms + stats.render_ms)
	}

	elapsed := ui.time - state.bench_t0
	if elapsed < state.bench do return

	samples := state.samples[:]
	slice.sort(samples)

	sum: f64
	for sample in samples {
		sum += sample
	}

	sample_count := len(samples)
	divisor := f64(max(sample_count, 1))
	p95_idx := min(sample_count - 1, sample_count * 95 / 100)
	scroll_offset := doui.scroll_state(ui, state.scroll_id).offset.y

	fmt.printfln(
		"bench offset=%.0f virtualize=%v frames=%d fps=%.1f cpu_ms mean=%.2f p50=%.2f p95=%.2f max=%.2f builds_per_paint=%.2f nodes=%d skipped=%d",
		scroll_offset,
		!ui.cull_disabled,
		sample_count,
		f64(sample_count) / elapsed,
		sum / divisor,
		samples[sample_count / 2],
		samples[p95_idx],
		samples[sample_count - 1],
		f64(stats.builds - state.builds0) / divisor,
		stats.nodes,
		state.skipped,
	)
	os.exit(0)
}

main :: proc() {
	path := "build/spec/spec.txt"
	if len(os.args) > 1 {
		path = os.args[1]
	}

	state := State {
		speed = 3000,
	}

	bench_env := os.get_env("SPEC_BENCH", context.temp_allocator)
	if len(bench_env) > 0 {
		bench_seconds, _ := strconv.parse_f64(bench_env)
		state.bench = bench_seconds

		speed_env := os.get_env("SPEC_SPEED", context.temp_allocator)
		if len(speed_env) > 0 {
			speed, _ := strconv.parse_f32(speed_env)
			state.speed = speed
		}
	}

	if !load(&state.doc, path) {
		fmt.eprintln("could not load", path, "- run: mise run demo:spec")
		os.exit(1)
	}
	fmt.printfln("loaded %d items, %d spans in %.0f ms", len(state.doc.items), len(state.doc.spans), state.doc.load_ms)

	config := doui.Config {
		title = "HTML Standard - doui",
		size  = {1400, 900},
		theme = doui.theme_light(),
	}
	when ODIN_OS == .Darwin {
		config.font = "/System/Library/Fonts/Supplemental/Arial.ttf"
		config.font_medium = "/System/Library/Fonts/Supplemental/Arial.ttf"
		config.font_bold = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
		config.font_italic = "/System/Library/Fonts/Supplemental/Arial Italic.ttf"
		config.font_bold_italic = "/System/Library/Fonts/Supplemental/Arial Bold Italic.ttf"
		config.font_mono = "/System/Library/Fonts/Menlo.ttc"
	} else {
		config.font = "examples/gallery/assets/Inter-Regular.ttf"
		config.font_medium = "examples/gallery/assets/Inter-Medium.ttf"
		config.font_bold = "examples/gallery/assets/Inter-SemiBold.ttf"
	}

	if len(os.get_env("SPEC_NOCULL", context.temp_allocator)) > 0 {
		cull_off = true
	}

	exit_code := doui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}

MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
