package spec

import doui "../../doui"
import host "../../hosts/sdl3"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"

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
	h:         f32,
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

hex_color :: proc(s: string) -> doui.Color {
	if s == "0" do return {}
	v, _ := strconv.parse_u64_of_base(s, 16)
	return {u8(v >> 24), u8(v >> 16), u8(v >> 8), u8(v)}
}

num :: proc(s: string) -> f32 {
	v, _ := strconv.parse_f32(s)
	return v
}

unescape :: proc(s: string) -> string {
	if strings.index_byte(s, '\\') < 0 do return s
	b := transmute([]u8)s
	w := 0
	for i := 0; i < len(b); i += 1 {
		c := b[i]
		if c == '\\' && i + 1 < len(b) {
			i += 1
			switch b[i] {
			case 'n':
				c = '\n'
			case 't':
				c = '\t'
			case:
				c = b[i]
			}
		}
		b[w] = c
		w += 1
	}
	return string(b[:w])
}

load :: proc(d: ^Doc, path: string) -> bool {
	start := time.tick_now()
	data, err := os.read_entire_file_from_path(path, context.allocator)
	if err != nil do return false
	d.data = data
	styles := make([dynamic]doui.Span)
	defer delete(styles)
	stack := make([dynamic]int)
	defer delete(stack)
	fields: [24]string
	text := string(data)
	for line in strings.split_lines_iterator(&text) {
		if len(line) == 0 do continue
		n := 0
		rest := line
		for n < len(fields) - 1 {
			k := strings.index_byte(rest, '\t')
			if k < 0 do break
			fields[n] = rest[:k]
			rest = rest[k + 1:]
			n += 1
		}
		fields[n] = rest
		n += 1
		f := fields[:n]
		switch line[0] {
		case 'Y':
			flags := f[7]
			sp := doui.Span {
				style = {
					size = num(f[2]),
					line_height = num(f[3]),
					color = hex_color(f[4]),
					weight = strings.contains_rune(flags, 'b') ? .Bold : .Regular,
					italic = strings.contains_rune(flags, 'i'),
					mono = strings.contains_rune(flags, 'm'),
				},
				fill = hex_color(f[5]),
				underline = hex_color(f[6]),
			}
			append(&styles, sp)
		case 'T':
			it := Item {
				kind    = .Text,
				first   = len(d.spans),
				heading = int(num(f[2])),
			}
			switch f[1] {
			case "e":
				it.align = .End
			case "c":
				it.align = .Center
			}
			append(&d.items, it)
		case 'R':
			sp := styles[int(num(f[1]))]
			sp.text = unescape(f[2])
			append(&d.spans, sp)
			d.items[len(d.items) - 1].count += 1
		case 'S':
			append(&d.items, Item{kind = .Space, h = num(f[1])})
		case 'C':
			b: doui.Box
			switch f[1] {
			case "r":
				b.dir = .Row
			case "g":
				cols := make([]doui.Size, int(num(f[2])))
				for &c in cols do c = doui.fit()
				b.columns = cols
			case:
				b.dir = .Column
			}
			b.span = int(num(f[3]))
			p := strings.split(f[4], ",", context.temp_allocator)
			b.padding = {num(p[0]), num(p[1]), num(p[2]), num(p[3])}
			b.fill = hex_color(f[5])
			b.border = hex_color(f[6])
			b.border_width = num(f[7])
			b.radius = num(f[8])
			b.gap = num(f[9])
			b.row_gap = num(f[10])
			switch f[11] {
			case "e":
				b.align = .End
			case "c":
				b.align = .Center
			case "x":
				b.align = .Stretch
			}
			if f[12] == "c" do b.justify = .Center
			b.wrap = f[13] == "1"
			switch f[14] {
			case "g":
				b.width = doui.grow()
			case "f":
				b.width = doui.fit()
			case:
				b.width = doui.fixed(num(f[14]))
			}
			it := Item {
				kind = .Box,
				box  = b,
			}
			if len(f[19]) > 0 {
				badge := make([]doui.Span, 1)
				badge[0] = {
					text = f[19],
					style = {size = 13, line_height = 18, color = hex_color(f[15]), weight = .Bold},
				}
				it.badge = badge
				it.badge_bg = hex_color(f[16])
				it.badge_off = {num(f[17]), num(f[18])}
			}
			append(&stack, len(d.items))
			append(&d.items, it)
		case 'E':
			k := pop(&stack)
			d.items[k].end = len(d.items)
		}
		free_all(context.temp_allocator)
	}
	for &it in d.items {
		if it.kind == .Text do it.spans = d.spans[it.first:it.first + it.count]
	}
	if len(d.items) > 0 {
		i := 1
		for i < d.items[0].end {
			it := &d.items[i]
			k := i + 1
			for k < it.end && d.items[k].kind == .Space do k += 1
			if it.kind == .Box && k < it.end && d.items[k].kind == .Text && d.items[k].heading == 2 {
				append(&d.chapters, i)
				b := strings.builder_make()
				for sp in d.items[k].spans do strings.write_string(&b, sp.text)
				append(&d.titles, strings.to_string(b))
			}
			i = it.kind == .Box ? it.end : i + 1
		}
	}
	d.load_ms = time.duration_milliseconds(time.tick_since(start))
	return len(d.items) > 0
}

