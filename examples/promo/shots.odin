// The film: six shots. `update_*` draws the dui textures a frame needs, `compose_*` places them in
// space at a time u seconds into the shot.
package promo

import "base:runtime"
import "core:fmt"
import "core:math"
import la "core:math/linalg"
import "libs:dui"
import "libs:video"

FOV :: 40 * math.RAD_PER_DEG
// Where a point is a pixel at z = 0.
DISTANCE :: f32(1483.7)

HOT :: [3]f32{1.0, 0.102, 0.0137} // the accent, linear
WHITE :: [3]f32{1, 1, 1}

mix :: proc(a, b: $T/[$N]f32, k: f32) -> T {
	return a + (b - a) * k
}

smooth :: proc(a, b, x: f64) -> f32 {
	k := f32(clamp((x - a) / (b - a), 0, 1))
	return k * k * (3 - 2 * k)
}

noise :: proc(i, salt: int) -> f32 {
	v := math.sin(f32(i) * 12.9898 + f32(salt) * 78.233) * 43758.5453
	return v - math.floor(v)
}

at :: proc(pos: [3]f32, yaw: f32 = 0, pitch: f32 = 0, roll: f32 = 0) -> Mat {
	return(
		la.matrix4_translate_f32(pos) *
		la.matrix4_rotate_f32(yaw, {0, 1, 0}) *
		la.matrix4_rotate_f32(pitch, {1, 0, 0}) *
		la.matrix4_rotate_f32(roll, {0, 0, 1}) \
	)
}

image :: proc(tex: ^Tex, m: Mat, scale: f32 = 1, alpha: f32 = 1, layer := 1) -> Quad {
	return {m = m, tex = tex, size = tex.size * scale, color = WHITE, alpha = alpha, layer = layer}
}

glow :: proc(m: Mat, size: [2]f32, color: [3]f32, alpha: f32, soft: f32, layer := 0) -> Quad {
	return {
		m = m,
		size = size,
		color = color,
		alpha = alpha,
		soft = soft,
		radius = soft,
		add = true,
		layer = layer,
	}
}

hud :: proc(shot: ^Shot, tex: ^Tex, pos: [2]f32, scale: f32 = 1, alpha: f32 = 1, roll: f32 = 0) {
	append(&shot.hud, image(tex, at({pos.x, pos.y, 0}, roll = roll), scale, alpha))
}

orbit :: proc(target: [3]f32, distance, yaw, pitch: f32) -> [3]f32 {
	return(
		target +
		[3]f32{math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)} *
			distance \
	)
}

SNAPPY :: dui.Spring {
	stiffness = 260,
	damping   = 22,
}
SOFT :: dui.Spring {
	stiffness = 90,
	damping   = 16,
}

CODE :: `if dui.button(ui, "Save").clicked do save()`

Assets :: struct {
	glyphs:      [len(CODE)]^Tex,
	advance:     f32,
	save:        ^Tex,
	arrow:       ^Tex,
	widgets:     [dynamic]^Tex,
	pieces:      [dynamic]Piece,
	rows_ui:     ^dui.UI,
	rows_tex:    Tex,
	rows_id:     dui.Id,
	counter:     Tex,
	counter_row: int,
}

assets: Assets

code_color :: proc(i: int) -> dui.Color {
	switch {
	case i < 2, i >= 34 && i < 36:
		return dui.rgb(ORANGE) // if, do
	case i >= 19 && i < 25:
		return dui.rgb(0x8be28b) // "Save"
	case i >= 7 && i < 13:
		return dui.rgb(0x8fb8ff) // button
	}
	return dui.rgb(0xf4f4f5)
}

Glyph :: struct {
	text:  string,
	color: dui.Color,
}

glyph_build :: proc(ui: ^dui.UI, data: rawptr) {
	glyph := (^Glyph)(data)
	if dui.box(ui, {padding = {20, 20, 0, 0}}) {
		dui.text(
			ui,
			glyph.text,
			{size = 72, color = glyph.color, font = studio.code, nowrap = true},
		)
	}
}

GLYPH_CELL :: [2]f32{90, 130}

save_build :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.box(ui, {padding = dui.all(20)}) {
		_ = dui.button(ui, "Save", {variant = .Primary, size = .Large})
	}
}

arrow_build :: proc(ui: ^dui.UI, data: rawptr) {
	dui.svg(
		ui,
		`<svg viewBox="0 0 24 34"><path d="M3 2 L3 27 L9 21.5 L13.5 32 L18 30 L13.5 20 L21.5 20 Z" fill="#0b0b0f" stroke="#ffffff" stroke-width="2.2" stroke-linejoin="round"/></svg>`,
		{width = dui.fixed(24), height = dui.fixed(34)},
	)
}

