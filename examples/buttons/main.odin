package buttons

import "core:fmt"
import "libs:dui"

STAR :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 2.5l2.9 6 6.6.9-4.8 4.6 1.2 6.5L12 17.4l-5.9 3.1 1.2-6.5L2.5 9.4l6.6-.9z" fill="currentColor"/></svg>`
HEART :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="none" stroke="currentColor" stroke-width="2"/></svg>`
TICK :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 12"><path d="M2 6.5l2.5 2.5L10 3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`

VARIANTS :: [?]dui.Variant{.Default, .Primary, .Secondary, .Outline, .Ghost, .Danger, .Link}
SIZES :: [?]dui.Button_Size{.Small, .Medium, .Large}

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
	faded:    dui.Button_Style,
	ticks:    dui.Check_Style,
	profile:  dui.Button_Style,
	styled:   bool,
}

styles :: proc(ui: ^dui.Context, app_state: ^State) {
	if app_state.styled do return

	app_state.styled = true

	app_state.faded = ui.styles.button
	app_state.faded.disabled = {
		text    = MUTED_FG,
		fill    = MUTED,
		border  = BORDER,
		opacity = 1,
	}
	app_state.faded.variants[.Ghost].selected = PRIMARY
	app_state.faded.variants[.Ghost].selected_text = PRIMARY_FG

	app_state.ticks = ui.styles.checkbox
	app_state.ticks.tick_svg = TICK
	app_state.ticks.tick_inset = 2
	app_state.ticks.radius = 999
	app_state.ticks.disabled_on = {
		fill = MUTED_FG,
		mark = BG,
	}

	app_state.profile = ui.styles.button
	app_state.profile.sizes[.Large] = {56, 12}
}

section :: proc(ui: ^dui.Context, title, note: string) {
	dui.gap(ui, 8)
	dui.text(ui, title, {weight = .Bold, size = 16})
	dui.muted(ui, note)
}

variants :: proc(ui: ^dui.Context, app_state: ^State) {
	section(ui, "Variants and sizes", "Every variant at Small, Medium and Large.")
	for size in SIZES {
		dui.scope(ui, int(size))
		if dui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8, width = dui.grow()}) {
			for variant in VARIANTS {
				dui.scope(ui, int(variant))
				if dui.button(ui, fmt.tprint(variant), {variant = variant, size = size}).clicked {
					app_state.last = fmt.tprintf("%v %v", variant, size)
				}
			}
		}
	}
}

icons :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"Icons",
		"icon, icon_svg (tinted with the text color) and icon_right. icon_button is square and labelled for screen readers.",
	)
	if dui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8}) {
		if dui.button(ui, "New", {variant = .Primary, icon = .Plus}).clicked {
			app_state.last = "New"
		}
		if dui.button(ui, "Star", {icon_svg = STAR}).clicked {
			app_state.last = "Star"
		}
		if dui.button(ui, "Like", {variant = .Secondary, icon_svg = HEART}).clicked {
			app_state.last = "Like"
		}
		if dui.button(ui, "Next", {variant = .Outline, icon_right = .Chevron_Right}).clicked {
			app_state.last = "Next"
		}
		if dui.icon_button(ui, .Search, "Search").clicked {
			app_state.last = "Search"
		}
		if dui.icon_button(ui, .None, "Favourite", {icon_svg = STAR, variant = .Outline}).clicked {
			app_state.last = "Favourite"
		}
		if dui.icon_button(ui, .Close, "Remove", {variant = .Danger}).clicked {
			app_state.last = "Remove"
		}
	}
}

toolbar :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"Selected and focusable",
		"selected = true marks toggles; the variant's selected and selected_text set the look. These toolbar buttons use focusable = false, so Tab skips them.",
	)
	bar := dui.Box {
		dir          = .Row,
		gap          = 2,
		padding      = dui.all(4),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		role         = .Toolbar,
		label        = "Formatting",
	}
	if dui.box(ui, bar) {
		labels := [Format]string {
			.Bold      = "B",
			.Italic    = "I",
			.Underline = "U",
		}
		for format in Format {
			dui.scope(ui, int(format))
			on := format in app_state.format
			options := dui.Button {
				variant   = .Ghost,
				size      = .Icon,
				label     = fmt.tprint(format),
				selected  = on,
				focusable = false,
				style     = &app_state.faded,
			}
			if dui.button_box_begin(ui, options) {
				dui.text(ui, labels[format], {weight = .Bold})
			}
			if dui.interact(ui, ui.last_id).clicked {
				app_state.format ~= {format}
			}
		}

		dui.divider(ui)

		for name, i in ([?]string{"Left", "Center", "Right"}) {
			dui.scope(ui, i)
			if dui.button(ui, name, {variant = .Ghost, size = .Small, selected = app_state.align == i, focusable = false, style = &app_state.faded}).clicked {
				app_state.align = i
			}
		}
	}

	aligns := [?]string{"left", "center", "right"}
	dui.muted(
		ui,
		fmt.tprintf(
			"Bold %v, italic %v, underline %v, %s aligned. Tab never stops in the toolbar.",
			.Bold in app_state.format,
			.Italic in app_state.format,
			.Underline in app_state.format,
			aligns[app_state.align],
		),
	)
}

