// Box.transform: 2D and 3D transforms that drawing and pointer input both follow.
package transforms

import "core:fmt"
import "core:math"
import "core:os"
import "core:strings"
import "libs:dui"

State :: struct {
	// The playground's transform, with angles in degrees for the sliders.
	rotate:      f32,
	rotate_x:    f32,
	rotate_y:    f32,
	skew_x:      f32,
	skew_y:      f32,
	scale_x:     f32,
	scale_y:     f32,
	translate_z: f32,
	perspective: f32,
	origin_x:    f32,
	origin_y:    f32,
	backface:    bool,
	wobble:      bool,
	clicks:      int,
	note:        strings.Builder,
	flipped:     bool,
	spin:        f32,
	tilt:        f32,
	auto_spin:   bool,
	cover:       int,
	volume:      f32,
	playing:     string,
	last_time:   f64,
}

DEG :: math.PI / 180

PAGE :: dui.Color{0xf6, 0xf6, 0xf8, 255}
STAGE :: dui.Color{0x0f, 0x12, 0x1e, 255}
STAGE_LINE :: dui.Color{0x1d, 0x22, 0x35, 255}
INK :: dui.Color{0x0b, 0x0d, 0x14, 255}
SOFT :: dui.Color{0x6b, 0x72, 0x80, 255}
WHITE :: dui.Color{255, 255, 255, 255}
CARD_SHADOW :: dui.Shadow {
	color  = {0, 0, 0, 90},
	offset = {0, 12},
	blur   = 30,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	dt := f32(0)
	if state.last_time > 0 do dt = f32(min(ui.time - state.last_time, 0.1))
	state.last_time = ui.time

	if dui.scroll(ui, {width = dui.grow(), height = dui.grow(), fill = PAGE}) {
		if dui.column(ui, {width = dui.grow(), padding = dui.all(40), gap = 40}) {
			if dui.column(ui, {gap = 6}) {
				dui.heading(ui, "Transforms", 32)
				dui.text(
					ui,
					"Box.transform turns, scales, skews and tilts boxes in 3D. Drawing and the pointer both follow it, so everything inside stays clickable and editable.",
					{color = SOFT, width = dui.grow()},
				)
			}
			playground(ui, state, dt)
			flip_card(ui, state)
			tilt_cards(ui, state)
			cube(ui, state, dt)
			cover_flow(ui, state)
			flat_tiles(ui)
			nested(ui, state)
		}
	}
}

section :: proc(ui: ^dui.UI, title, note: string) {
	if dui.column(ui, {gap = 4, width = dui.grow()}) {
		dui.text(ui, title, {size = 20, weight = .Bold, color = INK})
		dui.text(ui, note, {color = SOFT, width = dui.grow()})
	}
}

stage :: proc(width, height: dui.Size) -> dui.Box {
	return {
		width = width,
		height = height,
		fill = STAGE,
		radius = 18,
		align = .Center,
		justify = .Center,
		clip = true,
		border = STAGE_LINE,
		border_width = 1,
	}
}

// Playground

