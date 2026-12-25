package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import "base:intrinsics"
import "core:fmt"
import "core:math"
import "core:mem/virtual"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"

// Stress for what the renderer keeps between frames. A seed picks screens of text, emoji, icons and
// boxes; one renderer draws them with almost no room for glyphs and little time per frame. Each time
// it says it is done, a new renderer draws the same screen, and the pixels must match.
//   gpu-tests                    the fixed seeds, with the other GPU tests
//   gpu-tests stress [SECONDS]   new seeds until time is up, or forever, damage.odin's too
//   gpu-tests stress seed SEED   one seed, printing each step

STRESS_SEEDS :: 60
STRESS_STEPS :: 14
STRESS_SIZE :: 360
// Frames a screen may take to settle with STRESS_UNITS rasters each.
STRESS_SETTLE_FRAMES :: 400
STRESS_UNITS :: 12
// A glyph's cell is elsewhere in the two atlases, so its texels round differently.
STRESS_TOLERANCE :: 2
// A curve's edge can round differently in a few px when the group it is in reuses a larger texture.
STRESS_FAINT :: 16
STRESS_FAINT_COUNT :: 4
// Text with no room in the atlas draws from curves, whose edges differ: those screens compare the
// average of each block of px, which a missing glyph still changes.
STRESS_BLOCK :: 8
STRESS_BLOCK_TOLERANCE :: 20
STRESS_DIR :: "build/stress"

// Seeds that found a bug, which the fixed ones may miss.
STRESS_SAVED := [?]u64 {
	288307972046, // a letter's first draw wasn't cut at a round corner
	288307972144,
	288486784583, // letters there was no time for stayed missing (75bbd53)
	288486784648,
}

PAPER :: dui.Color{255, 255, 255, 255}

// splitmix64, as tests/vopr: a seed means the same with any Odin release.
Rng :: struct {
	state: u64,
}

rng_next :: proc(rng: ^Rng) -> u64 {
	rng.state += 0x9e3779b97f4a7c15
	z := rng.state
	z = (z ~ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ~ (z >> 27)) * 0x94d049bb133111eb
	return z ~ (z >> 31)
}

// lo ..= hi
rng_range :: proc(rng: ^Rng, lo, hi: int) -> int {
	return lo + int(rng_next(rng) % u64(hi - lo + 1))
}

rng_chance :: proc(rng: ^Rng, percent: int) -> bool {
	return rng_range(rng, 0, 99) < percent
}

rng_pick :: proc(rng: ^Rng, choices: []$T) -> T {
	return choices[rng_range(rng, 0, len(choices) - 1)]
}

Text_Kind :: enum {
	Ascii,
	Accents,
	Cjk,
	Arabic,
	Emoji,
}

Item_Kind :: enum {
	Text,
	Box,
	Shadow,
	Line,
	Icon,
	Picture,
}

Wrap_Kind :: enum {
	None,
	Clip,
	Group,
	Turn,
	Tilt,
}

Item :: struct {
	kind:    Item_Kind,
	rect:    dui.Rect,
	text:    string,
	font:    int,
	size:    f32,
	rtl:     bool,
	// Whether the command says how wide the text is.
	wide:    bool,
	color:   dui.Color,
	radius:  f32,
	opacity: f32,
	wrap:    Wrap_Kind,
	clip:    dui.Rect,
	radii:   [4]f32,
	mat:     dui.Mat3,
}

Stress_Counts :: struct {
	screens:    int,
	frames:     int,
	// Frames that ran out of time, and that found no room for a glyph.
	unfinished: int,
	full:       int,
	// Times glyphs were thrown out to make room.
	evictions:  int,
}

Stress_Fonts :: struct {
	fonts: [2]dui.Font,
}

ICONS := [?]string {
	`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/></svg>`,
	`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>`,
	`<svg viewBox="0 0 24 24" fill="currentColor"><path d="M4 4h16v6H4zM4 14h7v6H4zM15 14h5v6h-5z"/></svg>`,
}
PICTURES := [?]string {
	`<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10" fill="#e11d48"/><path d="M6 12h12" stroke="#fff" stroke-width="3"/></svg>`,
	`<svg viewBox="0 0 24 24"><rect width="24" height="24" rx="5" fill="#2563eb"/><circle cx="8" cy="8" r="4" fill="#fde047"/></svg>`,
}

