package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:testing"
import "core:time"

Item_Drag :: struct {
	from: int,
}

D_App :: struct {
	items: [dynamic]string,
	drops: int,
}

d_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^D_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 6, width = doui.fixed(300)}) {
		for it, k in s.items {
			doui.scope(ui, it)
			over := doui.drag_over(ui, doui.id(ui, "row"), Item_Drag)
			if doui.box(ui, {key = 1, width = doui.grow(), padding = doui.all(8), fill = over ? ui.theme.hover : ui.theme.muted, role = .Group, label = it}) {
				doui.text(ui, it)
			}
			doui.drag_source(ui, Item_Drag{k})
			if v, ok := doui.drop_target(ui, Item_Drag); ok {
				moved := s.items[v.from]
				ordered_remove(&s.items, v.from)
				inject_at(&s.items, k, moved)
				s.drops += 1
			}
		}
	}
}

@(test)
drag_and_drop_reorders :: proc(t: ^testing.T) {
	s: D_App
	append(&s.items, "one", "two", "three", "four")
	defer delete(s.items)
	h: dt.Harness
	dt.start(&h, d_app, &s)
	defer dt.stop(&h)
	a := dt.find(&h, .Group, "one")
	c := dt.find(&h, .Group, "three")
	dt.h_press_drag(&h, dt.center(a), dt.center(c), proc(h: ^dt.Harness) -> bool {
		_, ok := doui.dragging(&h.ui, Item_Drag)
		return ok
	})
	testing.expect(t, h.ui.drag.active == false, "drag finished")
	testing.expect_value(t, s.drops, 1)
	testing.expect_value(t, s.items[0], "two")
	testing.expect_value(t, s.items[2], "one")
	dt.drag(&h, dt.center(dt.find(&h, .Group, "four")), {700, 500})
	testing.expect_value(t, s.drops, 1)
	b := dt.find(&h, .Group, "two")
	dt.move(&h, dt.center(b))
	dt.press(&h, dt.center(b))
	dt.move(&h, dt.center(b) + {0, 60})
	testing.expect(t, h.ui.drag.active, "dragging")
	cmds := len(h.out.commands)
	dt.key(&h, .Escape)
	testing.expect(t, !h.ui.drag.active, "escape cancels")
	testing.expect(t, len(h.out.commands) < cmds, "preview removed")
	dt.move(&h, dt.center(b) + {0, 80})
	testing.expect(t, !h.ui.drag.active, "stays cancelled while held")
	dt.release(&h, dt.center(b) + {0, 60})
	testing.expect_value(t, s.drops, 1)
	dt.drag(&h, dt.center(dt.find(&h, .Group, "four")), dt.center(dt.find(&h, .Group, "two")))
	testing.expect_value(t, s.drops, 2)
	testing.expect_value(t, s.items[0], "four")
}

Lay_App :: struct {
	ids: [8]doui.Id,
}

lay_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Lay_App)(data)
	if doui.column(ui, {width = doui.grow(), height = doui.grow(), padding = doui.all(10), gap = 10}) {
		if doui.row(ui, {width = doui.grow(), gap = 10, height = doui.fixed(40)}) {
			_ = doui.leaf(ui, {width = doui.fixed(100), height = doui.grow()})
			s.ids[0] = doui.last_id(ui)
			_ = doui.leaf(ui, {width = doui.grow(1)})
			s.ids[1] = doui.last_id(ui)
			_ = doui.leaf(ui, {width = doui.grow(3)})
			s.ids[2] = doui.last_id(ui)
		}
		if doui.grid(ui, {width = doui.fixed(640), gap = 10, row_gap = 10, fill_min = 150}) {
			for k in 0 ..< 6 {
				doui.scope(ui, k)
				_ = doui.leaf(ui, {height = doui.fixed(30), span = k == 0 ? 2 : 1})
				if k < 2 do s.ids[3 + k] = doui.last_id(ui)
			}
		}
		if doui.row(ui, {width = doui.fixed(200), justify = .Between, align = .Center, height = doui.fixed(50)}) {
			_ = doui.leaf(ui, {width = doui.fixed(20), height = doui.fixed(20)})
			_ = doui.leaf(ui, {width = doui.fixed(20), height = doui.fixed(10)})
			s.ids[5] = doui.last_id(ui)
		}
		doui.text(ui, "the quick brown fox jumps over the lazy dog", {width = doui.fixed(120)})
		s.ids[6] = doui.last_id(ui)
	}
}

