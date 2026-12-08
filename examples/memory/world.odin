// The M4 Pro's module: the processor die and the RAM chips beside it, on one substrate.
// A diagram: the parts and their connections are real, the layout and sizes are not.
package memory

import "core:math"
import "libs:dui"
import "libs:video"

CPU_COLOR :: 0x3d5a98
L1_COLOR :: 0x1fb6a6
L2_COLOR :: 0x2f7fd8
SLC_COLOR :: 0x44507a
RAM_COLOR :: 0x31406b
TLB_COLOR :: 0x9a6cf0
YOURS :: 0xffd23f
LINE_COLOR :: 0xff8a3d
MISS :: 0xff4d6a
HIT :: 0x4ee38a
GOLD :: 0xc9a23f
SILVER :: 0xaab2c4
EPOXY :: 0x1c1d24

CORES :: 5 // one cluster
FOCUS :: 3
RAM_COLS :: 16
RAM_ROWS :: 24
TABLE_ROWS :: 2
// A page is 8 rows of 16 lines: 128 lines, 16 KB. Page 1 is deliberately not after page 0.
PAGE0_ROW :: 16
PAGE1_ROW :: 3
APART :: 12.0 // how far the grid of addresses sits from the module
LINE_LENGTH :: 1.7

core_z :: proc(core_idx: int) -> f32 {
	return -4.4 + 2.2 * f32(core_idx)
}

cell_at :: proc(col, row: int) -> [3]f32 {
	return {2.6 + 0.43 * f32(col), 0.45, -4.945 + 0.43 * f32(row)}
}

l1_slot :: proc(slot: int) -> [3]f32 {
	return {-8.55 + 0.3 * f32(slot), 0.68, core_z(FOCUS)}
}

l2_slot :: proc(slot: int) -> [3]f32 {
	return {-5.9 + 0.36 * f32(slot % 6), 0.68, core_z(FOCUS)}
}

FOCUS_Z :: -4.4 + 2.2 * FOCUS
FETCH :: [3]f32{-11.0, 0.95, FOCUS_Z + 0.45}
ALU_AT :: [3]f32{-10.2, 0.95, FOCUS_Z - 0.45}
REGISTER :: [3]f32{-10.2, 0.92, FOCUS_Z + 0.45}
LSU :: [3]f32{-9.38, 0.95, FOCUS_Z + 0.45}
TLB :: [3]f32{-9.38, 0.92, FOCUS_Z - 0.45}
L1_AT :: [3]f32{-7.95, 0.7, FOCUS_Z}
L2_AT :: [3]f32{-5.0, 0.7, FOCUS_Z}
SLC_AT :: [3]f32{-2.95, 0.7, FOCUS_Z}
MC_AT :: [3]f32{-2.15, 0.7, FOCUS_Z}

Light :: struct {
	fetch, alu, lsu, reg, tlb, l1, l2, slc: f32,
	lid:                                    f32, // 1 while the die is shown from outside
	open:                                   f32, // the RAM chips give way to the map
	table:                                  f32,
	apart:                                  f32, // the grid moves off the module: addresses
	row_color:                              [RAM_ROWS]u32, // 0 keeps the row's own
	row_alpha:                              [RAM_ROWS]f32, // how much of the row is missing
}

machine :: proc(light: Light) {
	box({0, -0.1, 0}, {90, 0.2, 90}, 0, kind = .Floor)
	box({-1.3, 0.005, -1.0}, {30, 0.01, 22}, 0, 0.75, kind = .Glow)

	module()
	die(light)
	traces()
	ram(light)
}

// The substrate that carries both, with the metal frame around it.
module :: proc() {
	box({-1.3, 0.05, -1.2}, {23.8, 0.1, 16.4}, 0x0e2b20, kind = .Board)
	for x in ([2]f32{-13.05, 10.45}) {
		box({x, 0.2, -1.2}, {0.3, 0.2, 16.4}, GOLD, kind = .Metal)
	}
	for z in ([2]f32{-9.25, 6.85}) {
		box({-1.3, 0.2, z}, {23.8, 0.2, 0.3}, GOLD, kind = .Metal)
	}
}