when ODIN_OS == .Darwin {
	STRESS_FALLBACKS := [?]cstring {
		"/System/Library/Fonts/Apple Color Emoji.ttc",
		"/System/Library/Fonts/Hiragino Sans GB.ttc",
		"/System/Library/Fonts/GeezaPro.ttc",
	}
} else when ODIN_OS == .Windows {
	STRESS_FALLBACKS := [?]cstring {
		"C:/Windows/Fonts/seguiemj.ttf",
		"C:/Windows/Fonts/msyh.ttc",
		"C:/Windows/Fonts/segoeui.ttf",
	}
} else {
	STRESS_FALLBACKS := [?]cstring {
		"/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf",
		"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
		"/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf",
	}
}

// Kept from one seed to the next for their compiled shaders; each seed restarts them.
stress_worn: dui.Renderer
stress_fresh: dui.Renderer

stress_renderers_close :: proc() {
	dui.offscreen_destroy(&stress_worn)
	dui.offscreen_destroy(&stress_fresh)
}

stress_renderer_open :: proc(renderer: ^dui.Renderer, density: f32) -> (Stress_Fonts, bool) {
	if !dui.offscreen_restart(renderer, density) do return {}, false

	fonts: Stress_Fonts
	fonts.fonts[0] = dui.font_load(renderer, INTER)
	fonts.fonts[1] = dui.font_load(renderer, "examples/gallery/assets/Inter-SemiBold.ttf")
	for path in STRESS_FALLBACKS {
		dui.font_fallback_load(renderer, path)
	}
	return fonts, true
}

stress_text :: proc(rng: ^Rng, kind: Text_Kind) -> string {
	out := strings.builder_make()
	switch kind {
	case .Ascii:
		for _ in 0 ..< rng_range(rng, 1, 28) {
			strings.write_byte(&out, byte(rng_range(rng, 0x20, 0x7e)))
		}
	case .Accents:
		for _ in 0 ..< rng_range(rng, 1, 16) {
			strings.write_rune(&out, rune(rng_range(rng, 0xc0, 0x17f)))
		}
	case .Cjk:
		for _ in 0 ..< rng_range(rng, 1, 14) {
			strings.write_rune(&out, rune(rng_range(rng, 0x4e00, 0x9fa5)))
		}
	case .Arabic:
		for _ in 0 ..< rng_range(rng, 2, 14) {
			strings.write_rune(&out, rune(rng_range(rng, 0x627, 0x64a)))
		}
		// One glyph as wide as a sentence.
		if rng_chance(rng, 10) do strings.write_rune(&out, '\ufdfd')
	case .Emoji:
		for _ in 0 ..< rng_range(rng, 1, 6) {
			switch rng_range(rng, 0, 3) {
			case 0:
				strings.write_rune(&out, rune(rng_range(rng, 0x1f600, 0x1f64f)))
			case 1:
				strings.write_rune(&out, rune(rng_range(rng, 0x1f400, 0x1f4fc)))
			case 2:
				strings.write_rune(&out, rune(rng_range(rng, 0x1f680, 0x1f6c5)))
			case 3:
				strings.write_string(
					&out,
					rng_pick(
						rng,
						[]string {
							"👩‍🚀",
							"👨‍👩‍👧",
							"👍🏽",
							"❤️",
							"🇪🇸",
						},
					),
				)
			}
		}
	}
	return strings.to_string(out)
}

stress_color :: proc(rng: ^Rng) -> dui.Color {
	alpha: u8 = 255
	if rng_chance(rng, 15) do alpha = u8(rng_range(rng, 60, 254))
	return {
		u8(rng_range(rng, 0, 190)),
		u8(rng_range(rng, 0, 190)),
		u8(rng_range(rng, 0, 190)),
		alpha,
	}
}

// What a screen is mostly made of.
Screen_Style :: struct {
	texts:  []Text_Kind,
	sizes:  []f32,
	others: int, // percent of items that aren't text
}

