package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Rt_App :: struct {
	text:       [dynamic]u8,
	input:      dui.Text_Input,
	editing:    bool,
	region:     dui.Region,
	edits:      [dynamic]dui.Text_Edit,
	field:      strings.Builder,
	spaces:     int,
	enters:     int,
	closes:     int,
	settings:   int,
	select_all: int,
	dropped:    [dynamic]string,
	drop_at:    dui.Vec2,
	cover:      dui.Rect,
}

rt_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rt_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.field(ui, &state.field, {label = "Name", width = dui.fixed(200)})
		state.region = dui.region(
			ui,
			{width = dui.fixed(300), height = dui.fixed(200), focusable = true, label = "Canvas"},
		)
		r := state.region

		if r.focused && dui.key_pressed(ui, .Space) do state.spaces += 1
		if r.focused && dui.key_pressed(ui, .Enter) do state.enters += 1
		if state.editing && r.focused && dui.key_pressed(ui, .Backspace) {
			input := &state.input
			lo := min(input.selection[0], input.selection[1])
			hi := max(input.selection[0], input.selection[1])
			if lo == hi && lo > 0 do lo -= 1
			dui.text_edit_apply(&state.text, input, {range = {lo, hi}})
		}

		if state.editing {
			state.input.text = string(state.text[:])
			state.input.caret = {40, 20, 1, 16}
			for edit in dui.region_text_input(ui, r, state.input) {
				append(
					&state.edits,
					dui.Text_Edit{edit.kind, edit.range, strings.clone(edit.text), edit.selected},
				)
				dui.text_edit_apply(&state.text, &state.input, edit)
			}
		}

		paths, at := dui.region_dropped_files(ui, r)
		for path in paths do append(&state.dropped, strings.clone(path))
		if len(paths) > 0 do state.drop_at = at

		cover := dui.leaf(
			ui,
			{
				width = dui.fixed(50),
				height = dui.fixed(50),
				clickable = true,
				position = .Absolute,
				offset = {200, 150},
			},
		)
		state.cover = cover.rect
	}

	if dui.shortcut(ui, {.Cmd}, .W) do state.closes += 1
	if dui.app_command(ui, .Settings) do state.settings += 1
	if dui.shortcut(ui, {.Cmd}, .A) do state.select_all += 1
}

rt_setup :: proc(harness: ^dt.Harness, state: ^Rt_App) {
	state.field = strings.builder_make()
	dt.start(harness, rt_app, state)
	dt.frame(harness)
}

rt_teardown :: proc(harness: ^dt.Harness, state: ^Rt_App) {
	dt.stop(harness)
	delete(state.text)
	for edit in state.edits do delete(edit.text)
	delete(state.edits)
	for path in state.dropped do delete(path)
	delete(state.dropped)
	strings.builder_destroy(&state.field)
}

rt_text :: proc(state: ^Rt_App) -> string {
	return string(state.text[:])
}

rt_focus_region :: proc(harness: ^dt.Harness, state: ^Rt_App) {
	dt.click(harness, {state.region.rect.x + 100, state.region.rect.y + 100})
}

@(test)
focused_region_gets_space_and_enter :: proc(t: ^testing.T) {
	state: Rt_App
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	rt_focus_region(&harness, &state)
	testing.expect(t, state.region.focused)
	dt.key(&harness, .Space)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.spaces, 1)
	testing.expect_value(t, state.enters, 1)
}

@(test)
region_text_input_types_and_composes :: proc(t: ^testing.T) {
	state := Rt_App {
		editing = true,
	}
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	dt.frame(&harness)
	testing.expect(t, !harness.out.ime.active, "no IME before the region has focus")

	rt_focus_region(&harness, &state)
	testing.expect(t, harness.out.ime.active)
	region := state.region.rect
	testing.expect_value(t, harness.out.ime.rect, dui.Rect{region.x + 40, region.y + 20, 1, 16})

	dt.type(&harness, "ab")
	testing.expect_value(t, rt_text(&state), "ab")
	testing.expect_value(t, state.input.selection, [2]int{2, 2})

	dt.compose(&harness, "k", 1)
	testing.expect_value(t, rt_text(&state), "abk")
	testing.expect_value(t, state.input.marked, [2]int{2, 3})

	dt.compose(&harness, "か", len("か"))
	testing.expect_value(t, rt_text(&state), "abか")
	last := state.edits[len(state.edits) - 1]
	testing.expect_value(t, last.kind, dui.Text_Edit_Kind.Mark)
	testing.expect_value(t, last.range, [2]int{2, 3})

	dt.tick(&harness)
	dui.input_compose(&harness.ui, "", 0)
	dui.input_text(&harness.ui, "火")
	dt.frame(&harness)
	testing.expect_value(t, rt_text(&state), "ab火")
	testing.expect_value(t, state.input.marked, [2]int{})
	testing.expect_value(t, state.input.selection, [2]int{5, 5})
	testing.expect(t, !dui.composing(&harness.ui))
}

