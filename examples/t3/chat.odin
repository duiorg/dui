package t3

import "core:fmt"
import "core:strings"
import "libs:dui"

BODY :: 14
BODY_LH :: 22

WORK_LABELS := [Work_Kind]string {
	.Command = "Ran command",
	.Edit    = "Edited file",
	.Read    = "Read file",
}

fmt_dur :: proc(duration: f64) -> string {
	seconds := int(max(duration, 0))
	if seconds < 60 do return fmt.tprintf("%ds", seconds)

	return fmt.tprintf("%dm %ds", seconds / 60, seconds % 60)
}

work_summary :: proc(message: ^Message) -> string {
	counts: [Work_Kind]int
	for entry in message.work {
		counts[entry.kind] += 1
	}

	parts := make([dynamic]string, 0, 3, context.temp_allocator)

	if counts[.Command] > 0 do append(&parts, plural(counts[.Command], "command"))
	if counts[.Edit] > 0 do append(&parts, plural(counts[.Edit], "edit"))
	if counts[.Read] > 0 do append(&parts, plural(counts[.Read], "read"))

	return strings.join(parts[:], ", ", context.temp_allocator)
}

inline_spans :: proc(text: string, size: f32, bold_all := false) -> []dui.Span {
	spans := make([dynamic]dui.Span, 0, 8, context.temp_allocator)
	bold := false
	start := 0
	flush :: proc(spans: ^[dynamic]dui.Span, text: string, size: f32, bold: bool) {
		if len(text) == 0 do return

		style := dui.Text_Style {
			size  = size,
			color = C_TEXT,
		}
		if bold {
			style.weight = .Bold
		}
		append(spans, dui.Span{text = text, style = style})
	}

	byte_idx := 0
	for byte_idx < len(text) {
		if strings.has_prefix(text[byte_idx:], "**") &&
		   (bold || strings.contains(text[byte_idx + 2:], "**")) {
			flush(&spans, text[start:byte_idx], size, bold || bold_all)
			bold = !bold
			byte_idx += 2
			start = byte_idx
			continue
		}

		if text[byte_idx] == '`' {
			if close_offset := strings.index_byte(text[byte_idx + 1:], '`'); close_offset > 0 {
				flush(&spans, text[start:byte_idx], size, bold || bold_all)

				code := text[byte_idx + 1:byte_idx + 1 + close_offset]
				code_span := dui.Span {
					text = code,
					style = {size = size * 0.88, mono = true, color = C_CODE_TEXT},
					fill = C_INLINE_CODE,
				}
				append(&spans, code_span)

				byte_idx += close_offset + 2
				start = byte_idx
				continue
			}
		}
		byte_idx += 1
	}
	flush(&spans, text[start:], size, bold || bold_all)
	return spans[:]
}

heading_level :: proc(line_text: string) -> int {
	hash_count := 0
	for hash_count < len(line_text) && hash_count < 4 && line_text[hash_count] == '#' {
		hash_count += 1
	}

	if hash_count > 0 &&
	   hash_count < 4 &&
	   hash_count < len(line_text) &&
	   line_text[hash_count] == ' ' {
		return hash_count
	}

	return 0
}

number_prefix :: proc(line_text: string) -> int {
	digit_count := 0
	for digit_count < len(line_text) &&
	    line_text[digit_count] >= '0' &&
	    line_text[digit_count] <= '9' {
		digit_count += 1
	}

	if digit_count > 0 &&
	   digit_count + 1 < len(line_text) &&
	   line_text[digit_count] == '.' &&
	   line_text[digit_count + 1] == ' ' {
		return digit_count
	}

	return 0
}

