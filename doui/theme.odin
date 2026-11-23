package doui

Theme :: struct {
	dark:             bool,
	bg:               Color,
	fg:               Color,
	muted:            Color,
	muted_fg:         Color,
	border:           Color,
	input:            Color,
	ring:             Color,
	primary:          Color,
	primary_fg:       Color,
	primary_hover:    Color,
	secondary:        Color,
	secondary_hover:  Color,
	hover:            Color,
	danger:           Color,
	danger_hover:     Color,
	danger_fg:        Color,
	popover:          Color,
	selection:        Color,
	overlay:          Color,
	shadow:           Color,
	thumb:            Color,
	scrollbar:        Color,
	radius:           f32,
	radius_sm:        f32,
	radius_lg:        f32,
	control_h:        f32,
	motion:           f32,
	transition:       Transition,
	text_size:        f32,
	small_size:       f32,
	font:             Font,
	font_medium:      Font,
	font_bold:        Font,
	font_mono:        Font,
	font_italic:      Font,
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
		motion = 1,
		transition = {duration = 0.15, ease = EASE_OUT},
		text_size = 14,
		small_size = 12,
	}
}

theme_dark :: proc() -> Theme {
	theme := theme_light()
	theme.dark = true
	theme.bg = rgb(0x09090b)
	theme.fg = rgb(0xfafafa)
	theme.muted = rgb(0x27272a)
	theme.muted_fg = rgb(0xa1a1aa)
	theme.border = rgb(0x27272a)
	theme.input = rgb(0x3f3f46)
	theme.ring = rgb(0x3b82f6)
	theme.primary = rgb(0xfafafa)
	theme.primary_fg = rgb(0x18181b)
	theme.primary_hover = rgb(0xd4d4d8)
	theme.secondary = rgb(0x27272a)
	theme.secondary_hover = rgb(0x3f3f46)
	theme.hover = {255, 255, 255, 18}
	theme.danger = rgb(0xdc2626)
	theme.danger_hover = rgb(0xef4444)
	theme.popover = rgb(0x18181b)
	theme.selection = rgb(0x1e40af)
	theme.overlay = rgb(0x000000, 150)
	theme.shadow = rgb(0x000000, 120)
	theme.thumb = rgb(0xfafafa)
	theme.scrollbar = rgb(0xffffff, 80)
	return theme
}

set_theme :: proc(ui: ^Context, theme: Theme) {
	old_fonts := ui.theme
	ui.theme = theme

	if ui.theme.font == 0 {
		ui.theme.font = old_fonts.font
	}
	if ui.theme.font_medium == 0 {
		ui.theme.font_medium = old_fonts.font_medium
	}
	if ui.theme.font_bold == 0 {
		ui.theme.font_bold = old_fonts.font_bold
	}
	if ui.theme.font_mono == 0 {
		ui.theme.font_mono = old_fonts.font_mono
	}
	if ui.theme.font_italic == 0 {
		ui.theme.font_italic = old_fonts.font_italic
	}
	if ui.theme.font_bold_italic == 0 {
		ui.theme.font_bold_italic = old_fonts.font_bold_italic
	}
}

resolve_font :: proc(ui: ^Context, style: Text_Style) -> Font {
	if style.font != 0 {
		return style.font
	}

	theme := &ui.theme
	if style.mono && theme.font_mono != 0 {
		return theme.font_mono
	}

	if style.italic {
		if style.weight == .Bold && theme.font_bold_italic != 0 {
			return theme.font_bold_italic
		}
		if style.weight != .Bold && theme.font_italic != 0 {
			return theme.font_italic
		}
	}

	#partial switch style.weight {
	case .Medium:
		if theme.font_medium != 0 {
			return theme.font_medium
		}
	case .Bold:
		if theme.font_bold != 0 {
			return theme.font_bold
		}
		if theme.font_medium != 0 {
			return theme.font_medium
		}
	}
	return theme.font
}

line_height_of :: proc(style: Text_Style) -> f32 {
	if style.line_height > 0 {
		return style.line_height
	}
	return f32(int(style.size * 1.43 + 0.5))
}

merge_style :: proc(parent, child: Text_Style) -> Text_Style {
	merged := parent
	if child.font != 0 {
		merged.font = child.font
	}
	if child.size != 0 {
		merged.size = child.size
	}
	if child.color.a != 0 {
		merged.color = child.color
	}
	if child.weight != .Inherit {
		merged.weight = child.weight
	}
	if child.line_height != 0 {
		merged.line_height = child.line_height
	}
	if child.mono {
		merged.mono = true
	}
	if child.italic {
		merged.italic = true
	}
	if child.dir != .Auto {
		merged.dir = child.dir
	}
	return merged
}
