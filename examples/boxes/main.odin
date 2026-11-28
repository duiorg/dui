package boxes

import "core:fmt"
import "libs:dui"

State :: struct {
	clicks:  int,
	blocked: bool,
}

tile :: proc(ui: ^dui.Context) -> dui.Box {
	return {
		width = dui.fixed(160),
		height = dui.fixed(100),
		padding = dui.all(12),
		radius = 12,
		align = .Center,
		justify = .Center,
		transition = ui.styles.transition,
	}
}

section :: proc(ui: ^dui.Context, title, note: string) {
	dui.gap(ui, 8)
	dui.text(ui, title, {weight = .Bold, size = 16})
	dui.muted(ui, note)
}

fills :: proc(ui: ^dui.Context) {
	section(
		ui,
		"Gradients",
		"linear_gradient spreads colors evenly; gradient_stops places up to four. hover takes a gradient too.",
	)
	if dui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = dui.grow()}) {
		box := tile(ui)
		box.gradient = dui.linear_gradient(135, dui.rgb(0x6366f1), dui.rgb(0xec4899))
		box.hover = {
			gradient = dui.linear_gradient(135, dui.rgb(0x8b5cf6), dui.rgb(0xf97316)),
		}
		box.text = {
			color  = dui.rgb(0xffffff),
			weight = .Bold,
		}
		if dui.box(ui, box) {
			dui.text(ui, "Hover me")
		}

		box = tile(ui)
		box.gradient = dui.linear_gradient(90, dui.rgb(0xf43f5e), dui.rgb(0xfacc15), dui.rgb(0x22c55e))
		box.text = {
			color  = dui.rgb(0xffffff),
			weight = .Bold,
		}
		if dui.box(ui, box) {
			dui.text(ui, "Three colors")
		}

		box = tile(ui)
		box.gradient = dui.gradient_stops(
			90,
			{0, dui.rgb(0x22c55e)},
			{0.3, dui.rgb(0x06b6d4)},
			{1, dui.with_alpha(dui.rgb(0x06b6d4), 0)},
		)
		box.border = BORDER
		box.border_width = 1
		if dui.box(ui, box) {
			dui.text(ui, "Stops, fade out")
		}

		box = tile(ui)
		box.gradient = dui.linear_gradient(180, dui.rgb(0x0ea5e9), dui.rgb(0x1e3a8a))
		box.radius = 50
		box.width = dui.fixed(100)
		box.text = {
			color = dui.rgb(0xffffff),
		}
		if dui.box(ui, box) {
			dui.text(ui, "Round")
		}
	}
}

borders :: proc(ui: ^dui.Context) {
	section(
		ui,
		"Borders",
		"border_style, border_sides for one width per side, border_above to draw over the children.",
	)
	if dui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = dui.grow()}) {
		box := tile(ui)
		box.border = MUTED_FG
		box.border_width = 2
		box.border_style = .Dashed
		if dui.box(ui, box) {
			dui.text(ui, "Dashed")
		}

		box = tile(ui)
		box.border = MUTED_FG
		box.border_width = 3
		box.border_style = .Dotted
		if dui.box(ui, box) {
			dui.text(ui, "Dotted")
		}

		box = tile(ui)
		box.radius = 0
		box.fill = MUTED
		box.border = RING
		box.border_sides = {
			bottom = 3,
		}
		if dui.box(ui, box) {
			dui.text(ui, "Bottom only")
		}

		box = tile(ui)
		box.border = dui.rgb(0xf59e0b)
		box.border_sides = {
			left   = 6,
			top    = 1,
			right  = 1,
			bottom = 1,
		}
		if dui.box(ui, box) {
			dui.text(ui, "Per side")
		}

		box = tile(ui)
		box.padding = {}
		box.clip = true
		box.border = dui.with_alpha(FG, 60)
		box.border_width = 4
		box.border_above = true
		if dui.box(ui, box) {
			cover := dui.Box {
				width = dui.grow(),
				height = dui.grow(),
				gradient = dui.linear_gradient(180, dui.rgb(0xf97316), dui.rgb(0x7c2d12)),
				align = .Center,
				justify = .Center,
				text = {color = dui.rgb(0xffffff)},
			}
			if dui.box(ui, cover) {
				dui.text(ui, "Border above")
			}
		}
	}
}

pin :: proc(ui: ^dui.Context, label: string, at: dui.Vec2, offset: dui.Vec2 = {}) {
	box := dui.Box {
		position = .Absolute,
		anchor = at,
		pivot = at,
		offset = offset,
		padding = {6, 2, 6, 2},
		radius = 4,
		fill = PRIMARY,
		text = {color = PRIMARY_FG, size = 12},
	}
	if dui.box(ui, box) {
		dui.text(ui, label, {nowrap = true})
	}
}