markdown :: proc(ui: ^dui.UI, text: string) {
	line_start := 0
	text_len := len(text)
	for line_start < text_len {
		line_end := text_len
		newline_offset := strings.index_byte(text[line_start:], '\n')
		if newline_offset >= 0 do line_end = line_start + newline_offset

		text_line := text[line_start:line_end]
		trimmed := strings.trim_left(text_line, " \t")
		indent := f32((len(text_line) - len(trimmed)) / 2) * 18
		key := u64(line_start) + 1

		if strings.has_prefix(trimmed, "```") {
			body_start := min(line_end + 1, text_len)
			fence_offset := strings.index(text[body_start:], "\n```")
			body_end := text_len
			next_start := text_len
			if fence_offset >= 0 {
				body_end = body_start + fence_offset
				after_offset := strings.index_byte(text[body_end + 1:], '\n')
				if after_offset >= 0 {
					next_start = body_end + 1 + after_offset + 1
				}
			} else if strings.has_suffix(text[body_start:], "```") {
				body_end = text_len - 3
			}

			if dui.box(
				ui,
				{
					key = key,
					width = dui.grow(),
					padding = {14, 10, 14, 10},
					radius = 8,
					fill = C_CODE_BG,
					border = C_BORDER,
					border_width = 1,
				},
			) {
				code := strings.trim_right(text[body_start:max(body_start, body_end)], "\n")
				dui.text(
					ui,
					code,
					{key = key, mono = true, size = 12.5, line_height = 19, color = C_CODE_TEXT},
				)
			}
			line_start = next_start
			continue
		}

		if len(strings.trim_space(trimmed)) == 0 {
		} else if level := heading_level(trimmed); level > 0 {
			size: f32 = 15
			if level == 1 {
				size = 20
			} else if level == 2 {
				size = 16.5
			}

			dui.rich_text(
				ui,
				inline_spans(trimmed[level + 1:], size, true),
				{key = key, line_height = size * 1.5, role = .Heading, width = dui.grow()},
			)
		} else if strings.has_prefix(trimmed, "- ") ||
		   strings.has_prefix(trimmed, "* ") ||
		   strings.has_prefix(trimmed, "• ") {
			skip := 2
			if strings.has_prefix(trimmed, "• ") do skip = len("• ")

			if dui.row(ui, {key = key, width = dui.grow(), gap = 6, padding = {indent, 0, 0, 0}}) {
				if dui.box(ui, {height = dui.fixed(BODY_LH), dir = .Row, align = .Center}) {
					glyph(ui, .Dot, 14, C_MUTED)
				}
				dui.rich_text(
					ui,
					inline_spans(trimmed[skip:], BODY),
					{line_height = BODY_LH, width = dui.grow()},
				)
			}
		} else if number_len := number_prefix(trimmed); number_len > 0 {
			if dui.row(
				ui,
				{key = key, width = dui.grow(), gap = 6, padding = {indent + 2, 0, 0, 0}},
			) {
				dui.text(
					ui,
					trimmed[:number_len + 1],
					{size = BODY, line_height = BODY_LH, color = C_MUTED},
				)
				dui.rich_text(
					ui,
					inline_spans(trimmed[number_len + 2:], BODY),
					{line_height = BODY_LH, width = dui.grow()},
				)
			}
		} else {
			dui.rich_text(
				ui,
				inline_spans(trimmed, BODY),
				{key = key, line_height = BODY_LH, width = dui.grow()},
			)
		}
		line_start = line_end + 1
	}
}

