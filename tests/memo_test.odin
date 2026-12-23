package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:testing"

Memo_App :: struct {
	version:    u64,
	top_gap:    f32,
	panel_w:    f32,
	builds:     int,
	clicks:     int,
	show_panel: bool,
}

memo_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Memo_App)(data)
	if dui.column(ui, {padding = dui.all(12), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if state.top_gap > 0 {
			dui.gap(ui, state.top_gap)
		}
		if state.show_panel {
			box := dui.Box {
				dir     = .Column,
				gap     = 4,
				padding = dui.all(8),
				fill    = {240, 244, 250, 255},
				width   = dui.fixed(state.panel_w) if state.panel_w > 0 else dui.fit(),
			}
			if dui.memo(ui, state.version, box) {
				state.builds += 1
				dui.text(ui, fmt.tprintf("Version %d", state.version))
				if dui.button(ui, "Action").clicked {
					state.clicks += 1
				}
			}
		}
	}
}

@(test)
memo_skips_unchanged_body_and_replays :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	first_builds := state.builds
	first_cmds := len(harness.out.commands)
	first_a11y := len(harness.out.a11y)
	testing.expect(t, first_builds >= 1, "initial frame builds memo body")
	testing.expect(t, first_cmds > 0, "initial frame emits commands")

	// Subsequent unchanged frames must hit the memo cache and replay identical output.
	for _ in 0 ..< 5 {
		dt.frame(&harness)
	}
	testing.expect_value(t, state.builds, first_builds)
	testing.expect_value(t, len(harness.out.commands), first_cmds)
	testing.expect_value(t, len(harness.out.a11y), first_a11y)
	found_btn := dt.find(&harness, .Button, "Action")
	testing.expect(t, found_btn.id != 0, "a11y button preserved across memo hit")

	// Changing the version hash invalidates and rebuilds once.
	state.version = 2
	dt.frame(&harness)
	testing.expect_value(t, state.builds, first_builds + 1)
	dt.frame(&harness)
	testing.expect_value(t, state.builds, first_builds + 1)
}

@(test)
memo_button_click_works_and_recovers :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	before := state.builds

	dt.click_on(&harness, .Button, "Action")
	testing.expect_value(t, state.clicks, 1)
	testing.expect(t, state.builds > before, "pointer interaction inside memo rebuilds live")

	// Move pointer away and blur so memo resumes hitting.
	dt.click(&harness, {700, 500})
	dt.frame(&harness)
	settled := state.builds
	dt.frame(&harness)
	dt.frame(&harness)
	testing.expect_value(t, state.builds, settled)
}

@(test)
memo_shifts_without_rebuilding :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	btn_before := dt.find(&harness, .Button, "Action")
	y_before := btn_before.rect.y
	builds_before := state.builds

	// Insert a 40px gap above the memoized block: it should shift by +48px (40 + 8 gap) with 0 rebuilds.
	state.top_gap = 40
	dt.frame(&harness)
	testing.expect_value(t, state.builds, builds_before)

	btn_after := dt.find(&harness, .Button, "Action")
	testing.expect(t, btn_after.rect.y > y_before + 35, "memo replay shifts rects")
}

@(test)
memo_resizes_in_same_frame :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		panel_w    = 200,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	builds_before := state.builds

	state.panel_w = 320
	dt.frame(&harness)
	testing.expect(t, state.builds > builds_before, "width change rebuilds memo")
	found_wide := false
	for cmd in harness.out.commands {
		if cmd.kind == .Rect && cmd.rect.w == 320 {
			found_wide = true
			break
		}
	}
	testing.expect(t, found_wide, "resized memo painted at new width in same frame")
}

@(test)
memo_tab_focuses_inside :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	dt.key(&harness, .Tab)

	btn := dt.find(&harness, .Button, "Action")
	testing.expect_value(t, harness.ui.focus, btn.id)
}

@(test)
memo_gc_evicts_unused_entries :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	testing.expect_value(t, len(harness.ui.memos), 1)

	state.show_panel = false
	for _ in 0 ..< dui.MEMO_MAX_AGE + 2 {
		dt.frame(&harness)
	}
	testing.expect_value(t, len(harness.ui.memos), 0)
}

