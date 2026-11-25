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
	popover_bg:       Color,
	selection:        Color,
	overlay:          Color,
	shadow:           Color,
	thumb:            Color,
	scrollbar_thumb:  Color,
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
	focus_ring:       Focus_Ring,
	button:           Button_Style,
	checkbox:         Check_Style,
	toggle:           Switch_Style,
	radio:            Radio_Style,
	slider:           Slider_Style,
	progress:         Progress_Style,
	badge:            Badge_Style,
	kbd:              Kbd_Style,
	card:             Card_Style,
	link:             Link_Style,
	disclosure:       Disclosure_Style,
	menu:             Menu_Style,
	menubar:          Menubar_Style,
	popover:          Popover_Style,
	dialog:           Dialog_Style,
	tooltip:          Tooltip_Style,
	listbox:          Listbox_Style,
	select:           Select_Style,
	combobox:         Combobox_Style,
	tabs:             Tabs_Style,
	field:            Field_Style,
	scrollbar:        Scrollbar_Style,
	texts:            Text_Styles,
	divider:          Divider_Style,
	icon_size:        f32,
	drag:             Drag_Style,
}

Text_Styles :: struct {
	label:     Text_Style,
	muted:     Text_Style,
	heading:   Text_Style,
	selection: Color,
}

Divider_Style :: struct {
	color: Color,
	width: f32,
}

Drag_Style :: struct {
	fade: f32,
	lift: Look,
}

Surface :: struct {
	fill:         Color,
	border:       Color,
	border_width: f32,
	radius:       f32,
	shadow:       Shadow,
	padding:      Pad,
}

Focus_Ring :: struct {
	color:  Color,
	width:  f32,
	offset: f32,
}

Variant_Look :: struct {
	fill:          Color,
	border:        Color,
	border_width:  f32,
	text:          Color,
	hover:         Color,
	hover_text:    Color,
	pressed:       Color,
	selected:      Color,
	selected_text: Color,
}

Button_Metrics :: struct {
	height:  f32,
	padding: f32,
}

Button_Style :: struct {
	variants:  [Variant]Variant_Look,
	sizes:     [Button_Size]Button_Metrics,
	selected:  Color,
	disabled:  Look,
	radius:    f32,
	gap:       f32,
	icon_size: f32,
	text:      Text_Style,
}

Check_Style :: struct {
	size:         f32,
	radius:       f32,
	gap:          f32,
	border_width: f32,
	fill:         Color,
	border:       Color,
	on_fill:      Color,
	on_border:    Color,
	mark:         Color,
	ring:         Shadow,
	tick:         Icon,
	tick_svg:     string,
	tick_inset:   f32,
	disabled:     Check_Look,
	disabled_on:  Check_Look,
}

Check_Look :: struct {
	fill:   Color,
	border: Color,
	mark:   Color,
	text:   Color,
}

Switch_Style :: struct {
	width:       f32,
	height:      f32,
	radius:      f32,
	gap:         f32,
	inset:       f32,
	knob_radius: f32,
	off:         Color,
	on:          Color,
	knob:        Color,
	knob_shadow: Shadow,
	ring:        Shadow,
}

Radio_Style :: struct {
	size:         f32,
	radius:       f32,
	gap:          f32,
	border_width: f32,
	dot_scale:    f32,
	dot_radius:   f32,
	column_gap:   f32,
	row_gap:      f32,
	fill:         Color,
	border:       Color,
	on_border:    Color,
	dot:          Color,
	ring:         Shadow,
}

Slider_Style :: struct {
	height:             f32,
	track_height:       f32,
	track_radius:       f32,
	thumb_size:         f32,
	thumb_radius:       f32,
	thumb_border_width: f32,
	ring_spread:        f32,
	track:              Color,
	fill:               Color,
	thumb:              Color,
	thumb_border:       Color,
	ring:               Color,
	thumb_shadow:       Shadow,
}

Progress_Style :: struct {
	height: f32,
	radius: f32,
	track:  Color,
	fill:   Color,
}

Badge_Style :: struct {
	variants: [Variant]Variant_Look,
	padding:  Pad,
	radius:   f32,
	text:     Text_Style,
}

