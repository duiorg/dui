package buttons

import "core:fmt"
import "libs:doui"

STAR :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 2.5l2.9 6 6.6.9-4.8 4.6 1.2 6.5L12 17.4l-5.9 3.1 1.2-6.5L2.5 9.4l6.6-.9z" fill="currentColor"/></svg>`
HEART :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="none" stroke="currentColor" stroke-width="2"/></svg>`
TICK :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 12"><path d="M2 6.5l2.5 2.5L10 3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`

VARIANTS :: [?]doui.Variant{.Default, .Primary, .Secondary, .Outline, .Ghost, .Danger, .Link}
SIZES :: [?]doui.Button_Size{.Small, .Medium, .Large}

Format :: enum {
	Bold,
	Italic,
	Underline,
}

File :: struct {
	name:   string,
	size:   string,
	picked: bool,
}

State :: struct {
	clicks:   int,
	last:     string,
	format:   bit_set[Format],
	align:    int,
	disabled: bool,
	files:    [4]File,
	locked:   bool,
	faded:    doui.Button_Style,
	ticks:    doui.Check_Style,
	profile:  doui.Button_Style,
	styled:   bool,
}

styles :: proc(ui: ^doui.Context, s: ^State) {
	if s.styled do return

	s.styled = true

	s.faded = ui.styles.button
	s.faded.disabled = {
		text    = MUTED_FG,
		fill    = MUTED,
		border  = BORDER,
		opacity = 1,
	}
	s.faded.variants[.Ghost].selected = PRIMARY
	s.faded.variants[.Ghost].selected_text = PRIMARY_FG

	s.ticks = ui.styles.checkbox
	s.ticks.tick_svg = TICK
	s.ticks.tick_inset = 2
	s.ticks.radius = 999
	s.ticks.disabled_on = {
		fill = MUTED_FG,
		mark = BG,
	}

	s.profile = ui.styles.button
	s.profile.sizes[.Large] = {56, 12}
}

section :: proc(ui: ^doui.Context, title, note: string) {
	doui.gap(ui, 8)
	doui.text(ui, title, {weight = .Bold, size = 16})
	doui.muted(ui, note)
}

variants :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Variants and sizes", "Every variant at Small, Medium and Large.")
	for size in SIZES {
		doui.scope(ui, int(size))
		if doui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8, width = doui.grow()}) {
			for variant in VARIANTS {
				doui.scope(ui, int(variant))
				if doui.button(ui, fmt.tprint(variant), {variant = variant, size = size}).clicked {
					s.last = fmt.tprintf("%v %v", variant, size)
				}
			}
		}
	}
}

icons :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Icons",
		"icon, icon_svg (tinted with the text color) and icon_right. icon_button is square and labelled for screen readers.",
	)
	if doui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8}) {
		if doui.button(ui, "New", {variant = .Primary, icon = .Plus}).clicked {
			s.last = "New"
		}
		if doui.button(ui, "Star", {icon_svg = STAR}).clicked {
			s.last = "Star"
		}
		if doui.button(ui, "Like", {variant = .Secondary, icon_svg = HEART}).clicked {
			s.last = "Like"
		}
		if doui.button(ui, "Next", {variant = .Outline, icon_right = .Chevron_Right}).clicked {
			s.last = "Next"
		}
		if doui.icon_button(ui, .Search, "Search").clicked {
			s.last = "Search"
		}
		if doui.icon_button(ui, .None, "Favourite", {icon_svg = STAR, variant = .Outline}).clicked {
			s.last = "Favourite"
		}
		if doui.icon_button(ui, .Close, "Remove", {variant = .Danger}).clicked {
			s.last = "Remove"
		}
	}
}

toolbar :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Selected and focusable",
		"selected = true marks toggles; the variant's selected and selected_text set the look. These toolbar buttons use focusable = false, so Tab skips them.",
	)
	bar := doui.Box {
		dir          = .Row,
		gap          = 2,
		padding      = doui.all(4),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		role         = .Toolbar,
		label        = "Formatting",
	}
	if doui.box(ui, bar) {
		labels := [Format]string {
			.Bold      = "B",
			.Italic    = "I",
			.Underline = "U",
		}
		for format in Format {
			doui.scope(ui, int(format))
			on := format in s.format
			options := doui.Button {
				variant   = .Ghost,
				size      = .Icon,
				label     = fmt.tprint(format),
				selected  = on,
				focusable = false,
				style     = &s.faded,
			}
			if doui.button_box_begin(ui, options) {
				doui.text(ui, labels[format], {weight = .Bold})
			}
			if doui.interact(ui, ui.last_id).clicked {
				s.format ~= {format}
			}
		}
		doui.divider(ui)
		for name, i in ([?]string{"Left", "Center", "Right"}) {
			doui.scope(ui, i)
			if doui.button(ui, name, {variant = .Ghost, size = .Small, selected = s.align == i, focusable = false, style = &s.faded}).clicked {
				s.align = i
			}
		}
	}
	aligns := [?]string{"left", "center", "right"}
	doui.muted(
		ui,
		fmt.tprintf(
			"Bold %v, italic %v, underline %v, %s aligned. Tab never stops in the toolbar.",
			.Bold in s.format,
			.Italic in s.format,
			.Underline in s.format,
			aligns[s.align],
		),
	)
}