@(test)
memo_drops_hover_when_pointer_leaves :: proc(t: ^testing.T) {
	state := Memo_App {
		version    = 1,
		show_panel = true,
	}
	harness: dt.Harness
	dt.start(&harness, memo_app, &state)
	defer dt.stop(&harness)

	dt.move(&harness, {700, 500})
	resting := harness.ui.last_hash
	button := dt.find(&harness, .Button, "Action")
	dt.move(&harness, dt.center(button))
	testing.expect(t, harness.ui.last_hash != resting, "button shows hover")
	dt.move(&harness, {700, 500})
	testing.expect_value(t, harness.ui.last_hash, resting)
}

@(test)
memo_keeps_option_positions :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		if dui.memo(ui, 1) {
			(^int)(data)^ += 1
			dui.leaf(ui, {role = .Option, label = "First"})
			dui.leaf(ui, {role = .Option, label = "Second"})
		}
	}
	builds: int
	harness: dt.Harness
	dt.start(&harness, app, &builds)
	defer dt.stop(&harness)
	before := builds
	dt.frame(&harness)
	testing.expect_value(t, builds, before)
	option := dt.find(&harness, .Option, "Second")
	testing.expect_value(t, option.pos, 2)
	testing.expect_value(t, option.size, 2)
}

Memo_Pixel_App :: struct {
	gap: f32,
}

memo_pixel_row :: proc(ui: ^dui.UI, i: int) {
	box := dui.Box {
		key    = u64(i + 1),
		dir    = .Row,
		width  = dui.grow(),
		height = dui.fixed(40),
		align  = .Center,
	}
	if dui.memo(ui, 1, box) do dui.text(ui, fmt.tprintf("Row %d", i), {size = 13})
}

memo_pixel_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Memo_Pixel_App)(data)
	if dui.column(ui, {width = dui.grow()}) {
		dui.gap(ui, state.gap)
		memo_pixel_row(ui, 100)
	}
	box := dui.Box {
		width  = dui.grow(),
		height = dui.fixed(300),
		role   = .Scroll_Area,
		label  = "List",
	}
	if dui.scroll(ui, box) {
		for i in 0 ..< 40 do memo_pixel_row(ui, i)
	}
}

// Replayed where it moved to, a part looks as it does when built there.
@(test)
memo_moved_by_part_of_a_pixel_looks_as_built :: proc(t: ^testing.T) {
	text_y :: proc(harness: ^dt.Harness, label: string) -> f32 {
		for command in harness.out.commands {
			if command.kind == .Text && command.text == label do return command.rect.y
		}
		return -1
	}
	for density in ([]f32{1, 1.5, 2}) {
		state := Memo_Pixel_App {
			gap = 20,
		}
		harness: dt.Harness
		dt.start(&harness, memo_pixel_app, &state)
		defer dt.stop(&harness)
		harness.ui.density = density
		dt.frame(&harness)

		for tenth in 0 ..< 20 {
			state.gap = 20 + f32(tenth) / 10
			dt.frame(&harness)
			replayed := text_y(&harness, "Row 100")
			dui.memo_clear(&harness.ui)
			dt.frame(&harness)
			testing.expect(t, abs(replayed - text_y(&harness, "Row 100")) < 0.01, "row 100 moved")
		}

		// Scrolled, text keeps its place in its row.
		list := dt.find(&harness, .Scroll_Area, "List")
		first_y := text_y(&harness, "Row 6") - text_y(&harness, "Row 5")
		for _ in 0 ..< 60 {
			dt.tick(&harness)
			dui.input_wheel(&harness.ui, {0, -0.7}, dt.center(list), true)
			dt.frame(&harness)
			replayed := text_y(&harness, "Row 5")
			apart := text_y(&harness, "Row 6") - replayed
			testing.expect(t, abs(apart - first_y) < 0.01, "rows 5 and 6 moved apart")
			dui.memo_clear(&harness.ui)
			dt.frame(&harness)
			testing.expect(t, abs(replayed - text_y(&harness, "Row 5")) < 0.01, "row 5 moved")
		}
	}
}