@(test)
layout_flex_grid_text :: proc(t: ^testing.T) {
	s: Lay_App
	h: dt.Harness
	dt.start(&h, lay_app, &s)
	defer dt.stop(&h)
	r :: proc(h: ^dt.Harness, id: doui.Id) -> doui.Rect {return doui.rect_of(&h.ui, id)}
	testing.expect_value(t, r(&h, s.ids[0]), doui.Rect{10, 10, 100, 40})
	free := f32(780 - 100 - 20)
	testing.expect_value(t, r(&h, s.ids[1]).w, free / 4)
	testing.expect_value(t, r(&h, s.ids[2]).w, free * 3 / 4)
	testing.expect_value(t, r(&h, s.ids[2]).x + r(&h, s.ids[2]).w, 790)
	g0 := r(&h, s.ids[3])
	g1 := r(&h, s.ids[4])
	col := (640 - 30) / f32(4)
	testing.expect_value(t, g0.w, col * 2 + 10)
	testing.expect_value(t, g1.x, g0.x + g0.w + 10)
	testing.expect_value(t, g1.y, g0.y)
	j := r(&h, s.ids[5])
	testing.expect_value(t, j.x, 10 + 200 - 20)
	testing.expect_value(t, j.y - r(&h, s.ids[0]).y, 40 + 10 + 30 + 10 + 30 + 10 + 20)
	tx := r(&h, s.ids[6])
	lh := f32(20)
	testing.expect_value(t, tx.w, 120)
	testing.expect(t, tx.h >= lh * 4, fmt.tprint("wrapped text height", tx.h))
}

Idle_App :: struct {
	frames: int,
	on:     bool,
	n:      int,
}

idle_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Idle_App)(data)
	s.frames += 1
	if doui.column(ui, {padding = doui.all(10), gap = 4}) {
		doui.checkbox(ui, "Toggle", &s.on)
		for k in 0 ..< s.n {
			doui.scope(ui, k)
			if doui.row(ui, {gap = 8, padding = doui.all(4), fill = ui.theme.muted, radius = 4}) {
				doui.text(ui, "Item label that is reasonably long")
				doui.button(ui, "Edit", {size = .Small})
			}
		}
	}
}

@(test)
idle_is_quiet :: proc(t: ^testing.T) {
	s: Idle_App
	s.n = 5
	h: dt.Harness
	dt.start(&h, idle_app, &s)
	defer dt.stop(&h)
	testing.expect_value(t, h.out.wake_at, 0)
	testing.expect(t, !h.out.rerun, "settled")
	dt.advance(&h, 0.1)
	testing.expect(t, !h.out.changed, "no repaint needed without input")
	testing.expect(t, !doui.has_input(&h.ui), "no pending input")
	before := h.runs
	dt.click_on(&h, .Checkbox, "Toggle")
	testing.expect(t, h.runs - before <= 8, fmt.tprint("bounded reruns", h.runs - before))
	testing.expect_value(t, h.out.wake_at, 0)
}

@(test)
ids_are_stable_and_unique :: proc(t: ^testing.T) {
	h: dt.Harness
	dt.start(&h, proc(ui: ^doui.Context, data: rawptr) {
			ids := (^[dynamic]doui.Id)(data)
			clear(ids)
			for k in 0 ..< 3 {
				doui.button(ui, "Same")
				append(ids, doui.last_id(ui))
				_ = k
			}
			for k in 0 ..< 3 {
				doui.scope(ui, k)
				doui.button(ui, "Keyed")
				append(ids, doui.last_id(ui))
			}
		}, nil)
	defer dt.stop(&h)
	a: [dynamic]doui.Id
	defer delete(a)
	h.data = &a
	dt.frame(&h)
	first := make([]doui.Id, len(a))
	defer delete(first)
	copy(first, a[:])
	dt.frame(&h)
	for x, i in a do testing.expect_value(t, x, first[i])
	for i in 0 ..< len(a) {
		for j in i + 1 ..< len(a) do testing.expect(t, a[i] != a[j], "unique")
	}
}

@(test)
perf_big_ui :: proc(t: ^testing.T) {
	s: Idle_App
	s.n = 1000
	h: dt.Harness
	dt.start(&h, idle_app, &s)
	defer dt.stop(&h)
	nodes := len(h.ui.nodes)
	N :: 50
	sw: time.Stopwatch
	time.stopwatch_start(&sw)
	for _ in 0 ..< N {
		h.time += 0.016
		doui.begin(&h.ui, h.size, h.time)
		idle_app(&h.ui, &s)
		_ = doui.end(&h.ui)
	}
	time.stopwatch_stop(&sw)
	per := time.duration_microseconds(time.stopwatch_duration(sw)) / N
	fmt.printfln("perf: %d nodes, %.0f µs per frame", nodes, per)
	testing.expect(t, nodes > 4000, "big tree")
	testing.expect(t, per < 16000, "under a frame")
}

Count_App :: struct {
	clicks: int,
}

count_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Count_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 8}) {
		if doui.button(ui, "Add").clicked do s.clicks += 1
		doui.text(ui, fmt.tprintf("Clicked %d times", s.clicks))
	}
}

@(test)
click_without_move_reports_change :: proc(t: ^testing.T) {
	s: Count_App
	h: dt.Harness
	dt.start(&h, count_app, &s)
	defer dt.stop(&h)
	p := dt.center(dt.find(&h, .Button, "Add"))
	dt.move(&h, p)
	for i in 1 ..= 3 {
		dt.press(&h, p)
		dt.release(&h, p)
		testing.expect_value(t, s.clicks, i)
		testing.expect(t, h.out.changed, "the pass the host paints from must report the click")
	}
	dt.tick(&h)
	dt.frame(&h)
	testing.expect(t, !h.out.changed)
}