stress_style :: proc(rng: ^Rng) -> Screen_Style {
	sizes := make([]f32, rng_range(rng, 1, 6))
	for &size in sizes {
		// Most UI text is small; 40 device px and up draws from curves.
		size = f32(rng_range(rng, 16, 60)) / 2
		if rng_chance(rng, 15) do size = f32(rng_range(rng, 30, 90))
	}

	texts := make([dynamic]Text_Kind)
	for kind in Text_Kind {
		if rng_chance(rng, 40) do append(&texts, kind)
	}
	if len(texts) == 0 do append(&texts, Text_Kind.Ascii)
	return {texts = texts[:], sizes = sizes, others = rng_pick(rng, []int{0, 25, 60})}
}

stress_item :: proc(rng: ^Rng, style: Screen_Style) -> Item {
	x := f32(rng_range(rng, -80, STRESS_SIZE * 4)) / 4
	y := f32(rng_range(rng, -80, STRESS_SIZE * 4)) / 4
	item := Item {
		rect    = {x, y, f32(rng_range(rng, 8, 120)), f32(rng_range(rng, 8, 60))},
		color   = stress_color(rng),
		radius  = f32(rng_range(rng, 0, 16)),
		font    = rng_range(rng, 0, 1),
		size    = rng_pick(rng, style.sizes),
		wide    = rng_chance(rng, 70),
		opacity = 1,
		wrap    = .None,
		mat     = {1, 0, 0, 0, 1, 0, 0, 0, 1},
	}
	if rng_chance(rng, style.others) {
		item.kind = Item_Kind(rng_range(rng, 1, len(Item_Kind) - 1))
	}

	#partial switch item.kind {
	case .Text:
		text_kind := rng_pick(rng, style.texts)
		item.text = stress_text(rng, text_kind)
		item.rtl = text_kind == .Arabic
	case .Icon:
		item.text = rng_pick(rng, ICONS[:])
		item.rect.w = f32(rng_range(rng, 6, 70))
		item.rect.h = item.rect.w
	case .Picture:
		item.text = rng_pick(rng, PICTURES[:])
		item.rect.w = f32(rng_range(rng, 6, 70))
		item.rect.h = item.rect.w
	}

	if rng_chance(rng, 35) {
		item.wrap = Wrap_Kind(rng_range(rng, 1, len(Wrap_Kind) - 1))
	}
	item.clip = {
		x + f32(rng_range(rng, -10, 30)),
		y + f32(rng_range(rng, -10, 12)),
		f32(rng_range(rng, 10, 120)),
		f32(rng_range(rng, 8, 50)),
	}
	if rng_chance(rng, 60) {
		for &radius in item.radii {
			radius = min(f32(rng_range(rng, 0, 20)), item.clip.w / 2, item.clip.h / 2)
		}
	}
	if item.wrap == .Group {
		item.opacity = f32(rng_range(rng, 20, 90)) / 100
	}
	if item.wrap == .Turn || item.wrap == .Tilt {
		stress_turn(rng, &item)
	}
	return item
}

// Turns, scales or tilts the item about its corner.
stress_turn :: proc(rng: ^Rng, item: ^Item) {
	angle := f32(rng_range(rng, -60, 60)) / 180 * math.PI
	scale := f32(rng_range(rng, 50, 180)) / 100
	if rng_chance(rng, 30) do angle = 0
	if rng_chance(rng, 30) do scale = 1
	a := math.cos(angle) * scale
	b := -math.sin(angle) * scale
	c := math.sin(angle) * scale
	d := a
	x := item.rect.x
	y := item.rect.y
	item.mat = {a, b, x - a * x - b * y, c, d, y - c * x - d * y, 0, 0, 1}
	if item.wrap == .Tilt {
		tilt := f32(rng_range(rng, -20, 20)) / 10000
		item.mat[6] = tilt
		item.mat[8] = 1 - tilt * x
	}
}

