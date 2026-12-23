package t3

import "core:fmt"
import "core:path/slashpath"
import "libs:dui"

DIFF_LH :: 19

draw_diff_line :: proc(ui: ^dui.UI, diff_line: Diff_Line, line_idx: int) {
	fill: dui.Color
	bar: dui.Color
	sign := " "
	sign_color := C_FAINT
	text_color := C_CODE_TEXT
	switch diff_line.kind {
	case .Add:
		fill = C_ADD_BG
		bar = C_GREEN
		sign = "+"
		sign_color = C_GREEN
		text_color = C_TEXT
	case .Del:
		fill = C_DEL_BG
		bar = C_RED
		sign = "-"
		sign_color = C_RED
		text_color = C_TEXT
	case .Hunk:
		fill = C_HUNK_BG
	case .Ctx:
	}

	if dui.row(
		ui,
		{
			key = u64(line_idx) + 1,
			width = dui.grow(),
			height = dui.fixed(DIFF_LH),
			align = .Center,
			fill = fill,
		},
	) {
		dui.leaf(ui, {width = dui.fixed(2), height = dui.grow(), fill = bar})
		if diff_line.kind == .Hunk {
			dui.gap(ui, 10)
			dui.text(
				ui,
				diff_line.text,
				{
					size = 11.5,
					mono = true,
					color = C_MUTED,
					nowrap = true,
					ellipsis = true,
					width = dui.grow(),
				},
			)
			return
		}

		old_no := ""
		if diff_line.old_no > 0 do old_no = fmt.tprintf("%d", diff_line.old_no)
		new_no := ""
		if diff_line.new_no > 0 do new_no = fmt.tprintf("%d", diff_line.new_no)

		dui.text(
			ui,
			old_no,
			{
				size = 11,
				mono = true,
				color = C_FAINT,
				nowrap = true,
				align = .End,
				width = dui.fixed(30),
			},
		)
		dui.text(
			ui,
			new_no,
			{
				size = 11,
				mono = true,
				color = C_FAINT,
				nowrap = true,
				align = .End,
				width = dui.fixed(32),
			},
		)
		dui.gap(ui, 8)
		dui.text(ui, sign, {size = 12, mono = true, color = sign_color, width = dui.fixed(12)})
		dui.text(
			ui,
			diff_line.text,
			{
				size = 12,
				mono = true,
				color = text_color,
				nowrap = true,
				ellipsis = true,
				width = dui.grow(),
			},
		)
	}
}

draw_diff_panel :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	tween_target: f32 = 0
	if state.diff_open do tween_target = 1

	open_amount := dui.tween(ui, tween_target, {duration = 0.22, ease = dui.EASE_OUT})
	if open_amount < 0.005 do return

	diff_width: f32 = DIFF_W
	if state.narrow do diff_width = ui.size.x

	visible_width := f32(int(diff_width * open_amount + 0.5))
	if dui.row(ui, {width = dui.fixed(visible_width), height = dui.grow(), clip = true}) {
		dui.leaf(ui, {width = dui.fixed(1), height = dui.grow(), fill = C_BORDER})
		if dui.column(
			ui,
			{
				width = dui.fixed(diff_width - 1),
				height = dui.grow(),
				fill = C_SIDEBAR,
				role = .Group,
				label = "Changes",
			},
		) {
			adds, dels := diff_totals(thread)
			if dui.row(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(HEADER_H),
					align = .Center,
					gap = 10,
					padding = {18, 0, 12, 0},
				},
			) {
				dui.text(ui, "Changes", {size = 14, weight = .Bold, role = .Heading})
				if len(thread.diffs) > 0 {
					dui.text(
						ui,
						plural(len(thread.diffs), "file"),
						{size = 12.5, color = C_MUTED, nowrap = true},
					)
					dui.text(
						ui,
						fmt.tprintf("+%d", adds),
						{size = 12, mono = true, color = C_GREEN, nowrap = true},
					)
					dui.text(
						ui,
						fmt.tprintf("−%d", dels),
						{size = 12, mono = true, color = C_RED, nowrap = true},
					)
				}
				dui.spacer(ui)
				if icon_button_builtin(ui, .Close, "Close changes", 28) {
					state.diff_open = false
				}
			}
			dui.divider(ui)

			if len(thread.diffs) == 0 {
				if dui.column(
					ui,
					{
						width = dui.grow(),
						height = dui.grow(),
						align = .Center,
						justify = .Center,
						gap = 8,
					},
				) {
					dui.text(ui, "No changes yet", {size = 14, color = C_TEXT_DIM})
					dui.text(
						ui,
						"Edits made by the agent will show up here.",
						{size = 12.5, color = C_MUTED},
					)
				}
				return
			}

			thread.diff_sel = clamp(thread.diff_sel, 0, len(thread.diffs) - 1)
			if dui.column(ui, {width = dui.grow(), padding = {8, 6, 8, 6}}) {
				for diff_file, diff_idx in thread.diffs {
					if diff_idx >= 8 do break

					selected := diff_idx == thread.diff_sel
					box := button_box(diff_file.path, selected, true, u64(diff_idx) + 1)
					box.width = dui.grow()
					box.gap = 8
					box.radius = 7
					if dui.box(ui, box) {
						hovered := dui.here(ui).hovered
						glyph(ui, .File, 12, C_MUTED)

						name_color := C_TEXT_DIM
						if selected || hovered do name_color = C_TEXT

						dui.text(
							ui,
							slashpath.base(diff_file.path),
							{size = 13, color = name_color, nowrap = true},
						)
						dui.text(
							ui,
							slashpath.dir(diff_file.path, context.temp_allocator),
							{
								size = 12,
								color = C_FAINT,
								nowrap = true,
								ellipsis = true,
								width = dui.grow(),
							},
						)
						changed := fmt.tprintf("+%d −%d", diff_file.adds, diff_file.dels)
						dui.a11y_info(ui).description = changed
						dui.text(
							ui,
							fmt.tprintf("+%d", diff_file.adds),
							{size = 11.5, mono = true, color = C_GREEN, nowrap = true},
						)
						dui.text(
							ui,
							fmt.tprintf("−%d", diff_file.dels),
							{size = 11.5, mono = true, color = C_RED, nowrap = true},
						)
					}
					if dui.interact(ui, ui.last_id).clicked {
						thread.diff_sel = diff_idx
					}
				}
			}
			dui.divider(ui)

			shown_diff := thread.diffs[thread.diff_sel]
			if dui.row(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(32),
					align = .Center,
					padding = {16, 0, 16, 0},
					fill = C_CARD,
				},
			) {
				dui.text(
					ui,
					shown_diff.path,
					{
						size = 12,
						mono = true,
						color = C_TEXT_DIM,
						nowrap = true,
						ellipsis = true,
						width = dui.grow(),
					},
				)
			}
			dui.divider(ui)

			if dui.scroll(
				ui,
				{
					key = thread.id << 16 + u64(thread.diff_sel) + 1,
					width = dui.grow(),
					height = dui.grow(),
					padding = {0, 8, 0, 8},
					fill = C_BG,
					role = .Scroll_Area,
					label = "Diff",
				},
			) {
				if dui.column(ui, {width = dui.grow(), select_text = true}) {
					for diff_line, i in shown_diff.lines {
						draw_diff_line(ui, diff_line, i)
					}
				}
			}
		}
	}
}
