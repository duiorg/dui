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
	s := colored_styles(VIOLET)
	s.button.radius = 999
	s.button.variants[.Ghost].text = VIOLET.muted_fg
	s.button.variants[.Ghost].hover_text = VIOLET.fg
	s.checkbox.radius = 999
	s.checkbox.tick_svg = TICK
	s.checkbox.tick_inset = 2
	s.field.hover_border = VIOLET.ring
	s.field.focus_fill = VIOLET.popover
	s.menu.check_trailing = true
	s.menu.tick_svg = TICK
	s.card.surface.shadow = {}
	return s
}

follow_look :: proc(ui: ^dui.Context, s: ^State) -> Colors {
	look := s.look
	if look == 0 {
		look = ui.prefers_dark ? 2 : 1
	}
	colors := [?]Colors{LIGHT, LIGHT, DARK, VIOLET}
	if s.applied == look {
		return colors[look]
	}
	s.applied = look
	ui.styles = look == 3 ? violet_styles() : colored_styles(colors[look])

	s.pink = ui.styles.button
	s.pink.variants[.Primary] = {
		fill  = dui.rgb(0xec4899),
		hover = dui.rgb(0xdb2777),
		text  = dui.rgb(0xffffff),
	}
	s.pill = ui.styles.button
	s.pill.radius = 999
	s.pill.sizes[.Small] = {24, 12}
	return colors[look]
}

tag :: proc(ui: ^dui.Context, s: ^State, label: string) -> bool {
	return dui.button(ui, label, {variant = .Secondary, size = .Small, style = &s.pill}).clicked
}

app :: proc(ui: ^dui.Context, s: ^State) {
	colors := follow_look(ui, s)
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Styles")
		dui.muted(
			ui,
			"dui has no themes. ui.styles holds the default look of every component, shadcn-like out of the box. This app keeps its own colors, builds Styles from them and follows ui.prefers_dark when set to System.",
		)
		names := LOOKS
		dui.radio_group(ui, &s.look, names[:], {horizontal = true, label = "Look"})
		dui.text(ui, ui.prefers_dark ? "The system prefers dark." : "The system prefers light.", {color = colors.muted_fg})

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
				dui.button(ui, "Pink primary", {variant = .Primary, style = &s.pink})
				dui.muted(ui, "A tag component: a proc that wraps a button with a pill style.")
				if dui.row(ui, {gap = 6}) {
					tag(ui, s, "design")
					tag(ui, s, "ui")
					tag(ui, s, "odin")
				}

				dui.label(ui, "Text")
				if dui.row(ui, {gap = 8, align = .Center}) {
					dui.badge(ui, "Badge")
					dui.badge(ui, "Primary", .Primary)
					dui.badge(ui, "Danger", .Danger)
					dui.kbd(ui, "⌘K")
					dui.link(ui, "A link")
				}
			}

			if dui.card(ui, {width = dui.grow()}) {
				dui.label(ui, "Inputs")
				dui.field(ui, &s.name, {label = "Name", placeholder = "Ada Lovelace", width = dui.grow()})
				dui.select(ui, &s.fruit, {"Apple", "Banana", "Cherry"}, {label = "Fruit", width = dui.grow()})
				dui.checkbox(ui, "Remember me", &s.check)
				dui.toggle_switch(ui, "Notifications", &s.on)
				dui.radio_group(ui, &s.choice, {"Small", "Medium", "Large"}, {horizontal = true, label = "Size"})
				dui.slider(ui, &s.volume, {min = 0, max = 100, step = 1, width = dui.grow(), label = "Volume"})
				dui.progress(ui, s.volume / 100, "Progress")
				if dui.menu(ui, dui.menu_button(ui, "Menu")) {
					dui.menu_check(ui, "Show grid", &s.check)
					dui.menu_check(ui, "Notifications", &s.on)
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
