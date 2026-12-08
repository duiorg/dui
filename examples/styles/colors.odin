package styles

import "libs:dui"

Colors :: struct {
	bg, fg, muted, muted_fg, border, input, ring, primary, primary_fg, primary_hover: dui.Color,
	raised, hover, danger, popover, selection, overlay, shadow, scrollbar:            dui.Color,
}

LIGHT :: Colors {
	bg            = {0xff, 0xff, 0xff, 255},
	fg            = {0x09, 0x09, 0x0b, 255},
	muted         = {0xf4, 0xf4, 0xf5, 255},
	muted_fg      = {0x71, 0x71, 0x7a, 255},
	border        = {0xe4, 0xe4, 0xe7, 255},
	input         = {0xd4, 0xd4, 0xd8, 255},
	ring          = {0x3b, 0x82, 0xf6, 255},
	primary       = {0x18, 0x18, 0x1b, 255},
	primary_fg    = {0xfa, 0xfa, 0xfa, 255},
	primary_hover = {0x3f, 0x3f, 0x46, 255},
	raised        = {0xe4, 0xe4, 0xe7, 255},
	hover         = {0, 0, 0, 12},
	danger        = {0xdc, 0x26, 0x26, 255},
	popover       = {0xff, 0xff, 0xff, 255},
	selection     = {0xbf, 0xdb, 0xfe, 255},
	overlay       = {0, 0, 0, 110},
	shadow        = {0, 0, 0, 40},
	scrollbar     = {0, 0, 0, 70},
}

DARK :: Colors {
	bg            = {0x09, 0x09, 0x0b, 255},
	fg            = {0xfa, 0xfa, 0xfa, 255},
	muted         = {0x27, 0x27, 0x2a, 255},
	muted_fg      = {0xa1, 0xa1, 0xaa, 255},
	border        = {0x27, 0x27, 0x2a, 255},
	input         = {0x3f, 0x3f, 0x46, 255},
	ring          = {0x3b, 0x82, 0xf6, 255},
	primary       = {0xfa, 0xfa, 0xfa, 255},
	primary_fg    = {0x18, 0x18, 0x1b, 255},
	primary_hover = {0xd4, 0xd4, 0xd8, 255},
	raised        = {0x3f, 0x3f, 0x46, 255},
	hover         = {255, 255, 255, 18},
	danger        = {0xdc, 0x26, 0x26, 255},
	popover       = {0x18, 0x18, 0x1b, 255},
	selection     = {0x1e, 0x40, 0xaf, 255},
	overlay       = {0, 0, 0, 150},
	shadow        = {0, 0, 0, 120},
	scrollbar     = {255, 255, 255, 80},
}

VIOLET :: Colors {
	bg            = {0x1e, 0x1b, 0x2e, 255},
	fg            = {0xed, 0xe9, 0xfe, 255},
	muted         = {0x2e, 0x2a, 0x45, 255},
	muted_fg      = {0xa5, 0xa1, 0xc2, 255},
	border        = {0x3b, 0x36, 0x57, 255},
	input         = {0x4c, 0x46, 0x70, 255},
	ring          = {0xa7, 0x8b, 0xfa, 255},
	primary       = {0x8b, 0x5c, 0xf6, 255},
	primary_fg    = {0xff, 0xff, 0xff, 255},
	primary_hover = {0x7c, 0x3a, 0xed, 255},
	raised        = {0x3b, 0x36, 0x57, 255},
	hover         = {255, 255, 255, 18},
	danger        = {0xdc, 0x26, 0x26, 255},
	popover       = {0x26, 0x22, 0x3a, 255},
	selection     = {0x5b, 0x21, 0xb6, 255},
	overlay       = {0, 0, 0, 150},
	shadow        = {0, 0, 0, 120},
	scrollbar     = {255, 255, 255, 80},
}