WIDGETS :: 32

widget_build :: proc(ui: ^dui.UI, data: rawptr) {
	kind := (^int)(data)^
	on := kind % 3 != 0
	value := f32(25 + kind * 17 % 70)
	choice := kind % 3
	color := dui.rgb(ORANGE)

	frame := dui.Box {
		padding = dui.all(16),
		gap     = 10,
		radius  = 14,
		fill    = dui.rgb(0xffffff),
	}
	if dui.box(ui, {padding = dui.all(10)}) {
		if dui.column(ui, frame) {
			switch kind % 16 {
			case 0:
				labels := []string{"Deploy", "Share", "Save"}
				_ = dui.button(ui, labels[kind % 3], {variant = .Primary, size = .Large})
			case 1:
				_ = dui.toggle_switch(ui, "Live reload", &on)
			case 2:
				_ = dui.checkbox(ui, "Accessible", &on)
				_ = dui.checkbox(ui, "Bidirectional", &on)
			case 3:
				_ = dui.slider(
					ui,
					&value,
					{min = 0, max = 100, step = 1, width = dui.fixed(220), label = "Value"},
				)
			case 4:
				_ = dui.segmented(ui, &choice, {"Day", "Week", "Month"})
			case 5:
				if dui.row(ui, {gap = 6}) {
					dui.badge(ui, "Odin", .Primary)
					dui.badge(ui, "Metal")
					dui.badge(ui, "wasm")
				}
			case 6:
				if dui.row(ui, {gap = 6}) {
					dui.kbd(ui, "⌘")
					dui.kbd(ui, "⇧")
					dui.kbd(ui, "P")
				}
			case 7:
				_ = dui.color_editor(ui, &color, {width = 200, height = 120})
			case 8:
				_ = dui.radio_group(ui, &choice, {"Arrow keys", "Tab order", "Type ahead"})
			case 9:
				dui.text(ui, "Uploading", {weight = .Medium})
				dui.progress(ui, value / 100)
				dui.muted(ui, "build/dui.mp4")
			case 10:
				_ = dui.button(ui, "Delete", {variant = .Danger})
			case 11:
				if dui.row(ui, {gap = 10, align = .Center}) {
					_ = dui.spinner(ui, {size = 22, color = dui.rgb(ORANGE)})
					dui.text(ui, "Shaping text…")
				}
			case 12:
				dui.text(ui, "مرحبا بالعالم", {size = 24, weight = .Bold})
				dui.text(ui, "שלום עולם", {size = 20})
			case 13:
				dui.text(ui, "こんにちは 🎉", {size = 24, weight = .Bold})
			case 14:
				_ = dui.button(ui, "Cancel")
			case 15:
				dui.text(ui, "98", {size = 54, weight = .Bold, color = dui.rgb(ORANGE)})
				dui.muted(ui, "unread")
			}
		}
	}
}

assets_init :: proc() {
	code := CODE
	assets.advance = words("MMMMMMMMMMMMMMMMMMMM", 72, font = studio.code).size.x / 20
	for i in 0 ..< len(code) {
		glyph := Glyph{code[i:i + 1], code_color(i)}
		studio.clock += 10
		out := run_ui(studio.scratch, GLYPH_CELL, 2, studio.clock, glyph_build, &glyph)
		w, h := int(GLYPH_CELL.x * 2), int(GLYPH_CELL.y * 2)
		tex := new(Tex)
		upload(tex, paint(out.commands, w, h), w, 0, 0, w, h, 2)
		assets.glyphs[i] = tex
	}

	assets.save = sprite({200, 100}, 10, save_build, nil)
	assets.arrow = sprite({40, 40}, 8, arrow_build, nil)

	for i in 0 ..< WIDGETS {
		kind := i
		append(&assets.widgets, sprite({420, 340}, 2, widget_build, &kind))
	}

	assets.rows_ui = studio_ui()
	assets.rows_ui.styles.text.color = dui.rgb(0xf4f4f5)
	assets.rows_ui.styles.progress.track = dui.rgb(0x2c2c34)
	assets.counter_row = -1
}

// 1. One line of code, a click.