render :: proc(ui: ^doui.Context, d: ^Doc, i: int) -> int {
	it := &d.items[i]
	switch it.kind {
	case .Text:
		doui.rich_text(ui, it.spans, {key = u64(i), width = doui.grow(), align = it.align})
		return i + 1
	case .Space:
		if doui.box(ui, {key = u64(i), height = doui.fixed(it.h)}) {}
		return i + 1
	case .Box:
		b := it.box
		b.key = u64(i)
		if doui.box(ui, b) {
			if it.badge != nil {
				if doui.box(ui, {key = u64(i), position = .Absolute, offset = it.badge_off, fill = it.badge_bg, padding = {4, 2, 4, 2}}) {
					doui.rich_text(ui, it.badge, {key = u64(i), nowrap = true})
				}
			}
			j := i + 1
			for j < it.end do j = render(ui, d, j)
		}
		return it.end
	}
	return i + 1
}

render_range :: proc(ui: ^doui.Context, d: ^Doc, from, to: int) {
	j := from
	for j < to do j = render(ui, d, j)
}

update_stats :: proc(ui: ^doui.Context, s: ^State) {
	st := host.stats(ui)
	v := [4]f64{st.build_ms, st.end_ms, st.render_ms, st.present_ms}
	s.avg = s.avg == {} ? v : s.avg * 0.8 + v * 0.2
	s.worst = max(s.worst, st.build_ms + st.end_ms + st.render_ms)
	if ui.time - s.win_t >= 0.5 {
		s.fps = f64(st.paints - s.win_paints) / (ui.time - s.win_t)
		s.win_t = ui.time
		s.win_paints = st.paints
	}
}

auto_scroll :: proc(ui: ^doui.Context, s: ^State) {
	dt := f32(ui.time - s.last_t)
	s.last_t = ui.time
	if !s.auto || s.scroll_id == 0 do return
	doui.wake(ui, ui.time + 0.001)
	st := doui.scroll_state(ui, s.scroll_id)
	if st == nil do return
	limit := max(0, st.content.y - st.view.y)
	st.offset.y += s.speed * min(dt, 0.1)
	if st.offset.y >= limit do st.offset.y = 0
}

stat :: proc(ui: ^doui.Context, name, value: string) {
	if doui.row(ui, {gap = 4, align = .Center}) {
		doui.text(ui, name, {color = ui.theme.muted_fg, size = 12})
		doui.text(ui, value, {mono = true, size = 12})
	}
}

toolbar :: proc(ui: ^doui.Context, s: ^State) {
	d := &s.doc
	st := host.stats(ui)
	if doui.column(ui, {width = doui.grow(), padding = doui.pad(12, 8), gap = 8, fill = ui.theme.muted, text = {size = 13}}) {
		if doui.row(ui, {gap = 16, align = .Center, width = doui.grow()}) {
			doui.text(ui, "HTML Standard in doui", {weight = .Bold})
			options := make([]string, len(d.titles) + 1, context.temp_allocator)
			options[0] = "Whole spec"
			for t, k in d.titles do options[k + 1] = t
			before := s.chapter
			doui.select(ui, &s.chapter, options, {label = "Chapter", width = doui.fixed(340)})
			if s.chapter != before {
				s.worst = 0
				if st := doui.scroll_state(ui, s.scroll_id); st != nil {
					st.offset = {}
					st.pending = {}
				}
			}
			virt := !ui.cull_disabled
			if doui.toggle_switch(ui, "Virtualize", &virt).changed {
				ui.cull_disabled = !virt
				s.worst = 0
			}
		}
		if doui.row(ui, {gap = 16, align = .Center, wrap = true, width = doui.grow()}) {
			stat(ui, "FPS", fmt.tprintf("%5.1f", s.fps))
			stat(ui, "build", fmt.tprintf("%6.1f ms", s.avg[0]))
			stat(ui, "layout+paint", fmt.tprintf("%6.1f ms", s.avg[1]))
			stat(ui, "render", fmt.tprintf("%5.1f ms", s.avg[2]))
			stat(ui, "present", fmt.tprintf("%5.1f ms", s.avg[3]))
			stat(ui, "worst cpu", fmt.tprintf("%6.0f ms", s.worst))
			stat(ui, "nodes", fmt.tprintf("%d", st.nodes))
			stat(ui, "skipped", fmt.tprintf("%d", s.skipped))
			stat(ui, "commands", fmt.tprintf("%d", st.commands))
			stat(ui, "builds/paints", fmt.tprintf("%d/%d", st.builds, st.paints))
			stat(ui, "load", fmt.tprintf("%.0f ms", d.load_ms))
		}
	}
}