stress_commands :: proc(
	renderer: ^dui.Renderer,
	fonts: Stress_Fonts,
	items: []Item,
) -> []dui.Command {
	commands := make([dynamic]dui.Command, context.temp_allocator)
	for item in items {
		command := dui.Command {
			rect    = item.rect,
			color   = item.color,
			radius  = min(item.radius, item.rect.w / 2, item.rect.h / 2),
			opacity = 1,
		}
		switch item.kind {
		case .Text:
			font := fonts.fonts[item.font]
			direction := dui.Text_Dir.LTR
			if item.rtl do direction = .RTL
			shaped := dui.shape_plain(renderer, font, item.text, {direction = direction})
			width := dui.glyphs_width(dui.shaped_glyphs(renderer, shaped)) * item.size
			command.kind = .Text
			command.text = item.text
			command.font = font
			command.size = item.size
			command.rtl = item.rtl
			command.rect.w = 0
			command.rect.h = item.size * 1.25
			if item.wide do command.rect.w = width
		case .Box:
			command.kind = .Rect
			command.border = {90, 90, 100, 255}
			command.border_width = f32(int(item.radius) % 3)
		case .Shadow:
			command.kind = .Shadow
			command.width = item.radius + 2
		case .Line:
			command.kind = .Line
			command.a = {item.rect.x, item.rect.y}
			command.b = {item.rect.x + item.rect.w, item.rect.y + item.rect.h}
			command.width = 1 + item.radius / 8
		case .Icon, .Picture:
			command.kind = .Svg
			command.text = item.text
		}

		bounds := dui.Rect {
			item.rect.x - 100,
			item.rect.y - 100,
			STRESS_SIZE + 200,
			item.rect.h + item.size * 2 + 200,
		}
		switch item.wrap {
		case .None:
			append(&commands, command)
		case .Clip:
			clip := dui.Command {
				kind = .Clip,
				rect = item.clip,
			}
			clip.clip_radii = item.radii
			append(&commands, clip, command)
			append(&commands, dui.Command{kind = .Clip, rect = {0, 0, -1, -1}})
		case .Group:
			append(
				&commands,
				dui.Command{kind = .Group_Begin, rect = bounds, opacity = item.opacity},
			)
			append(&commands, command)
			append(&commands, dui.Command{kind = .Group_End})
		case .Turn, .Tilt:
			begin := dui.Command {
				kind = .Transform_Begin,
				rect = bounds,
			}
			begin.mat = item.mat
			append(&commands, begin, command)
			append(&commands, dui.Command{kind = .Transform_End})
		}
	}
	return commands[:]
}

// The time a frame has, as a number of rasters instead of milliseconds, so a seed always does the
// same: the scheduler reports each raster to its trace, and asks queued_ms what is left to wait for.
rasters_left: int

raster_counted :: proc(kind: dui.Unit_Kind, ms: f64, weight: int) {
	if kind != dui.UNIT_GLYPH && kind != dui.UNIT_SVG && kind != dui.UNIT_COLOR do return

	rasters_left -= 1
}

raster_wait :: proc() -> f64 {
	if rasters_left > 0 do return -1e12
	return 1e12
}

// One frame with room for that many rasters. Whether the renderer says the screen is done.
stress_frame :: proc(
	renderer: ^dui.Renderer,
	commands: []dui.Command,
	size, units: int,
) -> (
	target: dui.Texture,
	done: bool,
) {
	rasters_left = units
	renderer.sched.trace = raster_counted
	renderer.sched.queued_ms = raster_wait
	dui.sched_begin(&renderer.sched, true)
	target = dui.offscreen_render(renderer, commands, size, size, PAPER)
	refused := dui.sched_end(&renderer.sched)
	return target, !refused && !renderer.partial
}

Difference :: struct {
	count:          int,
	worst:          int,
	x0, y0, x1, y1: int,
}

pixels_differ :: proc(a, b: []u8, w, tolerance: int) -> Difference #no_bounds_check {
	found := Difference {
		x0 = max(int),
		y0 = max(int),
	}
	a_words := slice.reinterpret([]u32, a)
	b_words := slice.reinterpret([]u32, b)
	for pixel_idx in 0 ..< len(a) / 4 {
		if a_words[pixel_idx] == b_words[pixel_idx] do continue

		worst := 0
		for channel in 0 ..< 4 {
			at := pixel_idx * 4 + channel
			worst = max(worst, abs(int(a[at]) - int(b[at])))
		}
		if worst <= tolerance do continue

		x := pixel_idx % w
		y := pixel_idx / w
		found.count += 1
		found.worst = max(found.worst, worst)
		found.x0 = min(found.x0, x)
		found.y0 = min(found.y0, y)
		found.x1 = max(found.x1, x)
		found.y1 = max(found.y1, y)
	}
	return found
}

