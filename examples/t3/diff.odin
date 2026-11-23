package t3

import doui "../../doui"
import "core:fmt"
import "core:path/slashpath"

DIFF_LH :: 19

draw_diff_line :: proc(ui: ^doui.Context, l: Diff_Line, idx: int) {
	fill: doui.Color
	bar: doui.Color
	sign := " "
	sign_color := C_FAINT
	text_color := C_CODE_TEXT
	switch l.kind {
	case .Add:
		fill, bar, sign, sign_color, text_color = C_ADD_BG, C_GREEN, "+", C_GREEN, C_TEXT
	case .Del:
		fill, bar, sign, sign_color, text_color = C_DEL_BG, C_RED, "-", C_RED, C_TEXT
	case .Hunk:
		fill = C_HUNK_BG
	case .Ctx:
	}

	if doui.row(
		ui,
		{key = u64(idx) + 1, width = doui.grow(), height = doui.fixed(DIFF_LH), align = .Center, fill = fill},
	) {
		doui.leaf(ui, {width = doui.fixed(2), height = doui.grow(), fill = bar})
		if l.kind == .Hunk {
			doui.gap(ui, 10)
			doui.text(
				ui,
				l.text,
				{size = 11.5, mono = true, color = C_MUTED, nowrap = true, ellipsis = true, width = doui.grow()},
			)
			return
		}
		old_no := l.old_no > 0 ? fmt.tprintf("%d", l.old_no) : ""
		new_no := l.new_no > 0 ? fmt.tprintf("%d", l.new_no) : ""
		doui.text(
			ui,
			old_no,
			{size = 11, mono = true, color = C_FAINT, nowrap = true, align = .End, width = doui.fixed(30)},
		)
		doui.text(
			ui,
			new_no,
			{size = 11, mono = true, color = C_FAINT, nowrap = true, align = .End, width = doui.fixed(32)},
		)
		doui.gap(ui, 8)
		doui.text(ui, sign, {size = 12, mono = true, color = sign_color, width = doui.fixed(12)})
		doui.text(
			ui,
			l.text,
			{size = 12, mono = true, color = text_color, nowrap = true, ellipsis = true, width = doui.grow()},
		)
	}
}

draw_diff_panel :: proc(ui: ^doui.Context, s: ^State, t: ^Thread) {
	open := doui.tween(ui, s.diff_open ? f32(1) : 0, {duration = 0.22, ease = doui.EASE_OUT})
	if open < 0.005 {
		return
	}

	diff_w: f32 = s.narrow ? ui.size.x : DIFF_W
	if doui.row(ui, {width = doui.fixed(f32(int(diff_w * open + 0.5))), height = doui.grow(), clip = true}) {
		doui.leaf(ui, {width = doui.fixed(1), height = doui.grow(), fill = C_BORDER})
		if doui.column(
			ui,
			{width = doui.fixed(diff_w - 1), height = doui.grow(), fill = C_SIDEBAR, role = .Group, label = "Changes"},
		) {
			adds, dels := diff_totals(t)
			if doui.row(
				ui,
				{
					width = doui.grow(),
					height = doui.fixed(HEADER_H),
					align = .Center,
					gap = 10,
					padding = {18, 0, 12, 0},
				},
			) {
				doui.text(ui, "Changes", {size = 14, weight = .Bold, role = .Heading})
				if len(t.diffs) > 0 {
					doui.text(ui, plural(len(t.diffs), "file"), {size = 12.5, color = C_MUTED, nowrap = true})
					doui.text(ui, fmt.tprintf("+%d", adds), {size = 12, mono = true, color = C_GREEN, nowrap = true})
					doui.text(ui, fmt.tprintf("−%d", dels), {size = 12, mono = true, color = C_RED, nowrap = true})
				}
				doui.spacer(ui)
				if icon_button_builtin(ui, .Close, "Close changes", 28) {
					s.diff_open = false
				}
			}
			doui.divider(ui)

			if len(t.diffs) == 0 {
				if doui.column(
					ui,
					{width = doui.grow(), height = doui.grow(), align = .Center, justify = .Center, gap = 8},
				) {
					doui.text(ui, "No changes yet", {size = 14, color = C_TEXT_DIM})
					doui.text(ui, "Edits made by the agent will show up here.", {size = 12.5, color = C_MUTED})
				}
				return
			}

			t.diff_sel = clamp(t.diff_sel, 0, len(t.diffs) - 1)
			if doui.column(ui, {width = doui.grow(), padding = {8, 6, 8, 6}}) {
				for d, idx in t.diffs {
					if idx >= 8 {
						break
					}
					selected := idx == t.diff_sel
					box := button_box(d.path, selected, true, u64(idx) + 1)
					box.width = doui.grow()
					box.gap = 8
					box.radius = 7
					if doui.box(ui, box) {
						hovered := doui.here(ui).hovered
						glyph(ui, .File, 12, C_MUTED)
						doui.text(
							ui,
							slashpath.base(d.path),
							{size = 13, color = selected || hovered ? C_TEXT : C_TEXT_DIM, nowrap = true},
						)
						doui.text(
							ui,
							slashpath.dir(d.path, context.temp_allocator),
							{size = 12, color = C_FAINT, nowrap = true, ellipsis = true, width = doui.grow()},
						)
						doui.text(
							ui,
							fmt.tprintf("+%d", d.adds),
							{size = 11.5, mono = true, color = C_GREEN, nowrap = true},
						)
						doui.text(
							ui,
							fmt.tprintf("−%d", d.dels),
							{size = 11.5, mono = true, color = C_RED, nowrap = true},
						)
					}
					if doui.interact(ui, ui.last_id).clicked {
						t.diff_sel = idx
					}
				}
			}
			doui.divider(ui)

			f := t.diffs[t.diff_sel]
			if doui.row(
				ui,
				{
					width = doui.grow(),
					height = doui.fixed(32),
					align = .Center,
					padding = {16, 0, 16, 0},
					fill = C_CARD,
				},
			) {
				doui.text(
					ui,
					f.path,
					{size = 12, mono = true, color = C_TEXT_DIM, nowrap = true, ellipsis = true, width = doui.grow()},
				)
			}
			doui.divider(ui)

			if doui.scroll(
				ui,
				{
					key = u64(uintptr(f)),
					width = doui.grow(),
					height = doui.grow(),
					padding = {0, 8, 0, 8},
					fill = C_BG,
					role = .Scroll_Area,
					label = "Diff",
				},
			) {
				if doui.column(ui, {width = doui.grow(), select_text = true}) {
					for l, idx in f.lines {
						draw_diff_line(ui, l, idx)
					}
				}
			}
		}
	}
}