disabled :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"Disabled look",
		"By default a disabled button fades to 50%. Button_Style.disabled replaces that with your own look.",
	)
	dui.checkbox(ui, "Disable", &app_state.disabled)

	if dui.row(ui, {gap = 8}) {
		dui.button(ui, "Default fade", {variant = .Primary, disabled = app_state.disabled})
		dui.button(ui, "Custom look", {variant = .Primary, disabled = app_state.disabled, style = &app_state.faded})
	}
}

custom :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"Any content",
		"button_box_begin gives you the button box, focus ring and keyboard handling; you draw what goes inside.",
	)
	if dui.button_box_begin(
		ui,
		{variant = .Outline, size = .Large, label = "Ada Lovelace, admin", style = &app_state.profile},
	) {
		avatar := dui.Box {
			width = dui.fixed(36),
			height = dui.fixed(36),
			radius = 18,
			gradient = dui.linear_gradient(135, dui.rgb(0x6366f1), dui.rgb(0xec4899)),
			align = .Center,
			justify = .Center,
			text = {color = dui.rgb(0xffffff), weight = .Bold},
		}
		if dui.box(ui, avatar) {
			dui.text(ui, "AL")
		}

		if dui.column(ui, {gap = 2}) {
			dui.text(ui, "Ada Lovelace", {weight = .Medium})
			dui.text(ui, "Admin", {size = 12, color = MUTED_FG})
		}
		dui.icon(ui, .Chevron_Down, 14, MUTED_FG)
	}

	if dui.interact(ui, ui.last_id).clicked {
		app_state.clicks += 1
		app_state.last = "Profile"
	}
}

checks :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"Checkboxes",
		"indicator = true draws only the box, for rows that handle the click themselves. Check_Style sets a custom tick and the disabled looks.",
	)
	picked := 0
	for file in app_state.files do picked += int(file.picked)

	all_picked := picked == len(app_state.files)
	if dui.checkbox(ui, "Select all", &all_picked, {mixed = picked > 0 && !all_picked}).changed {
		for &file in app_state.files do file.picked = all_picked
	}

	list := dui.Box {
		width        = dui.fixed(380),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		padding      = dui.all(4),
		role         = .Group,
		label        = "Files",
	}
	if dui.column(ui, list) {
		for &file, file_idx in app_state.files {
			dui.scope(ui, file_idx)

			row_fill := dui.Color{}
			if file.picked do row_fill = MUTED

			row := dui.Box {
				dir = .Row,
				gap = 10,
				align = .Center,
				width = dui.grow(),
				padding = {8, 6, 8, 6},
				radius = 6,
				fill = row_fill,
				hover = {fill = HOVER},
				clickable = true,
				focusable = true,
				role = .Button,
				label = file.name,
				cursor = .Pointer,
			}
			if dui.box(ui, row) {
				dui.checkbox(ui, "", &file.picked, {indicator = true, style = &app_state.ticks})
				dui.text(ui, file.name, {width = dui.grow()})
				dui.text(ui, file.size, {size = 12, color = MUTED_FG})
			}

			if dui.interact(ui, ui.last_id).clicked {
				file.picked = !file.picked
			}
		}
	}

	if dui.row(ui, {gap = 16}) {
		dui.checkbox(ui, "Custom tick", &app_state.locked, {style = &app_state.ticks})

		on := true
		dui.checkbox(ui, "Locked on", &on, {disabled = true, style = &app_state.ticks})
		dui.checkbox(ui, "Default disabled", &on, {disabled = true})
	}
}

app :: proc(ui: ^dui.Context, app_state: ^State) {
	styles(ui, app_state)

	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
			dui.heading(ui, "Buttons and checkboxes")
			last_text := app_state.last
			if app_state.last == "" do last_text = "nothing yet"

			dui.text(ui, fmt.tprintf("Last clicked: %s", last_text), {color = MUTED_FG})

			variants(ui, app_state)
			icons(ui, app_state)
			toolbar(ui, app_state)
			disabled(ui, app_state)
			custom(ui, app_state)
			checks(ui, app_state)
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
	dui.run({title = "Buttons", size = {900, 760}}, app, &state)
}

BG :: dui.Color{0xff, 0xff, 0xff, 255}
BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
HOVER :: dui.Color{0, 0, 0, 12}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: dui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: dui.Color{0xfa, 0xfa, 0xfa, 255}
