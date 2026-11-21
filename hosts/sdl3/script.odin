package doui_sdl3

import doui "../../doui"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import sdl "vendor:sdl3"

@(private)
Pending :: struct {
	ev: sdl.Event,
	at: f64,
}

Script :: struct {
	active:       bool,
	steps:        [dynamic]string,
	at:           int,
	queue:        [dynamic]Pending,
	wait_until:   f64,
	idle:         bool,
	idle_until:   f64,
	fails:        int,
	passes:       int,
	pending_shot: string,
	size:         [2]i32,
	keep:         [dynamic]cstring,
	pos:          [2]f32,
}

script_load :: proc(s: ^Script) {
	src := os.get_env("DOUI_DO", context.temp_allocator)
	if sz := os.get_env("DOUI_SIZE", context.temp_allocator); len(sz) > 0 {
		parts := strings.split(sz, "x", context.temp_allocator)
		if len(parts) == 2 {
			w, _ := strconv.parse_int(parts[0])
			h, _ := strconv.parse_int(parts[1])
			s.size = {i32(w), i32(h)}
		}
	}
	if len(src) == 0 do return
	s.active = true
	for part in strings.split(src, ";", context.temp_allocator) {
		p := strings.trim_space(part)
		if len(p) == 0 do continue
		append(&s.steps, strings.clone(p))
	}
}

script_free :: proc(s: ^Script) {
	for x in s.steps do delete(x)
	delete(s.steps)
	delete(s.queue)
	for c in s.keep do delete(c)
	delete(s.keep)
	if s.pending_shot != "" do delete(s.pending_shot)
}

script_timeout :: proc(h: ^Host) -> i32 {
	s := &h.script
	t := now(h)
	if len(s.queue) > 0 do return clamp(i32((s.queue[0].at - t) * 1000), 0, 50)
	if t < s.wait_until do return clamp(i32((s.wait_until - t) * 1000) + 1, 0, 1000)
	if s.idle do return 20
	return 0
}

@(private)
push_at :: proc(h: ^Host, ev: sdl.Event, delay: f64) {
	s := &h.script
	base := now(h)
	if len(s.queue) > 0 do base = max(base, s.queue[len(s.queue) - 1].at)
	append(&s.queue, Pending{ev, base + delay})
}

@(private)
ev_move :: proc(h: ^Host, p: [2]f32) -> sdl.Event {
	e: sdl.Event
	e.type = .MOUSE_MOTION
	e.motion.windowID = sdl.GetWindowID(h.window)
	e.motion.x = p.x
	e.motion.y = p.y
	return e
}

@(private)
ev_button :: proc(h: ^Host, p: [2]f32, button: u8, down: bool) -> sdl.Event {
	e: sdl.Event
	e.type = down ? .MOUSE_BUTTON_DOWN : .MOUSE_BUTTON_UP
	e.button.windowID = sdl.GetWindowID(h.window)
	e.button.button = button
	e.button.down = down
	e.button.clicks = 1
	e.button.x = p.x
	e.button.y = p.y
	return e
}

@(private)
ev_key :: proc(h: ^Host, k: sdl.Keycode, m: sdl.Keymod, down: bool) -> sdl.Event {
	e: sdl.Event
	e.type = down ? .KEY_DOWN : .KEY_UP
	e.key.windowID = sdl.GetWindowID(h.window)
	e.key.key = k
	e.key.mod = m
	e.key.down = down
	return e
}

@(private)
ev_text :: proc(h: ^Host, t: string, editing: bool) -> sdl.Event {
	c := strings.clone_to_cstring(t)
	append(&h.script.keep, c)
	e: sdl.Event
	if editing {
		e.type = .TEXT_EDITING
		e.edit.windowID = sdl.GetWindowID(h.window)
		e.edit.text = c
		e.edit.start = i32(strings.rune_count(t))
		e.edit.length = 0
	} else {
		e.type = .TEXT_INPUT
		e.text.windowID = sdl.GetWindowID(h.window)
		e.text.text = c
	}
	return e
}

@(private)
find_label :: proc(nodes: []doui.A11y_Node, spec: string) -> (doui.A11y_Node, bool) {
	label := spec
	role_name := ""
	if i := strings.index_byte(spec, ':'); i > 0 {
		role_name = spec[:i]
		label = spec[i + 1:]
	}
	match :: proc(n: doui.A11y_Node, role_name: string) -> bool {
		return role_name == "" || doui.role_name(n.role) == role_name
	}
	for n in nodes do if n.label == label && match(n, role_name) && n.rect.w > 0 do return n, true
	for n in nodes do if strings.has_prefix(n.label, label) && match(n, role_name) && n.rect.w > 0 do return n, true
	return {}, false
}

