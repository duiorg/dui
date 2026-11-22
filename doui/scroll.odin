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
SCROLLBAR_TRACK_WIDTH :: 16
SCROLLBAR_MIN_THUMB :: 40
SCROLLBAR_FADE_DELAY :: 1.2
SMOOTH_SCROLL_FACTOR :: 0.3
SMOOTH_SCROLL_MAX_STEP :: 0.05
SMOOTH_SCROLL_FIRST_STEP :: 1.0 / 120
SMOOTH_SCROLL_REST_DISTANCE :: 0.5
SMOOTH_SCROLL_REST_SPEED :: 20

scroll_state :: proc(ui: ^Context, id: Id) -> ^Scroll_State {
	return peek_state(ui, sub_id(id, SCROLL_TAG), Scroll_State)
}

@(private)
max_offset :: proc(scroll_state: ^Scroll_State) -> Vec2 {
	max_x := max(0, scroll_state.content.x - scroll_state.view.x)
	max_y := max(0, scroll_state.content.y - scroll_state.view.y)
	return {max_x, max_y}
}

@(private)
scroll_begin :: proc(ui: ^Context, id: Id, box: Box, horizontal: bool) -> i32 {
	scroll_state, _ := get_state(ui, sub_id(id, SCROLL_TAG), Scroll_State)

	clipped_box := box
	clipped_box.clip = true

	flags: Node_Flags = {.Hit, .Scroll_Y}
	if horizontal {
		flags += {.Scroll_X}
	}
	new_node_idx := enter_node(ui, id, clipped_box, flags)
	if previous, ok := ui.previous[id];
	   ok && previous.rect.w * previous.rect.h > ui.main_scroll_area && !inside_layer(ui) {
		ui.main_scroll = id
		ui.main_scroll_area = previous.rect.w * previous.rect.h
	}

	if ui.wheel_target == id && ui.pointer.wheel != {} {
		wheel := ui.pointer.wheel
		if scroll_state.pending == {} {
			scroll_state.step_t = ui.time - SMOOTH_SCROLL_FIRST_STEP
		}

		if horizontal {
			scroll_state.pending.x -= wheel.x
		}
		scroll_state.pending.y -= wheel.y
		clamp_pending(scroll_state)
		scroll_state.last_active = ui.time

		ui.pointer.wheel = {}
		ui.dirty = true
	}

	scroll_step(ui, scroll_state)
	drag_thumb(ui, id, scroll_state)
	if !horizontal {
		scroll_state.offset.x = 0
		scroll_state.pending.x = 0
	}
	ui.nodes[new_node_idx].scroll = scroll_state.offset
	return new_node_idx
}

@(private)
clamp_pending :: proc(scroll_state: ^Scroll_State) {
	max_scroll := max_offset(scroll_state)
	target_x := clamp(scroll_state.offset.x + scroll_state.pending.x, 0, max_scroll.x)
	target_y := clamp(scroll_state.offset.y + scroll_state.pending.y, 0, max_scroll.y)
	scroll_state.pending.x = target_x - scroll_state.offset.x
	scroll_state.pending.y = target_y - scroll_state.offset.y
}

@(private)
scroll_step :: proc(ui: ^Context, scroll_state: ^Scroll_State) {
	if scroll_state.pending == {} {
		scroll_state.vel = {}
		return
	}

	smooth_time := motion_speed(ui) * ui.theme.transition.duration * SMOOTH_SCROLL_FACTOR
	if smooth_time <= 0 {
		scroll_state.offset += scroll_state.pending
		scroll_state.pending = {}
		scroll_state.vel = {}
		return
	}

	step_seconds := f32(min(ui.time - scroll_state.step_t, SMOOTH_SCROLL_MAX_STEP))
	if step_seconds <= 0 {
		return
	}

	omega := 2 / smooth_time
	x := omega * step_seconds
	decay := 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)

	change := -scroll_state.pending
	temp := (scroll_state.vel + omega * change) * step_seconds
	scroll_state.vel = (scroll_state.vel - omega * temp) * decay
	rest := (change + temp) * decay

	rest_is_small := abs(rest.x) < SMOOTH_SCROLL_REST_DISTANCE && abs(rest.y) < SMOOTH_SCROLL_REST_DISTANCE
	speed_is_small :=
		abs(scroll_state.vel.x) < SMOOTH_SCROLL_REST_SPEED && abs(scroll_state.vel.y) < SMOOTH_SCROLL_REST_SPEED
	if rest_is_small && speed_is_small {
		rest = {}
	}

	scroll_state.offset += scroll_state.pending + rest
	scroll_state.pending = -rest
	scroll_state.step_t = ui.time
	scroll_state.last_active = ui.time

	if scroll_state.pending == {} {
		scroll_state.vel = {}
	} else {
		wake(ui, ui.time + 0.001)
	}
}