placement :: proc(ui: ^dui.Context) {
	section(
		ui,
		"Absolute boxes",
		"anchor is a point on the parent, pivot the point on the box placed there, both as fractions. offset nudges it.",
	)
	stage := dui.Box {
		width        = dui.grow(),
		height       = dui.fixed(180),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		fill         = MUTED,
	}

	if dui.box(ui, stage) {
		pin(ui, "{0, 0}", {0, 0}, {8, 8})
		pin(ui, "{0.5, 0}", {0.5, 0}, {0, 8})
		pin(ui, "{1, 0}", {1, 0}, {-8, 8})
		pin(ui, "{0, 0.5}", {0, 0.5}, {8, 0})
		pin(ui, "{0.5, 0.5}", {0.5, 0.5})
		pin(ui, "{1, 0.5}", {1, 0.5}, {-8, 0})
		pin(ui, "{0, 1}", {0, 1}, {8, -8})
		pin(ui, "{0.5, 1}", {0.5, 1}, {0, -8})
		pin(ui, "{1, 1}", {1, 1}, {-8, -8})
	}

	dui.text(ui, "A notification dot hangs off the corner of a button:")
	if dui.row(ui, {gap = 24}) {
		for count in ([?]int{3, 12, 99}) {
			dui.scope(ui, count)
			if dui.box(ui, {}) {
				dui.button(ui, "Inbox")
				dot := dui.Box {
					position = .Absolute,
					anchor = {1, 0},
					pivot = {0.5, 0.5},
					padding = {5, 1, 5, 1},
					radius = 999,
					fill = DANGER,
					text = {color = DANGER_FG, size = 11, weight = .Bold},
				}
				if dui.box(ui, dot) {
					dui.text(ui, fmt.tprint(count))
				}
			}
		}
	}
}

blocking :: proc(ui: ^dui.Context, app_state: ^State) {
	section(
		ui,
		"block_pointer",
		"A box with block_pointer catches clicks and the wheel so nothing under it gets them, without becoming clickable or focusable.",
	)
	dui.checkbox(ui, "Cover the button with a blocking glass", &app_state.blocked)

	area := dui.Box {
		width   = dui.fixed(320),
		height  = dui.fixed(90),
		align   = .Center,
		justify = .Center,
	}
	if dui.box(ui, area) {
		if dui.button(ui, fmt.tprintf("Clicked %d times", app_state.clicks), {variant = .Primary}).clicked {
			app_state.clicks += 1
		}

		glass_alpha: u8 = 0
		glass_note := "Passes clicks through"
		if app_state.blocked {
			glass_alpha = 30
			glass_note = "Blocked"
		}

		glass := dui.Box {
			position = .Absolute,
			width = dui.grow(),
			height = dui.grow(),
			radius = 8,
			fill = dui.with_alpha(FG, glass_alpha),
			border = MUTED_FG,
			border_width = 1,
			border_style = .Dashed,
			block_pointer = app_state.blocked,
			align = .End,
			justify = .End,
			padding = dui.all(6),
			text = {size = 12, color = MUTED_FG},
		}
		if dui.box(ui, glass) {
			dui.text(ui, glass_note)
		}
	}
}

gaps :: proc(ui: ^dui.Context) {
	section(
		ui,
		"gap and row_gap",
		"gap(ui, size, cross) is a spacer: size along the parent, cross across it. Wrapping rows take gap and row_gap.",
	)
	if dui.row(ui, {align = .Center}) {
		dui.badge(ui, "A")
		dui.gap(ui, 4)
		dui.badge(ui, "4 px")
		dui.gap(ui, 32)
		dui.badge(ui, "32 px")
		dui.gap(ui, 64, 0)
		dui.badge(ui, "64 px")
	}

	if dui.row(ui, {gap = 6, row_gap = 18, wrap = true, width = dui.fixed(420)}) {
		for i in 0 ..< 14 {
			dui.scope(ui, i)
			dui.badge(ui, fmt.tprintf("tag %d", i + 1), .Outline)
		}
	}
}

app :: proc(ui: ^dui.Context, app_state: ^State) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
			dui.heading(ui, "Boxes")
			fills(ui)
			borders(ui)
			placement(ui)
			blocking(ui, app_state)
			gaps(ui)
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "Boxes", size = {960, 760}}, app, &state)
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
DANGER :: dui.Color{0xdc, 0x26, 0x26, 255}
DANGER_FG :: dui.Color{0xff, 0xff, 0xff, 255}
FG :: dui.Color{0x09, 0x09, 0x0b, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: dui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: dui.Color{0xfa, 0xfa, 0xfa, 255}
RING :: dui.Color{0x3b, 0x82, 0xf6, 255}
