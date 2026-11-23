package t3

import doui "../../doui"
import "core:strings"

PLACEHOLDER :: "Ask anything, @tag files/folders, or use / to show available commands"

toolbar_box :: proc(label: string) -> doui.Box {
	box := button_box(label, false, true)
	box.height = doui.fixed(28)
	box.gap = 7
	return box
}

separator :: proc(ui: ^doui.Context, key: u64) {
	doui.leaf(ui, {key = key, width = doui.fixed(1), height = doui.fixed(16), fill = C_BORDER})
}

composer_send :: proc(ui: ^doui.Context, s: ^State, t: ^Thread) {
	if send_message(s, t, strings.to_string(s.composer), ui.time) {
		strings.builder_reset(&s.composer)
	}
}

draw_composer :: proc(ui: ^doui.Context, s: ^State, t: ^Thread) {
	if doui.column(ui, {width = doui.grow(), align = .Center, padding = {side_pad(s), 4, side_pad(s), 12}}) {
		if doui.column(ui, {width = doui.grow(max = COL_MAX), gap = 6}) {
			focused := s.composer_id != 0 && doui.focused(ui) == s.composer_id
			if doui.column(
				ui,
				{
					width = doui.grow(),
					padding = {16, 14, 8, 6},
					gap = 4,
					radius = 16,
					fill = C_CARD,
					border = focused ? C_BORDER_HI : C_BORDER,
					border_width = 1,
					shadow = {color = {0, 0, 0, 110}, offset = {0, 8}, blur = 24},
				},
			) {
				if focused && !doui.composing(ui) && doui.key_pressed(ui, .Enter) {
					composer_send(ui, s, t)
				}
				result := doui.text_area(
					ui,
					&s.composer,
					{placeholder = PLACEHOLDER, label = "Message", rows = 2, max_rows = 10, borderless = true},
				)
				s.composer_id = result.id
				draw_toolbar(ui, s, t)
			}
			draw_below(ui, s)
		}
	}
}

draw_toolbar :: proc(ui: ^doui.Context, s: ^State, t: ^Thread) {
	if doui.row(ui, {width = doui.grow(), align = .Center, gap = 4, padding = {0, 0, 0, 0}}) {
		if doui.box(ui, toolbar_box(MODELS[s.model])) {
			doui.text(
				ui,
				MODELS[s.model],
				{size = 13, color = doui.here(ui).hovered ? C_TEXT : C_TEXT_DIM, nowrap = true},
			)
			doui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		trigger := doui.interact(ui, ui.last_id)
		if doui.menu(ui, trigger, {side = .Top, width = 240}) {
			doui.menu_label(ui, "Model")
			for name, idx in MODELS {
				if doui.menu_item(ui, name, {checked = idx == s.model, key = u64(idx) + 1}) {
					s.model = idx
				}
			}
		}
		separator(ui, 1)

		if doui.box(ui, toolbar_box(s.plan ? "Plan" : "Build")) {
			hovered := doui.here(ui).hovered
			if s.plan {
				glyph(ui, .List, 11, C_ACCENT)
				if !s.narrow {
					doui.text(ui, "Plan", {size = 13, color = C_ACCENT, nowrap = true})
				}
			} else {
				glyph(ui, .Pencil, 11, hovered ? C_TEXT : C_MUTED)
				if !s.narrow {
					doui.text(ui, "Build", {size = 13, color = hovered ? C_TEXT : C_TEXT_DIM, nowrap = true})
				}
			}
		}
		if doui.interact(ui, ui.last_id).clicked {
			s.plan = !s.plan
		}
		separator(ui, 2)

		access := s.full_access ? "Full access" : "Supervised"
		if doui.box(ui, toolbar_box(access)) {
			hovered := doui.here(ui).hovered
			lock_color := s.full_access ? C_AMBER : hovered ? C_TEXT : C_MUTED
			glyph(ui, s.full_access ? .Lock_Open : .Lock, 11, lock_color)
			text_color := s.full_access ? C_TEXT_DIM : C_MUTED
			if !s.narrow {
				doui.text(ui, access, {size = 13, color = hovered ? C_TEXT : text_color, nowrap = true})
			}
		}
		if doui.interact(ui, ui.last_id).clicked {
			s.full_access = !s.full_access
		}

		doui.spacer(ui)

		running := t.status == .Running
		can_send := len(strings.trim_space(strings.to_string(s.composer))) > 0 && !running
		active := running || can_send
		fill := C_SELECTED
		if active {
			fill = C_TEXT
		}
		label := running ? "Stop" : "Send"
		if doui.box(
			ui,
			{
				width = doui.fixed(30),
				height = doui.fixed(30),
				dir = .Row,
				align = .Center,
				justify = .Center,
				radius = 15,
				fill = fill,
				hover = {fill = active ? C_TEXT_DIM : C_SELECTED},
				clickable = true,
				focusable = true,
				disabled = !active,
				cursor = active ? .Pointer : .Default,
				role = .Button,
				label = label,
			},
		) {
			if running {
				glyph(ui, .Stop, 13, C_BG)
			} else {
				glyph(ui, .Send, 13, can_send ? C_BG : C_FAINT)
			}
		}
		if doui.interact(ui, ui.last_id).clicked {
			if running {
				stop_sim(t, ui.time)
			} else if can_send {
				composer_send(ui, s, t)
			}
		}
	}
}

draw_below :: proc(ui: ^doui.Context, s: ^State) {
	if doui.row(ui, {width = doui.grow(), align = .Center}) {
		env := s.worktree ? "Worktree" : "Local"
		if doui.box(ui, toolbar_box(env)) {
			hovered := doui.here(ui).hovered
			glyph(ui, .Monitor, 11, hovered ? C_TEXT : C_MUTED)
			doui.text(ui, env, {size = 13, color = hovered ? C_TEXT : C_MUTED, nowrap = true})
			doui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		if doui.interact(ui, ui.last_id).clicked {
			s.worktree = !s.worktree
		}
		doui.spacer(ui)
		if doui.box(ui, toolbar_box("Branch")) {
			hovered := doui.here(ui).hovered
			glyph(ui, .Branch, 12, hovered ? C_TEXT : C_MUTED)
			doui.text(ui, "main", {size = 13, color = hovered ? C_TEXT : C_MUTED, nowrap = true})
			doui.icon(ui, .Chevron_Down, 11, C_MUTED)
		}
		if doui.interact(ui, ui.last_id).clicked {
			toast(ui, s, "Branch switching isn't wired up yet")
		}
	}
}
