package styles

import "core:strings"
import "libs:doui"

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
	pink:    doui.Button_Style,
	pill:    doui.Button_Style,
}

violet_styles :: proc() -> doui.Styles {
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

follow_look :: proc(ui: ^doui.Context, s: ^State) -> Colors {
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
		fill  = doui.rgb(0xec4899),
		hover = doui.rgb(0xdb2777),
		text  = doui.rgb(0xffffff),
	}
	s.pill = ui.styles.button
	s.pill.radius = 999
	s.pill.sizes[.Small] = {24, 12}
	return colors[look]
}

tag :: proc(ui: ^doui.Context, s: ^State, label: string) -> bool {
	return doui.button(ui, label, {variant = .Secondary, size = .Small, style = &s.pill}).clicked
}

app :: proc(ui: ^doui.Context, s: ^State) {
	colors := follow_look(ui, s)
	if doui.column(ui, {padding = doui.all(24), gap = 16, width = doui.grow(), height = doui.grow()}) {
		doui.heading(ui, "Styles")
		doui.muted(
			ui,
			"doui has no themes. ui.styles holds the default look of every component, shadcn-like out of the box. This app keeps its own colors, builds Styles from them and follows ui.prefers_dark when set to System.",
		)
		names := LOOKS
		doui.radio_group(ui, &s.look, names[:], {horizontal = true, label = "Look"})
		doui.text(ui, ui.prefers_dark ? "The system prefers dark." : "The system prefers light.", {color = colors.muted_fg})

		if doui.row(ui, {gap = 16, width = doui.grow(), align = .Start}) {
			if doui.card(ui, {width = doui.grow()}) {
				doui.label(ui, "Buttons")
				if doui.row(ui, {gap = 8, wrap = true, row_gap = 8, width = doui.grow()}) {
					doui.button(ui, "Primary", {variant = .Primary})
					doui.button(ui, "Secondary", {variant = .Secondary})
					doui.button(ui, "Outline", {variant = .Outline})
					doui.button(ui, "Ghost", {variant = .Ghost})
					doui.button(ui, "Danger", {variant = .Danger})
					doui.button(ui, "Link", {variant = .Link})
				}
				doui.muted(ui, "One button with its own style, passed in the call:")
				doui.button(ui, "Pink primary", {variant = .Primary, style = &s.pink})
				doui.muted(ui, "A tag component: a proc that wraps a button with a pill style.")
				if doui.row(ui, {gap = 6}) {
					tag(ui, s, "design")
					tag(ui, s, "ui")
					tag(ui, s, "odin")
				}

				doui.label(ui, "Text")
				if doui.row(ui, {gap = 8, align = .Center}) {
					doui.badge(ui, "Badge")
					doui.badge(ui, "Primary", .Primary)
					doui.badge(ui, "Danger", .Danger)
					doui.kbd(ui, "⌘K")
					doui.link(ui, "A link")
				}
			}

			if doui.card(ui, {width = doui.grow()}) {
				doui.label(ui, "Inputs")
				doui.field(ui, &s.name, {label = "Name", placeholder = "Ada Lovelace", width = doui.grow()})
				doui.select(ui, &s.fruit, {"Apple", "Banana", "Cherry"}, {label = "Fruit", width = doui.grow()})
				doui.checkbox(ui, "Remember me", &s.check)
				doui.toggle_switch(ui, "Notifications", &s.on)
				doui.radio_group(ui, &s.choice, {"Small", "Medium", "Large"}, {horizontal = true, label = "Size"})
				doui.slider(ui, &s.volume, {min = 0, max = 100, step = 1, width = doui.grow(), label = "Volume"})
				doui.progress(ui, s.volume / 100, "Progress")
				if doui.menu(ui, doui.menu_button(ui, "Menu")) {
					doui.menu_check(ui, "Show grid", &s.check)
					doui.menu_check(ui, "Notifications", &s.on)
					doui.menu_separator(ui)
					_ = doui.menu_item(ui, "Delete", {danger = true})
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
	doui.run({title = "Styles", size = {900, 680}}, app, &state)
}