compose_code :: proc(shot: ^Shot, u: f64) {
	code := CODE
	burst := f32(max(u - 2.62, 0))
	advance := assets.advance * 0.86
	width := advance * f32(len(code))
	pull := smooth(1.3, 2.0, u)
	follow := (f32(clamp((u - 0.2) / 1.45, 0, 1)) - 0.5) * width * (1 - pull)
	distance := DISTANCE * math.lerp(f32(0.46) + 0.04 * f32(u), 1.08, pull)

	shot.camera = {
		eye      = {follow + 150 * (1 - pull), -40 * (1 - pull), distance},
		target   = {follow, 0, 0},
		fov      = FOV,
		aperture = 4,
	}
	shot.look = {
		glow          = {HOT.r, HOT.g, HOT.b, 0.012 + 0.05 * video.ramp(u, 1.7, 0.8)},
		glow_at       = {0, -0.35},
		grid          = video.ramp(u, 1.4, 1.2),
		grid_scroll   = f32(u) * 90,
		floor_y       = -430,
		ripple_at     = {0.5, 0.65},
		ripple_radius = burst * 2.6,
		ripple        = math.exp(-burst * 3) * (1 if u > 2.62 else 0),
		flash         = math.exp(-burst * 11) * (0.9 if u > 2.62 else 0),
		aberration    = math.exp(-burst * 5) * (0.12 if u > 2.62 else 0),
	}

	typed := int(clamp((u - 0.2) / 1.45, 0, 1) * f64(len(code)))
	lift := video.spring(u, 1.7, SOFT) * 110
	for i in 0 ..< typed {
		born := 0.2 + f64(i + 1) / f64(len(code)) * 1.45
		pop := video.spring(u, born, SNAPPY)
		home := [3]f32{-width / 2 + (f32(i) + 0.5) * advance, lift, 0}
		fly := [3]f32 {
			home.x * 2.4 + (noise(i, 1) - 0.5) * 900,
			(noise(i, 2) - 0.3) * 1500,
			500 + noise(i, 3) * 1300,
		}
		spin := (noise(i, 4) - 0.5) * 9 * burst
		pos := home + fly * burst * (0.5 + burst * 2)
		quad := image(
			assets.glyphs[i],
			at(pos, spin, spin * 0.6, spin * 0.3),
			(0.6 + 0.4 * pop) * 0.86,
		)
		// New letters burn bright for a moment.
		heat := math.exp(-f32(max(u - born, 0)) * 14)
		quad.color = WHITE * (1 + heat * 3)
		append(&shot.world, quad)
	}

	if u < 2.62 {
		x := -width / 2 + f32(typed) * advance + 6
		blink: f32 = 1 if typed < len(code) || math.mod(u, 0.4) < 0.24 else 0.15
		caret := at({x + 5, lift - 2, 0})
		append(
			&shot.world,
			Quad {
				m = caret,
				size = {14, 82},
				color = HOT * 3.2,
				alpha = blink,
				radius = 3,
				layer = 2,
			},
		)
		append(&shot.world, glow(caret, {14, 82}, HOT, 0.45 * blink, 70))
	}

	rise := video.spring(u, 1.75, SNAPPY)
	if u >= 1.75 && u < 2.75 {
		press: f32 = 0.9 if u > 2.5 && u < 2.6 else 1
		scale := 4.2 * (0.5 + 0.5 * rise) * press
		m := at({0, -180 - (1 - rise) * 160, 60}, pitch = (1 - rise) * 1.2)
		append(&shot.world, glow(m, assets.save.size * scale, HOT, 0.5 * rise, 120))
		append(
			&shot.world,
			image(assets.save, m, scale, video.fade(rise) * (1 - smooth(2.62, 2.75, u))),
		)
	}

	if u >= 2.05 && u < 2.75 {
		arrive := video.ramp(u, 2.05, 0.45)
		pos := mix([3]f32{760, -640, 300}, [3]f32{70, -215, 75}, arrive)
		append(&shot.world, image(assets.arrow, at(pos), 4, 1 - smooth(2.64, 2.75, u), 3))
	}
}

// 2. Into the widgets, and the name.

widget_cloud :: proc(shot: ^Shot, count: int, time: f64, spread, alpha: f32) {
	for i in 0 ..< count {
		tex := assets.widgets[i % len(assets.widgets)]
		angle := f32(i) * 2.39996 + f32(time) * (0.1 + noise(i, 5) * 0.12)
		radius := (430 + noise(i, 6) * 950) * spread
		z := 600 - f32(i) * 26
		pos := [3]f32 {
			math.cos(angle) * radius * 1.35,
			math.sin(angle) * radius * 0.85,
			z * (0.2 + 0.8 * spread),
		}
		yaw := (noise(i, 7) - 0.5) * 0.9
		pitch := (noise(i, 8) - 0.5) * 0.9
		roll := (noise(i, 9) - 0.5) * 0.5 + (1 - spread) * (noise(i, 10) - 0.5) * 8
		quad := image(tex, at(pos, yaw, pitch, roll), 1.35, alpha)
		quad.color = WHITE * (0.55 + 0.45 * noise(i, 11))
		append(&shot.world, quad)
		if i % 7 == 0 {
			dot := pos * 1.18 + {0, 0, noise(i, 12) * 300}
			append(&shot.world, glow(at(dot), {6, 6}, HOT * 5, alpha, 16, 1))
		}
	}
}