playground :: proc(ui: ^dui.UI, state: ^State, dt: f32) {
	section(
		ui,
		"Playground",
		"Every field of dui.Transform. The card keeps working through it: press the button, type in the field.",
	)
	if state.wobble {
		state.rotate_y = 35 * math.sin(f32(ui.time) * 1.3)
		state.rotate_x = 18 * math.sin(f32(ui.time) * 0.9)
		dui.next_frame(ui)
	}

	if dui.row(ui, {gap = 24, width = dui.grow(), align = .Stretch}) {
		if dui.box(ui, stage(dui.grow(), dui.fixed(460))) {
			t := dui.Transform {
				rotate          = state.rotate * DEG,
				rotate_x        = state.rotate_x * DEG,
				rotate_y        = state.rotate_y * DEG,
				skew            = {state.skew_x * DEG, state.skew_y * DEG},
				scale           = {state.scale_x, state.scale_y},
				translate_z     = state.translate_z,
				perspective     = state.perspective,
				origin          = {state.origin_x, state.origin_y},
				backface_hidden = state.backface,
			}
			subject := dui.Box {
				width     = dui.fixed(300),
				padding   = dui.all(22),
				gap       = 12,
				radius    = 18,
				gradient  = dui.linear_gradient(
					135,
					dui.rgb(0x6366f1),
					dui.rgb(0xa855f7),
					dui.rgb(0xec4899),
				),
				shadow    = CARD_SHADOW,
				transform = t,
			}
			if dui.column(ui, subject) {
				dui.text(ui, "Hello, 3D", {size = 26, weight = .Bold, color = WHITE})
				dui.text(
					ui,
					"Text stays sharp: 2D turns draw from glyph outlines, 3D ones at extra density.",
					{color = dui.with_alpha(WHITE, 220), width = dui.grow()},
				)
				dui.field(ui, &state.note, {placeholder = "Type here", label = "Note"})
				label := fmt.tprintf("Pressed %d times", state.clicks)
				if dui.button(ui, label, {variant = .Secondary, width = dui.grow()}).clicked {
					state.clicks += 1
				}
			}
		}

		if dui.column(ui, {width = dui.fixed(380), gap = 10}) {
			control(ui, "rotate", &state.rotate, -180, 180, 1, "°", 1)
			control(ui, "rotate_x", &state.rotate_x, -180, 180, 1, "°", 2)
			control(ui, "rotate_y", &state.rotate_y, -180, 180, 1, "°", 3)
			control(ui, "translate_z", &state.translate_z, -200, 200, 1, "px", 4)
			control(ui, "perspective", &state.perspective, 0, 2000, 10, "px", 5)
			control(ui, "scale.x", &state.scale_x, -2, 2, 0.05, "", 6)
			control(ui, "scale.y", &state.scale_y, -2, 2, 0.05, "", 7)
			control(ui, "skew.x", &state.skew_x, -60, 60, 1, "°", 8)
			control(ui, "skew.y", &state.skew_y, -60, 60, 1, "°", 9)
			control(ui, "origin.x", &state.origin_x, -0.5, 0.5, 0.05, "", 10)
			control(ui, "origin.y", &state.origin_y, -0.5, 0.5, 0.05, "", 11)
			dui.toggle_switch(ui, "backface_hidden", &state.backface)
			dui.toggle_switch(ui, "Wobble", &state.wobble)
			if dui.row(ui, {gap = 8, wrap = true, row_gap = 8}) {
				if dui.button(ui, "Reset", {variant = .Outline}).clicked do reset(state)
				if dui.button(ui, "Tilt", {variant = .Outline}).clicked {
					reset(state)
					state.rotate_x, state.rotate_y, state.perspective = 20, -30, 800
				}
				if dui.button(ui, "Fly in", {variant = .Outline}).clicked {
					reset(state)
					state.rotate_x, state.translate_z, state.perspective = 55, -120, 600
				}
				if dui.button(ui, "Lean", {variant = .Outline}).clicked {
					reset(state)
					state.skew_x, state.rotate = -15, 6
				}
				if dui.button(ui, "Hinge", {variant = .Outline}).clicked {
					reset(state)
					state.rotate_y, state.origin_x, state.perspective = -60, -0.5, 700
				}
				if dui.button(ui, "Back", {variant = .Outline}).clicked {
					reset(state)
					state.rotate_y, state.perspective = 160, 900
				}
			}
		}
	}
}

reset :: proc(state: ^State) {
	state.rotate, state.rotate_x, state.rotate_y = 0, 0, 0
	state.skew_x, state.skew_y = 0, 0
	state.scale_x, state.scale_y = 1, 1
	state.translate_z, state.perspective = 0, 0
	state.origin_x, state.origin_y = 0, 0
	state.wobble = false
}

control :: proc(
	ui: ^dui.UI,
	label: string,
	value: ^f32,
	lo, hi, step: f32,
	unit: string,
	key: u64,
) {
	if dui.row(ui, {gap = 10, align = .Center, width = dui.grow(), key = key}) {
		dui.text(ui, label, {width = dui.fixed(90), size = 13, mono = true, key = key})
		dui.slider(
			ui,
			value,
			{min = lo, max = hi, step = step, width = dui.grow(), label = label, key = key},
		)
		shown := fmt.tprintf("%.0f%s", value^, unit)
		if step < 1 do shown = fmt.tprintf("%.2f", value^)
		dui.text(ui, shown, {width = dui.fixed(56), size = 13, align = .End, key = key})
	}
}