@(private)
Scrollbar_Geometry :: struct {
	track:   Rect,
	thumb_h: f32,
	span:    f32,
}

@(private)
scrollbar_geometry :: proc(view_rect: Rect, scroll_state: ^Scroll_State) -> Scrollbar_Geometry {
	view := view_rect.h
	content := scroll_state.content.y

	track := Rect{view_rect.w - SCROLLBAR_TRACK_WIDTH, 2, SCROLLBAR_TRACK_WIDTH, view - 4}
	thumb_h := min(track.h, max(SCROLLBAR_MIN_THUMB, track.h * view / content))
	span := max(1, track.h - thumb_h)
	return Scrollbar_Geometry{track = track, thumb_h = thumb_h, span = span}
}

@(private)
drag_thumb :: proc(ui: ^Context, id: Id, scroll_state: ^Scroll_State) {
	if !scroll_state.drag || !ui.pointer.down[.Left] {
		return
	}

	previous, ok := ui.previous[id]
	if !ok {
		return
	}

	geometry := scrollbar_geometry(previous.rect, scroll_state)
	max_scroll := max_offset(scroll_state)

	track_top := previous.rect.y + geometry.track.y
	pointer_y := ui.pointer.pos.y - track_top - scroll_state.grab
	new_offset_y := pointer_y / geometry.span * max_scroll.y
	scroll_state.offset.y = clamp(new_offset_y, 0, max_scroll.y)
	scroll_state.last_active = ui.time
}

@(private)
scroll_finish :: proc(ui: ^Context) {
	node_idx := ui.stack[len(ui.stack) - 1]
	id := ui.nodes[node_idx].id
	scroll_state := scroll_state(ui, id)
	previous, ok := ui.previous[id]

	if scroll_state != nil && ok {
		reach := scroll_keys_reach(ui, id, node_idx)
		for &event in ui.events {
			if !reach {
				break
			}
			if event.kind != .Key || event.handled {
				continue
			}

			delta, is_scroll_key := scroll_key_delta(ui, event, previous.rect, .Scroll_X in ui.nodes[node_idx].flags)
			if !is_scroll_key {
				continue
			}

			max_scroll := max_offset(scroll_state)
			target := scroll_state.offset + scroll_state.pending + delta
			target = {clamp(target.x, 0, max_scroll.x), clamp(target.y, 0, max_scroll.y)}
			if target == scroll_state.offset + scroll_state.pending {
				continue
			}

			event.handled = true
			scroll_state.offset = target
			scroll_state.pending = {}
			scroll_state.last_active = ui.time
			ui.dirty = true
		}

		view := previous.rect.h
		content := scroll_state.content.y
		if content > view + 1 {
			bar_id := sub_id(id, 0xba5)
			bar := interact(ui, bar_id)

			geometry := scrollbar_geometry(previous.rect, scroll_state)
			track := geometry.track
			thumb_h := geometry.thumb_h
			span := geometry.span
			max_scroll := max_offset(scroll_state)

			thumb_y: f32 = 0
			if max_scroll.y > 0 {
				thumb_y = span * scroll_state.offset.y / max_scroll.y
			}

			if bar.pressed && ui.pointer.pressed[.Left] {
				pointer_y := ui.pointer.pos.y - (previous.rect.y + track.y)
				if pointer_y >= thumb_y && pointer_y <= thumb_y + thumb_h {
					scroll_state.grab = pointer_y - thumb_y
				} else {
					scroll_state.grab = thumb_h / 2
				}
				scroll_state.drag = true
				scroll_state.pending = {}
				ui.dirty = true
			}

			if scroll_state.drag && !ui.pointer.down[.Left] {
				scroll_state.drag = false
			}

			recent := ui.time - scroll_state.last_active < SCROLLBAR_FADE_DELAY
			if recent {
				wake(ui, scroll_state.last_active + 1.25)
			}

			if is_hovered(ui, id) || recent || scroll_state.drag {
				add_node(
					ui,
					bar_id,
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

				thumb_color := ui.theme.scrollbar
				active := bar.hovered || scroll_state.drag
				if active {
					thumb_color = with_alpha(thumb_color, u8(min(255, int(thumb_color.a) * 2)))
				}

				thumb_w: f32 = 6
				if active {
					thumb_w = 10
				}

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
						offset = {track.x + track.w - thumb_w - 3, track.y + thumb_y},
						width = fixed(thumb_w),
						height = fixed(thumb_h),
						fill = thumb_color,
						radius = thumb_w / 2,
					},
					{.Hidden_A11y},
				)
			}
		}
	}
	leave(ui)
}