// The average of each block px square, as pixels of a smaller image.
pixels_average :: proc(pixels: []u8, w, h, block: int) -> []u8 #no_bounds_check {
	across := w / block
	down := h / block
	averages := make([]u8, across * down * 4, context.temp_allocator)
	sums := make([][4]int, across, context.temp_allocator)
	for row in 0 ..< down {
		slice.zero(sums)
		for y in row * block ..< (row + 1) * block {
			line := pixels[y * w * 4:]
			for &sum, column in sums {
				for x in column * block ..< (column + 1) * block {
					sum += {int(line[x * 4]), int(line[x * 4 + 1]), int(line[x * 4 + 2]), int(line[x * 4 + 3])}
				}
			}
		}
		for sum, column in sums {
			block_idx := row * across + column
			for channel in 0 ..< 4 {
				averages[block_idx * 4 + channel] = u8(sum[channel] / (block * block))
			}
		}
	}
	return averages
}

pixels_save :: proc(pixels: []u8, w, h: int, path: string) {
	surface := sdl.CreateSurfaceFrom(i32(w), i32(h), .RGBA32, raw_data(pixels), i32(w * 4))
	if surface == nil do return
	defer sdl.DestroySurface(surface)

	_ = sdl.SavePNG(surface, strings.clone_to_cstring(path, context.temp_allocator))
}

// Draws the screen with a clean renderer and compares. False when the pixels differ.
stress_compare :: proc(
	worn: ^dui.Renderer,
	fresh: ^dui.Renderer,
	fresh_fonts: Stress_Fonts,
	worn_buf: []u8,
	fresh_buf: []u8,
	target: dui.Texture,
	items: []Item,
	size: int,
	name: string,
	averaged: bool,
) -> bool {
	worn_pixels, w, h, worn_ok := dui.texture_read(worn, target, worn_buf)
	if !worn_ok {
		fmt.eprintfln("FAIL stress %s: can't read the pixels", name)
		return false
	}

	// Groups draw into textures the size of the worn renderer's, which may be bigger than the new
	// one would make. Lavapipe, Linux's software GPU, samples colour bitmaps (emoji) a little
	// differently in targets of another height: seed 16, step 8.
	for worn_texture, idx in worn.group_textures {
		texture_size := dui.texture_size(worn, worn_texture)
		want := [2]int{int(texture_size.x), int(texture_size.y)}
		if idx < len(fresh.group_textures) {
			cur_size := dui.texture_size(fresh, fresh.group_textures[idx])
			if int(cur_size.x) == want.x && int(cur_size.y) == want.y do continue
			dui.texture_destroy(fresh, fresh.group_textures[idx])
			fresh.group_textures[idx] = dui.target_create(fresh, want.x, want.y)
		} else {
			append(&fresh.group_textures, dui.target_create(fresh, want.x, want.y))
		}
	}
	for len(fresh.group_textures) > len(worn.group_textures) {
		dui.texture_destroy(fresh, pop(&fresh.group_textures))
	}
	commands := stress_commands(fresh, fresh_fonts, items)
	fresh_target := dui.offscreen_render(fresh, commands, size, size, PAPER)
	fresh_pixels, _, _, fresh_ok := dui.texture_read(fresh, fresh_target, fresh_buf)
	if !fresh_ok || len(fresh_pixels) != len(worn_pixels) {
		fmt.eprintfln("FAIL stress %s: can't read the new renderer's pixels", name)
		return false
	}

	stress_digest_add(name, worn_pixels, fresh_pixels, w, h)
	// Same bytes: no difference, averaged or not.
	if string(worn_pixels) == string(fresh_pixels) do return true

	found: Difference
	if averaged {
		worn_blocks := pixels_average(worn_pixels, w, h, STRESS_BLOCK)
		fresh_blocks := pixels_average(fresh_pixels, w, h, STRESS_BLOCK)
		found = pixels_differ(worn_blocks, fresh_blocks, w / STRESS_BLOCK, STRESS_BLOCK_TOLERANCE)
	} else {
		found = pixels_differ(worn_pixels, fresh_pixels, w, STRESS_TOLERANCE)
	}
	faint := found.worst <= STRESS_FAINT && found.count <= STRESS_FAINT_COUNT
	if found.count == 0 || (faint && !averaged) do return true

	_ = os.make_directory("build")
	_ = os.make_directory(STRESS_DIR)
	worn_path := fmt.tprintf("%s/%s-worn.png", STRESS_DIR, name)
	fresh_path := fmt.tprintf("%s/%s-new.png", STRESS_DIR, name)
	pixels_save(worn_pixels, w, h, worn_path)
	pixels_save(fresh_pixels, w, h, fresh_path)
	fmt.eprintfln(
		"FAIL stress %s: %d pixels differ by up to %d, in %d,%d to %d,%d\n  %s\n  %s",
		name,
		found.count,
		found.worst,
		found.x0,
		found.y0,
		found.x1,
		found.y1,
		worn_path,
		fresh_path,
	)
	return false
}