die :: proc(light: Light) {
	box({-7.0, 0.22, -1.2}, {10.8, 0.24, 14.9}, 0x121528, kind = .Silicon)

	if light.lid < 1 {
		// The rest of the die, which this story doesn't use.
		box({-9.7, 0.42, -7.2}, {4.7, 0.16, 2.1}, 0x232a44, kind = .Silicon)
		box({-5.5, 0.42, -7.2}, {3.2, 0.16, 2.1}, 0x1d2f4a, kind = .Silicon)
		box({-2.75, 0.42, -7.2}, {1.7, 0.16, 2.1}, 0x2a2540, kind = .Silicon)

		for core_idx in 0 ..< CORES {
			cpu_core(core_idx, light)

			z := core_z(core_idx)
			focus := core_idx == FOCUS
			box(
				{-7.95, 0.42, z},
				{1.65, 0.24, 1.95},
				0x145e5c if focus else 0x1a3140,
				1,
				light.l1 if focus else 0,
				.Silicon,
			)
			for slot in 0 ..< 5 {
				at := l1_slot(slot)
				box({at.x, 0.56, z}, {0.2, 0.05, LINE_LENGTH}, L1_COLOR, 1 if focus else 0.35)
			}
			for wire in 0 ..< 4 {
				wz := z - 0.36 + 0.24 * f32(wire)
				box({-6.67, 0.37, wz}, {0.9, 0.05, 0.05}, GOLD, kind = .Metal)
			}
		}

		box({-5.0, 0.42, 0}, {2.45, 0.24, 11.0}, 0x16365f, 1, 0.8 * light.l2, .Silicon)
		for col in 0 ..< 6 {
			for row in 0 ..< CORES {
				box(
					{-5.9 + 0.36 * f32(col), 0.56, core_z(row)},
					{0.22, 0.05, LINE_LENGTH},
					0x2a5c9c,
				)
			}
		}
		box({-2.95, 0.42, 0}, {0.8, 0.24, 11.0}, SLC_COLOR, 1, 0.8 * light.slc, .Silicon)
		// Memory controllers.
		for part in 0 ..< 6 {
			box(
				{-2.15, 0.42, -4.6 + 1.84 * f32(part)},
				{0.45, 0.24, 1.6},
				0x6a5430,
				kind = .Silicon,
			)
		}
	}
	box({-7.0, 0.8, -1.2}, {10.7, 0.9, 14.8}, 0x4a5266, light.lid, kind = .Metal)
}

// One performance core. Its L1 data cache is drawn beside it, inside the same outline.
cpu_core :: proc(core_idx: int, light: Light) {
	z := core_z(core_idx)
	focus := core_idx == FOCUS
	lift: f32 = 1 if focus else 0.28
	dim :: 0x10131f
	on := focus ? light : Light{}

	box({-10.2, 0.52, z}, {2.2, 0.34, 1.95}, mix(dim, CPU_COLOR, lift * 0.75), kind = .Silicon)
	if focus {
		for side in ([2]f32{-1, 1}) {
			box({-9.22, 0.7, z + side * 1.05}, {4.38, 0.07, 0.07}, 0x8fb2ff, 1, 1)
			box({-9.22 + side * 2.16, 0.7, z}, {0.07, 0.07, 2.17}, 0x8fb2ff, 1, 1)
		}
	}

	// Front end: the instruction cache, then fetch and decode.
	box({-11.0, 0.78, z - 0.45}, {0.46, 0.18, 0.82}, mix(dim, 0x3f8f86, lift), kind = .Silicon)
	box(
		{-11.0, 0.8, z + 0.45},
		{0.46, 0.22, 0.82},
		mix(dim, 0x6474b8, lift),
		1,
		on.fetch,
		.Silicon,
	)

	// The 8 integer arithmetic units.
	for unit in 0 ..< 8 {
		at := [3]f32{-10.57 + 0.247 * f32(unit % 4), 0.8, z - 0.66 + 0.42 * f32(unit / 4)}
		glow := on.alu if unit == 1 else 0
		box(at, {0.19, 0.24, 0.32}, mix(dim, 0x7f9be8, lift), 1, glow, .Metal)
	}

	// The 31 general registers.
	box({-10.2, 0.72, z + 0.45}, {1.16, 0.08, 0.84}, mix(dim, 0x1c2238, lift))
	for index in 0 ..< 31 {
		col, row := index % 8, index / 8
		used := on.reg > 0 && index == 11
		box(
			{-10.66 + 0.131 * f32(col), 0.82, z + 0.16 + 0.19 * f32(row)},
			{0.1, 0.22 if used else 0.12, 0.14},
			YOURS if used else mix(dim, 0xaab8e8, lift),
			1,
			on.reg if used else 0,
			.Metal,
		)
	}

	// The load/store unit, and the TLB: a small table from page to place in RAM.
	box({-9.38, 0.8, z + 0.45}, {0.46, 0.22, 0.82}, mix(dim, 0x4b9bb0, lift), 1, on.lsu, .Silicon)
	box({-9.38, 0.74, z - 0.45}, {0.5, 0.1, 0.84}, mix(dim, 0x35245c, lift))
	for row in 0 ..< 4 {
		rz := z - 0.72 + 0.18 * f32(row)
		glow := on.tlb if row == 1 else 0
		box({-9.5, 0.85, rz}, {0.17, 0.1, 0.12}, mix(dim, TLB_COLOR, lift), 1, glow)
		box({-9.26, 0.85, rz}, {0.22, 0.1, 0.12}, mix(dim, 0xc3a6ff, lift), 1, glow)
	}
}