@(private)
SCROLL_LINE :: 40
SCROLL_FAR :: 1e9

@(private)
inside_layer :: proc(ui: ^Context) -> bool {
	for node_idx in ui.stack {
		if .Layer in ui.nodes[node_idx].flags {
			return true
		}
	}
	return false
}

@(private)
pick_key_scroll :: proc(ui: ^Context) {
	if ui.main_scroll != 0 {
		ui.prev_main_scroll = ui.main_scroll
	}
	ui.main_scroll = 0
	ui.main_scroll_area = 0

	ui.key_scroll = 0
	if _, ok := ui.previous[ui.scroll_click]; ok && ui.scroll_click != 0 {
		ui.key_scroll = ui.scroll_click
		return
	}
	for id in ui.chain {
		if .Scroll_Y in ui.previous[id].flags {
			ui.key_scroll = id
			return
		}
	}
	if _, ok := ui.previous[ui.prev_main_scroll]; ok {
		ui.key_scroll = ui.prev_main_scroll
	}
}

@(private)
scroll_keys_reach :: proc(ui: ^Context, id: Id, node_idx: i32) -> bool {
	if ui.focus != 0 {
		focused, ok := ui.previous[ui.focus]
		if ok && .Text_Input in focused.flags {
			return false
		}
		if node_in_subtree_open(ui, ui.focus, node_idx) {
			return true
		}
		if !ok || .Selectable not_in focused.flags {
			return false
		}
	}
	return is_inside(ui, ui.key_scroll, id)
}

@(private)
scroll_key_delta :: proc(ui: ^Context, event: Event, view: Rect, horizontal: bool) -> (Vec2, bool) {
	page := max(SCROLL_LINE, view.h - SCROLL_LINE)
	primary := primary_mod(ui)
	mods := event.mods

	#partial switch event.key {
	case .Up, .Down:
		sign: f32 = event.key == .Up ? -1 : 1
		if mods == {} {
			return {0, sign * SCROLL_LINE}, true
		}
		if mods == {.Cmd} && ui.host.platform == .Mac {
			return {0, sign * SCROLL_FAR}, true
		}
	case .Left, .Right:
		if horizontal && mods == {} {
			sign: f32 = event.key == .Left ? -1 : 1
			return {sign * SCROLL_LINE, 0}, true
		}
	case .Page_Up, .Page_Down:
		if mods == {} || mods == {.Shift} {
			sign: f32 = event.key == .Page_Up ? -1 : 1
			return {0, sign * page}, true
		}
	case .Space:
		if mods == {} {
			return {0, page}, true
		}
		if mods == {.Shift} {
			return {0, -page}, true
		}
	case .Home, .End:
		if mods == {} || (mods == {primary} && ui.host.platform != .Mac) {
			sign: f32 = event.key == .Home ? -1 : 1
			return {0, sign * SCROLL_FAR}, true
		}
	}
	return {}, false
}