colored_styles :: proc(colors: Colors) -> dui.Styles {
	styles := dui.default_styles()
	styles.background = colors.bg
	styles.text.color = colors.fg
	styles.selection = colors.selection
	styles.focus_ring.color = colors.ring
	styles.muted.color = colors.muted_fg
	styles.divider.color = colors.border
	styles.drag.lift.shadow.color = colors.shadow

	variants := &styles.button.variants
	variants[.Default] = {
		fill         = colors.bg,
		border       = colors.input,
		border_width = 1,
		hover        = colors.hover,
		pressed      = colors.raised,
	}
	variants[.Outline] = variants[.Default]
	variants[.Primary] = {
		fill  = colors.primary,
		text  = colors.primary_fg,
		hover = colors.primary_hover,
	}
	variants[.Secondary] = {
		fill  = colors.muted,
		hover = colors.raised,
	}
	variants[.Ghost] = {
		hover   = colors.hover,
		pressed = colors.raised,
	}
	variants[.Link] = {
		text = colors.ring,
	}
	styles.button.selected = colors.raised
	styles.badge.variants = variants^

	styles.checkbox.fill = colors.bg
	styles.checkbox.border = colors.input
	styles.checkbox.on_fill = colors.primary
	styles.checkbox.on_border = colors.primary
	styles.checkbox.mark = colors.primary_fg
	styles.checkbox.ring.color = colors.ring
	styles.toggle.off = colors.input
	styles.toggle.on = colors.primary
	styles.toggle.knob = colors.bg
	styles.toggle.knob_shadow.color = colors.shadow
	styles.toggle.ring.color = colors.ring
	styles.radio.fill = colors.bg
	styles.radio.border = colors.input
	styles.radio.on_border = colors.primary
	styles.radio.dot = colors.primary
	styles.radio.ring.color = colors.ring
	styles.slider.track = colors.raised
	styles.slider.fill = colors.primary
	styles.slider.thumb = colors.bg
	styles.slider.thumb_border = colors.primary
	styles.slider.ring = dui.with_alpha(colors.ring, 70)
	styles.slider.thumb_shadow.color = colors.shadow
	styles.progress.track = colors.raised
	styles.progress.fill = colors.primary

	styles.kbd.surface.fill = colors.muted
	styles.kbd.surface.border = colors.border
	styles.kbd.text.color = colors.muted_fg
	styles.card.surface.fill = colors.bg
	styles.card.surface.border = colors.border
	styles.card.surface.shadow.color = dui.with_alpha(colors.shadow, colors.shadow.a / 3)
	styles.link.color = colors.ring
	styles.link.hover = colors.primary_hover
	styles.disclosure.hover = colors.hover
	styles.disclosure.chevron = colors.muted_fg

	popup := &styles.menu.panel
	popup.fill = colors.popover
	popup.border = colors.border
	popup.shadow.color = colors.shadow
	styles.menu.highlight = colors.hover
	styles.menu.chevron = colors.muted_fg
	styles.menu.shortcut.color = colors.muted_fg
	styles.menu.separator = colors.border
	styles.menu.label.color = colors.muted_fg
	styles.menubar.bar.border = colors.border
	styles.menubar.hover = colors.hover
	styles.menubar.open = colors.hover
	styles.popover.surface.fill = colors.popover
	styles.popover.surface.border = colors.border
	styles.popover.surface.shadow.color = colors.shadow
	styles.dialog.scrim = colors.overlay
	styles.dialog.panel.fill = colors.bg
	styles.dialog.panel.border = colors.border
	styles.dialog.panel.shadow.color = colors.shadow
	styles.dialog.description.color = colors.muted_fg
	styles.dialog.close_hover = colors.hover
	styles.dialog.close_icon = colors.muted_fg
	styles.tooltip.surface.fill = colors.primary
	styles.tooltip.text.color = colors.primary_fg

	option := &styles.listbox.option
	option.selected = colors.raised
	option.highlight = colors.hover
	option.hover = colors.hover
	option.hint.color = colors.muted_fg
	styles.listbox.surface.border = colors.border
	styles.select.option = option^
	styles.select.trigger = variants[.Outline]
	styles.select.placeholder = colors.muted_fg
	styles.select.chevron = colors.muted_fg
	styles.select.popup = popup^
	styles.combobox.option = option^
	styles.combobox.popup = popup^
	styles.combobox.empty = colors.muted_fg

	styles.tabs.list.fill = colors.muted
	styles.tabs.text.color = colors.muted_fg
	styles.tabs.hover_text = colors.fg
	styles.tabs.selected_text = colors.fg
	styles.tabs.selected_fill = colors.bg
	styles.tabs.selected_shadow.color = dui.with_alpha(colors.shadow, colors.shadow.a / 2)

	styles.field.fill = colors.bg
	styles.field.border = colors.input
	styles.field.focus_border = colors.ring
	styles.field.ring = dui.with_alpha(colors.ring, 60)
	styles.field.adornment = colors.muted_fg
	styles.field.placeholder = colors.muted_fg
	styles.field.caret = colors.fg
	styles.field.selection = colors.selection
	styles.field.selection_unfocused = dui.with_alpha(colors.selection, 120)

	styles.scrollbar.thumb = colors.scrollbar
	styles.scrollbar.thumb_hover = dui.with_alpha(
		colors.scrollbar,
		u8(min(255, int(colors.scrollbar.a) * 2)),
	)
	styles.scrollbar.band = dui.with_alpha(colors.scrollbar, colors.scrollbar.a / 4)
	return styles
}
