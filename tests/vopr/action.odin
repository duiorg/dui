package vopr

import dui "../../dui"
import "core:fmt"
import "core:reflect"
import "core:strconv"
import "core:strings"

Action_Kind :: enum {
	// Lets ms of the fake clock pass, running the frames dui asked to be woken for.
	Wait,
	Move,
	Press,
	Release,
	Click,
	Key,
	Key_Down,
	Key_Up,
	Type,
	Compose,
	Wheel,
	Resize,
	// The window loses focus.
	Blur,
	Activate,
	// The system takes the pointer away mid-press.
	Cancel,
	A11y_Press,
	// Assistive technology sets the target's value to `value`.
	A11y_Set,
	// Something outside the UI, which the case defines: late data, an answer, an app change.
	App,
}

// One step of a scenario, as plain data: what a run prints, saves and replays. Numbers are whole
// so the text form loses nothing.
Action :: struct {
	kind:  Action_Kind,
	// The target: the nth node on screen with this role and label. None is the window itself.
	role:  dui.Role,
	label: string,
	nth:   int,
	// Where: percent of the target, or pixels in the window without one.
	at:    [2]int,
	key:   dui.Key,
	mods:  dui.Mods,
	text:  string,
	// Pixels to scroll by, or the window's new size.
	by:    [2]int,
	ms:    int,
	value: int,
	// The events come in one burst, with no frame in between.
	burst: bool,
	// In a saved scenario: the control is known not to be on screen, as when only the bug left it
	// there. The step still counts, and a click still waits.
	gone:  bool,
	// Which step it was, from 1, in the run that recorded it, which decides the checks after it,
	// so that taking out steps before it leaves them as they were; 0 goes by where it is now.
	step:  int,
}

action_write :: proc(out: ^strings.Builder, action: Action) {
	strings.write_string(out, reflect.enum_string(action.kind))
	if action.role != .None {
		fmt.sbprintf(out, " role=%v label=%q", action.role, action.label)
		if action.nth != 0 do fmt.sbprintf(out, " nth=%d", action.nth)
	}
	if action.at != {} do fmt.sbprintf(out, " at=%d,%d", action.at.x, action.at.y)
	if action.key != .None do fmt.sbprintf(out, " key=%v", action.key)
	if action.mods != {} {
		strings.write_string(out, " mods=")
		written := 0
		for mod in action.mods {
			if written > 0 do strings.write_byte(out, '+')
			strings.write_string(out, reflect.enum_string(mod))
			written += 1
		}
	}
	if action.text != "" do fmt.sbprintf(out, " text=%q", action.text)
	if action.by != {} do fmt.sbprintf(out, " by=%d,%d", action.by.x, action.by.y)
	if action.ms != 0 do fmt.sbprintf(out, " ms=%d", action.ms)
	if action.value != 0 do fmt.sbprintf(out, " value=%d", action.value)
	if action.burst do strings.write_string(out, " burst=1")
	if action.gone do strings.write_string(out, " gone=1")
	if action.step != 0 do fmt.sbprintf(out, " step=%d", action.step)
}

action_string :: proc(action: Action) -> string {
	out := strings.builder_make(context.temp_allocator)
	action_write(&out, action)
	return strings.to_string(out)
}

action_parse :: proc(line: string, allocator := context.allocator) -> (Action, bool) {
	action: Action
	rest := strings.trim_space(line)
	kind_text := word_next(&rest)
	kind, kind_ok := reflect.enum_from_name(Action_Kind, kind_text)
	if !kind_ok do return {}, false

	action.kind = kind
	for len(rest) > 0 {
		equals := strings.index_byte(rest, '=')
		if equals < 0 do return {}, false

		name := rest[:equals]
		rest = rest[equals + 1:]
		value: string
		if strings.has_prefix(rest, "\"") {
			end := quoted_end(rest)
			if end < 0 do return {}, false

			unquoted, _, unquote_err := strconv.unquote_string(rest[:end], allocator)
			if unquote_err != nil do return {}, false

			value = unquoted
			rest = strings.trim_left_space(rest[end:])
		} else {
			value = word_next(&rest)
		}

		ok := true
		switch name {
		case "role":
			action.role, ok = reflect.enum_from_name(dui.Role, value)
		case "label":
			action.label = value
		case "nth":
			action.nth, ok = strconv.parse_int(value)
		case "at":
			action.at, ok = pair_parse(value)
		case "key":
			action.key, ok = reflect.enum_from_name(dui.Key, value)
		case "mods":
			for mod_text in strings.split_iterator(&value, "+") {
				mod, mod_ok := reflect.enum_from_name(dui.Mod, mod_text)
				if !mod_ok do return {}, false

				action.mods += {mod}
			}
		case "text":
			action.text = value
		case "by":
			action.by, ok = pair_parse(value)
		case "ms":
			action.ms, ok = strconv.parse_int(value)
		case "value":
			action.value, ok = strconv.parse_int(value)
		case "burst":
			action.burst = value == "1"
		case "gone":
			action.gone = value == "1"
		case "step":
			action.step, ok = strconv.parse_int(value)
		case:
			ok = false
		}
		if !ok do return {}, false
	}
	return action, true
}

@(private = "file")
word_next :: proc(rest: ^string) -> string {
	end := strings.index_byte(rest^, ' ')
	if end < 0 do end = len(rest)

	word := rest[:end]
	rest^ = strings.trim_left_space(rest[end:])
	return word
}

@(private = "file")
quoted_end :: proc(text: string) -> int {
	for i := 1; i < len(text); i += 1 {
		if text[i] == '\\' {
			i += 1
		} else if text[i] == '"' {
			return i + 1
		}
	}
	return -1
}

pair_parse :: proc(text: string) -> ([2]int, bool) {
	comma := strings.index_byte(text, ',')
	if comma < 0 do return {}, false

	first, first_ok := strconv.parse_int(text[:comma])
	second, second_ok := strconv.parse_int(text[comma + 1:])
	return {first, second}, first_ok && second_ok
}