@(private)
node_in_subtree_open :: proc(ui: ^Context, id: Id, root: i32) -> bool {
	for node_idx in root ..< i32(len(ui.nodes)) {
		if ui.nodes[node_idx].id == id {
			return true
		}
	}
	return false
}

@(private)
scroll_end :: proc(ui: ^Context, box: Box, horizontal: bool, loc: runtime.Source_Code_Location) {
	scroll_finish(ui)
}

@(require_results, deferred_in = scroll_end)
scroll :: proc(ui: ^Context, box: Box, horizontal := false, loc := #caller_location) -> bool {
	id := make_id(ui, loc, box.key)
	scroll_begin(ui, id, box, horizontal)
	return true
}

reveal :: proc(ui: ^Context, id: Id) {
	ui.reveal = id
}

@(private)
pick_wheel_target :: proc(ui: ^Context) {
	ui.wheel_target = 0
	wheel := ui.pointer.wheel
	if wheel == {} {
		return
	}

	first: Id
	for id in ui.chain {
		previous := ui.previous[id]
		if .Scroll_Y not_in previous.flags {
			continue
		}

		scroll_state := scroll_state(ui, id)
		if scroll_state == nil {
			continue
		}

		if first == 0 {
			first = id
		}

		max_scroll := max_offset(scroll_state)
		offset := scroll_state.offset + scroll_state.pending

		can_scroll_y := (wheel.y > 0 && offset.y > 0) || (wheel.y < 0 && offset.y < max_scroll.y)
		if can_scroll_y {
			ui.wheel_target = id
			return
		}

		can_scroll_x := (wheel.x > 0 && offset.x > 0) || (wheel.x < 0 && offset.x < max_scroll.x)
		if .Scroll_X in previous.flags && can_scroll_x {
			ui.wheel_target = id
			return
		}
	}
	ui.wheel_target = first
}

@(private)
after_layout :: proc(ui: ^Context) {
	zone(.After_Layout)

	for &node in ui.nodes {
		if .Scroll_Y not_in node.flags {
			continue
		}

		scroll_state := scroll_state(ui, node.id)
		if scroll_state == nil {
			continue
		}

		scroll_state.content = {node.content_w, node.content_h}
		scroll_state.view = {node.w, node.h}

		max_scroll := max_offset(scroll_state)
		clamped := Vec2{clamp(scroll_state.offset.x, 0, max_scroll.x), clamp(scroll_state.offset.y, 0, max_scroll.y)}
		if clamped != scroll_state.offset {
			scroll_state.offset = clamped
			ui.dirty = true
		}
		clamp_pending(scroll_state)
	}

	target := ui.reveal
	if target == 0 && ui.focus_by_key {
		target = ui.focus
	}
	if target == 0 {
		return
	}

	ui.reveal = 0
	ui.focus_by_key = false

	target_idx := find_node(ui, target)
	if target_idx < 0 {
		return
	}

	node := &ui.nodes[target_idx]
	rect := node_rect(node)

	parent_idx := node.parent
	for parent_idx >= 0 {
		parent := &ui.nodes[parent_idx]
		if .Scroll_Y in parent.flags {
			scroll_state := scroll_state(ui, parent.id)
			if scroll_state != nil {
				top := parent.y
				bottom := parent.y + parent.h

				delta: f32
				if rect.y < top + 4 {
					delta = rect.y - top - 8
				} else if rect.y + rect.h > bottom - 4 {
					delta = rect.y + rect.h - bottom + 8
				}
				if rect.h > parent.h {
					delta = rect.y - top
				}

				if delta != 0 {
					max_scroll := max_offset(scroll_state)
					new_offset := clamp(scroll_state.offset.y + delta, 0, max_scroll.y)
					if new_offset != scroll_state.offset.y {
						scroll_state.offset.y = new_offset
						scroll_state.pending = {}
						scroll_state.last_active = ui.time
						ui.dirty = true
						rect.y -= delta
					}
				}
			}
		}
		parent_idx = parent.parent
	}
}
