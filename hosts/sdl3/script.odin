package doui_sdl3

import doui "../../doui"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import sdl "vendor:sdl3"

@(private)
Pending :: struct {
	event: sdl.Event,
	at:    f64,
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

STEP_GAP :: 0.03
TYPE_GAP :: 0.01
DRAG_STEPS :: 10
DRAG_STEP_GAP :: 0.02
IDLE_SECONDS :: 3
RESIZE_SETTLE_SECONDS :: 0.1
SWEEP_HZ :: 120
SCROLLBAR_INSET :: 6

script_load :: proc(script: ^Script) {
	source := os.get_env("DOUI_DO", context.temp_allocator)

	size_spec := os.get_env("DOUI_SIZE", context.temp_allocator)
	if len(size_spec) > 0 {
		parts := strings.split(size_spec, "x", context.temp_allocator)
		if len(parts) == 2 {
			width, _ := strconv.parse_int(parts[0])
			height, _ := strconv.parse_int(parts[1])
			script.size = {i32(width), i32(height)}
		}
	}

	if len(source) == 0 {
		return
	}

	script.active = true
	for part in strings.split(source, ";", context.temp_allocator) {
		step := strings.trim_space(part)
		if len(step) == 0 {
			continue
		}
		append(&script.steps, strings.clone(step))
	}
}

script_free :: proc(script: ^Script) {
	for step in script.steps {
		delete(step)
	}
	delete(script.steps)
	delete(script.queue)

	for kept in script.keep {
		delete(kept)
	}
	delete(script.keep)

	if script.pending_shot != "" {
		delete(script.pending_shot)
	}
}

script_timeout :: proc(host: ^Host) -> i32 {
	script := &host.script
	current := now(host)

	if len(script.queue) > 0 {
		until_next := i32((script.queue[0].at - current) * 1000)
		return clamp(until_next, 0, 50)
	}
	if current < script.wait_until {
		until_wait := i32((script.wait_until - current) * 1000) + 1
		return clamp(until_wait, 0, 1000)
	}
	if script.idle {
		return 20
	}
	return 0
}

@(private)
push_at :: proc(host: ^Host, event: sdl.Event, delay: f64) {
	script := &host.script

	base := now(host)
	if len(script.queue) > 0 {
		last_pending := script.queue[len(script.queue) - 1]
		base = max(base, last_pending.at)
	}

	append(&script.queue, Pending{event, base + delay})
}

@(private)
ev_move :: proc(host: ^Host, pos: [2]f32) -> sdl.Event {
	event: sdl.Event
	event.type = .MOUSE_MOTION
	event.motion.windowID = sdl.GetWindowID(host.window)
	event.motion.x = pos.x
	event.motion.y = pos.y
	return event
}

@(private)
ev_button :: proc(host: ^Host, pos: [2]f32, button: u8, down: bool) -> sdl.Event {
	event: sdl.Event
	event.type = .MOUSE_BUTTON_UP
	if down {
		event.type = .MOUSE_BUTTON_DOWN
	}
	event.button.windowID = sdl.GetWindowID(host.window)
	event.button.button = button
	event.button.down = down
	event.button.clicks = 1
	event.button.x = pos.x
	event.button.y = pos.y
	return event
}

@(private)
ev_key :: proc(host: ^Host, keycode: sdl.Keycode, keymod: sdl.Keymod, down: bool) -> sdl.Event {
	event: sdl.Event
	event.type = .KEY_UP
	if down {
		event.type = .KEY_DOWN
	}
	event.key.windowID = sdl.GetWindowID(host.window)
	event.key.key = keycode
	event.key.mod = keymod
	event.key.down = down
	return event
}

@(private)
ev_text :: proc(host: ^Host, text: string, editing: bool) -> sdl.Event {
	ctext := strings.clone_to_cstring(text)
	append(&host.script.keep, ctext)

	event: sdl.Event
	if editing {
		event.type = .TEXT_EDITING
		event.edit.windowID = sdl.GetWindowID(host.window)
		event.edit.text = ctext
		event.edit.start = i32(strings.rune_count(text))
		event.edit.length = 0
	} else {
		event.type = .TEXT_INPUT
		event.text.windowID = sdl.GetWindowID(host.window)
		event.text.text = ctext
	}
	return event
}

@(private)
find_label :: proc(nodes: []doui.A11y_Node, spec: string) -> (doui.A11y_Node, bool) {
	label := spec
	role_name := ""
	if colon_idx := strings.index_byte(spec, ':'); colon_idx > 0 {
		role_name = spec[:colon_idx]
		label = spec[colon_idx + 1:]
	}

	role_matches :: proc(node: doui.A11y_Node, role_name: string) -> bool {
		return role_name == "" || doui.role_name(node.role) == role_name
	}

	for node in nodes {
		if node.label == label && role_matches(node, role_name) && node.rect.w > 0 {
			return node, true
		}
	}

	for node in nodes {
		if strings.has_prefix(node.label, label) && role_matches(node, role_name) && node.rect.w > 0 {
			return node, true
		}
	}

	return {}, false
}

@(private)
target :: proc(host: ^Host, spec: string) -> ([2]f32, bool) {
	if strings.has_prefix(spec, "@") {
		node, ok := find_label(host.out.a11y, spec[1:])
		if !ok {
			fmt.println("FAIL target", spec, "not found")
			host.script.fails += 1
			return {}, false
		}
		return {node.rect.x + node.rect.w / 2, node.rect.y + node.rect.h / 2}, true
	}

	parts := strings.split(spec, ",", context.temp_allocator)
	if len(parts) < 2 {
		return {}, false
	}

	x, _ := strconv.parse_f32(strings.trim_space(parts[0]))
	y, _ := strconv.parse_f32(strings.trim_space(parts[1]))
	return {x, y}, true
}

@(private)
parse_key :: proc(spec: string) -> (sdl.Keycode, sdl.Keymod) {
	keymod: sdl.Keymod
	keycode: sdl.Keycode

	lower_spec := strings.to_lower(spec, context.temp_allocator)
	for part in strings.split(lower_spec, "+", context.temp_allocator) {
		switch part {
		case "cmd":
			keymod += {.LGUI}
		case "shift":
			keymod += {.LSHIFT}
		case "alt", "opt":
			keymod += {.LALT}
		case "ctrl":
			keymod += {.LCTRL}
		case "enter", "return":
			keycode = sdl.K_RETURN
		case "esc", "escape":
			keycode = sdl.K_ESCAPE
		case "tab":
			keycode = sdl.K_TAB
		case "backspace":
			keycode = sdl.K_BACKSPACE
		case "delete":
			keycode = sdl.K_DELETE
		case "space":
			keycode = sdl.K_SPACE
		case "left":
			keycode = sdl.K_LEFT
		case "right":
			keycode = sdl.K_RIGHT
		case "up":
			keycode = sdl.K_UP
		case "down":
			keycode = sdl.K_DOWN
		case "home":
			keycode = sdl.K_HOME
		case "end":
			keycode = sdl.K_END
		case "pageup":
			keycode = sdl.K_PAGEUP
		case "pagedown":
			keycode = sdl.K_PAGEDOWN
		case "f10":
			keycode = sdl.K_F10
		case "menu", "application":
			keycode = sdl.K_APPLICATION
		case:
			if len(part) == 1 {
				keycode = sdl.Keycode(part[0])
			}
		}
	}
	return keycode, keymod
}

@(private)
snapshot :: proc(host: ^Host) {
	depths := make([]int, len(host.out.a11y), context.temp_allocator)
	for node, node_idx in host.out.a11y {
		depth := 0
		if node.parent >= 0 {
			depth = depths[node.parent] + 1
		}
		depths[node_idx] = depth

		for _ in 0 ..< depth {
			fmt.print("  ")
		}
		fmt.printf("%s", doui.role_name(node.role))
		if len(node.label) > 0 {
			fmt.printf(" %q", node.label)
		}
		if len(node.value) > 0 {
			fmt.printf(" value=%q", node.value)
		}
		for state in doui.A11y_State {
			if state != .Focusable && state in node.states {
				fmt.printf(" %s", doui.state_name(state))
			}
		}
		fmt.printfln(" @%.0f,%.0f", node.rect.x + node.rect.w / 2, node.rect.y + node.rect.h / 2)
	}
}

@(private)
check :: proc(host: ^Host, want: string, negate: bool) {
	dump := doui.a11y_dump(host.out.a11y, context.temp_allocator)
	found := strings.contains(dump, want)

	suffix := ""
	if negate {
		suffix = "-not"
	}

	if found != negate {
		fmt.printfln("ok   expect%s %s", suffix, want)
		host.script.passes += 1
	} else {
		fmt.printfln("FAIL expect%s %s\n%s", suffix, want, dump)
		host.script.fails += 1
	}
}

script_step :: proc(host: ^Host) {
	script := &host.script
	current := now(host)

	if len(script.queue) > 0 {
		if script.queue[0].at <= current {
			event := script.queue[0].event
			ordered_remove(&script.queue, 0)
			_ = sdl.PushEvent(&event)
		}
		return
	}

	if current < script.wait_until {
		return
	}
	if host.out.rerun {
		return
	}

	if script.idle {
		if host.out.wake_at > 0 && current < script.idle_until {
			return
		}
		script.idle = false
	}

	if script.at >= len(script.steps) {
		fmt.printfln(
			"done: %d ok, %d failed, %d frames, %d paints",
			script.passes,
			script.fails,
			host.frames,
			host.paints,
		)
		host.quit = true
		return
	}

	step := script.steps[script.at]
	script.at += 1

	command := step
	arg := ""
	if colon_idx := strings.index_byte(step, ':'); colon_idx >= 0 {
		command = step[:colon_idx]
		arg = step[colon_idx + 1:]
	}

	switch command {
	case "click", "dbl", "rclick", "hover", "move":
		pos, ok := target(host, arg)
		if !ok {
			return
		}

		push_at(host, ev_move(host, pos), 0)
		if command == "hover" || command == "move" {
			return
		}

		button: u8 = sdl.BUTTON_LEFT
		if command == "rclick" {
			button = sdl.BUTTON_RIGHT
		}

		click_count := 1
		if command == "dbl" {
			click_count = 2
		}

		for _ in 0 ..< click_count {
			push_at(host, ev_button(host, pos, button, true), STEP_GAP)
			push_at(host, ev_button(host, pos, button, false), STEP_GAP)
		}
		script.wait_until = 0

	case "drag":
		ends := strings.split(arg, ">", context.temp_allocator)
		if len(ends) != 2 {
			return
		}

		from, from_ok := target(host, ends[0])
		to, to_ok := target(host, ends[1])
		if !from_ok || !to_ok {
			return
		}

		push_at(host, ev_move(host, from), 0)
		push_at(host, ev_button(host, from, sdl.BUTTON_LEFT, true), STEP_GAP)
		for step_idx in 1 ..= DRAG_STEPS {
			progress := f32(step_idx) / DRAG_STEPS
			push_at(host, ev_move(host, from + (to - from) * progress), DRAG_STEP_GAP)
		}
		push_at(host, ev_button(host, to, sdl.BUTTON_LEFT, false), STEP_GAP)

	case "sweep":
		push_sweep(host, arg)

	case "wheel":
		parts := strings.split(arg, "|", context.temp_allocator)
		if len(parts) != 2 {
			return
		}

		pos, ok := target(host, parts[0])
		if !ok {
			return
		}

		delta_y, _ := strconv.parse_f32(parts[1])
		push_at(host, ev_move(host, pos), 0)

		event: sdl.Event
		event.type = .MOUSE_WHEEL
		event.wheel.windowID = sdl.GetWindowID(host.window)
		event.wheel.y = delta_y / WHEEL_STEP
		event.wheel.mouse_x = pos.x
		event.wheel.mouse_y = pos.y
		push_at(host, event, STEP_GAP)

	case "type":
		for r in arg {
			encoded, byte_count := utf8_encode(r)
			push_at(host, ev_text(host, string(encoded[:byte_count]), false), TYPE_GAP)
		}

	case "paste":
		push_at(host, ev_text(host, arg, false), TYPE_GAP)

	case "compose":
		push_at(host, ev_text(host, arg, true), TYPE_GAP)

	case "key":
		keycode, keymod := parse_key(arg)
		push_at(host, ev_key(host, keycode, keymod, true), TYPE_GAP)
		push_at(host, ev_key(host, keycode, keymod, false), TYPE_GAP)

	case "wait":
		ms, _ := strconv.parse_int(arg)
		script.wait_until = current + f64(ms) / 1000

	case "idle":
		script.idle = true
		script.idle_until = current + IDLE_SECONDS

	case "shot":
		if script.pending_shot != "" {
			delete(script.pending_shot)
		}
		script.pending_shot = strings.clone(arg)
		host.painted = false
		wake_frame(host)

	case "snapshot":
		snapshot(host)

	case "expect":
		check(host, arg, false)

	case "expect-not":
		check(host, arg, true)

	case "focus":
		fmt.println("focus:", host.ui.focus)
		for node in host.out.a11y {
			if .Focused in node.states {
				fmt.printfln("focus: %s %q", doui.role_name(node.role), node.label)
			}
		}

	case "log":
		fmt.println("log:", arg)

	case "motion":
		motion, _ := strconv.parse_f32(arg)
		host.ui.theme.motion = motion

	case "theme":
		theme := doui.theme_light()
		if arg == "dark" {
			theme = doui.theme_dark()
		}
		doui.set_theme(&host.ui, theme)
		wake_frame(host)

	case "size":
		parts := strings.split(arg, "x", context.temp_allocator)
		if len(parts) == 2 {
			width, _ := strconv.parse_int(parts[0])
			height, _ := strconv.parse_int(parts[1])
			_ = sdl.SetWindowSize(host.window, i32(width), i32(height))
			script.wait_until = current + RESIZE_SETTLE_SECONDS
		}

	case "a11y":
		parts := strings.split(arg, "|", context.temp_allocator)
		if len(parts) < 2 {
			return
		}

		node, ok := find_label(host.out.a11y, strings.trim_prefix(parts[1], "@"))
		if !ok {
			fmt.println("FAIL a11y target", parts[1])
			script.fails += 1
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

		value := ""
		if len(parts) > 2 {
			value = parts[2]
		}
		doui.input_a11y(&host.ui, node.id, action, value)
		wake_frame(host)

	case "quit":
		script.at = len(script.steps)

	case:
		fmt.println("FAIL unknown step", step)
		script.fails += 1
	}
}

@(private)
utf8_encode :: proc(r: rune) -> ([4]u8, int) {
	encoded: [4]u8
	code := u32(r)
	switch {
	case code < 0x80:
		encoded[0] = u8(code)
		return encoded, 1
	case code < 0x800:
		encoded[0] = u8(0xC0 | (code >> 6))
		encoded[1] = u8(0x80 | (code & 0x3F))
		return encoded, 2
	case code < 0x10000:
		encoded[0] = u8(0xE0 | (code >> 12))
		encoded[1] = u8(0x80 | ((code >> 6) & 0x3F))
		encoded[2] = u8(0x80 | (code & 0x3F))
		return encoded, 3
	}
	encoded[0] = u8(0xF0 | (code >> 18))
	encoded[1] = u8(0x80 | ((code >> 12) & 0x3F))
	encoded[2] = u8(0x80 | ((code >> 6) & 0x3F))
	encoded[3] = u8(0x80 | (code & 0x3F))
	return encoded, 4
}

@(private)
push_sweep :: proc(host: ^Host, arg: string) {
	parts := strings.split(arg, "|", context.temp_allocator)
	if len(parts) != 3 {
		fmt.println("FAIL sweep wants @label|seconds|period")
		host.script.fails += 1
		return
	}

	label := strings.trim_prefix(parts[0], "@")
	area, found := find_label(host.out.a11y, label)
	if !found {
		fmt.println("FAIL sweep target", parts[0], "not found")
		host.script.fails += 1
		return
	}

	seconds, _ := strconv.parse_f32(parts[1])
	period, _ := strconv.parse_f32(parts[2])

	track_x := area.rect.x + area.rect.w - SCROLLBAR_INSET
	track_top := area.rect.y + 12
	track_bottom := area.rect.y + area.rect.h - 12
	track_span := track_bottom - track_top

	start := [2]f32{track_x, track_top}
	push_at(host, ev_move(host, start), 0)
	push_at(host, ev_button(host, start, sdl.BUTTON_LEFT, true), STEP_GAP)

	move_count := int(seconds * SWEEP_HZ)
	pos := start
	for move_idx in 1 ..= move_count {
		elapsed := f32(move_idx) / SWEEP_HZ
		cycles := elapsed / period
		phase := cycles - f32(int(cycles))
		triangle := phase * 2
		if phase > 0.5 {
			triangle = 2 - phase * 2
		}
		pos = {track_x, track_top + track_span * triangle}
		push_at(host, ev_move(host, pos), 1.0 / SWEEP_HZ)
	}

	push_at(host, ev_button(host, pos, sdl.BUTTON_LEFT, false), STEP_GAP)
}