compose_storm :: proc(shot: ^Shot, u: f64) {
	spread := video.ramp(u, 0, 0.9)
	travel := 7600 * smooth(0, 3.7, u) + f32(u) * 520
	title := video.ramp(u, 1.75, 0.35)
	leave := smooth(3.6, 4.0, u)
	hit := f32(max(u - 1.82, 0))

	eye := [3]f32{math.sin(f32(u) * 0.9) * 120, math.cos(f32(u) * 0.7) * 60, DISTANCE - travel}
	shot.camera = {
		eye      = eye,
		target   = {0, 0, eye.z - 1000},
		roll     = f32(u) * 0.16 - 0.3,
		fov      = FOV * (1.45 - 0.35 * spread),
		aperture = 5 + 26 * title,
		focus    = 1000,
	}
	shot.look = {
		glow       = {HOT.r, HOT.g, HOT.b, 0.07},
		streaks    = 1 - 0.7 * title + leave * 2,
		flash      = math.exp(-f32(u) * 9) *
			0.55 + (math.exp(-hit * 10) * 0.35 if u > 1.82 else 0),
		aberration = math.exp(-f32(u) * 3) *
			0.12 + (math.exp(-hit * 6) * 0.1 if u > 1.82 else 0) + leave * 0.15,
		glitch     = 0.12 if u > 1.78 && u < 1.92 else 0,
		dim        = 0,
	}

	widget_cloud(shot, 520, u, 0.08 + 0.92 * spread, 1 - 0.55 * title)

	if u < 1.75 do return

	// A shade so the name reads over the cloud.
	append(&shot.hud, Quad{m = 1, size = {2400, 1400}, alpha = 0.55 * title * (1 - leave)})

	letters := [3]string{"d", "u", "i"}
	texes: [3]^Tex
	total: f32
	for letter, i in letters {
		texes[i] = words(letter, 520)
		total += texes[i].size.x + 18
	}
	x := -total / 2
	for tex, i in texes {
		born := 1.75 + f64(i) * 0.09
		land := video.spring(u, born, {stiffness = 320, damping = 20})
		scale := math.lerp(f32(3.2), 1, land) * (1 + leave * 2.2)
		pos := [2]f32{(x + tex.size.x / 2) * (1 + leave * 2.2), 70 + tex.size.y / 2 - 200}
		if u >= born do hud(shot, tex, pos, scale, video.fade(land * 2) * (1 - leave), (1 - land) * 0.5 * (f32(i) - 1))
		x += tex.size.x + 18
	}

	bar := video.ramp(u, 2.05, 0.5)
	line := Quad {
		m      = at({0, -150, 0}),
		size   = {total * bar, 14},
		color  = HOT * 3,
		alpha  = 1 - leave,
		radius = 7,
	}
	append(&shot.hud, line)
	append(&shot.hud, glow(line.m, line.size, HOT, 0.6 * (1 - leave), 60))

	sub := words("UI for Odin that behaves like the web.", 62, font = studio.bold)
	rise := video.spring(u, 2.25, SOFT)
	if u >= 2.25 do hud(shot, sub, {0, -250 - (1 - rise) * 60}, 1, video.fade(rise) * (1 - leave))
}

// 3. A real app, really operated.

app_world :: proc(point: [2]f32, z: f32 = 0) -> [3]f32 {
	return {point.x - APP_SIZE.x / 2, APP_SIZE.y / 2 - point.y, z}
}

View :: struct {
	at:                   f64,
	point:                [2]f32,
	distance, yaw, pitch: f32,
}

VIEWS := []View {
	{0.00, {640, 400}, 3400, -1.05, 0.35},
	{0.55, {640, 400}, 1640, -0.34, 0.12},
	{1.30, {640, 400}, 1540, -0.20, 0.08},
	{1.70, {1040, 255}, 800, 0.26, 0.05},
	{2.45, {1040, 255}, 760, 0.18, 0.04},
	{2.85, {1040, 345}, 740, -0.24, -0.07},
	{3.45, {1040, 345}, 700, -0.16, -0.05},
	{3.80, {520, 320}, 1000, 0.34, 0.12},
	{4.55, {520, 280}, 940, 0.24, 0.10},
	{5.00, {640, 400}, 1200, -0.18, 0.02},
	{5.70, {640, 400}, 1120, -0.10, 0.02},
	{6.10, {560, 370}, 800, 0.30, 0.08},
	{6.90, {600, 390}, 900, 0.14, 0.05},
}