// Flip card: two faces turned half a turn apart, each hiding its back.

flip_card :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Flip",
		"Two faces half a turn apart with backface_hidden, eased with transition = {properties = {.Transform}}. Click the card.",
	)
	if dui.box(ui, stage(dui.grow(), dui.fixed(320))) {
		angle: f32 = math.PI if state.flipped else 0
		flip := dui.Transition {
			properties = {.Transform},
			duration   = 0.8,
			ease       = dui.EASE_IN_OUT,
		}
		holder := dui.Box {
			width     = dui.fixed(360),
			height    = dui.fixed(220),
			clickable = true,
			role      = .Button,
			label     = "Flip card",
			cursor    = .Pointer,
		}
		if dui.box(ui, holder) {
			face :: proc(turn: f32, flip: dui.Transition) -> dui.Box {
				return {
					position = .Absolute,
					width = dui.fixed(360),
					height = dui.fixed(220),
					padding = dui.all(24),
					radius = 18,
					shadow = CARD_SHADOW,
					transform = {rotate_y = turn, perspective = 1000, backface_hidden = true},
					transition = flip,
				}
			}
			front := face(angle, flip)
			front.gradient = dui.linear_gradient(120, dui.rgb(0x0ea5e9), dui.rgb(0x6366f1))
			front.justify = .End
			front.gap = 6
			if dui.column(ui, front) {
				dui.text(ui, "4012  8888  8888  1881", {size = 22, mono = true, color = WHITE})
				dui.text(
					ui,
					"ADA LOVELACE        12/29",
					{size = 13, mono = true, color = dui.with_alpha(WHITE, 200)},
				)
			}
			back := face(angle - math.PI, flip)
			back.gradient = dui.linear_gradient(120, dui.rgb(0x1e293b), dui.rgb(0x334155))
			back.padding = {
				top = 28,
			}
			back.gap = 18
			if dui.column(ui, back) {
				dui.leaf(ui, {width = dui.grow(), height = dui.fixed(42), fill = INK})
				if dui.row(ui, {padding = {left = 24, right = 24}, gap = 12, align = .Center}) {
					dui.leaf(
						ui,
						{
							width = dui.fixed(200),
							height = dui.fixed(34),
							fill = dui.rgb(0xe5e7eb),
							radius = 4,
						},
					)
					dui.text(ui, "CVV 737", {mono = true, color = WHITE})
				}
			}
		}
		if dui.interact(ui, ui.last_id).clicked do state.flipped = !state.flipped
	}
	dui.text(ui, "Showing the back" if state.flipped else "Showing the front", {color = SOFT})
}

// Tilt: cards that lean toward the pointer, lifted toward the viewer.

COVERS := [?]struct {
	title, artist: string,
	from, to:      u32,
} {
	{"Night Drive", "Neon Coast", 0xf43f5e, 0x7c3aed},
	{"Low Tide", "Harbour", 0x06b6d4, 0x1e3a8a},
	{"Copper", "Field Notes", 0xf59e0b, 0xb45309},
	{"Glasshouse", "Fern", 0x22c55e, 0x065f46},
	{"Static", "Radio Mast", 0x64748b, 0x0f172a},
	{"Bloom", "Petals", 0xec4899, 0xf97316},
	{"Orbit", "Satellites", 0x8b5cf6, 0x0ea5e9},
}