stress_seed :: proc(seed: u64, counts: ^Stress_Counts, verbose := false) -> bool {
	arena: virtual.Arena
	if virtual.arena_init_growing(&arena) != nil do return false
	defer virtual.arena_destroy(&arena)

	rng := Rng{seed}
	densities := [?]f32{1, 1, 1.5, 2, 2, 3}
	density := rng_pick(&rng, densities[:])
	size := int(STRESS_SIZE * density)

	worn := &stress_worn
	fonts, opened := stress_renderer_open(worn, density)
	if !opened do return false
	fresh := &stress_fresh
	fresh_fonts, fresh_opened := stress_renderer_open(fresh, density)
	if !fresh_opened do return false
	// Room for the whole screen at once: what the clean renderer draws is the truth.
	fresh.atlas.keep_pages = 16
	fresh.emoji.keep_pages = 16
	worn_buf := make([]u8, size * size * 4, virtual.arena_allocator(&arena))
	fresh_buf := make([]u8, size * size * 4, virtual.arena_allocator(&arena))
	worn.atlas.keep_pages = rng_pick(&rng, []int{1, 1, 1, 2, 3})
	worn.emoji.keep_pages = rng_pick(&rng, []int{1, 1, 2})
	worn.atlas.first_size = rng_pick(&rng, []i32{32, 64, 128, 512})
	worn.emoji.first_size = rng_pick(&rng, []i32{128, 256, 512})
	// Pages the CPU can't write to directly, as on the other platforms. Every platform rolls it, so
	// a seed means the same screens everywhere.
	staged := rng_chance(&rng, 50)
	when ODIN_OS == .Darwin {
		if staged do worn.unified_memory = false
	} else {
		_ = staged
	}
	// Some never get more pages: the text that finds no room draws from curves.
	overflows := rng_chance(&rng, 40)
	if overflows {
		worn.atlas.max_pages = worn.atlas.keep_pages
		worn.atlas.first_size = rng_pick(&rng, []i32{32, 64})
	}

	screens := make([][dynamic]Item, 3, virtual.arena_allocator(&arena))
	styles := make([]Screen_Style, 3, virtual.arena_allocator(&arena))
	{
		context.allocator = virtual.arena_allocator(&arena)
		for &screen, screen_idx in screens {
			styles[screen_idx] = stress_style(&rng)
			screen = make([dynamic]Item)
			for _ in 0 ..< rng_pick(&rng, []int{6, 15, 40}) {
				append(&screen, stress_item(&rng, styles[screen_idx]))
			}
		}
	}

	shown := 0
	for step in 0 ..< STRESS_STEPS {
		{
			context.allocator = virtual.arena_allocator(&arena)
			if rng_chance(&rng, 35) do shown = rng_range(&rng, 0, len(screens) - 1)
			items := &screens[shown]
			for _ in 0 ..< rng_range(&rng, 0, 4) {
				item := &items[rng_range(&rng, 0, len(items) - 1)]
				switch rng_range(&rng, 0, 4) {
				case 0:
					item^ = stress_item(&rng, styles[shown])
				case 1:
					item.rect.x += f32(rng_range(&rng, -40, 40)) / 4
				case 2:
					item.size = max(item.size + f32(rng_range(&rng, -6, 6)) / 2, 6)
				case 3:
					item.color = stress_color(&rng)
				case 4:
					item.font = 1 - item.font
				}
			}
			// The whole screen scrolls.
			if rng_chance(&rng, 25) {
				by := f32(rng_range(&rng, -30, 30))
				for &item in items {
					item.rect.y += by
				}
			}
		}

		// A long time passes: what nothing used is freed.
		if rng_chance(&rng, 10) do worn.frame = (worn.frame / 30 + 40) * 30 - 1

		worn.zooming = rng_chance(&rng, 15)
		units := rng_pick(&rng, []int{0, 1, 3, STRESS_UNITS, 60, 1 << 30})
		frames := rng_range(&rng, 1, 3)
		settles := step == STRESS_STEPS - 1 || rng_chance(&rng, 20)
		if settles {
			worn.zooming = false
			units = STRESS_UNITS
			frames = STRESS_SETTLE_FRAMES
		}
		evicted := int(worn.atlas.gen + worn.emoji.gen)

		target: dui.Texture
		done := false
		commands := stress_commands(worn, fonts, screens[shown][:])
		for _ in 0 ..< frames {
			target, done = stress_frame(worn, commands, size, units)
			counts.frames += 1
			if !done do counts.unfinished += 1
			if worn.atlas.full_frame == worn.frame || worn.emoji.full_frame == worn.frame {
				counts.full += 1
			}
			if done do break

			dui.offscreen_submit(worn)
		}
		counts.evictions += int(worn.atlas.gen + worn.emoji.gen) - evicted

		if verbose {
			fmt.printfln(
				"step %2d: screen %d, %d items, %d rasters a frame, done %v, %d+%d pages",
				step,
				shown,
				len(screens[shown]),
				units,
				done,
				len(worn.atlas.pages),
				len(worn.emoji.pages),
			)
		}
		if settles && !done {
			fmt.eprintfln("FAIL stress %d-%d: not done after %d frames", seed, step, frames)
			return false
		}
		if !done || worn.zooming {
			free_all(context.temp_allocator)
			continue
		}

		counts.screens += 1
		name := fmt.tprintf("%d-%d", seed, step)
		same := stress_compare(worn, fresh, fresh_fonts, worn_buf, fresh_buf, target, screens[shown][:], size, name, overflows)
		free_all(context.temp_allocator)
		if !same do return false
	}
	return true
}