BEATS := []struct {
	at:   f64,
	text: string,
} {
	{0.30, "Tab order"},
	{1.55, "IME, any language"},
	{2.78, "Text selection"},
	{3.75, "Drag and drop"},
	{4.98, "Dialogs"},
	{6.08, "Menus"},
}

app_view :: proc(u: f64) -> (target, eye: [3]f32) {
	a, b := VIEWS[0], VIEWS[0]
	for view in VIEWS {
		b = view
		if view.at > u do break
		a = view
	}
	k := smooth(a.at, b.at, u) if b.at > a.at else 0
	target = app_world(mix(a.point, b.point, k))
	distance := math.lerp(a.distance, b.distance, k)
	yaw := math.lerp(a.yaw, b.yaw, k) + math.sin(f32(u) * 1.7) * 0.015
	return target, orbit(target, distance, yaw, math.lerp(a.pitch, b.pitch, k))
}

compose_app :: proc(shot: ^Shot, u: f64) {
	target, eye := app_view(u)
	shot.camera = {
		eye      = eye,
		target   = target,
		fov      = FOV,
		aperture = 4,
	}
	shot.look = {
		glow        = {HOT.r, HOT.g, HOT.b, 0.035},
		glow_at     = {0, -0.2},
		grid        = 1,
		grid_scroll = f32(u) * 60,
		floor_y     = -520,
		flash       = math.exp(-f32(u) * 10) * 0.5,
		aberration  = math.exp(-f32(u) * 5) * 0.1,
	}

	append(&shot.world, glow(at({0, 0, -40}), APP_SIZE, HOT, 0.22, 240))
	append(&shot.world, image(&app.tex, at({0, 0, 0}), 1, 1, 1))

	mirror := image(&app.tex, at({0, -APP_SIZE.y - 240, 0}), 1, 0.22, 0)
	mirror.uv = {0, 1, 1, -1}
	mirror.fade = 0.55
	append(&shot.world, mirror)

	// A ring where each click lands.
	for step in SCRIPT {
		if step.act != .Down && step.act != .Right_Down do continue
		age := f32(u - step.at)
		if age < 0 || age > 0.45 do continue
		point := spot_point(step.spot)
		size := 20 + age * 220
		ring := Quad {
			m      = at(app_world(point, 6)),
			size   = {size, size},
			color  = HOT * 3,
			alpha  = 1 - age / 0.45,
			radius = size / 2,
			border = 4,
			layer  = 2,
		}
		append(&shot.world, ring)
	}

	// The pointer's tip is the arrow's top left.
	cursor := app_world(app.cursor, 14) + {9, -15, 0}
	append(&shot.world, image(assets.arrow, at(cursor), 1.15, video.ramp(u, 1.3, 0.2), 3))

	for beat, beat_idx in BEATS {
		next := BEATS[beat_idx + 1].at if beat_idx + 1 < len(BEATS) else 6.9
		if u < beat.at || u >= next do continue

		tex := words(beat.text, 78, fill = dui.rgb(ORANGE))
		enter := video.spring(u, beat.at, SNAPPY)
		pos := [2]f32{-870 + tex.size.x / 2 - (1 - enter) * 500, -400}
		hud(shot, tex, pos, 1, video.fade(enter * 2), (1 - enter) * -0.12)
	}
}

// 4. The app comes apart into the draw commands the core returned.

Piece :: struct {
	tex:   ^Tex,
	rect:  [4]f32, // in the app's points
	label: ^Tex,
	chip:  [3]f32, // behind a piece of text, so it reads as its own tile
	text:  bool,
}

command_count: int

explode_capture :: proc(commands: []dui.Command) {
	w, h := int(APP_SIZE.x * APP_DENSITY), int(APP_SIZE.y * APP_DENSITY)
	command_count = len(commands)
	clip: dui.Command
	for command in commands {
		#partial switch command.kind {
		case .Clip:
			clip = command
			continue
		case .Group_Begin, .Group_End:
			continue
		}
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

		alone := make([dynamic]dui.Command, context.temp_allocator)
		if clip.kind == .Clip do append(&alone, clip)
		append(&alone, command)

		pixels := paint(alone[:], w, h)
		x, y, bw, bh, ok := bounds(pixels, w, h)
		if !ok do continue

		piece := Piece {
			tex  = new(Tex),
			rect = {f32(x), f32(y), f32(bw), f32(bh)} / APP_DENSITY,
		}
		upload(piece.tex, pixels, w, x, y, bw, bh, APP_DENSITY)

		piece.text = command.kind == .Text
		light := int(command.color.r) + int(command.color.g) + int(command.color.b) > 600
		piece.chip = HOT if light else WHITE

		name := fmt.tprintf("%v", command.kind)
		if command.kind == .Text && len(command.text) < 24 {
			name = fmt.tprintf("Text \"%s\"", command.text)
		}
		piece.label = words(name, 17, font = studio.code, fill = dui.rgb(0x18181b))
		append(&assets.pieces, piece)
	}
}