disabled :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Disabled look",
		"By default a disabled button fades to 50%. Button_Style.disabled replaces that with your own look.",
	)
	doui.checkbox(ui, "Disable", &s.disabled)
	if doui.row(ui, {gap = 8}) {
		doui.button(ui, "Default fade", {variant = .Primary, disabled = s.disabled})
		doui.button(ui, "Custom look", {variant = .Primary, disabled = s.disabled, style = &s.faded})
	}
}

custom :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Any content",
		"button_box_begin gives you the button box, focus ring and keyboard handling; you draw what goes inside.",
	)
	if doui.button_box_begin(
		ui,
		{variant = .Outline, size = .Large, label = "Ada Lovelace, admin", style = &s.profile},
	) {
		avatar := doui.Box {
			width = doui.fixed(36),
			height = doui.fixed(36),
			radius = 18,
			gradient = doui.linear_gradient(135, doui.rgb(0x6366f1), doui.rgb(0xec4899)),
			align = .Center,
			justify = .Center,
			text = {color = doui.rgb(0xffffff), weight = .Bold},
		}
		if doui.box(ui, avatar) {
			doui.text(ui, "AL")
		}
		if doui.column(ui, {gap = 2}) {
			doui.text(ui, "Ada Lovelace", {weight = .Medium})
			doui.text(ui, "Admin", {size = 12, color = MUTED_FG})
		}
		doui.icon(ui, .Chevron_Down, 14, MUTED_FG)
	}
	if doui.interact(ui, ui.last_id).clicked {
		s.clicks += 1
		s.last = "Profile"
	}
}

checks :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Checkboxes",
		"indicator = true draws only the box, for rows that handle the click themselves. Check_Style sets a custom tick and the disabled looks.",
	)
	picked := 0
	for file in s.files {
		picked += int(file.picked)
	}
	all := picked == len(s.files)
	if doui.checkbox(ui, "Select all", &all, {mixed = picked > 0 && !all}).changed {
		for &file in s.files {
			file.picked = all
		}
	}

	list := doui.Box {
		width        = doui.fixed(380),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		padding      = doui.all(4),
		role         = .Group,
		label        = "Files",
	}
	if doui.column(ui, list) {
		for &file, i in s.files {
			doui.scope(ui, i)
			row := doui.Box {
				dir = .Row,
				gap = 10,
				align = .Center,
				width = doui.grow(),
				padding = {8, 6, 8, 6},
				radius = 6,
				fill = file.picked ? MUTED : {},
				hover = {fill = HOVER},
				clickable = true,
				focusable = true,
				role = .Button,
				label = file.name,
				cursor = .Pointer,
			}
			if doui.box(ui, row) {
				doui.checkbox(ui, "", &file.picked, {indicator = true, style = &s.ticks})
				doui.text(ui, file.name, {width = doui.grow()})
				doui.text(ui, file.size, {size = 12, color = MUTED_FG})
			}
			if doui.interact(ui, ui.last_id).clicked {
				file.picked = !file.picked
			}
		}
	}

	if doui.row(ui, {gap = 16}) {
		doui.checkbox(ui, "Custom tick", &s.locked, {style = &s.ticks})
		on := true
		doui.checkbox(ui, "Locked on", &on, {disabled = true, style = &s.ticks})
		doui.checkbox(ui, "Default disabled", &on, {disabled = true})
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	styles(ui, s)
	if doui.scroll(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {padding = doui.all(24), gap = 10, width = doui.grow()}) {
			doui.heading(ui, "Buttons and checkboxes")
			doui.text(
				ui,
				fmt.tprintf("Last clicked: %s", s.last == "" ? "nothing yet" : s.last),
				{color = MUTED_FG},
			)
			variants(ui, s)
			icons(ui, s)
			toolbar(ui, s)
			disabled(ui, s)
			custom(ui, s)
			checks(ui, s)
		}
	}
}

main :: proc() {
	state := State {
		format = {.Bold},
		files  = {
			{name = "report.pdf", size = "1.2 MB", picked = true},
			{name = "photo.png", size = "3.4 MB"},
			{name = "notes.md", size = "4 KB"},
			{name = "budget.xlsx", size = "88 KB"},
		},
	}
	doui.run({title = "Buttons", size = {900, 760}}, app, &state)
}

BG :: doui.Color{0xff, 0xff, 0xff, 255}
BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
HOVER :: doui.Color{0, 0, 0, 12}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: doui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: doui.Color{0xfa, 0xfa, 0xfa, 255}
