package doui

Theme :: struct {
	dark:         bool,
	bg:           Color,
	fg:           Color,
	muted:        Color,
	muted_fg:     Color,
	border:       Color,
	input:        Color,
	ring:         Color,
	primary:      Color,
	primary_fg:   Color,
	primary_hover: Color,
	secondary:    Color,
	secondary_hover: Color,
	hover:        Color,
	danger:       Color,
	danger_hover: Color,
	danger_fg:    Color,
	popover:      Color,
	selection:    Color,
	overlay:      Color,
	shadow:       Color,
	thumb:        Color,
	scrollbar:    Color,
	radius:       f32,
	radius_sm:    f32,
	radius_lg:    f32,
	control_h:    f32,
	motion:       f32,
	text_size:    f32,
	small_size:   f32,
	font:         Font,
	font_medium:  Font,
	font_bold:    Font,
	font_mono:    Font,
	font_italic:  Font,
	font_bold_italic: Font,
}

theme_light :: proc() -> Theme {
	return {
		dark = false,
		bg = rgb(0xffffff),
		fg = rgb(0x09090b),
		muted = rgb(0xf4f4f5),
		muted_fg = rgb(0x71717a),
		border = rgb(0xe4e4e7),
		input = rgb(0xd4d4d8),
		ring = rgb(0x3b82f6),
		primary = rgb(0x18181b),
		primary_fg = rgb(0xfafafa),
		primary_hover = rgb(0x3f3f46),
		secondary = rgb(0xf4f4f5),
		secondary_hover = rgb(0xe4e4e7),
		hover = {0, 0, 0, 12},
		danger = rgb(0xdc2626),
		danger_hover = rgb(0xb91c1c),
		danger_fg = rgb(0xffffff),
		popover = rgb(0xffffff),
		selection = rgb(0xbfdbfe),
		overlay = rgb(0x000000, 110),
		shadow = rgb(0x000000, 40),
		thumb = rgb(0xffffff),
		scrollbar = rgb(0x000000, 70),
		radius = 6,
		radius_sm = 4,
		radius_lg = 10,
		control_h = 32,
		motion = 0.15,
		text_size = 14,
		small_size = 12,
	}
}

theme_dark :: proc() -> Theme {
	t := theme_light()
	t.dark = true
	t.bg = rgb(0x09090b)
	t.fg = rgb(0xfafafa)
	t.muted = rgb(0x27272a)
	t.muted_fg = rgb(0xa1a1aa)
	t.border = rgb(0x27272a)
	t.input = rgb(0x3f3f46)
	t.ring = rgb(0x3b82f6)
	t.primary = rgb(0xfafafa)
	t.primary_fg = rgb(0x18181b)
	t.primary_hover = rgb(0xd4d4d8)
	t.secondary = rgb(0x27272a)
	t.secondary_hover = rgb(0x3f3f46)
	t.hover = {255, 255, 255, 18}
	t.danger = rgb(0xdc2626)
	t.danger_hover = rgb(0xef4444)
	t.popover = rgb(0x18181b)
	t.selection = rgb(0x1e40af)
	t.overlay = rgb(0x000000, 150)
	t.shadow = rgb(0x000000, 120)
	t.thumb = rgb(0xfafafa)
	t.scrollbar = rgb(0xffffff, 80)
	return t
}

set_theme :: proc(ui: ^Context, t: Theme) {
	fonts := [6]Font{ui.theme.font, ui.theme.font_medium, ui.theme.font_bold, ui.theme.font_mono, ui.theme.font_italic, ui.theme.font_bold_italic}
	ui.theme = t
	if ui.theme.font == 0 do ui.theme.font = fonts[0]
	if ui.theme.font_medium == 0 do ui.theme.font_medium = fonts[1]
	if ui.theme.font_bold == 0 do ui.theme.font_bold = fonts[2]
	if ui.theme.font_mono == 0 do ui.theme.font_mono = fonts[3]
	if ui.theme.font_italic == 0 do ui.theme.font_italic = fonts[4]
	if ui.theme.font_bold_italic == 0 do ui.theme.font_bold_italic = fonts[5]
}

resolve_font :: proc(ui: ^Context, s: Text_Style) -> Font {
	if s.font != 0 do return s.font
	t := &ui.theme
	if s.mono && t.font_mono != 0 do return t.font_mono
	if s.italic {
		if s.weight == .Bold && t.font_bold_italic != 0 do return t.font_bold_italic
		if s.weight != .Bold && t.font_italic != 0 do return t.font_italic
	}
	#partial switch s.weight {
	case .Medium:
		if t.font_medium != 0 do return t.font_medium
	case .Bold:
		if t.font_bold != 0 do return t.font_bold
		if t.font_medium != 0 do return t.font_medium
	}
	return t.font
}

line_height_of :: proc(s: Text_Style) -> f32 {
	if s.line_height > 0 do return s.line_height
	return f32(int(s.size * 1.43 + 0.5))
}

merge_style :: proc(parent, child: Text_Style) -> Text_Style {
	r := parent
	if child.font != 0 do r.font = child.font
	if child.size != 0 do r.size = child.size
	if child.color.a != 0 do r.color = child.color
	if child.weight != .Inherit do r.weight = child.weight
	if child.line_height != 0 do r.line_height = child.line_height
	if child.mono do r.mono = true
	if child.italic do r.italic = true
	return r
}