Kbd_Style :: struct {
	surface: Surface,
	text:    Text_Style,
}

Card_Style :: struct {
	surface: Surface,
	gap:     f32,
}

Link_Style :: struct {
	color:     Color,
	hover:     Color,
	underline: f32,
}

Disclosure_Style :: struct {
	padding:      Pad,
	radius:       f32,
	gap:          f32,
	hover:        Color,
	chevron:      Color,
	chevron_size: f32,
	title:        Text_Style,
	body_padding: Pad,
	body_gap:     f32,
}

Menu_Style :: struct {
	panel:            Surface,
	min_width:        f32,
	offset:           f32,
	context_offset:   f32,
	submenu_offset:   f32,
	item_height:      f32,
	item_padding:     Pad,
	item_radius:      f32,
	item_gap:         f32,
	item_text:        Text_Style,
	highlight:        Color,
	danger:           Color,
	disabled:         Color,
	icon_size:        f32,
	icon:             Color,
	icon_hover:       Color,
	chevron:          Color,
	chevron_size:     f32,
	shortcut:         Text_Style,
	check_trailing:   bool,
	check:            Color,
	tick_svg:         string,
	tick_inset:       f32,
	separator:        Color,
	separator_width:  f32,
	separator_px:     f32,
	separator_before: f32,
	separator_after:  f32,
	label_padding:    Pad,
	label:            Text_Style,
	placement:        Placement,
}

Menubar_Style :: struct {
	bar:             Surface,
	gap:             f32,
	trigger_padding: Pad,
	trigger_radius:  f32,
	trigger_text:    Text_Style,
	hover:           Color,
	open:            Color,
}

Popover_Style :: struct {
	surface:   Surface,
	gap:       f32,
	offset:    f32,
	placement: Placement,
}

Dialog_Style :: struct {
	scrim:         Color,
	scrim_padding: f32,
	slide:         f32,
	width:         f32,
	panel:         Surface,
	gap:           f32,
	header_gap:    f32,
	title_gap:     f32,
	title:         Text_Style,
	description:   Text_Style,
	close_size:    f32,
	close_radius:  f32,
	close_inset:   f32,
	close_hover:   Color,
	close_icon:    Color,
}

Tooltip_Style :: struct {
	surface:   Surface,
	text:      Text_Style,
	max_width: f32,
	offset:    f32,
	delay:     f64,
	grace:     f64,
}

Option_Style :: struct {
	padding:    Pad,
	radius:     f32,
	gap:        f32,
	icon_size:  f32,
	check_size: f32,
	selected:   Color,
	highlight:  Color,
	hover:      Color,
	hint:       Text_Style,
}

Listbox_Style :: struct {
	surface: Surface,
	option:  Option_Style,
}

Select_Style :: struct {
	trigger:      Variant_Look,
	width:        f32,
	height:       f32,
	padding:      Pad,
	radius:       f32,
	gap:          f32,
	placeholder:  Color,
	chevron:      Color,
	chevron_size: f32,
	popup:        Surface,
	offset:       f32,
	max_height:   f32,
	option:       Option_Style,
}

Combobox_Style :: struct {
	width:         f32,
	popup:         Surface,
	offset:        f32,
	max_height:    f32,
	empty:         Color,
	empty_padding: Pad,
	option:        Option_Style,
}

Tabs_Style :: struct {
	list:            Surface,
	list_gap:        f32,
	panel_gap:       f32,
	tab_padding:     Pad,
	tab_radius:      f32,
	text:            Text_Style,
	hover_text:      Color,
	selected_text:   Color,
	selected_fill:   Color,
	selected_shadow: Shadow,
}

Field_Style :: struct {
	height:              f32,
	padding:             Pad,
	radius:              f32,
	border_width:        f32,
	fill:                Color,
	border:              Color,
	hover_fill:          Color,
	hover_border:        Color,
	focus_fill:          Color,
	focus_border:        Color,
	invalid_border:      Color,
	ring:                Color,
	invalid_ring:        Color,
	ring_spread:         f32,
	text:                Text_Style,
	align:               Align,
	gap:                 f32,
	adornment:           Color,
	placeholder:         Color,
	caret:               Color,
	caret_width:         f32,
	selection:           Color,
	selection_unfocused: Color,
	selection_radius:    f32,
	selection_pad:       f32,
}

