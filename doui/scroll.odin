package doui

import "base:runtime"

Scroll_State :: struct {
	offset:      Vec2,
	content:     Vec2,
	view:        Vec2,
	last_active: f64,
	drag:        bool,
	grab:        f32,
	pending:     Vec2,
	vel:         Vec2,
	step_t:      f64,
}

SCROLL_TAG :: 0x5c011

scroll_state :: proc(ui: ^Context, id: Id) -> ^Scroll_State {
	return peek_state(ui, sub_id(id, SCROLL_TAG), Scroll_State)
}

@(private)
max_offset :: proc(st: ^Scroll_State) -> Vec2 {
	return {max(0, st.content.x - st.view.x), max(0, st.content.y - st.view.y)}
}

@(private)
scroll_begin :: proc(ui: ^Context, id: Id, b: Box, horizontal: bool) -> i32 {
	st, _ := get_state(ui, sub_id(id, SCROLL_TAG), Scroll_State)
	bb := b
	bb.clip = true
	flags: Node_Flags = {.Hit, .Scroll_Y}
	if horizontal do flags += {.Scroll_X}
	i := enter_node(ui, id, bb, flags)
	if ui.wheel_target == id && ui.pointer.wheel != {} {
		w := ui.pointer.wheel
		if st.pending == {} do st.step_t = ui.time - 1.0 / 120
		if horizontal do st.pending.x -= w.x
		st.pending.y -= w.y
		clamp_pending(st)
		st.last_active = ui.time
		ui.pointer.wheel = {}
		ui.dirty = true
	}
	scroll_step(ui, st)
	if !horizontal {
		st.offset.x = 0
		st.pending.x = 0
	}
	ui.nodes[i].scroll = st.offset
	return i
}

@(private)
clamp_pending :: proc(st: ^Scroll_State) {
	mo := max_offset(st)
	st.pending.x = clamp(st.offset.x + st.pending.x, 0, mo.x) - st.offset.x
	st.pending.y = clamp(st.offset.y + st.pending.y, 0, mo.y) - st.offset.y
}

@(private)
scroll_step :: proc(ui: ^Context, st: ^Scroll_State) {
	if st.pending == {} {
		st.vel = {}
		return
	}
	smooth := f32(ui.theme.motion) * 0.3
	if smooth <= 0 {
		st.offset += st.pending
		st.pending = {}
		st.vel = {}
		return
	}
	dt := f32(min(ui.time - st.step_t, 0.05))
	if dt <= 0 do return
	w := 2 / smooth
	x := w * dt
	e := 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
	change := -st.pending
	tmp := (st.vel + w * change) * dt
	st.vel = (st.vel - w * tmp) * e
	rest := (change + tmp) * e
	if abs(rest.x) < 0.5 && abs(rest.y) < 0.5 && abs(st.vel.x) < 20 && abs(st.vel.y) < 20 do rest = {}
	st.offset += st.pending + rest
	st.pending = -rest
	st.step_t = ui.time
	st.last_active = ui.time
	if st.pending == {} {
		st.vel = {}
	} else {
		wake(ui, ui.time + 0.001)
	}
}

@(private)
scroll_finish :: proc(ui: ^Context) {
	i := ui.stack[len(ui.stack) - 1]
	id := ui.nodes[i].id
	st := scroll_state(ui, id)
	prev, ok := ui.prev[id]
	if st != nil && ok {
		for &ev in ui.events {
			if ev.kind != .Key || ev.handled || ev.mods != {} do continue
			if ui.focus == 0 || !node_in_subtree_open(ui, ui.focus, i) do continue
			if p, ok2 := ui.prev[ui.focus]; ok2 && .Text_Input in p.flags do continue
			page := max(40, prev.rect.h - 40)
			#partial switch ev.key {
			case .Page_Down:
				st.offset.y += page
			case .Page_Up:
				st.offset.y -= page
			case:
				continue
			}
			ev.handled = true
			st.pending = {}
			mo := max_offset(st)
			st.offset.y = clamp(st.offset.y, 0, mo.y)
			st.last_active = ui.time
			ui.dirty = true
		}
		view := prev.rect.h
		content := st.content.y
		if content > view + 1 {
			bar := sub_id(id, 0xba5)
			r := interact(ui, bar)
			track := Rect{prev.rect.w - 16, 2, 16, view - 4}
			thumb_h := min(track.h, max(40, track.h * view / content))
			span := max(1, track.h - thumb_h)
			mo := max_offset(st)
			thumb_y := mo.y > 0 ? span * st.offset.y / mo.y : 0
			if r.pressed && ui.pointer.pressed[.Left] {
				py := ui.pointer.pos.y - (prev.rect.y + track.y)
				if py >= thumb_y && py <= thumb_y + thumb_h {
					st.grab = py - thumb_y
				} else {
					st.grab = thumb_h / 2
				}
				st.drag = true
				st.pending = {}
			}
			if st.drag {
				if ui.pointer.down[.Left] {
					py := ui.pointer.pos.y - (prev.rect.y + track.y) - st.grab
					no := clamp(py / span * mo.y, 0, mo.y)
					st.last_active = ui.time
					if no != st.offset.y {
						st.offset.y = no
						ui.dirty = true
					}
					thumb_y = mo.y > 0 ? span * st.offset.y / mo.y : 0
				} else {
					st.drag = false
				}
			}
			recent := ui.time - st.last_active < 1.2
			if recent do wake(ui, st.last_active + 1.25)
			if is_hovered(ui, id) || recent || st.drag {
				add_node(
					ui,
					bar,
					.Box,
					{
						position = .Absolute,
						offset = {track.x, track.y},
						width = fixed(track.w),
						height = fixed(track.h),
						clickable = true,
					},
					{.Hidden_A11y},
				)
				col := ui.theme.scrollbar
				active := r.hovered || st.drag
				if active do col = with_alpha(col, u8(min(255, int(col.a) * 2)))
				tw: f32 = active ? 10 : 6
				if active {
					add_node(
						ui,
						sub_id(id, 0x7c),
						.Box,
						{
							position = .Absolute,
							offset = {track.x, 0},
							width = fixed(track.w),
							height = fixed(view),
							fill = with_alpha(ui.theme.scrollbar, ui.theme.scrollbar.a / 4),
						},
						{.Hidden_A11y},
					)
				}
				add_node(
					ui,
					sub_id(id, 0x7b),
					.Box,
					{
						position = .Absolute,
						offset = {track.x + track.w - tw - 3, track.y + thumb_y},
						width = fixed(tw),
						height = fixed(thumb_h),
						fill = col,
						radius = tw / 2,
					},
					{.Hidden_A11y},
				)
			}
		}
	}
	leave(ui)
}

