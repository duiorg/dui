package t3

import "core:fmt"
import "core:strings"
import "libs:doui"

C_BG :: doui.Color{0x0B, 0x0B, 0x0C, 255}
C_SIDEBAR :: doui.Color{0x11, 0x11, 0x13, 255}
C_CARD :: doui.Color{0x18, 0x18, 0x1B, 255}
C_BORDER :: doui.Color{0x27, 0x27, 0x2A, 255}
C_BORDER_HI :: doui.Color{0x3A, 0x3A, 0x41, 255}
C_HOVER :: doui.Color{0x1C, 0x1C, 0x20, 255}
C_SELECTED :: doui.Color{0x23, 0x23, 0x28, 255}
C_CODE_BG :: doui.Color{0x10, 0x10, 0x12, 255}
C_INLINE_CODE :: doui.Color{0x24, 0x24, 0x2A, 255}
C_CODE_TEXT :: doui.Color{0xD8, 0xD8, 0xE0, 255}
C_TEXT :: doui.Color{0xED, 0xED, 0xEF, 255}
C_TEXT_DIM :: doui.Color{0xB4, 0xB4, 0xBC, 255}
C_MUTED :: doui.Color{0x8B, 0x8B, 0x93, 255}
C_FAINT :: doui.Color{0x5C, 0x5C, 0x66, 255}
C_ACCENT :: doui.Color{0x7C, 0x8C, 0xFF, 255}
C_GREEN :: doui.Color{0x3F, 0xB9, 0x50, 255}
C_RED :: doui.Color{0xF8, 0x51, 0x49, 255}
C_AMBER :: doui.Color{0xD2, 0x99, 0x22, 255}
C_ADD_BG :: doui.Color{0x3F, 0xB9, 0x50, 30}
C_DEL_BG :: doui.Color{0xF8, 0x51, 0x49, 30}
C_HUNK_BG :: doui.Color{0x7C, 0x8C, 0xFF, 22}

HEADER_H :: 52
COL_MAX :: 768
DIFF_W :: 460
SIDEBAR_MIN :: 200
SIDEBAR_MAX :: 420
NARROW_W :: 720

MODELS := [?]string{"Claude Opus 5.5", "Claude Sonnet 5.5", "Claude Haiku 5.5", "GPT-5.5 Codex"}

State :: struct {
	projects:       [dynamic]^Project,
	selected:       ^Thread,
	scripts:        []Script,
	script_next:    int,
	sidebar_w:      f32,
	sidebar_open:   bool,
	narrow:         bool,
	resizing:       bool,
	resize_grab:    f32,
	diff_open:      bool,
	search:         strings.Builder,
	search_id:      doui.Id,
	composer:       strings.Builder,
	composer_id:    doui.Id,
	focus_composer: bool,
	model:          int,
	plan:           bool,
	full_access:    bool,
	worktree:       bool,
	toast:          string,
	toast_at:       f64,
	themed:         bool,
}

toast :: proc(ui: ^doui.Context, s: ^State, text: string) {
	delete(s.toast)
	s.toast = strings.clone(text)
	s.toast_at = ui.time
}

apply_theme :: proc(ui: ^doui.Context) {
	theme := ui.theme
	theme.bg = C_BG
	theme.fg = C_TEXT
	theme.muted = C_CARD
	theme.muted_fg = C_MUTED
	theme.border = C_BORDER
	theme.input = C_BORDER_HI
	theme.ring = C_ACCENT
	theme.popover_bg = C_CARD
	theme.hover = C_HOVER
	theme.secondary = C_CARD
	theme.secondary_hover = C_HOVER
	theme.selection = doui.Color{0x7C, 0x8C, 0xFF, 90}
	theme.text_size = 14
	doui.theme_styles(&theme)
	theme.button.radius = 6
	theme.button.variants[.Ghost] = {
		text       = C_MUTED,
		hover      = C_HOVER,
		hover_text = C_TEXT,
	}
	doui.set_theme(ui, theme)
}

button_box :: proc(label: string, active := false, ghost := false, key: u64 = 0) -> doui.Box {
	fill := C_CARD
	border := C_BORDER
	if active {
		fill = C_SELECTED
		border = C_BORDER_HI
	}
	if ghost {
		border = {}
		if !active {
			fill = {}
		}
	}
	return {
		dir = .Row,
		align = .Center,
		gap = 6,
		height = doui.fixed(30),
		padding = {10, 0, 10, 0},
		radius = 8,
		fill = fill,
		border = border,
		border_width = 1,
		hover = {fill = active ? C_SELECTED : C_HOVER},
		clickable = true,
		focusable = true,
		cursor = .Pointer,
		role = .Button,
		label = label,
		key = key,
	}
}

