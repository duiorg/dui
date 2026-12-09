package styles

import "core:strings"
import "libs:dui"

LOOKS :: [?]string{"System", "Light", "Dark", "Violet"}

TICK :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 12"><path d="M2 6.5l2.5 2.5L10 3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`

State :: struct {
	look:    int,
	applied: int,
	check:   bool,
	on:      bool,
	choice:  int,
	volume:  f32,
	fruit:   int,
	name:    strings.Builder,
	pink:    dui.Button_Style,
	pill:    dui.Button_Style,
}

violet_styles :: proc() -> dui.Styles {
	styles := colored_styles(VIOLET)
	styles.button.radius = 999
	styles.button.variants[.Ghost].text = VIOLET.muted_fg
	styles.button.variants[.Ghost].hover_text = VIOLET.fg
	styles.checkbox.radius = 999
	styles.checkbox.tick_svg = TICK
	styles.checkbox.tick_inset = 2
	styles.field.hover_border = VIOLET.ring
	styles.field.focus_fill = VIOLET.popover
	styles.menu.check_trailing = true
	styles.menu.tick_svg = TICK
	styles.card.surface.shadow = {}
	return styles
}

follow_look :: proc(ui: ^dui.UI, state: ^State) -> Colors {
	look := state.look
	if look == 0 {
		look = 1
		if ui.prefers_dark do look = 2
	}

	colors := [?]Colors{LIGHT, LIGHT, DARK, VIOLET}
	if state.applied == look do return colors[look]

	state.applied = look
	if look == 3 {
		ui.styles = violet_styles()
	} else {
		ui.styles = colored_styles(colors[look])
	}

	state.pink = ui.styles.button
	state.pink.variants[.Primary] = {
		fill  = dui.rgb(0xec4899),
		hover = dui.rgb(0xdb2777),
		text  = dui.rgb(0xffffff),
	}
	state.pill = ui.styles.button
	state.pill.radius = 999
	state.pill.sizes[.Small] = {24, 12}
	return colors[look]
}

tag :: proc(ui: ^dui.UI, state: ^State, label: string) -> bool {
	return(
		dui.button(ui, label, {variant = .Secondary, size = .Small, style = &state.pill}).clicked \
	)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	colors := follow_look(ui, state)
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Styles")
		dui.muted(
			ui,
			"dui has no themes. ui.styles holds the default look of every component, shadcn-like out of the box. This app keeps its own colors, builds Styles from them and follows ui.prefers_dark when set to System.",
		)
		names := LOOKS
		dui.radio_group(ui, &state.look, names[:], {horizontal = true, label = "Look"})

		system_theme_text := "The system prefers light."
		if ui.prefers_dark {
			system_theme_text = "The system prefers dark."
		}
		dui.text(ui, system_theme_text, {color = colors.muted_fg})

		if dui.row(ui, {gap = 16, width = dui.grow(), align = .Start}) {
			if dui.card(ui, {width = dui.grow()}) {
				dui.label(ui, "Buttons")
				if dui.row(ui, {gap = 8, wrap = true, row_gap = 8, width = dui.grow()}) {
					dui.button(ui, "Primary", {variant = .Primary})
					dui.button(ui, "Secondary", {variant = .Secondary})
					dui.button(ui, "Outline", {variant = .Outline})
					dui.button(ui, "Ghost", {variant = .Ghost})
					dui.button(ui, "Danger", {variant = .Danger})
					dui.button(ui, "Link", {variant = .Link})
				}
				dui.muted(ui, "One button with its own style, passed in the call:")
				dui.button(ui, "Pink primary", {variant = .Primary, style = &state.pink})
				dui.muted(ui, "A tag component: a proc that wraps a button with a pill style.")
				if dui.row(ui, {gap = 6}) {
					tag(ui, state, "design")
					tag(ui, state, "ui")
					tag(ui, state, "odin")
				}

				dui.label(ui, "Text")
				if dui.row(ui, {gap = 8, align = .Center}) {
					dui.badge(ui, "Badge")
					dui.badge(ui, "Primary", .Primary)
					dui.badge(ui, "Danger", .Danger)
					dui.kbd(ui, dui.shortcut_glyphs(ui, "⌘K"))
					dui.link(ui, "A link")
				}
			}

			if dui.card(ui, {width = dui.grow()}) {
				dui.label(ui, "Inputs")
				dui.field(
					ui,
					&state.name,
					{label = "Name", placeholder = "Ada Lovelace", width = dui.grow()},
				)
				dui.select(
					ui,
					&state.fruit,
					{"Apple", "Banana", "Cherry"},
					{label = "Fruit", width = dui.grow()},
				)
				dui.checkbox(ui, "Remember me", &state.check)
				dui.toggle_switch(ui, "Notifications", &state.on)
				dui.radio_group(
					ui,
					&state.choice,
					{"Small", "Medium", "Large"},
					{horizontal = true, label = "Size"},
				)
				dui.slider(
					ui,
					&state.volume,
					{min = 0, max = 100, step = 1, width = dui.grow(), label = "Volume"},
				)
				dui.progress(ui, state.volume / 100, "Progress")
				if dui.menu(ui, dui.menu_button(ui, "Menu")) {
					dui.menu_check(ui, "Show grid", &state.check)
					dui.menu_check(ui, "Notifications", &state.on)
					dui.menu_separator(ui)
					_ = dui.menu_item(ui, "Delete", {danger = true})
				}
			}
		}
	}
}

main :: proc() {
	state := State {
		volume = 40,
		check  = true,
	}
	dui.run({title = "Styles", size = {900, 680}}, app, &state)
}
