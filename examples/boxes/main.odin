package boxes

import "core:fmt"
import "libs:doui"

State :: struct {
	clicks:  int,
	blocked: bool,
}

tile :: proc(ui: ^doui.Context) -> doui.Box {
	return {
		width = doui.fixed(160),
		height = doui.fixed(100),
		padding = doui.all(12),
		radius = 12,
		align = .Center,
		justify = .Center,
		transition = ui.styles.transition,
	}
}

section :: proc(ui: ^doui.Context, title, note: string) {
	doui.gap(ui, 8)
	doui.text(ui, title, {weight = .Bold, size = 16})
	doui.muted(ui, note)
}

fills :: proc(ui: ^doui.Context) {
	section(
		ui,
		"Gradients",
		"linear_gradient spreads colors evenly; gradient_stops places up to four. hover takes a gradient too.",
	)
	if doui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = doui.grow()}) {
		box := tile(ui)
		box.gradient = doui.linear_gradient(135, doui.rgb(0x6366f1), doui.rgb(0xec4899))
		box.hover = {
			gradient = doui.linear_gradient(135, doui.rgb(0x8b5cf6), doui.rgb(0xf97316)),
		}
		box.text = {
			color  = doui.rgb(0xffffff),
			weight = .Bold,
		}
		if doui.box(ui, box) {
			doui.text(ui, "Hover me")
		}

		box = tile(ui)
		box.gradient = doui.linear_gradient(90, doui.rgb(0xf43f5e), doui.rgb(0xfacc15), doui.rgb(0x22c55e))
		box.text = {
			color  = doui.rgb(0xffffff),
			weight = .Bold,
		}
		if doui.box(ui, box) {
			doui.text(ui, "Three colors")
		}

		box = tile(ui)
		box.gradient = doui.gradient_stops(
			90,
			{0, doui.rgb(0x22c55e)},
			{0.3, doui.rgb(0x06b6d4)},
			{1, doui.with_alpha(doui.rgb(0x06b6d4), 0)},
		)
		box.border = BORDER
		box.border_width = 1
		if doui.box(ui, box) {
			doui.text(ui, "Stops, fade out")
		}

		box = tile(ui)
		box.gradient = doui.linear_gradient(180, doui.rgb(0x0ea5e9), doui.rgb(0x1e3a8a))
		box.radius = 50
		box.width = doui.fixed(100)
		box.text = {
			color = doui.rgb(0xffffff),
		}
		if doui.box(ui, box) {
			doui.text(ui, "Round")
		}
	}
}

borders :: proc(ui: ^doui.Context) {
	section(
		ui,
		"Borders",
		"border_style, border_sides for one width per side, border_above to draw over the children.",
	)
	if doui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = doui.grow()}) {
		box := tile(ui)
		box.border = MUTED_FG
		box.border_width = 2
		box.border_style = .Dashed
		if doui.box(ui, box) {
			doui.text(ui, "Dashed")
		}

		box = tile(ui)
		box.border = MUTED_FG
		box.border_width = 3
		box.border_style = .Dotted
		if doui.box(ui, box) {
			doui.text(ui, "Dotted")
		}

		box = tile(ui)
		box.radius = 0
		box.fill = MUTED
		box.border = RING
		box.border_sides = {
			bottom = 3,
		}
		if doui.box(ui, box) {
			doui.text(ui, "Bottom only")
		}

		box = tile(ui)
		box.border = doui.rgb(0xf59e0b)
		box.border_sides = {
			left   = 6,
			top    = 1,
			right  = 1,
			bottom = 1,
		}
		if doui.box(ui, box) {
			doui.text(ui, "Per side")
		}

		box = tile(ui)
		box.padding = {}
		box.clip = true
		box.border = doui.with_alpha(FG, 60)
		box.border_width = 4
		box.border_above = true
		if doui.box(ui, box) {
			cover := doui.Box {
				width = doui.grow(),
				height = doui.grow(),
				gradient = doui.linear_gradient(180, doui.rgb(0xf97316), doui.rgb(0x7c2d12)),
				align = .Center,
				justify = .Center,
				text = {color = doui.rgb(0xffffff)},
			}
			if doui.box(ui, cover) {
				doui.text(ui, "Border above")
			}
		}
	}
}