cull_off := false

app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^State)(data)
	if cull_off {
		ui.cull_disabled = true
		cull_off = false
	}
	d := &s.doc
	update_stats(ui, s)
	bench(ui, s)
	auto_scroll(ui, s)
	right: f32 = ui.size.x < 1600 ? 160 : 40
	if doui.column(ui, {width = doui.grow(), height = doui.grow()}) {
		toolbar(ui, s)
		doui.divider(ui)
		if doui.scroll(ui, {width = doui.grow(), height = doui.grow(), align = .Center, role = .Scroll_Area, label = "HTML Standard"}) {
			s.scroll_id = doui.current_id(ui)
			if doui.column(ui, {width = doui.grow(max = 1280 + 40 + right), padding = {40, 0, right, 32}, text = {size = 16, color = {0, 0, 0, 255}}, select_text = true}) {
				root := d.items[0]
				if s.chapter == 0 {
					render_range(ui, d, 1, root.end)
				} else {
					k := s.chapter - 1
					from := d.chapters[k]
					to := k + 1 < len(d.chapters) ? d.chapters[k + 1] : root.end
					render_range(ui, d, from, to)
				}
			}
		}
	}
	s.skipped = doui.culled_count(ui)
}

bench :: proc(ui: ^doui.Context, s: ^State) {
	if s.bench <= 0 do return
	st := host.stats(ui)
	if s.bench_t0 == 0 {
		if st.paints < 3 do return
		s.bench_t0 = ui.time
		s.auto = true
		s.builds0 = st.builds
		s.last_paint = st.paints
		return
	}
	if st.paints != s.last_paint {
		s.last_paint = st.paints
		append(&s.samples, st.build_ms + st.end_ms + st.render_ms)
	}
	el := ui.time - s.bench_t0
	if el < s.bench do return
	xs := s.samples[:]
	slice.sort(xs)
	sum: f64
	for x in xs do sum += x
	n := len(xs)
	fmt.printfln(
		"bench offset=%.0f virtualize=%v frames=%d fps=%.1f cpu_ms mean=%.2f p50=%.2f p95=%.2f max=%.2f builds_per_paint=%.2f nodes=%d skipped=%d",
		doui.scroll_state(ui, s.scroll_id).offset.y,
		!ui.cull_disabled,
		n,
		f64(n) / el,
		sum / f64(max(n, 1)),
		xs[n / 2],
		xs[min(n - 1, n * 95 / 100)],
		xs[n - 1],
		f64(st.builds - s.builds0) / f64(max(n, 1)),
		st.nodes,
		s.skipped,
	)
	os.exit(0)
}

main :: proc() {
	path := len(os.args) > 1 ? os.args[1] : "build/spec/spec.txt"
	s := State {
		speed = 3000,
	}
	if b := os.get_env("SPEC_BENCH", context.temp_allocator); len(b) > 0 {
		v, _ := strconv.parse_f64(b)
		s.bench = v
		if v2 := os.get_env("SPEC_SPEED", context.temp_allocator); len(v2) > 0 {
			sp, _ := strconv.parse_f32(v2)
			s.speed = sp
		}
	}
	if !load(&s.doc, path) {
		fmt.eprintln("could not load", path, "- run: mise run spec")
		os.exit(1)
	}
	fmt.printfln("loaded %d items, %d spans in %.0f ms", len(s.doc.items), len(s.doc.spans), s.doc.load_ms)
	cfg := host.Config {
		title = "HTML Standard - doui",
		size  = {1400, 900},
	}
	when ODIN_OS == .Darwin {
		cfg.font = "/System/Library/Fonts/Supplemental/Arial.ttf"
		cfg.font_medium = "/System/Library/Fonts/Supplemental/Arial.ttf"
		cfg.font_bold = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
		cfg.font_italic = "/System/Library/Fonts/Supplemental/Arial Italic.ttf"
		cfg.font_bold_italic = "/System/Library/Fonts/Supplemental/Arial Bold Italic.ttf"
		cfg.font_mono = "/System/Library/Fonts/Menlo.ttc"
	} else {
		cfg.font = "examples/gallery/assets/Inter-Regular.ttf"
		cfg.font_medium = "examples/gallery/assets/Inter-Medium.ttf"
		cfg.font_bold = "examples/gallery/assets/Inter-SemiBold.ttf"
	}
	if len(os.get_env("SPEC_NOCULL", context.temp_allocator)) > 0 do cull_off = true
	code := host.run(cfg, app, &s)
	if code != 0 do os.exit(code)
}