@(private)
target :: proc(h: ^Host, spec: string) -> ([2]f32, bool) {
	if strings.has_prefix(spec, "@") {
		n, ok := find_label(h.out.a11y, spec[1:])
		if !ok {
			fmt.println("FAIL target", spec, "not found")
			h.script.fails += 1
			return {}, false
		}
		return {n.rect.x + n.rect.w / 2, n.rect.y + n.rect.h / 2}, true
	}
	parts := strings.split(spec, ",", context.temp_allocator)
	if len(parts) < 2 do return {}, false
	x, _ := strconv.parse_f32(strings.trim_space(parts[0]))
	y, _ := strconv.parse_f32(strings.trim_space(parts[1]))
	return {x, y}, true
}

@(private)
parse_key :: proc(spec: string) -> (sdl.Keycode, sdl.Keymod) {
	m: sdl.Keymod
	k: sdl.Keycode
	for p in strings.split(strings.to_lower(spec, context.temp_allocator), "+", context.temp_allocator) {
		switch p {
		case "cmd":
			m += {.LGUI}
		case "shift":
			m += {.LSHIFT}
		case "alt", "opt":
			m += {.LALT}
		case "ctrl":
			m += {.LCTRL}
		case "enter", "return":
			k = sdl.K_RETURN
		case "esc", "escape":
			k = sdl.K_ESCAPE
		case "tab":
			k = sdl.K_TAB
		case "backspace":
			k = sdl.K_BACKSPACE
		case "delete":
			k = sdl.K_DELETE
		case "space":
			k = sdl.K_SPACE
		case "left":
			k = sdl.K_LEFT
		case "right":
			k = sdl.K_RIGHT
		case "up":
			k = sdl.K_UP
		case "down":
			k = sdl.K_DOWN
		case "home":
			k = sdl.K_HOME
		case "end":
			k = sdl.K_END
		case "pageup":
			k = sdl.K_PAGEUP
		case "pagedown":
			k = sdl.K_PAGEDOWN
		case "f10":
			k = sdl.K_F10
		case "menu", "application":
			k = sdl.K_APPLICATION
		case:
			if len(p) == 1 do k = sdl.Keycode(p[0])
		}
	}
	return k, m
}

@(private)
snapshot :: proc(h: ^Host) {
	depth := make([]int, len(h.out.a11y), context.temp_allocator)
	for n, i in h.out.a11y {
		d := n.parent >= 0 ? depth[n.parent] + 1 : 0
		depth[i] = d
		for _ in 0 ..< d do fmt.print("  ")
		fmt.printf("%s", doui.role_name(n.role))
		if len(n.label) > 0 do fmt.printf(" %q", n.label)
		if len(n.value) > 0 do fmt.printf(" value=%q", n.value)
		for st in doui.A11y_State {
			if st != .Focusable && st in n.states do fmt.printf(" %s", doui.state_name(st))
		}
		fmt.printfln(" @%.0f,%.0f", n.rect.x + n.rect.w / 2, n.rect.y + n.rect.h / 2)
	}
}

@(private)
check :: proc(h: ^Host, want: string, negate: bool) {
	dump := doui.a11y_dump(h.out.a11y, context.temp_allocator)
	found := strings.contains(dump, want)
	if found != negate {
		fmt.printfln("ok   expect%s %s", negate ? "-not" : "", want)
		h.script.passes += 1
	} else {
		fmt.printfln("FAIL expect%s %s\n%s", negate ? "-not" : "", want, dump)
		h.script.fails += 1
	}
}

