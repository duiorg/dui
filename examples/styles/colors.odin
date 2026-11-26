package styles

import "libs:doui"

Colors :: struct {
	bg, fg, muted, muted_fg, border, input, ring, primary, primary_fg, primary_hover: doui.Color,
	raised, hover, danger, popover, selection, overlay, shadow, scrollbar:            doui.Color,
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

colored_styles :: proc(c: Colors) -> doui.Styles {
	s := doui.default_styles()
	s.background = c.bg
	s.text.color = c.fg
	s.selection = c.selection
	s.focus_ring.color = c.ring
	s.muted.color = c.muted_fg
	s.divider.color = c.border
	s.drag.lift.shadow.color = c.shadow

	v := &s.button.variants
	v[.Default] = {
		fill         = c.bg,
		border       = c.input,
		border_width = 1,
		hover        = c.hover,
		pressed      = c.raised,
	}
	v[.Outline] = v[.Default]
	v[.Primary] = {
		fill  = c.primary,
		text  = c.primary_fg,
		hover = c.primary_hover,
	}
	v[.Secondary] = {
		fill  = c.muted,
		hover = c.raised,
	}
	v[.Ghost] = {
		hover   = c.hover,
		pressed = c.raised,
	}
	v[.Link] = {
		text = c.ring,
	}
	s.button.selected = c.raised
	s.badge.variants = v^

	s.checkbox.fill = c.bg
	s.checkbox.border = c.input
	s.checkbox.on_fill = c.primary
	s.checkbox.on_border = c.primary
	s.checkbox.mark = c.primary_fg
	s.checkbox.ring.color = c.ring
	s.toggle.off = c.input
	s.toggle.on = c.primary
	s.toggle.knob = c.bg
	s.toggle.knob_shadow.color = c.shadow
	s.toggle.ring.color = c.ring
	s.radio.fill = c.bg
	s.radio.border = c.input
	s.radio.on_border = c.primary
	s.radio.dot = c.primary
	s.radio.ring.color = c.ring
	s.slider.track = c.raised
	s.slider.fill = c.primary
	s.slider.thumb = c.bg
	s.slider.thumb_border = c.primary
	s.slider.ring = doui.with_alpha(c.ring, 70)
	s.slider.thumb_shadow.color = c.shadow
	s.progress.track = c.raised
	s.progress.fill = c.primary

	s.kbd.surface.fill = c.muted
	s.kbd.surface.border = c.border
	s.kbd.text.color = c.muted_fg
	s.card.surface.fill = c.bg
	s.card.surface.border = c.border
	s.card.surface.shadow.color = doui.with_alpha(c.shadow, c.shadow.a / 3)
	s.link.color = c.ring
	s.link.hover = c.primary_hover
	s.disclosure.hover = c.hover
	s.disclosure.chevron = c.muted_fg

	popup := &s.menu.panel
	popup.fill = c.popover
	popup.border = c.border
	popup.shadow.color = c.shadow
	s.menu.highlight = c.hover
	s.menu.chevron = c.muted_fg
	s.menu.shortcut.color = c.muted_fg
	s.menu.separator = c.border
	s.menu.label.color = c.muted_fg
	s.menubar.bar.border = c.border
	s.menubar.hover = c.hover
	s.menubar.open = c.hover
	s.popover.surface.fill = c.popover
	s.popover.surface.border = c.border
	s.popover.surface.shadow.color = c.shadow
	s.dialog.scrim = c.overlay
	s.dialog.panel.fill = c.bg
	s.dialog.panel.border = c.border
	s.dialog.panel.shadow.color = c.shadow
	s.dialog.description.color = c.muted_fg
	s.dialog.close_hover = c.hover
	s.dialog.close_icon = c.muted_fg
	s.tooltip.surface.fill = c.primary
	s.tooltip.text.color = c.primary_fg

	option := &s.listbox.option
	option.selected = c.raised
	option.highlight = c.hover
	option.hover = c.hover
	option.hint.color = c.muted_fg
	s.listbox.surface.border = c.border
	s.select.option = option^
	s.select.trigger = v[.Outline]
	s.select.placeholder = c.muted_fg
	s.select.chevron = c.muted_fg
	s.select.popup = popup^
	s.combobox.option = option^
	s.combobox.popup = popup^
	s.combobox.empty = c.muted_fg

	s.tabs.list.fill = c.muted
	s.tabs.text.color = c.muted_fg
	s.tabs.hover_text = c.fg
	s.tabs.selected_text = c.fg
	s.tabs.selected_fill = c.bg
	s.tabs.selected_shadow.color = doui.with_alpha(c.shadow, c.shadow.a / 2)

	s.field.fill = c.bg
	s.field.border = c.input
	s.field.focus_border = c.ring
	s.field.ring = doui.with_alpha(c.ring, 60)
	s.field.adornment = c.muted_fg
	s.field.placeholder = c.muted_fg
	s.field.caret = c.fg
	s.field.selection = c.selection
	s.field.selection_unfocused = doui.with_alpha(c.selection, 120)

	s.scrollbar.thumb = c.scrollbar
	s.scrollbar.thumb_hover = doui.with_alpha(c.scrollbar, u8(min(255, int(c.scrollbar.a) * 2)))
	s.scrollbar.band = doui.with_alpha(c.scrollbar, c.scrollbar.a / 4)
	return s
}