Stress_Worker :: struct {
	process: os.Process,
	output:  ^os.File,
	seeds:   int,
	started: bool,
}

// The fixed seeds, shared out to child processes that run while the other tests do: the renderer
// keeps globals, so not threads. stress_fixed_finish waits for them.
stress_fixed_start :: proc() -> []Stress_Worker {
	seeds := make([dynamic]u64, context.temp_allocator)
	for seed in 1 ..= u64(STRESS_SEEDS) {
		append(&seeds, seed)
	}
	append(&seeds, ..STRESS_SAVED[:])

	worker_count := clamp(os.get_processor_core_count(), 1, 8)
	workers := make([]Stress_Worker, worker_count)
	executable, _ := os.get_executable_path(context.temp_allocator)
	for &worker, worker_idx in workers {
		command := make([dynamic]string, context.temp_allocator)
		append(&command, executable, "stress", "seeds")
		for seed_idx := worker_idx; seed_idx < len(seeds); seed_idx += len(workers) {
			append(&command, fmt.tprint(seeds[seed_idx]))
		}
		worker.seeds = len(command) - 3

		output_end, input_end, pipe_err := os.pipe()
		if pipe_err != nil do continue

		desc := os.Process_Desc {
			command = command[:],
			stdout  = input_end,
			stderr  = os.stderr,
		}
		process, start_err := os.process_start(desc)
		os.close(input_end)
		worker.process = process
		worker.output = output_end
		worker.started = start_err == nil
	}
	return workers
}