// The wiring between the die and the RAM chips.
traces :: proc() {
	for trace in 0 ..< 17 {
		z := -4.8 + 0.6 * f32(trace)
		box({0.2, 0.12, z}, {3.6, 0.05, 0.09}, 0x8a7030, kind = .Metal)
	}
}

// Two RAM chips. As `open` rises they give way to a map of what is stored: one square is one
// 128 byte line, not one cell.
ram :: proc(light: Light) {
	for z in ([2]f32{-2.65, 2.75}) {
		box(
			{5.83, 0.45, z},
			{7.4, 0.6, 5.2},
			EPOXY,
			max(1 - light.open, light.apart),
			kind = .Package,
		)
	}
	if light.open <= 0 do return

	up := [3]f32{APART * light.apart, 2.6 * math.sin(light.apart * math.PI), 0} // over, not through
	box(up + {5.83, 0.2, 0.02}, {7.2, 0.2, 10.7}, 0x0b0d14, light.open)
	for col in 0 ..< RAM_COLS {
		for row in 0 ..< RAM_ROWS {
			color: u32 = RAM_COLOR
			glow: f32
			if row < TABLE_ROWS {
				color = mix(RAM_COLOR, TLB_COLOR, 0.45 + 0.55 * light.table)
				glow = 0.4 * light.table
			}
			if light.row_color[row] != 0 do color = light.row_color[row]
			at := cell_at(col, row)
			alpha := (1 - light.row_alpha[row]) * light.open
			box(up + {at.x, 0.42, at.z}, {0.36, 0.2, 0.36}, color, alpha, glow)
		}
	}
}

mix :: proc(a, b: u32, amount: f32) -> u32 {
	out: u32
	for shift in ([3]uint{16, 8, 0}) {
		x, y := f32(a >> shift & 0xff), f32(b >> shift & 0xff)
		out |= u32(x + (y - x) * clamp(amount, 0, 1)) << shift
	}
	return out
}