compose_explode :: proc(shot: ^Shot, u: f64) {
	open := video.spring(u, 0.25, {stiffness = 60, damping = 13}) * (1 - smooth(3.9, 4.5, u))
	swing := smooth(0.1, 1.6, u) * (1 - smooth(3.7, 4.5, u))

	from_target, from_eye := app_view(6.9)
	wide := [3]f32{-230, 150, 140}
	target := mix(from_target, wide, swing)
	yaw := 0.82 - 0.38 * smooth(1.2, 3.8, u)
	eye := mix(from_eye, orbit(wide, 2180, yaw, 0.2), swing)
	// Fly into the stack at the end.
	dive := smooth(4.15, 4.6, u)
	eye = mix(eye, target + [3]f32{0, 0, 60}, dive * dive)

	shot.camera = {
		eye      = eye,
		target   = target,
		fov      = FOV,
		aperture = 7,
	}
	shot.look = {
		glow        = {HOT.r, HOT.g, HOT.b, 0.05},
		grid        = 1,
		grid_scroll = f32(u + 6.9) * 60,
		floor_y     = -520 - 120 * swing,
		aberration  = dive * 0.2,
		flash       = dive * dive * dive * 0.8,
	}

	count := len(assets.pieces)
	for piece, i in assets.pieces {
		order := f32(i) / f32(count)
		center := [2]f32{piece.rect.x + piece.rect.z / 2, piece.rect.y + piece.rect.w / 2}
		pos := app_world(center)
		pos.xy *= 1 + 0.2 * open
		pos.z = (order - 0.35) * 1600 * open
		m := at(pos)
		shown := clamp(open, 0, 1)
		quad := image(piece.tex, m)
		quad.depth = f32(i) * 3 + 2
		// Big panels turn to glass, so the layers behind them show.
		if piece.rect.z * piece.rect.w > 60_000 do quad.alpha = math.lerp(f32(1), 0.07, shown)
		if piece.text {
			chip := Quad {
				m      = m,
				size   = piece.rect.zw + {18, 14},
				color  = piece.chip,
				alpha  = shown,
				radius = 7,
				layer  = 1,
				depth  = f32(i) * 3 + 1,
			}
			append(&shot.world, chip)
		}
		append(&shot.world, quad)

		// Edges light up as a wave passes through the stack.
		wave := math.exp(-math.pow((order - f32(u - 0.4) / 1.4) * 9, 2))
		edge := Quad {
			m      = m,
			size   = piece.rect.zw + {2, 2},
			color  = HOT * (1.2 + wave * 4),
			alpha  = clamp(open, 0, 1) * (0.3 + wave * 0.7),
			border = 1.5,
			radius = 4,
			add    = true,
			layer  = 1,
			depth  = f32(i) * 3 + 3,
		}
		append(&shot.world, edge)

		if i % max(count / 11, 1) == 3 {
			corner := pos + {-piece.rect.z / 2, piece.rect.w / 2 + 20, 4}
			corner.x += piece.label.size.x * 0.85
			alpha := shown * smooth(0.6, 1.1, u) * (1 - smooth(3.7, 4.1, u))
			label := image(piece.label, at(corner, yaw * 0.7), 1.7, alpha, 2)
			append(&shot.world, label)
		}
	}

	leave := 1 - smooth(3.8, 4.15, u)
	line :: proc(shot: ^Shot, u, born: f64, tex: ^Tex, y, alpha: f32) {
		if u < born do return
		enter := video.spring(u, born, SNAPPY)
		hud(
			shot,
			tex,
			{-880 + tex.size.x / 2 - (1 - enter) * 120, y},
			1,
			video.fade(enter * 2) * alpha,
		)
	}
	append(
		&shot.hud,
		Quad{m = at({-560, 390, 0}), size = {900, 160}, alpha = 0.7 * leave, soft = 200},
	)
	line(shot, u, 0.45, words("The core makes no draw calls.", 62), 440, leave)
	counted := int(f32(command_count) * video.ramp(u, 1.3, 0.9))
	line(
		shot,
		u,
		1.3,
		words(fmt.tprintf("It returns %d draw commands.", counted), 62, dui.rgb(ORANGE)),
		362,
		leave,
	)
	line(shot, u, 2.5, words("Your renderer draws them.", 62), 284, leave)
}

