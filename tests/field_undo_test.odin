package dui_tests

import dt "../dui/testing"
import "core:mem"
import "core:strings"
import "core:testing"

@(private)
pause :: proc(harness: ^dt.Harness) {
	harness.time += 2
}

@(test)
undo_steps_restore_each_state :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.type(&harness, "hello world")
	pause(&harness)
	for _ in 0 ..< 5 do dt.key(&harness, .Left)
	dt.type(&harness, "big ")
	testing.expect_value(t, strings.to_string(state.area), "hello big world")
	pause(&harness)
	for _ in 0 ..< 6 do dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.area), "hellworld")
	pause(&harness)
	for _ in 0 ..< 2 do dt.key(&harness, .Delete)
	testing.expect_value(t, strings.to_string(state.area), "hellrld")
	pause(&harness)
	dt.type(&harness, "X")
	testing.expect_value(t, strings.to_string(state.area), "hellXrld")

	states := []string{"hellXrld", "hellrld", "hellworld", "hello big world", "hello world", ""}
	for i in 1 ..< len(states) {
		dt.key(&harness, .Z, {.Cmd})
		testing.expect_value(t, strings.to_string(state.area), states[i])
	}

	#reverse for want in states[:len(states) - 1] {
		dt.key(&harness, .Z, {.Cmd, .Shift})
		testing.expect_value(t, strings.to_string(state.area), want)
	}
}

@(test)
undo_after_app_change_keeps_app_text :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "abc")
	strings.builder_reset(&state.line)
	strings.write_string(&state.line, "xyz")
	dt.frame(&harness)

	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.line), "xyz")

	dt.type(&harness, "1")
	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.line), "xyz")
}

// Each step keeps what it changed, not a copy of the whole text.
@(test)
undo_memory_follows_edits_not_text :: proc(t: ^testing.T) {
	track: mem.Tracking_Allocator
	mem.tracking_allocator_init(&track, context.allocator)
	defer mem.tracking_allocator_destroy(&track)
	context.allocator = mem.tracking_allocator(&track)

	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	for _ in 0 ..< 2000 do strings.write_string(&state.area, "a line of a long note\n")
	dt.click_on(&harness, .Text_Area, "Area")
	before := track.current_memory_allocated
	for _ in 0 ..< 50 {
		pause(&harness)
		dt.type(&harness, "x")
	}

	grown := track.current_memory_allocated - before
	testing.expectf(t, grown < 100_000, "50 steps on a 44 KB text took %d bytes", grown)
}

@(test)
undo_history_drops_oldest_past_byte_cap :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	paste := strings.repeat("forty bytes of pasted text, then a line\n", 15_000)
	defer delete(paste)
	dt.set_clipboard(&harness, paste)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.key(&harness, .V, {.Cmd})
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, len(state.area.buf), 2 * len(paste))

	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, len(state.area.buf), len(paste))
	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, len(state.area.buf), len(paste))
}