tilt_cards :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Tilt",
		"Each card leans toward the pointer: rotate_x and rotate_y from where the pointer is, translate_z to lift it. The buttons on them still take clicks.",
	)
	if dui.box(ui, stage(dui.grow(), dui.fixed(320))) {
		if dui.row(ui, {gap = 36}) {
			for i in 0 ..< 3 {
				key := u64(i + 1)
				holder := dui.Box {
					width  = dui.fixed(220),
					height = dui.fixed(240),
					key    = key,
				}
				if dui.box(ui, holder) {
					rect := dui.rect_of(ui, ui.last_id)
					pointer := dui.pointer_pos(ui)
					t := dui.Transform{}
					shadow := CARD_SHADOW
					if rect.w > 0 && dui.rect_contains(rect, pointer) {
						at := dui.Vec2 {
							(pointer.x - rect.x) / rect.w - 0.5,
							(pointer.y - rect.y) / rect.h - 0.5,
						}
						t = {
							rotate_x    = -at.y * 0.6,
							rotate_y    = at.x * 0.6,
							translate_z = 40,
							perspective = 700,
						}
						shadow = {
							color  = {0, 0, 0, 120},
							offset = {-at.x * 30, 24 - at.y * 20},
							blur   = 40,
						}
					}
					cover := COVERS[i * 2]
					card := dui.Box {
						width = dui.grow(),
						height = dui.grow(),
						padding = dui.all(20),
						gap = 8,
						radius = 18,
						justify = .End,
						gradient = dui.linear_gradient(
							150,
							dui.rgb(cover.from),
							dui.rgb(cover.to),
						),
						shadow = shadow,
						transform = t,
						transition = {
							properties = {.Transform, .Shadow},
							duration = 0.18,
							ease = dui.EASE_OUT,
						},
						key = key,
					}
					if dui.column(ui, card) {
						dui.text(
							ui,
							cover.title,
							{size = 22, weight = .Bold, color = WHITE, key = key},
						)
						dui.text(ui, cover.artist, {color = dui.with_alpha(WHITE, 210), key = key})
						play := dui.Button {
							variant = .Secondary,
							key     = key,
							label   = fmt.tprintf("Play %s", cover.title),
						}
						if dui.button(ui, "Play", play).clicked do state.playing = cover.title
					}
				}
			}
		}
	}
	if state.playing != "" do dui.text(ui, fmt.tprintf("Playing %s", state.playing), {color = SOFT})
}

// Cube: six faces, each turned out from the centre, hiding the ones that face away.

CUBE :: 170

cube :: proc(ui: ^dui.UI, state: ^State, dt: f32) {
	section(
		ui,
		"Cube",
		"Six boxes in one place, each turned to its side and pushed out with translate_z; backface_hidden hides the far ones. Drag to turn it.",
	)
	if state.auto_spin {
		state.spin += dt * 0.6
		dui.next_frame(ui)
	}
	if dui.row(ui, {gap = 24, width = dui.grow(), align = .Center}) {
		if dui.box(ui, stage(dui.grow(), dui.fixed(380))) {
			if dui.box(ui, {width = dui.fixed(CUBE), height = dui.fixed(CUBE)}) {
				drag := dui.region(
					ui,
					{
						position = .Absolute,
						offset = {-200, -100},
						width = dui.fixed(CUBE + 400),
						height = dui.fixed(CUBE + 200),
						cursor = .Grab,
					},
				)
				if drag.held[.Left] {
					state.spin += drag.delta.x * 0.01
					state.tilt = clamp(state.tilt - drag.delta.y * 0.01, -1.4, 1.4)
				}

				Face :: struct {
					label: string,
					color: u32,
					t:     dui.Transform,
				}
				half := f32(CUBE) / 2
				p := f32(900)
				faces := [6]Face {
					{"Front", 0x6366f1, {rotate_x = state.tilt, rotate_y = state.spin}},
					{
						"Right",
						0x0ea5e9,
						{rotate_x = state.tilt, rotate_y = state.spin + math.PI / 2},
					},
					{"Back", 0x22c55e, {rotate_x = state.tilt, rotate_y = state.spin + math.PI}},
					{
						"Left",
						0xf59e0b,
						{rotate_x = state.tilt, rotate_y = state.spin - math.PI / 2},
					},
					// Turning a top face about y turns it in its own plane: rotate after rotate_x.
					{"Top", 0xec4899, {rotate_x = state.tilt + math.PI / 2, rotate = -state.spin}},
					{
						"Bottom",
						0x64748b,
						{rotate_x = state.tilt - math.PI / 2, rotate = state.spin},
					},
				}
				for face, i in faces {
					t := face.t
					t.translate_z = half
					t.perspective = p
					t.backface_hidden = true
					box := dui.Box {
						position     = .Absolute,
						width        = dui.fixed(CUBE),
						height       = dui.fixed(CUBE),
						align        = .Center,
						justify      = .Center,
						radius       = 10,
						gradient     = dui.linear_gradient(
							135,
							dui.rgb(face.color),
							dui.with_alpha(dui.rgb(face.color), 170),
						),
						border       = dui.with_alpha(WHITE, 90),
						border_width = 2,
						transform    = t,
						key          = u64(i + 1),
					}
					if dui.box(ui, box) {
						dui.text(
							ui,
							face.label,
							{size = 24, weight = .Bold, color = WHITE, key = u64(i + 1)},
						)
					}
				}
			}
		}
		if dui.column(ui, {gap = 12, width = dui.fixed(220)}) {
			dui.toggle_switch(ui, "Spin", &state.auto_spin)
			if dui.button(ui, "Front on", {variant = .Outline}).clicked {
				state.spin, state.tilt = 0, 0
			}
			dui.text(
				ui,
				fmt.tprintf("spin %.0f°  tilt %.0f°", state.spin / DEG, state.tilt / DEG),
				{color = SOFT, size = 13},
			)
		}
	}
}

