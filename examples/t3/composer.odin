package t3

import "core:strings"
import "libs:dui"

PLACEHOLDER :: "Ask anything, @tag files/folders, or use / to show available commands"

toolbar_box :: proc(label: string) -> dui.Box {
	box := button_box(label, false, true)
	box.height = dui.fixed(28)
	box.gap = 7
	return box
}

separator :: proc(ui: ^dui.UI, key: u64) {
	dui.leaf(ui, {key = key, width = dui.fixed(1), height = dui.fixed(16), fill = C_BORDER})
}

composer_send :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	if send_message(state, thread, strings.to_string(state.composer), ui.time) {
		strings.builder_reset(&state.composer)
	}
}

draw_composer :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	if dui.column(
		ui,
		{width = dui.grow(), align = .Center, padding = {side_pad(state), 4, side_pad(state), 12}},
	) {
		if dui.column(ui, {width = dui.grow(max = COL_MAX), gap = 6}) {
			focused := state.composer_id != 0 && ui.focus == state.composer_id

			card_border := C_BORDER
			if focused do card_border = C_BORDER_HI

			if dui.column(
				ui,
				{
					width = dui.grow(),
					padding = {16, 14, 8, 6},
					gap = 4,
					radius = 16,
					fill = C_CARD,
					border = card_border,
					border_width = 1,
					shadow = {color = {0, 0, 0, 110}, offset = {0, 8}, blur = 24},
				},
			) {
				if focused && !dui.composing(ui) && dui.key_pressed(ui, .Enter) {
					composer_send(ui, state, thread)
				}
				result := dui.text_area(
					ui,
					&state.composer,
					{
						placeholder = PLACEHOLDER,
						label = "Message",
						rows = 2,
						max_rows = 10,
						borderless = true,
					},
				)
				state.composer_id = result.id
				draw_toolbar(ui, state, thread)
			}
			draw_below(ui, state)
		}
	}
}

draw_toolbar :: proc(ui: ^dui.UI, state: ^State, thread: ^Thread) {
	if dui.row(ui, {width = dui.grow(), align = .Center, gap = 4, padding = {0, 0, 0, 0}}) {
		if dui.box(ui, toolbar_box(MODELS[state.model])) {
			model_color := C_TEXT_DIM
			if dui.here(ui).hovered do model_color = C_TEXT

			dui.text(ui, MODELS[state.model], {size = 13, color = model_color, nowrap = true})
			dui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		trigger := dui.interact(ui, ui.last_id)
		if dui.menu(ui, trigger, {side = .Top, width = 240}) {
			dui.menu_label(ui, "Model")
			for name, i in MODELS {
				if dui.menu_item(ui, name, {checked = i == state.model, key = u64(i) + 1}) {
					state.model = i
				}
			}
		}
		separator(ui, 1)

		mode_label := "Build"
		if state.plan do mode_label = "Plan"

		if dui.box(ui, toolbar_box(mode_label)) {
			hovered := dui.here(ui).hovered
			if state.plan {
				glyph(ui, .List, 11, C_ACCENT)
				if !state.narrow {
					dui.text(ui, "Plan", {size = 13, color = C_ACCENT, nowrap = true})
				}
			} else {
				pencil_color := C_MUTED
				if hovered do pencil_color = C_TEXT

				glyph(ui, .Pencil, 11, pencil_color)
				if !state.narrow {
					build_color := C_TEXT_DIM
					if hovered do build_color = C_TEXT

					dui.text(ui, "Build", {size = 13, color = build_color, nowrap = true})
				}
			}
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.plan = !state.plan
		}
		separator(ui, 2)

		access := "Supervised"
		if state.full_access do access = "Full access"

		if dui.box(ui, toolbar_box(access)) {
			hovered := dui.here(ui).hovered

			lock_color := C_MUTED
			if state.full_access {
				lock_color = C_AMBER
			} else if hovered {
				lock_color = C_TEXT
			}

			lock_glyph := Glyph.Lock
			if state.full_access do lock_glyph = .Lock_Open

			glyph(ui, lock_glyph, 11, lock_color)

			text_color := C_MUTED
			if state.full_access do text_color = C_TEXT_DIM

			if !state.narrow {
				access_color := text_color
				if hovered do access_color = C_TEXT

				dui.text(ui, access, {size = 13, color = access_color, nowrap = true})
			}
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.full_access = !state.full_access
		}

		dui.spacer(ui)

		running := thread.status == .Running
		composer_text := strings.to_string(state.composer)
		can_send := len(strings.trim_space(composer_text)) > 0 && !running
		active := running || can_send

		fill := C_SELECTED
		if active do fill = C_TEXT

		label := "Send"
		if running do label = "Stop"

		hover_fill := C_SELECTED
		if active do hover_fill = C_TEXT_DIM

		send_cursor := dui.Cursor.Default
		if active do send_cursor = .Pointer

		if dui.box(
			ui,
			{
				width = dui.fixed(30),
				height = dui.fixed(30),
				dir = .Row,
				align = .Center,
				justify = .Center,
				radius = 15,
				fill = fill,
				hover = {fill = hover_fill},
				clickable = true,
				focusable = true,
				disabled = !active,
				cursor = send_cursor,
				role = .Button,
				label = label,
			},
		) {
			if running {
				glyph(ui, .Stop, 13, C_BG)
			} else {
				send_color := C_FAINT
				if can_send do send_color = C_BG

				glyph(ui, .Send, 13, send_color)
			}
		}
		if dui.interact(ui, ui.last_id).clicked {
			if running {
				stop_sim(thread, ui.time)
			} else if can_send {
				composer_send(ui, state, thread)
			}
		}
	}
}

draw_below :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {width = dui.grow(), align = .Center}) {
		env := "Local"
		if state.worktree do env = "Worktree"

		if dui.box(ui, toolbar_box(env)) {
			env_color := C_MUTED
			if dui.here(ui).hovered do env_color = C_TEXT

			glyph(ui, .Monitor, 11, env_color)
			dui.text(ui, env, {size = 13, color = env_color, nowrap = true})
			dui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.worktree = !state.worktree
		}
		dui.spacer(ui)
		if dui.box(ui, toolbar_box("Branch")) {
			branch_color := C_MUTED
			if dui.here(ui).hovered do branch_color = C_TEXT

			glyph(ui, .Branch, 12, branch_color)
			dui.a11y_info(ui).description = "main"
			dui.text(ui, "main", {size = 13, color = branch_color, nowrap = true})
			dui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		if dui.interact(ui, ui.last_id).clicked {
			toast(ui, state, "Branch switching isn't wired up yet")
		}
	}
}