icon_button :: proc(
	ui: ^doui.Context,
	g: Glyph,
	label: string,
	size: f32 = 28,
	key: u64 = 0,
	loc := #caller_location,
) -> bool {
	style := ui.theme.button
	style.sizes[.Icon] = {size, 0}
	if doui.button_box_begin(ui, {variant = .Ghost, size = .Icon, label = label, key = key, style = &style}, loc) {
		glyph(ui, g, 14, doui.here(ui).hovered ? C_TEXT : C_MUTED)
	}
	return doui.interact(ui, ui.last_id).clicked
}

side_pad :: proc(s: ^State) -> f32 {
	return s.narrow ? 12 : 24
}

plural :: proc(n: int, word: string) -> string {
	return fmt.tprintf("%d %s%s", n, word, n == 1 ? "" : "s")
}

handle_shortcuts :: proc(ui: ^doui.Context, s: ^State) {
	cmd := doui.primary_mod(ui)
	if doui.shortcut(ui, {cmd}, .N) {
		new_thread(s, s.selected.project)
	}
	if doui.shortcut(ui, {cmd}, .B) {
		s.sidebar_open = !s.sidebar_open
	}
	if doui.shortcut(ui, {cmd}, .D) {
		s.diff_open = !s.diff_open
	}
	if doui.shortcut(ui, {cmd}, .K) {
		s.sidebar_open = true
		if s.search_id != 0 {
			doui.focus(ui, s.search_id)
		}
	}
	if s.focus_composer && s.composer_id != 0 {
		doui.focus(ui, s.composer_id)
		s.focus_composer = false
	}
	if ui.focus == 0 && s.composer_id != 0 {
		for event in ui.events {
			if event.kind == .Text && !event.handled {
				doui.focus(ui, s.composer_id)
				break
			}
		}
	}
}

update_sims :: proc(ui: ^doui.Context, s: ^State) {
	for p in s.projects {
		for t in p.threads {
			at := update_sim(s, t, ui.time)
			if at > 0 && at <= ui.time {
				ui.dirty = true
			} else if at > 0 {
				doui.wake(ui, at)
			}
		}
	}
}

draw_toast :: proc(ui: ^doui.Context, s: ^State) {
	age := ui.time - s.toast_at
	visible := len(s.toast) > 0 && age < 2.6
	if visible {
		doui.wake(ui, s.toast_at + 2.6)
	}
	if doui.box(
		ui,
		{position = .Absolute, offset = {0, HEADER_H + 14}, width = doui.grow(), dir = .Row, justify = .Center},
	) {
		if doui.presence(
			ui,
			visible,
			{
				from = {translate = {0, -8}},
				timing = {duration = 0.18},
				dir = .Row,
				align = .Center,
				gap = 8,
				height = doui.fixed(36),
				padding = {14, 0, 16, 0},
				radius = 10,
				fill = C_CARD,
				border = C_BORDER_HI,
				border_width = 1,
				shadow = {color = {0, 0, 0, 90}, offset = {0, 6}, blur = 18},
				role = .Group,
			},
		) {
			glyph(ui, .Dot, 12, C_GREEN)
			doui.text(ui, s.toast, {size = 13, nowrap = true})
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if !s.themed {
		apply_theme(ui)
		s.themed = true
	}
	narrow := ui.size.x < NARROW_W
	if narrow != s.narrow {
		s.narrow = narrow
		s.sidebar_open = !narrow
		s.diff_open = false
	}
	update_sims(ui, s)
	handle_shortcuts(ui, s)

	if doui.row(ui, {width = doui.grow(), height = doui.grow(), fill = C_BG}) {
		if !narrow {
			draw_sidebar(ui, s)
		}
		if !narrow || !s.diff_open {
			if doui.column(ui, {width = doui.grow(), height = doui.grow(), clip = true}) {
				draw_header(ui, s, s.selected)
				draw_timeline(ui, s, s.selected)
				draw_composer(ui, s, s.selected)
				draw_toast(ui, s)
			}
		}
		draw_diff_panel(ui, s, s.selected)
		if narrow {
			draw_sidebar_overlay(ui, s)
		}
	}
}

state_init :: proc(state: ^State) {
	state.sidebar_w = 268
	state.sidebar_open = true
	state.full_access = true
	data_init(state)
	state.focus_composer = true
}