@(test)
region_marked_text_replaces_selection_and_keeps_ime_selection :: proc(t: ^testing.T) {
	state := Rt_App {
		editing = true,
	}
	append(&state.text, "hello")
	state.input.selection = {1, 4}
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	rt_focus_region(&harness, &state)
	dt.tick(&harness)
	dui.input_compose(&harness.ui, "日本語", len("日"), len("本"))
	dt.frame(&harness)
	testing.expect_value(t, rt_text(&state), "h日本語o")
	testing.expect_value(t, state.input.marked, [2]int{1, 10})
	testing.expect_value(t, state.input.selection, [2]int{4, 7})
	testing.expect(t, dui.composing(&harness.ui), "composing while the IME holds marked text")

	dt.key(&harness, .A, {.Cmd})
	testing.expect_value(t, state.select_all, 0)
	dt.key(&harness, .W, {.Cmd})
	testing.expect_value(t, state.closes, 0)

	dt.tick(&harness)
	dui.input_compose(&harness.ui, "", 0)
	dt.frame(&harness)
	testing.expect_value(t, rt_text(&state), "ho")
	testing.expect_value(t, state.input.selection, [2]int{1, 1})
}

@(test)
region_unmarks_when_focus_leaves :: proc(t: ^testing.T) {
	state := Rt_App {
		editing = true,
	}
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	rt_focus_region(&harness, &state)
	dt.compose(&harness, "にほ", len("にほ"))
	dt.click_on(&harness, .Text_Field, "Name")
	testing.expect_value(t, rt_text(&state), "にほ")
	testing.expect_value(t, state.input.marked, [2]int{})
	last := state.edits[len(state.edits) - 1]
	testing.expect_value(t, last.kind, dui.Text_Edit_Kind.Unmark)

	dt.type(&harness, "x")
	testing.expect_value(t, rt_text(&state), "にほ")
	testing.expect_value(t, strings.to_string(state.field), "x")
}

@(test)
region_keys_and_text_keep_their_order :: proc(t: ^testing.T) {
	state := Rt_App {
		editing = true,
	}
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	rt_focus_region(&harness, &state)
	dt.tick(&harness)
	dui.input_text(&harness.ui, "ab")
	dui.input_key(&harness.ui, .Backspace, {})
	dui.input_text(&harness.ui, "c")
	dt.frame(&harness)
	testing.expect_value(t, rt_text(&state), "ac")
}

@(test)
region_text_input_leaves_app_shortcuts :: proc(t: ^testing.T) {
	state := Rt_App {
		editing = true,
	}
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	rt_focus_region(&harness, &state)
	dt.key(&harness, .A, {.Cmd})
	testing.expect_value(t, state.select_all, 0)
	dt.key(&harness, .W, {.Cmd})
	dt.key(&harness, .Comma, {.Cmd})
	testing.expect_value(t, state.closes, 1)
	testing.expect_value(t, state.settings, 1)
}

@(test)
shortcuts_fire_while_a_field_has_focus :: proc(t: ^testing.T) {
	state: Rt_App
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "ada")
	dt.key(&harness, .W, {.Cmd})
	dt.key(&harness, .Comma, {.Cmd})
	dt.key(&harness, .A, {.Cmd})
	testing.expect_value(t, state.closes, 1)
	testing.expect_value(t, state.settings, 1)
	testing.expect_value(t, state.select_all, 0)

	dt.compose(&harness, "に", len("に"))
	dt.key(&harness, .W, {.Cmd})
	testing.expect_value(t, state.closes, 1)
}

@(test)
region_gets_files_dropped_on_it :: proc(t: ^testing.T) {
	state: Rt_App
	harness: dt.Harness
	rt_setup(&harness, &state)
	defer rt_teardown(&harness, &state)

	region := state.region.rect
	dt.tick(&harness)
	dui.input_drop_files(&harness.ui, {"/tmp/a.png", "/tmp/b.png"}, {region.x + 30, region.y + 40})
	dt.frame(&harness)
	testing.expect_value(t, len(state.dropped), 2)
	testing.expect_value(t, state.drop_at, dui.Vec2{30, 40})

	dt.tick(&harness)
	cover := state.cover
	testing.expect(
		t,
		cover.x > region.x && cover.y > region.y && cover.y + cover.h < region.y + region.h,
	)
	dui.input_drop_files(&harness.ui, {"/tmp/c.png"}, {cover.x + 10, cover.y + 10})
	dt.frame(&harness)
	testing.expect_value(t, len(state.dropped), 2)
}