Scrollbar_Style :: struct {
	thumb:              Color,
	thumb_hover:        Color,
	band:               Color,
	width:              f32,
	active_width:       f32,
	field_width:        f32,
	field_active_width: f32,
	track_width:        f32,
	inset:              f32,
	end_inset:          f32,
	min_thumb:          f32,
	visible_for:        f32,
	fade:               f32,
	on_hover:           bool,
	rounded:            bool,
	smooth:             f32,
}

@(private)
surface_box :: proc(box: ^Box, surface: Surface) {
	box.fill = surface.fill
	box.border = surface.border
	box.border_width = surface.border_width
	box.radius = surface.radius
	box.shadow = surface.shadow
	box.padding = surface.padding
}

@(private)
palette_light :: proc() -> Theme {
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
		popover_bg = rgb(0xffffff),
		selection = rgb(0xbfdbfe),
		overlay = rgb(0x000000, 110),
		shadow = rgb(0x000000, 40),
		thumb = rgb(0xffffff),
		scrollbar_thumb = rgb(0x000000, 70),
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

theme_light :: proc() -> Theme {
	theme := palette_light()
	theme_styles(&theme)
	return theme
}

theme_dark :: proc() -> Theme {
	theme := palette_light()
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
	theme.popover_bg = rgb(0x18181b)
	theme.selection = rgb(0x1e40af)
	theme.overlay = rgb(0x000000, 150)
	theme.shadow = rgb(0x000000, 120)
	theme.thumb = rgb(0xfafafa)
	theme.scrollbar_thumb = rgb(0xffffff, 80)
	theme_styles(&theme)
	return theme
}

theme_plain :: proc() -> Theme {
	theme := Theme {
		bg = rgb(0xffffff),
		fg = rgb(0x1a1a1a),
		muted = rgb(0xf2f2f2),
		muted_fg = rgb(0x6b6b6b),
		border = rgb(0xc8c8c8),
		input = rgb(0x8f8f8f),
		ring = rgb(0x0a64d6),
		primary = rgb(0x1a1a1a),
		primary_fg = rgb(0xffffff),
		primary_hover = rgb(0x404040),
		secondary = rgb(0xf2f2f2),
		secondary_hover = rgb(0xe0e0e0),
		hover = {0, 0, 0, 16},
		danger = rgb(0xc62828),
		danger_hover = rgb(0xa31f1f),
		danger_fg = rgb(0xffffff),
		popover_bg = rgb(0xffffff),
		selection = rgb(0xb3d4fc),
		overlay = rgb(0x000000, 80),
		shadow = {},
		thumb = rgb(0xffffff),
		scrollbar_thumb = rgb(0x000000, 90),
		control_h = 28,
		motion = 1,
		transition = {duration = 0.15, ease = EASE_OUT},
		text_size = 14,
		small_size = 12,
	}
	theme_styles(&theme)

	theme.focus_ring.offset = 2
	for &look, variant in theme.button.variants {
		look = {
			border       = theme.input,
			border_width = 1,
			hover        = theme.hover,
			pressed      = theme.secondary_hover,
		}
		#partial switch variant {
		case .Primary:
			look.border = theme.fg
		case .Ghost:
			look.border_width = 0
			look.border = {}
		case .Danger:
			look.border = theme.danger
			look.text = theme.danger
		case .Link:
			look = {
				text = theme.ring,
			}
		}
	}
	theme.button.sizes = {
		.Medium = {28, 10},
		.Small  = {24, 8},
		.Large  = {34, 14},
		.Icon   = {28, 0},
	}
	theme.button.text = {}

	theme.checkbox.on_fill = {}
	theme.checkbox.on_border = theme.fg
	theme.checkbox.mark = theme.fg
	theme.toggle.on = theme.fg
	theme.toggle.radius = 0
	theme.toggle.knob_radius = 0
	theme.toggle.knob_shadow = {}
	theme.radio.on_border = theme.fg
	theme.radio.dot = theme.fg
	theme.slider.thumb_radius = 0
	theme.slider.track_radius = 0
	theme.slider.thumb_shadow = {}
	theme.slider.thumb_border_width = 1
	theme.slider.fill = theme.fg
	theme.slider.track = theme.border
	theme.progress.fill = theme.fg
	theme.progress.track = theme.muted

	theme.badge.variants = theme.button.variants
	theme.badge.text = {
		size = theme.small_size,
	}
	theme.kbd.surface.fill = {}
	theme.card.surface.fill = {}
	theme.card.surface.padding = all(16)
	theme.disclosure.title = {}
	theme.menubar.trigger_text = {}
	theme.tabs.text = {
		color = theme.muted_fg,
	}
	theme.tabs.list.fill = {}
	theme.tabs.list.border = theme.border
	theme.tabs.list.border_width = 1
	theme.tabs.selected_fill = theme.secondary_hover

	theme.tooltip.surface.fill = theme.bg
	theme.tooltip.surface.border = theme.input
	theme.tooltip.surface.border_width = 1
	theme.tooltip.text.color = theme.fg
	theme.dialog.title = {
		size   = 16,
		weight = .Bold,
	}

	theme.field.ring = theme.ring
	theme.field.invalid_ring = theme.danger
	theme.field.ring_spread = 1

	plain_surfaces(&theme)
	return theme
}