// 5. A million rows.

ROWS :: 1_000_000
ROWS_SIZE :: [2]f32{900, 1700}
ROWS_DENSITY :: 1.4
ROW_HEIGHT :: 68

row_at :: proc(u: f64) -> f64 {
	k := clamp((u - 0.25) / 2.0, 0, 1)
	k = 4 * k * k * k if k < 0.5 else 1 - math.pow(-2 * k + 2, 3) / 2
	return k * (ROWS - 1)
}

rows_build :: proc(ui: ^dui.UI, data: rawptr) {
	names := []string {
		"Render glyphs",
		"Shape Arabic",
		"Lay out the grid",
		"Trap focus",
		"Decode an image",
		"Speak the label",
	}
	list, ok := dui.rows(
		ui,
		ROWS,
		{width = dui.grow(), height = dui.grow(), estimate = ROW_HEIGHT, fill = dui.rgb(0x15151a)},
	)
	if !ok do return

	assets.rows_id = list.id
	for i in dui.rows_next(ui, &list) {
		row := dui.Box {
			width        = dui.grow(),
			height       = dui.fixed(ROW_HEIGHT),
			padding      = {32, 0, 32, 0},
			gap          = 20,
			align        = .Center,
			border       = dui.rgb(0x2c2c34),
			border_width = 1,
			border_sides = {0, 0, 0, 1},
		}
		if dui.row(ui, row) {
			dui.text(
				ui,
				fmt.tprintf("%7d", i + 1),
				{size = 24, mono = true, color = dui.rgb(0x8a8a94)},
			)
			dui.text(
				ui,
				"●",
				{size = 24, color = dui.hsv_to_color(f32(i % 12) * 30, 0.75, 0.95)},
			)
			dui.text(ui, names[i % len(names)], {size = 28, weight = .Medium})
			dui.spacer(ui)
			if i % 5 == 0 do dui.badge(ui, "done", .Primary)
			if dui.box(ui, {width = dui.fixed(180)}) do dui.progress(ui, f32((i * 37) % 100) / 100)
		}
	}
}

rows_update :: proc(u, time: f64) {
	row := int(row_at(u))
	if assets.rows_id != 0 {
		// The last rows can't start at the top.
		if row > ROWS - 40 {
			dui.rows_reveal(assets.rows_ui, assets.rows_id, ROWS - 1, .End)
		} else {
			dui.rows_reveal(assets.rows_ui, assets.rows_id, row, .Start)
		}
	}
	out := run_ui(assets.rows_ui, ROWS_SIZE, ROWS_DENSITY, time, rows_build, nil)
	w, h := int(ROWS_SIZE.x * ROWS_DENSITY), int(ROWS_SIZE.y * ROWS_DENSITY)
	upload(&assets.rows_tex, paint(out.commands, w, h), w, 0, 0, w, h, ROWS_DENSITY)

	if row != assets.counter_row {
		assets.counter_row = row
		line := Words {
			text = fmt.tprintf(
				"%d,%3d,%3d",
				(row + 1) / 1_000_000,
				(row + 1) / 1000 % 1000,
				(row + 1) % 1000,
			),
			style = {size = 150, color = dui.rgb(0xffffff), font = studio.code, nowrap = true},
		}
		switch n := row + 1; {
		case n < 1000:
			line.text = fmt.tprintf("%d", n)
		case n < 1_000_000:
			line.text = fmt.tprintf("%d,%03d", n / 1000, n % 1000)
		case:
			line.text = "1,000,000"
		}
		build :: proc(ui: ^dui.UI, data: rawptr) {
			line := (^Words)(data)
			if dui.row(ui, {width = dui.grow(), justify = .Center, padding = dui.all(20)}) {
				dui.text(ui, line.text, line.style)
			}
		}
		counter := run_ui(studio.scratch, {1000, 240}, 1, studio.clock, build, &line)
		upload(&assets.counter, paint(counter.commands, 1000, 240), 1000, 0, 0, 1000, 240, 1)
	}
}