stress_fixed_finish :: proc(workers: []Stress_Worker) {
	defer delete(workers)

	seeds := 0
	counts: Stress_Counts
	failed := 0
	for worker in workers {
		seeds += worker.seeds
		// A worker that crashed or said nothing fails all its seeds.
		worker_failed := worker.seeds
		if worker.started {
			_, _ = os.process_wait(worker.process)
			output, _ := os.read_entire_file(worker.output, context.temp_allocator)
			fields := strings.fields(string(output), context.temp_allocator)
			if len(fields) == 6 {
				worker_failed, _ = strconv.parse_int(fields[0])
				counts.screens += strconv.parse_int(fields[1]) or_else 0
				counts.frames += strconv.parse_int(fields[2]) or_else 0
				counts.unfinished += strconv.parse_int(fields[3]) or_else 0
				counts.full += strconv.parse_int(fields[4]) or_else 0
				counts.evictions += strconv.parse_int(fields[5]) or_else 0
			}
		}
		if worker.output != nil do os.close(worker.output)
		failed += worker_failed
	}

	expect(failed == 0, fmt.tprintf("stress: %d of %d seeds failed", failed, seeds))
	// A run that never ran out of room or time tests nothing.
	expect(counts.unfinished > 0, "stress: no frame ran out of time")
	expect(counts.full > 0, "stress: no frame ran out of room")
	expect(counts.evictions > 0, "stress: no glyph was thrown out")
	stress_report(seeds, failed, counts)
}

stress_report :: proc(seeds, failed: int, counts: Stress_Counts) {
	fmt.printfln(
		"stress: %d seeds, %d screens compared, %d frames, %d unfinished, %d full, %d evictions: %d failed",
		seeds,
		counts.screens,
		counts.frames,
		counts.unfinished,
		counts.full,
		counts.evictions,
		failed,
	)
}

// The stress command line. Returns the exit code.
stress_main :: proc(args: []string) -> int {
	defer stress_renderers_close()

	counts: Stress_Counts
	if len(args) == 2 && args[0] == "seed" {
		seed, ok := strconv.parse_u64(args[1])
		if !ok {
			fmt.eprintfln("not a seed: %s", args[1])
			return 2
		}
		if stress_seed(seed, &counts, verbose = true) do return 0
		return 1
	}

	if len(args) > 0 && args[0] == "digest-seeds" do return stress_digest_seeds(args[1:])

	// A share of stress_fixed's seeds, reported to it on stdout.
	if len(args) > 0 && args[0] == "seeds" {
		failed := 0
		for arg in args[1:] {
			seed, ok := strconv.parse_u64(arg)
			if !ok || !stress_seed(seed, &counts) do failed += 1
		}
		fmt.printfln(
			"%d %d %d %d %d %d",
			failed,
			counts.screens,
			counts.frames,
			counts.unfinished,
			counts.full,
			counts.evictions,
		)
		return 0
	}

	seconds := max(int)
	if len(args) > 0 {
		given, ok := strconv.parse_int(args[0])
		if !ok {
			fmt.eprintfln("not seconds: %s", args[0])
			return 2
		}
		seconds = given
	}

	// Each new seed also drives the partial redraw check (damage.odin).
	_ = sdl.SetHint(sdl.HINT_WINDOW_ACTIVATE_WHEN_SHOWN, "0")
	seeds := 0
	failed := 0
	damage_failed := 0
	damage_counts: Damage_Counts
	started := sdl.GetTicks()
	seed := u64(intrinsics.read_cycle_counter()) >> 8
	for int((sdl.GetTicks() - started) / 1000) < seconds && failed + damage_failed < 20 {
		if !stress_seed(seed, &counts) do failed += 1
		if !damage_seed(seed, &damage_counts) do damage_failed += 1
		seeds += 1
		seed += 1
	}
	stress_report(seeds, failed, counts)
	damage_report(seeds, damage_failed, damage_counts)
	if failed > 0 || damage_failed > 0 || !damage_enough_partial(damage_counts) do return 1
	return 0
}
