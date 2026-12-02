// dui's app for mygo's comparison (mygo/benchmarks/README.md): the same scenes, text and
// window sizes as the other frameworks' apps, and the same lines on standard output.
package mygo_bench

import dui "../../dui"
import "core:fmt"
import "core:math"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"

Scene :: enum {
	Counter,
	List,
	Grid,
	Document,
}

Recorder :: struct {
	warmup, frames: int,
	seen:           int,
	last, started:  time.Tick,
	intervals:      [dynamic]time.Duration,
}

State :: struct {
	scene:      Scene,
	rec:        Recorder,
	more:       bool,
	frame:      int,
	n:          int,
	ready:      bool,
	scroll_id:  dui.Id,
	y:          f32,
	paragraphs: [40]string,
}

env :: proc(name: string, fallback: int) -> int {
	value, ok := strconv.parse_int(os.get_env(name, context.temp_allocator))
	return value if ok else fallback
}

// Counts a frame, and returns whether the run wants another.
tick :: proc(rec: ^Recorder) -> bool {
	now := time.tick_now()
	rec.seen += 1
	if rec.seen == rec.warmup {
		fmt.println("start")
		rec.started = now
	} else if rec.seen > rec.warmup && rec.seen <= rec.warmup + rec.frames {
		append(&rec.intervals, time.tick_diff(rec.last, now))
		if len(rec.intervals) == rec.frames {
			slice.sort(rec.intervals[:])
			us :: proc(d: time.Duration) -> i64 {return i64(d / time.Microsecond)}
			fmt.printfln(
				`done {{"frames":%d,"wallUs":%d,"p50Us":%d,"p99Us":%d,"maxUs":%d}}`,
				rec.frames,
				us(time.tick_diff(rec.started, now)),
				us(rec.intervals[rec.frames / 2]),
				us(rec.intervals[rec.frames * 99 / 100]),
				us(rec.intervals[rec.frames - 1]),
			)
		}
	}
	rec.last = now
	return rec.seen <= rec.warmup + rec.frames
}

WORDS := [?]string {
	"window", "button", "layout", "render", "scroll", "update", "shadow", "cursor",
	"memory", "thread", "signal", "bitmap", "stroke", "column", "editor", "kernel",
	"packet", "vector", "syntax", "buffer", "format", "cipher", "socket", "module",
	"branch", "commit", "server", "client", "screen", "pointer", "display", "palette",
}

// The text of a seed, the same in every framework's app.
words :: proc(seed, n: int, allocator := context.temp_allocator) -> string {
	x := u32(seed)
	out := strings.builder_make(allocator)
	for i in 0 ..< n {
		x = x * 1103515245 + 12345
		if i > 0 do strings.write_byte(&out, ' ')
		strings.write_string(&out, WORDS[(x >> 16) % u32(len(WORDS))])
	}
	return strings.to_string(out)
}

cell_value :: proc(cell, frame: int) -> f64 {
	return f64((cell * 7919 + frame * 31) % 100000) / 100
}

cell_color :: proc(v: f64) -> dui.Color {
	if v < 333 do return dui.rgb(0xf6c9c4)
	if v < 666 do return dui.rgb(0xf4e8b8)
	return dui.rgb(0xc6e9c8)
}

counter :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {width = dui.grow(), height = dui.grow(), align = .Center, justify = .Center, gap = 16}) {
		dui.text(ui, fmt.tprint(state.n), {size = 56, weight = .Bold})
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "−", {width = dui.fixed(44)}).clicked do state.n -= 1
			if dui.button(ui, "Reset").clicked do state.n = 0
			if dui.button(ui, "+", {width = dui.fixed(44)}).clicked do state.n += 1
		}
	}
}

// 100,000 rows of text, scrolling 8 DIPs a frame. dui has no virtual list for plain rows: rows
// out of view are culled, as dui does by default.
list :: proc(ui: ^dui.UI, state: ^State) {
	if state.scroll_id != 0 do dui.scroll_to(ui, state.scroll_id, {0, state.y}, false)
	muted := dui.rgb(0x68686f)
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		state.scroll_id = ui.last_id
		for i in 0 ..< 100_000 {
			row := dui.Box {
				height  = dui.fixed(40),
				width   = dui.grow(),
				padding = {12, 0, 12, 0},
				gap     = 12,
				align   = .Center,
				key     = u64(i),
			}
			if dui.row(ui, row) {
				if dui.column(ui, {width = dui.grow()}) {
					dui.text(ui, fmt.tprintf("Item %d", i), {size = 13, nowrap = true})
					dui.text(ui, words(i + 1, 6), {size = 11, color = muted, nowrap = true})
				}
				dui.text(ui, fmt.tprintf("%.2f", cell_value(i, 0)), {size = 13, nowrap = true})
			}
		}
	}
}

// 600 cells of a live dashboard, each changing every frame.
grid :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		for r in 0 ..< 30 {
			if dui.row(ui, {key = u64(r)}) {
				for c in 0 ..< 20 {
					v := cell_value(r * 20 + c, state.frame)
					cell := dui.Box {
						width   = dui.fixed(40),
						height  = dui.fixed(20),
						align   = .Center,
						justify = .Center,
						fill    = cell_color(v),
						key     = u64(c),
					}
					if dui.box(ui, cell) {
						dui.text(ui, fmt.tprintf("%.2f", v), {size = 11, color = dui.rgb(0x101010), nowrap = true})
					}
				}
			}
		}
	}
}

// 40 paragraphs wrapping to a width that changes every frame, as when a window is resized.
document :: proc(ui: ^dui.UI, state: ^State) {
	width := f32(math.round(600 + 150 * math.sin(f64(state.frame) / 30)))
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {width = dui.fixed(width), gap = 8, padding = {12, 12, 12, 12}}) {
			for p, i in state.paragraphs {
				dui.text(ui, p, {size = 13, key = u64(i)})
			}
		}
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	switch state.scene {
	case .Counter:
		counter(ui, state)
	case .List:
		list(ui, state)
	case .Grid:
		grid(ui, state)
	case .Document:
		document(ui, state)
	}
}

after_frame :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^State)(data)
	if !state.ready {
		state.ready = true
		fmt.println("ready")
	}
	if state.scene != .Counter && tick(&state.rec) {
		state.frame += 1
		state.y += 8
		dui.next_frame(ui)
	}
}

main :: proc() {
	state: State
	name := os.args[1] if len(os.args) > 1 else "counter"
	switch name {
	case "counter":
		state.scene = .Counter
	case "list":
		state.scene = .List
	case "grid":
		state.scene = .Grid
	case "document":
		state.scene = .Document
	case:
		fmt.eprintfln("no scene %q", name)
		os.exit(1)
	}
	state.rec = {
		warmup = env("BENCH_WARMUP", 120),
		frames = env("BENCH_FRAMES", 600),
		last   = time.tick_now(),
	}
	for &p, i in state.paragraphs {
		p = words(i + 1, 70, context.allocator)
	}

	size := [2]i32{360, 260} if state.scene == .Counter else {800, 600}
	dui.run(dui.Config{title = "Benchmark", size = size, after_frame = after_frame}, app, &state)
}