draw_work :: proc(ui: ^dui.UI, message: ^Message) {
	has_work := len(message.work) > 0

	row_cursor := dui.Cursor.Default
	if has_work do row_cursor = .Pointer

	row_hover_fill: dui.Color
	if has_work do row_hover_fill = C_HOVER

	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(28),
			align = .Center,
			gap = 8,
			padding = {4, 0, 8, 0},
			radius = 6,
			clickable = has_work,
			focusable = has_work,
			cursor = row_cursor,
			role = .Button,
			label = "Work log",
			hover = {fill = row_hover_fill},
		},
	) {
		hovered := dui.here(ui).hovered && has_work
		if message.live {
			glyph(ui, .Spinner, 12, C_ACCENT)
		} else {
			chevron := dui.Icon.Chevron_Right
			if message.expanded do chevron = .Chevron_Down

			chevron_color := C_MUTED
			if hovered do chevron_color = C_TEXT_DIM

			dui.icon(ui, chevron, 12, chevron_color)
		}

		label: string
		if message.live {
			label = fmt.tprintf("Working for %s", fmt_dur(ui.time - message.started))
		} else {
			label = fmt.tprintf("Worked for %s", fmt_dur(message.duration))
		}
		if message.live {
			dui.wake(ui, ui.time + 1)
		}

		label_color := C_TEXT_DIM
		if hovered do label_color = C_TEXT

		dui.text(ui, label, {size = 13, color = label_color, nowrap = true})
		dui.a11y_info(ui).description = label
		if has_work {
			summary := work_summary(message)
			dui.a11y_info(ui).description = fmt.tprintf("%s, %s", label, summary)
			dui.text(ui, "·", {size = 13, color = C_FAINT})
			dui.text(
				ui,
				summary,
				{size = 13, color = C_MUTED, nowrap = true, ellipsis = true, width = dui.grow()},
			)
		}
	}
	if dui.interact(ui, ui.last_id).clicked {
		message.expanded = !message.expanded
	}
	if !message.expanded || !has_work do return

	if dui.column(
		ui,
		{
			width = dui.grow(),
			padding = {14, 5, 14, 5},
			radius = 10,
			fill = C_SIDEBAR,
			border = C_BORDER,
			border_width = 1,
		},
	) {
		for entry, entry_idx in message.work {
			if dui.row(
				ui,
				{
					key = u64(entry_idx) + 1,
					width = dui.grow(),
					height = dui.fixed(28),
					align = .Center,
					gap = 10,
				},
			) {
				entry_glyph: Glyph
				switch entry.kind {
				case .Command:
					entry_glyph = .Terminal
				case .Edit:
					entry_glyph = .Pencil
				case .Read:
					entry_glyph = .File
				}
				glyph(ui, entry_glyph, 12, C_MUTED)
				dui.text(
					ui,
					WORK_LABELS[entry.kind],
					{size = 13, color = C_TEXT_DIM, nowrap = true},
				)
				dui.text(
					ui,
					entry.detail,
					{
						size = 12,
						mono = true,
						color = C_MUTED,
						nowrap = true,
						ellipsis = true,
						width = dui.grow(),
					},
				)
			}
		}
	}
}

draw_message :: proc(ui: ^dui.UI, message: ^Message, column_width: f32) {
	text := string(message.text[:])
	switch message.kind {
	case .User:
		if dui.row(ui, {width = dui.grow(), justify = .End}) {
			if dui.box(
				ui,
				{
					width = dui.fit(max = column_width * 0.78),
					padding = {16, 10, 16, 10},
					radius = 16,
					fill = C_HOVER,
					border = C_BORDER,
					border_width = 1,
				},
			) {
				dui.text(ui, text, {size = BODY, line_height = BODY_LH})
			}
		}
	case .Assistant:
		if dui.column(ui, {width = dui.grow(), gap = 10}) {
			markdown(ui, text)
		}
	case .Work:
		if dui.column(ui, {width = dui.grow(), gap = 4}) {
			draw_work(ui, message)
		}
	}
}

draw_empty :: proc(ui: ^dui.UI, thread: ^Thread) {
	if dui.column(
		ui,
		{width = dui.grow(), height = dui.grow(), align = .Center, justify = .Center, gap = 12},
	) {
		dui.text(ui, fmt.tprintf("What should we build in %s?", thread.project.name), {size = 22})

		hint := "Describe a task below. ⌘N starts another thread, ⌘B toggles the sidebar."
		if ui.host.platform != .Mac {
			hint = "Describe a task below. Ctrl+N starts another thread, Ctrl+B toggles the sidebar."
		}
		dui.text(ui, hint, {size = 13, color = C_MUTED})
	}
}