pin :: proc(ui: ^doui.Context, label: string, at: doui.Vec2, offset: doui.Vec2 = {}) {
	box := doui.Box {
		position = .Absolute,
		anchor = at,
		pivot = at,
		offset = offset,
		padding = {6, 2, 6, 2},
		radius = 4,
		fill = PRIMARY,
		text = {color = PRIMARY_FG, size = 12},
	}
	if doui.box(ui, box) {
		doui.text(ui, label, {nowrap = true})
	}
}

placement :: proc(ui: ^doui.Context) {
	section(
		ui,
		"Absolute boxes",
		"anchor is a point on the parent, pivot the point on the box placed there, both as fractions. offset nudges it.",
	)
	stage := doui.Box {
		width        = doui.grow(),
		height       = doui.fixed(180),
		radius       = 8,
		border       = BORDER,
		border_width = 1,
		fill         = MUTED,
	}
	if doui.box(ui, stage) {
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

	doui.text(ui, "A notification dot hangs off the corner of a button:")
	if doui.row(ui, {gap = 24}) {
		for count in ([?]int{3, 12, 99}) {
			doui.scope(ui, count)
			if doui.box(ui, {}) {
				doui.button(ui, "Inbox")
				dot := doui.Box {
					position = .Absolute,
					anchor = {1, 0},
					pivot = {0.5, 0.5},
					padding = {5, 1, 5, 1},
					radius = 999,
					fill = DANGER,
					text = {color = DANGER_FG, size = 11, weight = .Bold},
				}
				if doui.box(ui, dot) {
					doui.text(ui, fmt.tprint(count))
				}
			}
		}
	}
}

blocking :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"block_pointer",
		"A box with block_pointer catches clicks and the wheel so nothing under it gets them, without becoming clickable or focusable.",
	)
	doui.checkbox(ui, "Cover the button with a blocking glass", &s.blocked)
	area := doui.Box {
		width   = doui.fixed(320),
		height  = doui.fixed(90),
		align   = .Center,
		justify = .Center,
	}
	if doui.box(ui, area) {
		if doui.button(ui, fmt.tprintf("Clicked %d times", s.clicks), {variant = .Primary}).clicked {
			s.clicks += 1
		}
		glass := doui.Box {
			position = .Absolute,
			width = doui.grow(),
			height = doui.grow(),
			radius = 8,
			fill = doui.with_alpha(FG, s.blocked ? 30 : 0),
			border = MUTED_FG,
			border_width = 1,
			border_style = .Dashed,
			block_pointer = s.blocked,
			align = .End,
			justify = .End,
			padding = doui.all(6),
			text = {size = 12, color = MUTED_FG},
		}
		if doui.box(ui, glass) {
			doui.text(ui, s.blocked ? "Blocked" : "Passes clicks through")
		}
	}
}

gaps :: proc(ui: ^doui.Context) {
	section(
		ui,
		"gap and row_gap",
		"gap(ui, size, cross) is a spacer: size along the parent, cross across it. Wrapping rows take gap and row_gap.",
	)
	if doui.row(ui, {align = .Center}) {
		doui.badge(ui, "A")
		doui.gap(ui, 4)
		doui.badge(ui, "4 px")
		doui.gap(ui, 32)
		doui.badge(ui, "32 px")
		doui.gap(ui, 64, 0)
		doui.badge(ui, "64 px")
	}
	if doui.row(ui, {gap = 6, row_gap = 18, wrap = true, width = doui.fixed(420)}) {
		for i in 0 ..< 14 {
			doui.scope(ui, i)
			doui.badge(ui, fmt.tprintf("tag %d", i + 1), .Outline)
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.scroll(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {padding = doui.all(24), gap = 10, width = doui.grow()}) {
			doui.heading(ui, "Boxes")
			fills(ui)
			borders(ui)
			placement(ui)
			blocking(ui, s)
			gaps(ui)
		}
	}
}

main :: proc() {
	state: State
	doui.run({title = "Boxes", size = {960, 760}}, app, &state)
}

BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
DANGER :: doui.Color{0xdc, 0x26, 0x26, 255}
DANGER_FG :: doui.Color{0xff, 0xff, 0xff, 255}
FG :: doui.Color{0x09, 0x09, 0x0b, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
PRIMARY :: doui.Color{0x18, 0x18, 0x1b, 255}
PRIMARY_FG :: doui.Color{0xfa, 0xfa, 0xfa, 255}
RING :: doui.Color{0x3b, 0x82, 0xf6, 255}