compose_rows :: proc(shot: ^Shot, u, frame_u: f64) {
	speed := f32((row_at(frame_u + 0.01) - row_at(frame_u - 0.01)) / 0.02) * ROW_HEIGHT
	fast := clamp(speed / 3_000_000, 0, 1)

	shot.camera = {
		eye      = {math.sin(f32(u) * 0.8) * 160, -120, DISTANCE * (1.12 - 0.1 * smooth(0, 3, u))},
		target   = {0, 40, -200},
		roll     = -0.05 + f32(u) * 0.03,
		fov      = FOV * (1 + fast * 0.25),
		aperture = 11,
		focus    = 1500,
	}
	shot.look = {
		glow       = {HOT.r, HOT.g, HOT.b, 0.05 + fast * 0.08},
		streaks    = fast,
		aberration = fast * 0.1,
		flash      = math.exp(-f32(u) * 9) *
			0.7 + (math.exp(-f32(u - 2.25) * 9) * 0.3 if u > 2.25 else 0),
	}

	// The list's blur: each sample sees it a little further on.
	slide := f32(u - frame_u) * min(speed, 5000) / ROWS_SIZE.y
	enter := video.spring(u, 0, SOFT)
	for side in -1 ..= 1 {
		x := f32(side) * 1180
		z: f32 = -520 if side != 0 else 0
		panel := image(
			&assets.rows_tex,
			at({x, -(1 - enter) * 900, z}, -f32(side) * 0.55, -0.72),
			1.12,
		)
		panel.uv = {0, 0.05 + slide, 1, 0.9}
		panel.size.y *= 0.9
		panel.radius = 28
		panel.color = WHITE * (1 if side == 0 else 0.3)
		append(&shot.world, panel)
		if side == 0 {
			edge := panel
			edge.tex, edge.color, edge.border, edge.add = nil, HOT * 3, 4, true
			edge.layer = 2
			append(&shot.world, edge)
		}
	}

	append(&shot.hud, Quad{m = at({0, 390, 0}), size = {1100, 340}, alpha = 0.97, soft = 150})
	hud(shot, &assets.counter, {0, 390})
	caption := words("rows. Only the ones you see get built.", 54, font = studio.bold)
	rise := video.spring(u, 0.9, SNAPPY)
	if u >= 0.9 do hud(shot, caption, {0, 262 - (1 - rise) * 40}, 1, video.fade(rise))
}

// 6. The name, and how to get it.

compose_end :: proc(shot: ^Shot, u: f64) {
	drift := f32(u) * 90
	shot.camera = {
		eye      = {0, 0, DISTANCE - drift},
		target   = {0, 0, -1500 - drift},
		roll     = f32(u) * 0.05,
		fov      = FOV,
		aperture = 15,
		focus    = 700,
	}
	shot.look = {
		glow          = {HOT.r, HOT.g, HOT.b, 0.06},
		flash         = math.exp(-f32(u) * 8) * 0.9,
		aberration    = math.exp(-f32(u) * 4) * 0.12,
		ripple_at     = {0.5, 0.4},
		ripple        = math.exp(-f32(u) * 2.5),
		ripple_radius = f32(u) * 1.8,
		dim           = smooth(3.3, 3.8, u),
	}
	widget_cloud(shot, 260, u + 9, 0.55 + 0.45 * video.ramp(u, 0, 1.2), 0.3)

	append(&shot.hud, Quad{m = at({0, 20, 0}), size = {900, 500}, alpha = 0.75, soft = 400})

	name := words("dui", 430)
	land := video.spring(u, 0, {stiffness = 220, damping = 18})
	hud(shot, name, {0, 190}, math.lerp(f32(1.9), 1, land), video.fade(land * 2))

	bar := video.ramp(u, 0.25, 0.5)
	line := Quad {
		m      = at({0, 12, 0}),
		size   = {name.size.x * bar, 12},
		color  = HOT * 3,
		alpha  = 1,
		radius = 6,
	}
	append(&shot.hud, line)
	append(&shot.hud, glow(line.m, line.size, HOT, 0.6, 60))

	show :: proc(shot: ^Shot, u, born: f64, tex: ^Tex, y: f32) {
		if u < born do return
		rise := video.spring(u, born, SNAPPY)
		hud(shot, tex, {0, y - (1 - rise) * 70}, 1, video.fade(rise))
	}
	show(
		shot,
		u,
		0.55,
		words(`import "libs/dui"`, 60, font = studio.code, fill = dui.rgb(0x18181b)),
		-110,
	)
	show(shot, u, 0.85, words("No flags. No system libraries.", 56, font = studio.bold), -240)
	show(
		shot,
		u,
		1.5,
		words(
			"Every widget and letter in this video was drawn by dui.",
			38,
			dui.rgb(0xd4d4d8),
			studio.bold,
		),
		-440,
	)
}