script_step :: proc(h: ^Host) {
	s := &h.script
	t := now(h)
	if len(s.queue) > 0 {
		if s.queue[0].at <= t {
			ev := s.queue[0].ev
			ordered_remove(&s.queue, 0)
			_ = sdl.PushEvent(&ev)
		}
		return
	}
	if t < s.wait_until do return
	if h.out.rerun do return
	if s.idle {
		if h.out.wake_at > 0 && t < s.idle_until do return
		s.idle = false
	}
	if s.at >= len(s.steps) {
		fmt.printfln("done: %d ok, %d failed, %d frames, %d paints", s.passes, s.fails, h.frames, h.paints)
		h.quit = true
		return
	}
	step := s.steps[s.at]
	s.at += 1
	cmd := step
	arg := ""
	if i := strings.index_byte(step, ':'); i >= 0 {
		cmd = step[:i]
		arg = step[i + 1:]
	}
	gap :: 0.03
	switch cmd {
	case "click", "dbl", "rclick", "hover", "move":
		p, ok := target(h, arg)
		if !ok do return
		push_at(h, ev_move(h, p), 0)
		if cmd == "hover" || cmd == "move" do return
		btn: u8 = cmd == "rclick" ? sdl.BUTTON_RIGHT : sdl.BUTTON_LEFT
		n := cmd == "dbl" ? 2 : 1
		for _ in 0 ..< n {
			push_at(h, ev_button(h, p, btn, true), gap)
			push_at(h, ev_button(h, p, btn, false), gap)
		}
		s.wait_until = 0
	case "drag":
		ends := strings.split(arg, ">", context.temp_allocator)
		if len(ends) != 2 do return
		a, ok1 := target(h, ends[0])
		b, ok2 := target(h, ends[1])
		if !ok1 || !ok2 do return
		push_at(h, ev_move(h, a), 0)
		push_at(h, ev_button(h, a, sdl.BUTTON_LEFT, true), gap)
		for k in 1 ..= 10 {
			f := f32(k) / 10
			push_at(h, ev_move(h, a + (b - a) * f), 0.02)
		}
		push_at(h, ev_button(h, b, sdl.BUTTON_LEFT, false), gap)
	case "wheel":
		parts := strings.split(arg, "|", context.temp_allocator)
		if len(parts) != 2 do return
		p, ok := target(h, parts[0])
		if !ok do return
		dy, _ := strconv.parse_f32(parts[1])
		push_at(h, ev_move(h, p), 0)
		e: sdl.Event
		e.type = .MOUSE_WHEEL
		e.wheel.windowID = sdl.GetWindowID(h.window)
		e.wheel.y = dy / 24
		e.wheel.mouse_x = p.x
		e.wheel.mouse_y = p.y
		push_at(h, e, gap)
	case "type":
		for r in arg {
			buf: [4]u8
			n := 0
			b, w := utf8_encode(r)
			buf = b
			n = w
			push_at(h, ev_text(h, string(buf[:n]), false), 0.01)
		}
	case "paste":
		push_at(h, ev_text(h, arg, false), 0.01)
	case "compose":
		push_at(h, ev_text(h, arg, true), 0.01)
	case "key":
		k, m := parse_key(arg)
		push_at(h, ev_key(h, k, m, true), 0.01)
		push_at(h, ev_key(h, k, m, false), 0.01)
	case "wait":
		ms, _ := strconv.parse_int(arg)
		s.wait_until = t + f64(ms) / 1000
	case "idle":
		s.idle = true
		s.idle_until = t + 3
	case "shot":
		if s.pending_shot != "" do delete(s.pending_shot)
		s.pending_shot = strings.clone(arg)
		h.painted = false
		wake_frame(h)
	case "snapshot":
		snapshot(h)
	case "expect":
		check(h, arg, false)
	case "expect-not":
		check(h, arg, true)
	case "focus":
		fmt.println("focus:", h.ui.focus)
		for n in h.out.a11y do if .Focused in n.states do fmt.printfln("focus: %s %q", doui.role_name(n.role), n.label)
	case "log":
		fmt.println("log:", arg)
	case "motion":
		v, _ := strconv.parse_f32(arg)
		h.ui.theme.motion = v
	case "theme":
		doui.set_theme(&h.ui, arg == "dark" ? doui.theme_dark() : doui.theme_light())
		wake_frame(h)
	case "size":
		parts := strings.split(arg, "x", context.temp_allocator)
		if len(parts) == 2 {
			w, _ := strconv.parse_int(parts[0])
			hh, _ := strconv.parse_int(parts[1])
			_ = sdl.SetWindowSize(h.window, i32(w), i32(hh))
			s.wait_until = t + 0.1
		}
	case "a11y":
		parts := strings.split(arg, "|", context.temp_allocator)
		if len(parts) < 2 do return
		n, ok := find_label(h.out.a11y, strings.trim_prefix(parts[1], "@"))
		if !ok {
			fmt.println("FAIL a11y target", parts[1])
			s.fails += 1
			return
		}
		action: doui.A11y_Action
		switch parts[0] {
		case "press":
			action = .Press
		case "focus":
			action = .Focus
		case "inc":
			action = .Increment
		case "dec":
			action = .Decrement
		case "set":
			action = .Set_Value
		}
		doui.input_a11y(&h.ui, n.id, action, len(parts) > 2 ? parts[2] : "")
		wake_frame(h)
	case "quit":
		s.at = len(s.steps)
	case:
		fmt.println("FAIL unknown step", step)
		s.fails += 1
	}
}

@(private)
utf8_encode :: proc(r: rune) -> ([4]u8, int) {
	buf: [4]u8
	c := u32(r)
	switch {
	case c < 0x80:
		buf[0] = u8(c)
		return buf, 1
	case c < 0x800:
		buf[0] = u8(0xC0 | (c >> 6))
		buf[1] = u8(0x80 | (c & 0x3F))
		return buf, 2
	case c < 0x10000:
		buf[0] = u8(0xE0 | (c >> 12))
		buf[1] = u8(0x80 | ((c >> 6) & 0x3F))
		buf[2] = u8(0x80 | (c & 0x3F))
		return buf, 3
	}
	buf[0] = u8(0xF0 | (c >> 18))
	buf[1] = u8(0x80 | ((c >> 12) & 0x3F))
	buf[2] = u8(0x80 | ((c >> 6) & 0x3F))
	buf[3] = u8(0x80 | (c & 0x3F))
	return buf, 4
}