// Cover flow: covers turned toward the one in the middle, sliding as the choice moves.

cover_flow :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Cover flow",
		"Side covers turn toward the middle with rotate_y; the chosen one comes forward with translate_z. Translate and transform both ease. Click a cover or use the arrows.",
	)
	if dui.key_pressed(ui, .Left) do state.cover = max(state.cover - 1, 0)
	if dui.key_pressed(ui, .Right) do state.cover = min(state.cover + 1, len(COVERS) - 1)

	if dui.box(ui, stage(dui.grow(), dui.fixed(340))) {
		if dui.box(ui, {width = dui.fixed(200), height = dui.fixed(200)}) {
			// Far covers first, so nearer ones draw over them.
			order: [len(COVERS)]int
			for i in 0 ..< len(COVERS) do order[i] = i
			for a in 1 ..< len(order) {
				for b := a;
				    b > 0 && abs(order[b] - state.cover) > abs(order[b - 1] - state.cover);
				    b -= 1 {
					order[b], order[b - 1] = order[b - 1], order[b]
				}
			}
			for i in order {
				d := i - state.cover
				x := f32(d) * 70
				t := dui.Transform {
					perspective = 800,
				}
				if d < 0 {
					x -= 90
					t.rotate_y = 1.0
				} else if d > 0 {
					x += 90
					t.rotate_y = -1.0
				} else {
					t.translate_z = 80
				}
				cover := COVERS[i]
				box := dui.Box {
					position = .Absolute,
					width = dui.fixed(200),
					height = dui.fixed(200),
					padding = dui.all(16),
					radius = 10,
					justify = .End,
					gradient = dui.linear_gradient(160, dui.rgb(cover.from), dui.rgb(cover.to)),
					shadow = CARD_SHADOW,
					translate = {x, 0},
					transform = t,
					transition = {
						properties = {.Transform, .Translate},
						duration = 0.45,
						ease = dui.EASE_OUT,
					},
					clickable = true,
					role = .Button,
					label = cover.title,
					cursor = .Pointer,
					key = u64(i + 1),
				}
				if dui.column(ui, box) {
					dui.text(
						ui,
						cover.title,
						{size = 18, weight = .Bold, color = WHITE, key = u64(i + 1)},
					)
					dui.text(
						ui,
						cover.artist,
						{size = 13, color = dui.with_alpha(WHITE, 210), key = u64(i + 1)},
					)
				}
				if dui.interact(ui, ui.last_id).clicked do state.cover = i
			}
		}
	}
	if dui.row(ui, {gap = 8, align = .Center}) {
		if dui.button(ui, "Previous", {variant = .Outline}).clicked do state.cover = max(state.cover - 1, 0)
		if dui.button(ui, "Next", {variant = .Outline}).clicked do state.cover = min(state.cover + 1, len(COVERS) - 1)
		dui.text(
			ui,
			fmt.tprintf("%s, by %s", COVERS[state.cover].title, COVERS[state.cover].artist),
			{color = SOFT},
		)
	}
}