@(private)
plain_surfaces :: proc(theme: ^Theme) {
	surfaces := [?]^Surface {
		&theme.kbd.surface,
		&theme.card.surface,
		&theme.menu.panel,
		&theme.menubar.bar,
		&theme.popover.surface,
		&theme.dialog.panel,
		&theme.tooltip.surface,
		&theme.listbox.surface,
		&theme.select.popup,
		&theme.combobox.popup,
		&theme.tabs.list,
	}
	for surface in surfaces {
		surface.radius = 0
		surface.shadow = {}
	}

	theme.button.radius = 0
	theme.checkbox.radius = 0
	theme.badge.radius = 0
	theme.progress.radius = 0
	theme.disclosure.radius = 0
	theme.menu.item_radius = 0
	theme.menubar.trigger_radius = 0
	theme.dialog.close_radius = 0
	theme.listbox.option.radius = 0
	theme.select.option.radius = 0
	theme.select.radius = 0
	theme.combobox.option.radius = 0
	theme.tabs.tab_radius = 0
	theme.tabs.selected_shadow = {}
	theme.field.radius = 0
	theme.scrollbar.rounded = false
}

theme_styles :: proc(theme: ^Theme) {
	t := theme

	t.focus_ring = {
		color  = t.ring,
		width  = 2,
		offset = 3,
	}

	variants: [Variant]Variant_Look
	variants[.Default] = {
		fill         = t.bg,
		border       = t.input,
		border_width = 1,
		hover        = t.hover,
		pressed      = t.secondary_hover,
	}
	variants[.Outline] = variants[.Default]
	variants[.Primary] = {
		fill  = t.primary,
		text  = t.primary_fg,
		hover = t.primary_hover,
	}
	variants[.Secondary] = {
		fill  = t.secondary,
		hover = t.secondary_hover,
	}
	variants[.Ghost] = {
		hover   = t.hover,
		pressed = t.secondary_hover,
	}
	variants[.Danger] = {
		fill  = t.danger,
		text  = t.danger_fg,
		hover = t.danger_hover,
	}
	variants[.Link] = {
		text = t.ring,
	}

	t.button = {
		variants = variants,
		sizes = {.Medium = {t.control_h, 14}, .Small = {28, 10}, .Large = {40, 20}, .Icon = {t.control_h, 0}},
		selected = t.secondary_hover,
		radius = t.radius,
		gap = 6,
		icon_size = 16,
		text = {weight = .Medium},
	}

	control_ring := Shadow {
		color  = t.ring,
		spread = 2,
	}
	t.checkbox = {
		size         = 16,
		radius       = 4,
		gap          = 8,
		border_width = 1,
		fill         = t.bg,
		border       = t.input,
		on_fill      = t.primary,
		on_border    = t.primary,
		mark         = t.primary_fg,
		ring         = control_ring,
	}
	t.toggle = {
		width = 36,
		height = 20,
		radius = 10,
		gap = 8,
		inset = 2,
		knob_radius = 8,
		off = t.input,
		on = t.primary,
		knob = t.bg,
		knob_shadow = {color = t.shadow, offset = {0, 1}, blur = 3},
		ring = control_ring,
	}
	t.radio = {
		size         = 16,
		radius       = 8,
		gap          = 8,
		border_width = 1,
		dot_scale    = 0.5,
		dot_radius   = 4,
		column_gap   = 10,
		row_gap      = 16,
		fill         = t.bg,
		border       = t.input,
		on_border    = t.primary,
		dot          = t.primary,
		ring         = control_ring,
	}
	t.slider = {
		height = 20,
		track_height = 6,
		track_radius = 3,
		thumb_size = 16,
		thumb_radius = 8,
		thumb_border_width = 2,
		ring_spread = 4,
		track = t.secondary_hover,
		fill = t.primary,
		thumb = t.bg,
		thumb_border = t.primary,
		ring = with_alpha(t.ring, 70),
		thumb_shadow = {color = t.shadow, offset = {0, 1}, blur = 3},
	}
	t.progress = {
		height = 8,
		radius = 4,
		track  = t.secondary_hover,
		fill   = t.primary,
	}
	t.badge = {
		variants = variants,
		padding = {8, 2, 8, 2},
		radius = 999,
		text = {size = t.small_size, weight = .Medium},
	}
	t.kbd = {
		surface = {padding = {6, 1, 6, 1}, radius = 4, fill = t.muted, border = t.border, border_width = 1},
		text = {size = t.small_size, mono = true, color = t.muted_fg},
	}
	t.card = {
		surface = {
			padding = all(20),
			fill = t.bg,
			border = t.border,
			border_width = 1,
			radius = t.radius_lg,
			shadow = {color = with_alpha(t.shadow, t.shadow.a / 3), offset = {0, 1}, blur = 3},
		},
		gap = 12,
	}
	t.link = {
		color     = t.ring,
		hover     = t.primary_hover,
		underline = 1,
	}
	t.disclosure = {
		padding = {4, 6, 4, 6},
		radius = t.radius_sm,
		gap = 6,
		hover = t.hover,
		chevron = t.muted_fg,
		chevron_size = 14,
		title = {weight = .Medium},
		body_padding = {24, 4, 0, 4},
		body_gap = 8,
	}

	popup := Surface {
		fill = t.popover_bg,
		border = t.border,
		border_width = 1,
		radius = t.radius,
		shadow = {color = t.shadow, offset = {0, 4}, blur = 16},
		padding = all(4),
	}
	t.menu = {
		panel = popup,
		min_width = 180,
		offset = 4,
		context_offset = 2,
		submenu_offset = 2,
		item_height = 30,
		item_padding = {8, 0, 8, 0},
		item_radius = t.radius_sm,
		item_gap = 8,
		highlight = t.hover,
		danger = t.danger,
		icon_size = 16,
		chevron = t.muted_fg,
		chevron_size = 14,
		shortcut = {color = t.muted_fg, size = t.small_size},
		separator = t.border,
		separator_width = 1,
		separator_after = 4,
		label_padding = {8, 6, 8, 4},
		label = {size = t.small_size, weight = .Medium, color = t.muted_fg},
	}
	t.menubar = {
		bar = {padding = all(4), border = t.border, border_width = 1, radius = t.radius},
		gap = 2,
		trigger_padding = {10, 4, 10, 4},
		trigger_radius = t.radius_sm,
		trigger_text = {weight = .Medium},
		hover = t.hover,
		open = t.hover,
	}

	popover_surface := popup
	popover_surface.padding = all(16)
	t.popover = {
		surface = popover_surface,
		gap     = 8,
		offset  = 6,
	}
	t.dialog = {
		scrim = t.overlay,
		scrim_padding = 16,
		slide = 24,
		width = 440,
		panel = {
			padding = all(24),
			fill = t.bg,
			border = t.border,
			border_width = 1,
			radius = t.radius_lg,
			shadow = {color = t.shadow, offset = {0, 10}, blur = 30},
		},
		gap = 16,
		header_gap = 8,
		title_gap = 6,
		title = {size = 18, weight = .Bold},
		description = {color = t.muted_fg},
		close_size = 24,
		close_radius = t.radius_sm,
		close_inset = 4,
		close_hover = t.hover,
		close_icon = t.muted_fg,
	}
	t.tooltip = {
		surface = {padding = {8, 5, 8, 5}, fill = t.primary, radius = t.radius_sm},
		text = {color = t.primary_fg, size = t.small_size},
		max_width = 280,
		offset = 6,
		delay = 0.5,
		grace = 0.4,
	}

	option := Option_Style {
		padding = {8, 6, 8, 6},
		radius = t.radius_sm,
		gap = 8,
		icon_size = 16,
		check_size = 14,
		selected = t.secondary_hover,
		highlight = t.hover,
		hover = t.hover,
		hint = {color = t.muted_fg, size = t.small_size},
	}
	t.listbox = {
		surface = {padding = all(4), border = t.border, border_width = 1, radius = t.radius},
		option = option,
	}
	t.select = {
		trigger      = variants[.Outline],
		width        = 200,
		height       = t.control_h,
		padding      = {12, 0, 10, 0},
		radius       = t.radius,
		gap          = 8,
		placeholder  = t.muted_fg,
		chevron      = t.muted_fg,
		chevron_size = 14,
		popup        = popup,
		offset       = 4,
		max_height   = 280,
		option       = option,
	}
	t.combobox = {
		width         = 240,
		popup         = popup,
		offset        = 4,
		max_height    = 260,
		empty         = t.muted_fg,
		empty_padding = all(8),
		option        = option,
	}
	t.tabs = {
		list = {padding = all(4), fill = t.muted, radius = t.radius},
		list_gap = 4,
		panel_gap = 12,
		tab_padding = {12, 5, 12, 5},
		tab_radius = t.radius_sm,
		text = {weight = .Medium, color = t.muted_fg},
		hover_text = t.fg,
		selected_text = t.fg,
		selected_fill = t.bg,
		selected_shadow = {color = with_alpha(t.shadow, t.shadow.a / 2), offset = {0, 1}, blur = 2},
	}
	t.field = {
		height = t.control_h,
		padding = {10, 6, 10, 6},
		radius = t.radius,
		border_width = 1,
		fill = t.bg,
		border = t.input,
		focus_border = t.ring,
		invalid_border = t.danger,
		ring = with_alpha(t.ring, 60),
		invalid_ring = with_alpha(t.danger, 60),
		ring_spread = 3,
		text = {size = t.text_size},
		gap = 6,
		adornment = t.muted_fg,
		placeholder = t.muted_fg,
		caret = t.fg,
		caret_width = 1.5,
		selection = t.selection,
		selection_unfocused = with_alpha(t.selection, 120),
	}
	t.scrollbar = {
		thumb              = t.scrollbar_thumb,
		thumb_hover        = with_alpha(t.scrollbar_thumb, u8(min(255, int(t.scrollbar_thumb.a) * 2))),
		band               = with_alpha(t.scrollbar_thumb, t.scrollbar_thumb.a / 4),
		width              = 6,
		active_width       = 10,
		field_width        = 4,
		field_active_width = 6,
		track_width        = 16,
		inset              = 3,
		end_inset          = 2,
		min_thumb          = 40,
		visible_for        = 1.2,
		on_hover           = true,
		rounded            = true,
		smooth             = 0.045,
	}
	t.texts = {
		label = {weight = .Medium, size = t.text_size},
		muted = {color = t.muted_fg, size = t.small_size + 1},
		heading = {size = 20, weight = .Bold},
		selection = t.selection,
	}
	t.divider = {
		color = t.border,
		width = 1,
	}
	t.icon_size = 16
	t.drag = {
		fade = 0.75,
		lift = {shadow = {color = t.shadow, offset = {0, 8}, blur = 24}},
	}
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