@(private)
node_in_subtree_open :: proc(ui: ^Context, id: Id, root: i32) -> bool {
	for k in root ..< i32(len(ui.nodes)) {
		if ui.nodes[k].id == id do return true
	}
	return false
}

@(private)
scroll_end :: proc(ui: ^Context, b: Box, horizontal: bool, loc: runtime.Source_Code_Location) {
	scroll_finish(ui)
}

@(require_results, deferred_in = scroll_end)
scroll :: proc(ui: ^Context, b: Box, horizontal := false, loc := #caller_location) -> bool {
	id := make_id(ui, loc, b.key)
	scroll_begin(ui, id, b, horizontal)
	return true
}

reveal :: proc(ui: ^Context, id: Id) {
	ui.reveal = id
}

@(private)
pick_wheel_target :: proc(ui: ^Context) {
	ui.wheel_target = 0
	w := ui.pointer.wheel
	if w == {} do return
	first: Id
	for id in ui.chain {
		p := ui.prev[id]
		if .Scroll_Y not_in p.flags do continue
		st := scroll_state(ui, id)
		if st == nil do continue
		if first == 0 do first = id
		mo := max_offset(st)
		o := st.offset + st.pending
		if (w.y > 0 && o.y > 0) || (w.y < 0 && o.y < mo.y) {
			ui.wheel_target = id
			return
		}
		if .Scroll_X in p.flags && ((w.x > 0 && o.x > 0) || (w.x < 0 && o.x < mo.x)) {
			ui.wheel_target = id
			return
		}
	}
	ui.wheel_target = first
}

@(private)
after_layout :: proc(ui: ^Context) {
	for &n in ui.nodes {
		if .Scroll_Y not_in n.flags do continue
		st := scroll_state(ui, n.id)
		if st == nil do continue
		st.content = {n.content_w, n.content_h}
		st.view = {n.w, n.h}
		mo := max_offset(st)
		o := Vec2{clamp(st.offset.x, 0, mo.x), clamp(st.offset.y, 0, mo.y)}
		if o != st.offset {
			st.offset = o
			ui.dirty = true
		}
		clamp_pending(st)
	}
	target := ui.reveal
	if target == 0 && ui.focus_by_key do target = ui.focus
	if target == 0 do return
	ui.reveal = 0
	ui.focus_by_key = false
	k := find_node(ui, target)
	if k < 0 do return
	node := &ui.nodes[k]
	r := node_rect(node)
	p := node.parent
	for p >= 0 {
		pn := &ui.nodes[p]
		if .Scroll_Y in pn.flags {
			st := scroll_state(ui, pn.id)
			if st != nil {
				top := pn.y
				bottom := pn.y + pn.h
				d: f32
				if r.y < top + 4 {
					d = r.y - top - 8
				} else if r.y + r.h > bottom - 4 {
					d = r.y + r.h - bottom + 8
				}
				if r.h > pn.h do d = r.y - top
				if d != 0 {
					mo := max_offset(st)
					no := clamp(st.offset.y + d, 0, mo.y)
					if no != st.offset.y {
						st.offset.y = no
						st.pending = {}
						st.last_active = ui.time
						ui.dirty = true
						r.y -= d
					}
				}
			}
		}
		p = pn.parent
	}
}