// 2D: hover looks with a transform, eased.

flat_tiles :: proc(ui: ^dui.UI) {
	section(
		ui,
		"Hover",
		"A look's transform replaces the box's while it shows, so hover = {transform = ...} eases in and out. These stay in 2D and draw in place.",
	)
	Tile :: struct {
		label: string,
		color: u32,
		hover: dui.Transform,
	}
	tiles := [?]Tile {
		{"rotate", 0x6366f1, {rotate = 12 * DEG}},
		{"scale", 0x0ea5e9, {scale = {1.15, 1.15}}},
		{"skew", 0x22c55e, {skew = {-14 * DEG, 0}}},
		{"origin", 0xf59e0b, {rotate = -14 * DEG, origin = {-0.5, 0.5}}},
		{"mirror", 0xec4899, {scale = {-1, 1}}},
		{"lift", 0x8b5cf6, {translate_z = 60, perspective = 500}},
	}
	if dui.row(ui, {gap = 20, wrap = true, row_gap = 20, width = dui.grow()}) {
		for tile, i in tiles {
			box := dui.Box {
				width = dui.fixed(150),
				height = dui.fixed(110),
				radius = 14,
				align = .Center,
				justify = .Center,
				fill = dui.rgb(tile.color),
				hover = {transform = tile.hover},
				transition = {properties = {.Transform}, duration = 0.3, ease = dui.EASE_OUT},
				key = u64(i + 1),
			}
			if dui.box(ui, box) {
				dui.text(
					ui,
					tile.label,
					{size = 18, weight = .Bold, color = WHITE, key = u64(i + 1)},
				)
			}
		}
	}
}

// Nested: a turned panel holding a card in perspective holding a spinning badge and a slider.

nested :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Nested",
		"Transforms compose: a 2D turn around a 3D tilt around a spinning badge. The slider inside still tracks the pointer through both.",
	)
	dui.next_frame(ui)
	if dui.box(ui, stage(dui.grow(), dui.fixed(360))) {
		panel := dui.Box {
			padding = dui.all(26),
			radius = 20,
			fill = dui.rgb(0x1e293b),
			border = STAGE_LINE,
			border_width = 1,
			transform = {rotate = -6 * DEG},
		}
		if dui.box(ui, panel) {
			card := dui.Box {
				width = dui.fixed(340),
				padding = dui.all(22),
				gap = 14,
				radius = 16,
				fill = WHITE,
				shadow = CARD_SHADOW,
				transform = {rotate_x = 28 * DEG, rotate_y = -18 * DEG, perspective = 700},
			}
			if dui.column(ui, card) {
				if dui.row(ui, {gap = 14, align = .Center}) {
					badge := dui.Box {
						width = dui.fixed(44),
						height = dui.fixed(44),
						radius = 10,
						align = .Center,
						justify = .Center,
						gradient = dui.linear_gradient(135, dui.rgb(0xf43f5e), dui.rgb(0xf59e0b)),
						transform = {rotate = f32(math.mod(ui.time, 2 * math.PI))},
					}
					if dui.box(ui, badge) {
						dui.text(ui, "★", {size = 20, color = WHITE})
					}
					if dui.column(ui, {gap = 2}) {
						dui.text(ui, "Volume", {weight = .Bold, color = INK})
						dui.text(
							ui,
							fmt.tprintf("%.0f%%", state.volume),
							{size = 13, color = SOFT},
						)
					}
				}
				dui.slider(
					ui,
					&state.volume,
					{min = 0, max = 100, step = 1, width = dui.grow(), label = "Volume"},
				)
			}
		}
	}
}

main :: proc() {
	state := State {
		scale_x     = 1,
		scale_y     = 1,
		rotate_x    = 18,
		rotate_y    = -28,
		perspective = 900,
		cover       = 3,
		volume      = 60,
		spin        = 0.6,
		tilt        = -0.45,
	}
	defer strings.builder_destroy(&state.note)
	exit_code := dui.run({title = "Transforms", size = {1240, 900}}, app, &state)
	if exit_code != 0 do os.exit(exit_code)
}