draw_timeline :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	if len(thread.messages) == 0 {
		draw_empty(ui, thread)
		return
	}

	if dui.scroll(
		ui,
		{
			key = thread.id,
			width = dui.grow(),
			height = dui.grow(),
			align = .Center,
			padding = {side_pad(state), 28, side_pad(state), 16},
			role = .Scroll_Area,
			label = "Conversation",
		},
		keys = .Page,
	) {
		scroll_id := dui.current_id(ui)
		scroll_state := dui.scroll_state(ui, scroll_id)
		before_selection := scroll_state.offset.y
		if dui.column(ui, {width = dui.grow(max = COL_MAX), gap = 20, select_text = true}) {
			column_width := dui.width(ui)
			for message in thread.messages {
				dui.scope(ui, dui.Id(message.id))
				draw_message(ui, message, column_width)
			}

			if thread.status == .Running && (thread.sim.work == nil || !thread.sim.work.live) {
				if dui.row(
					ui,
					{height = dui.fixed(28), align = .Center, gap = 8, padding = {4, 0, 0, 0}},
				) {
					glyph(ui, .Spinner, 12, C_ACCENT)

					dot_count := int(ui.time * 3) % 4
					dots := strings.repeat(".", dot_count, context.temp_allocator)
					elapsed := fmt_dur(ui.time - thread.sim.started)
					working_text := fmt.tprintf("Working%s %s", dots, elapsed)
					dui.text(ui, working_text, {size = 13, color = C_MUTED, nowrap = true})
				}
			}
		}
		end := dui.leaf(ui, {width = dui.fixed(1), height = dui.fixed(1)})

		max_y := scroll_state.content.y - scroll_state.view.y
		scrolled_up := ui.pointer.down[.Left] && scroll_state.offset.y < before_selection - 0.5
		if scroll_state.pending.y < 0 || scroll_state.drag || scrolled_up {
			thread.stick = false
		}
		if scroll_state.offset.y >= max_y - 2 && scroll_state.pending.y >= 0 {
			thread.stick = true
		}
		if thread.stick {
			ui.reveal = end.id
		}
	}
}

draw_header :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	left_padding: f32 = 18
	right_padding: f32 = 14
	if state.narrow {
		left_padding = 10
		right_padding = 10
	}

	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(HEADER_H),
			align = .Center,
			gap = 10,
			padding = {left_padding, 0, right_padding, 0},
		},
	) {
		if !state.sidebar_open {
			if icon_button(ui, .Sidebar, "Show sidebar") {
				state.sidebar_open = true
			}
		}
		dui.text(
			ui,
			thread.title,
			{size = 14, weight = .Bold, nowrap = true, ellipsis = true, role = .Heading},
		)
		if !state.narrow {
			if dui.row(
				ui,
				{
					align = .Center,
					gap = 6,
					height = dui.fixed(22),
					padding = {8, 0, 9, 0},
					radius = 6,
					border = C_BORDER,
					border_width = 1,
				},
			) {
				glyph(ui, .Folder, 11, C_MUTED)
				dui.text(ui, thread.project.name, {size = 12, color = C_MUTED, nowrap = true})
			}
		}
		dui.spacer(ui)

		if thread.status == .Running && !state.narrow {
			if dui.row(
				ui,
				{
					align = .Center,
					gap = 6,
					height = dui.fixed(22),
					padding = {8, 0, 10, 0},
					radius = 11,
					fill = dui.with_alpha(C_ACCENT, 30),
				},
			) {
				glyph(ui, .Pulse, 10, C_ACCENT)
				dui.text(ui, "Working", {size = 12, color = C_ACCENT, nowrap = true})
			}
		}

		adds, dels := diff_totals(thread)
		if dui.box(ui, button_box("Diff", state.diff_open)) {
			diff_color := C_TEXT_DIM
			if state.diff_open do diff_color = C_TEXT

			dui.text(ui, "Diff", {size = 13, color = diff_color, nowrap = true})
			if len(thread.diffs) > 0 {
				dui.a11y_info(ui).description = fmt.tprintf("+%d −%d", adds, dels)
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
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.diff_open = !state.diff_open
		}

		if dui.box(ui, button_box("Commit & push")) {
			glyph(ui, .Branch, 13, C_TEXT_DIM)
			if !state.narrow {
				dui.text(ui, "Commit & push", {size = 13, nowrap = true})
			}
		}
		if dui.interact(ui, ui.last_id).clicked {
			if len(thread.diffs) == 0 {
				toast(ui, state, "Nothing to commit")
			} else {
				file_count := plural(len(thread.diffs), "file")
				committed := fmt.tprintf("Committed %s and pushed to main", file_count)
				toast(ui, state, committed)
				clear(&thread.diffs)
			}
		}
	}
	dui.divider(ui)
}