// A cache line: 32 values of 4 bytes. `open` grows it from a map square to its full length, and
// `turn` swings it from lying along z (0) to along x (1).
cache_line :: proc(
	at: [3]f32,
	used: bit_set[0 ..< 32] = {},
	used_color: u32 = YOURS,
	open: f32 = 1,
	alpha: f32 = 1,
	turn: f32 = 0,
	scale: f32 = 1,
	groups := false, // shade it as four particles
) {
	step := math.lerp(f32(0.36), LINE_LENGTH, open) * scale / 32
	girth := 0.2 * math.pow(scale, 0.65)

	// One tray with end caps under all 32, so they read as a single thing. Boxes can't rotate,
	// so the tray is a piece per value.
	along := [3]f32{math.sin(turn * math.PI / 2), 0, math.cos(turn * math.PI / 2)}
	wide, thin := girth * 1.9, step * 1.05
	tray := [3]f32{math.lerp(wide, thin, turn), girth * 0.35, math.lerp(thin, wide, turn)}
	for value in 0 ..< 32 {
		box(
			value_at(at, value, step * 32, turn) - {0, girth * 0.55, 0},
			tray,
			0x8a4a22,
			alpha,
			0.3,
		)
	}
	cap := [3]f32 {
		math.lerp(girth * 2.1, girth * 0.35, turn),
		girth * 1.6,
		math.lerp(girth * 0.35, girth * 2.1, turn),
	}
	for end in ([2]f32{-0.5, 0.5}) {
		box(at + along * end * (step * 32 + girth * 0.7), cap, 0xffc08a, alpha, 0.8)
	}

	for value in 0 ..< 32 {
		pos := value_at(at, value, step * 32, turn)
		color: u32 = LINE_COLOR
		if groups && value / 8 % 2 == 1 do color = 0xc2571c
		size := [3]f32{girth, girth * 0.8, step * 0.7}
		glow: f32 = 0.15
		if value in used {
			color, glow = used_color, 1
			size = {girth * 1.3, girth * 1.6, max(step * 0.8, 0.07)}
		}
		size.x, size.z = math.lerp(size.x, size.z, turn), math.lerp(size.z, size.x, turn)
		box(pos, size, color, alpha, glow)
	}
}

value_at :: proc(at: [3]f32, value: int, length, turn: f32) -> [3]f32 {
	angle := turn * math.PI / 2
	along := (f32(value) + 0.5) / 32 - 0.5
	return at + [3]f32{math.sin(angle), 0, math.cos(angle)} * along * length
}

// Along an arc from a to b.
arc :: proc(a, b: [3]f32, progress, height: f32) -> [3]f32 {
	p := a + (b - a) * progress
	p.y += height * math.sin(progress * math.PI)
	return p
}

// The request travelling out: a small bright cube with a trail.
probe :: proc(
	a, b: [3]f32,
	progress: f32,
	color: u32 = YOURS,
	height: f32 = 1.6,
	size: f32 = 0.3,
) {
	if progress <= 0 || progress >= 1 do return

	for trail in 0 ..< 7 {
		p := progress - f32(trail) * 0.035
		if p < 0 do break
		side := size * (1 - f32(trail) * 0.11)
		box(arc(a, b, p, height), side, color, 1 - f32(trail) * 0.13, 1)
	}
}

// A probe that visits each stop in turn.
route :: proc(
	stops: [][3]f32,
	progress: f32,
	color: u32 = YOURS,
	height: f32 = 1.2,
	size: f32 = 0.3,
) {
	if progress <= 0 || progress >= 1 do return

	scaled := progress * f32(len(stops) - 1)
	leg := min(int(scaled), len(stops) - 2)
	probe(stops[leg], stops[leg + 1], clamp(scaled - f32(leg), 0.01, 0.99), color, height, size)
}

label_fade: f32 = 1

// A label pinned to a point of the world.
tag :: proc(ui: ^dui.UI, at: [3]f32, title, detail: string, color: u32, alpha: f32, key: int) {
	alpha := alpha * label_fade
	if alpha <= 0.01 do return

	pin := dui.Box {
		position     = .Absolute,
		pivot        = {0.5, 1},
		offset       = project(at),
		translate    = {0, 14 * (1 - alpha)},
		opacity      = video.fade(alpha),
		padding      = dui.pad(16, 8),
		radius       = 12,
		fill         = {10, 13, 26, 230},
		border       = dui.rgb(color),
		border_width = 2,
		align        = .Center,
		gap          = 2,
		key          = u64(key),
	}
	if dui.column(ui, pin) {
		dui.text(ui, title, {size = 27, weight = .Bold, color = dui.rgb(0xf4f6ff)})
		if detail != "" do dui.text(ui, detail, {size = 21, color = dui.rgb(0xbcc5e6)})
	}
}
