package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import "base:intrinsics"
import "core:fmt"
import "core:mem/virtual"
import "core:os"
import "core:strconv"
import "core:strings"

// Partial redraws against full ones. A seed picks a scene; each step changes a few of its commands
// and paints it in two hidden windows: one redraws only what changed, the other redraws all of it.
// Their pixels must be the same.
//   gpu-tests                    the fixed seeds, with the other GPU tests
//   gpu-tests damage [SECONDS]   new seeds until time is up, or forever
//   gpu-tests damage seed SEED   one seed, printing each step

// Lavapipe, Linux's software GPU, draws these much slower, while the stress seeds share its cores.
when ODIN_OS == .Darwin {
	DAMAGE_SEEDS :: 24
	DAMAGE_WORKERS :: 6
} else {
	DAMAGE_SEEDS :: 8
	DAMAGE_WORKERS :: 3
}
DAMAGE_STEPS :: 40
// Frames a step may take, waiting 1 ms between them, for an image to load.
DAMAGE_FRAMES :: 1000
// The fixed seeds stop and fail after this, rather than hang the tests.
DAMAGE_FIXED_SECONDS :: 600
DAMAGE_DIR :: "build/damage"
// Of the steps, at least this share must have been drawn by a partial redraw.
DAMAGE_PARTIAL_PERCENT :: 30

DAMAGE_IMAGE :: "examples/gallery/assets/portrait.png"

Damage_Kind :: enum {
	Text,
	Rect,
	Shadow,
	Line,
	Svg,
	Image,
	Clip,
	Unclip,
}

Damage_Wrap :: enum {
	None,
	Group,
	Transform,
}

Damage_Item :: struct {
	kind:     Damage_Kind,
	rect:     dui.Rect,
	color:    dui.Color,
	radius:   f32,
	// A shadow's blur, a line's or a border's width.
	width:    f32,
	text:     string,
	font:     int,
	size:     f32,
	rtl:      bool,
	// The text's box as a share of its width: 0 for no width, under 1 when the text runs past it.
	box:      f32,
	gradient: ^dui.Gradient,
	radii:    [4]f32,
	wrap:     Damage_Wrap,
	opacity:  f32,
	mat:      dui.Mat3,
	// Steps a wrap or an image stays: they redraw everything.
	lasts:    int,
}

Damage_Counts :: struct {
	steps:   int,
	// Steps whose change showed: the others skip the frame.
	drawn:   int,
	partial: int,
}

Damage_Window :: struct {
	window: ^sdl.Window,
	ui:     dui.UI,
	win:    dui.Window,
	opened: bool,
}

Damage_Scene :: struct {
	items:   [dynamic]Damage_Item,
	size:    [2]i32,
	density: f32,
	// The app has a GPU region this step: no partial redraw.
	has_gpu: bool,
}

// Both windows load them in the same order, so the handles are the same.
damage_fonts: [2]dui.Font

damage_fonts_load :: proc(renderer: ^dui.Renderer, user: rawptr) {
	damage_fonts[0] = dui.font_load(renderer, INTER)
	damage_fonts[1] = dui.font_load(renderer, "examples/gallery/assets/Inter-SemiBold.ttf")
	for path in STRESS_FALLBACKS {
		dui.font_fallback_load(renderer, path)
	}
}

damage_window_open :: proc(damage_window: ^Damage_Window, size: [2]i32, density: f32) -> bool {
	when ODIN_OS == .Darwin {
		flags := sdl.WindowFlags{.HIDDEN, .METAL}
	} else {
		flags := sdl.WindowFlags{.HIDDEN}
	}
	damage_window.window = sdl.CreateWindow("damage", size.x, size.y, flags)
	if damage_window.window == nil do return false

	dui.ui_init(&damage_window.ui, {})
	damage_window.win = dui.Window {
		scale = density,
		extra = true,
		on_rendered = proc(win: ^dui.Window) {},
	}
	dui.window_attach(&damage_window.win, damage_window.window, &damage_window.ui)
	damage_window.opened = dui.window_gpu_open(&damage_window.win, damage_fonts_load)
	if damage_window.opened {
		damage_window.win.gpu.sched.trace = raster_counted
		damage_window.win.gpu.sched.queued_ms = raster_wait
		damage_window.win.gpu.image_source = image_source
	}
	return damage_window.opened
}

damage_window_close :: proc(damage_window: ^Damage_Window) {
	if damage_window.window == nil do return

	dui.window_detach(&damage_window.win)
	dui.ui_destroy(&damage_window.ui)
	sdl.DestroyWindow(damage_window.window)
}

// What a density change does to the renderer, without what set_density clears: the renderer must
// see by itself that the last frame no longer fits.
damage_window_resize :: proc(damage_window: ^Damage_Window, size: [2]i32, density: f32) {
	_ = sdl.SetWindowSize(damage_window.window, size.x, size.y)
	_ = sdl.SyncWindow(damage_window.window)
	damage_window.win.scale = density
	damage_window.win.gpu.scale = density
	damage_window.win.gpu.density = density
}

damage_text :: proc(rng: ^Rng) -> (string, bool) {
	if rng_chance(rng, 12) {
		out := strings.builder_make()
		strings.write_byte(&out, byte(rng_range(rng, 'a', 'z')))
		// Marks stacked above or below the letter, as high as several lines.
		first_mark := rng_pick(rng, []int{0x300, 0x316})
		for _ in 0 ..< rng_range(rng, 2, 12) {
			strings.write_rune(&out, rune(first_mark + rng_range(rng, 0, 3)))
		}
		return strings.to_string(out), false
	}
	if rng_chance(rng, 8) {
		return rng_pick(rng, []string{"office", "ffi fl", "waffle", "﷽", "a﷽"}), false
	}
	kind := Text_Kind(rng_range(rng, 0, len(Text_Kind) - 1))
	if rng_chance(rng, 50) do kind = .Ascii
	return stress_text(rng, kind), kind == .Arabic
}

damage_item :: proc(rng: ^Rng, size: [2]i32) -> Damage_Item {
	w := f32(size.x)
	h := f32(size.y)
	item := Damage_Item {
		rect    = {
			f32(rng_range(rng, -40, int(w * 4))) / 4,
			f32(rng_range(rng, -20, int(h * 4))) / 4,
			f32(rng_range(rng, 4, 60)),
			f32(rng_range(rng, 4, 36)),
		},
		color   = stress_color(rng),
		radius  = f32(rng_range(rng, 0, 12)),
		width   = f32(rng_range(rng, 0, 3)),
		font    = rng_range(rng, 0, 1),
		size    = rng_pick(rng, []f32{9, 11, 13, 13, 16, 22, 30, 48}),
		box     = 1,
		opacity = 1,
		mat     = {1, 0, 0, 0, 1, 0, 0, 0, 1},
	}

	roll := rng_range(rng, 0, 99)
	switch {
	case roll < 45:
		item.kind = .Text
	case roll < 63:
		item.kind = .Rect
	case roll < 71:
		item.kind = .Shadow
	case roll < 78:
		item.kind = .Line
	case roll < 92:
		item.kind = .Svg
	case roll < 97:
		item.kind = .Clip
	case:
		item.kind = .Unclip
	}

	#partial switch item.kind {
	case .Text:
		item.text, item.rtl = damage_text(rng)
		damage_box_pick(rng, &item)
	case .Rect:
		if rng_chance(rng, 20) do item.gradient = damage_gradient(rng)
	case .Shadow:
		// Blur reaches well past the rect.
		item.width = f32(rng_range(rng, 0, 24))
	case .Svg:
		if rng_chance(rng, 50) {
			item.text = rng_pick(rng, ICONS[:])
		} else {
			item.text = rng_pick(rng, PICTURES[:])
		}
		item.rect.h = item.rect.w
	case .Clip:
		item.rect.w = f32(rng_range(rng, 40, int(w)))
		item.rect.h = f32(rng_range(rng, 30, int(h)))
		damage_radii_pick(rng, &item)
	}

	return item
}

damage_box_pick :: proc(rng: ^Rng, item: ^Damage_Item) {
	switch rng_range(rng, 0, 9) {
	case 0, 1:
		item.box = 0
	case 2, 3, 4:
		item.box = f32(rng_range(rng, 5, 95)) / 100
	case:
		item.box = 1
	}
}

damage_radii_pick :: proc(rng: ^Rng, item: ^Damage_Item) {
	item.radii = {}
	if rng_chance(rng, 50) do return

	for &radius in item.radii {
		radius = min(f32(rng_range(rng, 0, 16)), item.rect.w / 2, item.rect.h / 2)
	}
}

damage_wrap_pick :: proc(rng: ^Rng, item: ^Damage_Item) {
	item.wrap = Damage_Wrap(rng_range(rng, 0, len(Damage_Wrap) - 1))
	item.opacity = f32(rng_range(rng, 20, 90)) / 100
	stress_item := Item {
		rect = item.rect,
		wrap = .Turn,
	}
	stress_turn(rng, &stress_item)
	item.mat = stress_item.mat
	item.lasts = rng_range(rng, 1, 3)
}

damage_gradient :: proc(rng: ^Rng) -> ^dui.Gradient {
	gradient := new(dui.Gradient)
	gradient.angle = f32(rng_range(rng, 0, 359))
	gradient.count = u32(rng_range(rng, 2, 3))
	for stop_idx in 0 ..< int(gradient.count) {
		gradient.stops[stop_idx] = {f32(stop_idx) / f32(gradient.count - 1), stress_color(rng)}
	}
	return gradient
}

damage_commands :: proc(renderer: ^dui.Renderer, items: []Damage_Item) -> []dui.Command {
	commands := make([dynamic]dui.Command, context.temp_allocator)
	for item in items {
		command := dui.Command {
			kind    = .Rect,
			rect    = item.rect,
			color   = item.color,
			radius  = min(item.radius, item.rect.w / 2, item.rect.h / 2),
			opacity = 1,
		}
		switch item.kind {
		case .Text:
			font := damage_fonts[item.font]
			direction := dui.Text_Dir.LTR
			if item.rtl do direction = .RTL
			shaped := dui.shape_plain(renderer, font, item.text, {direction = direction})
			width := dui.glyphs_width(dui.shaped_glyphs(renderer, shaped)) * item.size
			command.kind = .Text
			command.text = item.text
			command.font = font
			command.size = item.size
			command.rtl = item.rtl
			command.rect.w = width * item.box
			command.rect.h = item.size * 1.25
		case .Rect:
			command.border = {90, 90, 100, 255}
			command.border_width = item.width
			command.gradient = item.gradient
		case .Shadow:
			command.kind = .Shadow
			command.width = item.width
		case .Line:
			command.kind = .Line
			command.a = {item.rect.x, item.rect.y}
			command.b = {item.rect.x + item.rect.w, item.rect.y + item.rect.h}
			command.width = 1 + item.width
		case .Svg:
			command.kind = .Svg
			command.text = item.text
		case .Image:
			command.kind = .Image
			command.image = DAMAGE_IMAGE
			command.uv = {0, 0, 1, 1}
		case .Clip:
			command.kind = .Clip
			command.clip_radii = item.radii
		case .Unclip:
			command = {
				kind = .Clip,
				rect = {0, 0, -1, -1},
			}
		}

		bounds := dui.Rect{item.rect.x - 60, item.rect.y - 60, item.rect.w + 200, item.rect.h + 120}
		switch item.wrap {
		case .None:
			append(&commands, command)
		case .Group:
			append(&commands, dui.Command{kind = .Group_Begin, rect = bounds, opacity = item.opacity})
			append(&commands, command, dui.Command{kind = .Group_End})
		case .Transform:
			begin := dui.Command {
				kind = .Transform_Begin,
				rect = bounds,
			}
			begin.mat = item.mat
			append(&commands, begin, command, dui.Command{kind = .Transform_End})
		}
	}
	return commands[:]
}

// A few changes to the scene, as a UI's frame makes. Returns what they were, for a failure.
damage_change :: proc(rng: ^Rng, scene: ^Damage_Scene) -> string {
	items := &scene.items
	what := strings.builder_make(context.temp_allocator)
	scene.has_gpu = false
	#reverse for &item, item_idx in items {
		if item.lasts == 0 do continue

		item.lasts -= 1
		if item.lasts > 0 do continue

		if item.kind == .Image {
			ordered_remove(items, item_idx)
		} else {
			item.wrap = .None
		}
	}
	change_count := 1
	if rng_chance(rng, 30) do change_count = rng_range(rng, 2, 4)
	for _ in 0 ..< change_count {
		if len(items) == 0 do append(items, damage_item(rng, scene.size))
		item_idx := rng_range(rng, 0, len(items) - 1)
		item := &items[item_idx]
		roll := rng_range(rng, 0, 99)
		switch {
		case roll < 18:
			item.rect.x += f32(rng_range(rng, -80, 80)) / 4
			item.rect.y += f32(rng_range(rng, -40, 40)) / 4
			fmt.sbprintf(&what, " moved %d", item_idx)
		case roll < 28:
			item.color = stress_color(rng)
			if item.gradient != nil do item.gradient.stops[0].color = stress_color(rng)
			fmt.sbprintf(&what, " recoloured %d", item_idx)
		case roll < 38:
			if item.kind == .Text {
				item.text, item.rtl = damage_text(rng)
			} else {
				item.rect.w = max(item.rect.w + f32(rng_range(rng, -20, 20)), 2)
				item.rect.h = max(item.rect.h + f32(rng_range(rng, -10, 10)), 2)
			}
			fmt.sbprintf(&what, " edited %d", item_idx)
		case roll < 48:
			inject_at(items, item_idx, damage_item(rng, scene.size))
			fmt.sbprintf(&what, " added %d", item_idx)
		case roll < 56:
			ordered_remove(items, item_idx)
			fmt.sbprintf(&what, " removed %d", item_idx)
		case roll < 62:
			other_idx := rng_range(rng, 0, len(items) - 1)
			items[item_idx], items[other_idx] = items[other_idx], items[item_idx]
			fmt.sbprintf(&what, " swapped %d %d", item_idx, other_idx)
		case roll < 72:
			// The nearest clip at or before the item.
			clip_idx := item_idx
			for clip_idx > 0 && items[clip_idx].kind != .Clip && items[clip_idx].kind != .Unclip {
				clip_idx -= 1
			}
			clip := &items[clip_idx]
			if clip.kind == .Clip && rng_chance(rng, 70) {
				clip.rect.x += f32(rng_range(rng, -40, 40)) / 2
				clip.rect.y += f32(rng_range(rng, -20, 20)) / 2
				clip.rect.w = max(clip.rect.w + f32(rng_range(rng, -30, 30)), 4)
				if rng_chance(rng, 30) do damage_radii_pick(rng, clip)
				fmt.sbprintf(&what, " clip %d changed", clip_idx)
			} else {
				clip.kind = .Unclip if clip.kind == .Clip else .Clip
				if clip.kind == .Clip {
					clip.rect = {
						f32(rng_range(rng, 0, int(scene.size.x))),
						f32(rng_range(rng, 0, int(scene.size.y))),
						f32(rng_range(rng, 20, 160)),
						f32(rng_range(rng, 20, 100)),
					}
				}
				fmt.sbprintf(&what, " clip %d toggled", clip_idx)
			}
		case roll < 77:
			if item.kind == .Clip || item.kind == .Unclip do continue
			if item.wrap != .None && rng_chance(rng, 50) {
				item.wrap = .None
			} else {
				damage_wrap_pick(rng, item)
			}
			fmt.sbprintf(&what, " wrap %d %v", item_idx, item.wrap)
		case roll < 84:
			if item.kind == .Text {
				damage_box_pick(rng, item)
				item.size = rng_pick(rng, []f32{9, 11, 13, 16, 22, 30, 48})
			} else {
				item.width = f32(rng_range(rng, 0, 24))
				item.radius = f32(rng_range(rng, 0, 16))
			}
			fmt.sbprintf(&what, " box %d", item_idx)
		case roll < 90:
			by := f32(rng_range(rng, -24, 24))
			for &each in items {
				if each.kind != .Unclip do each.rect.y += by
			}
			fmt.sbprintf(&what, " scrolled %v", by)
		case roll < 93:
			scene.size.x = clamp(scene.size.x + i32(rng_range(rng, -60, 60)), 80, 400)
			scene.size.y = clamp(scene.size.y + i32(rng_range(rng, -40, 40)), 60, 300)
			fmt.sbprintf(&what, " resized %v", scene.size)
		case roll < 95:
			scene.density = rng_pick(rng, []f32{1, 1.5, 2})
			fmt.sbprintf(&what, " density %v", scene.density)
		case roll < 97:
			scene.has_gpu = true
			fmt.sbprintf(&what, " gpu region")
		case:
			image := damage_item(rng, scene.size)
			image.kind = .Image
			image.wrap = .None
			image.lasts = rng_range(rng, 1, 3)
			inject_at(items, item_idx, image)
			fmt.sbprintf(&what, " image %d", item_idx)
		}
	}
	return strings.to_string(what)
}

// Paints the scene until the window says it has it all: whether it did, within DAMAGE_FRAMES, and
// whether any frame drew.
damage_paint :: proc(
	damage_window: ^Damage_Window,
	commands: []dui.Command,
	has_gpu: bool,
) -> (
	settled: bool,
	drew: bool,
) {
	win := &damage_window.win
	out := dui.Output {
		changed     = true,
		clear_color = PAPER,
		commands    = commands,
		has_gpu     = has_gpu,
	}
	ui := &damage_window.ui
	for _ in 0 ..< DAMAGE_FRAMES {
		rasters_left = 1 << 30
		dui.window_frame_begin(win)
		// As the UI asks for its images while it builds the frame. Both windows wait for them, so
		// they draw the same.
		for command in commands {
			if command.kind == .Image do _ = ui.host.image(ui.host.user, command.image)
		}
		if dui.window_paint(win, &out) do drew = true
		more, _ := dui.window_frame_end(win)
		// Includes an image loading again at the size it is drawn.
		loading := false
		for image in win.gpu.images.list {
			if image.state == .Loading || image.upgrading do loading = true
		}
		if !more && !loading do return true, drew

		if loading do sdl.Delay(1)
	}
	return false, drew
}

damage_seed :: proc(seed: u64, counts: ^Damage_Counts, verbose := false) -> bool {
	arena: virtual.Arena
	if virtual.arena_init_growing(&arena) != nil do return false
	defer virtual.arena_destroy(&arena)
	// The scene's: the renderers' threads must not allocate from the arena.
	scene_allocator := virtual.arena_allocator(&arena)

	rng := Rng{seed}
	scene := Damage_Scene {
		items   = make([dynamic]Damage_Item, scene_allocator),
		size    = {i32(rng_range(&rng, 200, 400)), i32(rng_range(&rng, 150, 300))},
		density = rng_pick(&rng, []f32{1, 1, 1.5, 2}),
	}
	{
		context.allocator = scene_allocator
		for _ in 0 ..< rng_pick(&rng, []int{8, 20, 40}) {
			append(&scene.items, damage_item(&rng, scene.size))
		}
	}
	shown_size := scene.size
	shown_density := scene.density

	// partial redraws only what changed; full has a GPU region, so it redraws everything.
	partial, full: Damage_Window
	defer damage_window_close(&partial)
	defer damage_window_close(&full)
	opened := damage_window_open(&partial, scene.size, scene.density)
	opened = opened && damage_window_open(&full, scene.size, scene.density)
	if !opened {
		fmt.eprintfln("FAIL damage %d: no window", seed)
		return false
	}

	for step in 0 ..< DAMAGE_STEPS {
		what := "first"
		if step > 0 {
			context.allocator = scene_allocator
			what = damage_change(&rng, &scene)
		}
		if scene.size != shown_size || scene.density != shown_density {
			damage_window_resize(&partial, scene.size, scene.density)
			damage_window_resize(&full, scene.size, scene.density)
			shown_size = scene.size
			shown_density = scene.density
		}

		partial_before := partial.win.gpu.partial_frames
		commands := damage_commands(&partial.win.gpu, scene.items[:])
		painted, drew := damage_paint(&partial, commands, scene.has_gpu)
		full_painted, _ := damage_paint(&full, commands, true)
		painted = painted && full_painted
		counts.steps += 1
		if drew do counts.drawn += 1
		used_partial := partial.win.gpu.partial_frames > partial_before
		if used_partial do counts.partial += 1
		if verbose {
			fmt.printfln(
				"step %2d: %d items, drew %v, partial %v:%s",
				step,
				len(scene.items),
				drew,
				used_partial,
				what,
			)
		}
		name := fmt.tprintf("%d-%d", seed, step)
		if !painted {
			fmt.eprintfln("FAIL damage %s: images never finished loading", name)
			return false
		}

		same := damage_compare(&partial, &full, name, what)
		free_all(context.temp_allocator)
		if !same do return false
	}
	return true
}

damage_compare :: proc(partial, full: ^Damage_Window, name, what: string) -> bool {
	partial_pixels, w, h, partial_ok := dui.texture_read(&partial.win.gpu, partial.win.gpu.main.texture)
	full_pixels, full_w, full_h, full_ok := dui.texture_read(&full.win.gpu, full.win.gpu.main.texture)
	if !partial_ok || !full_ok || w != full_w || h != full_h {
		fmt.eprintfln("FAIL damage %s: can't read the pixels", name)
		return false
	}
	if string(partial_pixels) == string(full_pixels) do return true

	found := pixels_differ(partial_pixels, full_pixels, w, 0)
	_ = os.make_directory("build")
	_ = os.make_directory(DAMAGE_DIR)
	partial_path := fmt.tprintf("%s/%s-partial.png", DAMAGE_DIR, name)
	full_path := fmt.tprintf("%s/%s-full.png", DAMAGE_DIR, name)
	pixels_save(partial_pixels, w, h, partial_path)
	pixels_save(full_pixels, w, h, full_path)
	fmt.eprintfln(
		"FAIL damage %s (%s): %d pixels differ by up to %d, in %d,%d to %d,%d\n  %s\n  %s",
		name,
		strings.trim_space(what),
		found.count,
		found.worst,
		found.x0,
		found.y0,
		found.x1,
		found.y1,
		partial_path,
		full_path,
	)
	return false
}

damage_report :: proc(seeds, failed: int, counts: Damage_Counts) {
	fmt.printfln(
		"damage: %d seeds, %d steps, %d drew, %d of them by a partial redraw: %d failed",
		seeds,
		counts.steps,
		counts.drawn,
		counts.partial,
		failed,
	)
}

// A run that seldom redrew in part tests little.
damage_enough_partial :: proc(counts: Damage_Counts) -> bool {
	// Windows redraws whole frames (prepare_damage).
	if ODIN_OS == .Windows do return true
	return counts.partial * 100 >= counts.drawn * DAMAGE_PARTIAL_PERCENT
}

// The fixed seeds, shared out to child processes that run while the other tests do.
damage_fixed_start :: proc() -> []Stress_Worker {
	executable, _ := os.get_executable_path(context.temp_allocator)
	workers := make([]Stress_Worker, DAMAGE_WORKERS)
	for &worker, worker_idx in workers {
		command := [?]string{executable, "damage", "fixed", fmt.tprint(worker_idx)}
		for seed_idx := worker_idx; seed_idx < DAMAGE_SEEDS; seed_idx += DAMAGE_WORKERS {
			worker.seeds += 1
		}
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

damage_fixed_finish :: proc(workers: []Stress_Worker) {
	defer delete(workers)

	failed := 0
	counts: Damage_Counts
	for worker in workers {
		// A worker that crashed or said nothing fails all its seeds.
		worker_failed := worker.seeds
		if worker.started {
			_, _ = os.process_wait(worker.process)
			output, _ := os.read_entire_file(worker.output, context.temp_allocator)
			fields := strings.fields(string(output), context.temp_allocator)
			if len(fields) == 4 {
				worker_failed, _ = strconv.parse_int(fields[0])
				counts.steps += strconv.parse_int(fields[1]) or_else 0
				counts.drawn += strconv.parse_int(fields[2]) or_else 0
				counts.partial += strconv.parse_int(fields[3]) or_else 0
			}
		}
		if worker.output != nil do os.close(worker.output)
		failed += worker_failed
	}

	expect(failed == 0, fmt.tprintf("damage: %d of %d seeds failed", failed, DAMAGE_SEEDS))
	expect(
		damage_enough_partial(counts),
		fmt.tprintf("damage: only %d of %d frames were partial redraws", counts.partial, counts.drawn),
	)
	damage_report(DAMAGE_SEEDS, failed, counts)
}

// The damage command line. Returns the exit code.
damage_main :: proc(args: []string) -> int {
	_ = sdl.SetHint(sdl.HINT_WINDOW_ACTIVATE_WHEN_SHOWN, "0")
	counts: Damage_Counts
	if len(args) == 2 && args[0] == "seed" {
		seed, ok := strconv.parse_u64(args[1])
		if !ok {
			fmt.eprintfln("not a seed: %s", args[1])
			return 2
		}
		if damage_seed(seed, &counts, verbose = true) do return 0
		return 1
	}

	// The fixed seeds, reported to damage_fixed_finish on stdout.
	// One worker's share of the fixed seeds: every DAMAGE_WORKERS-th from 1 + WORKER.
	if len(args) == 2 && args[0] == "fixed" {
		worker_idx := strconv.parse_int(args[1]) or_else 0
		failed := 0
		started := sdl.GetTicks()
		for seed := u64(worker_idx + 1); seed <= DAMAGE_SEEDS; seed += DAMAGE_WORKERS {
			if sdl.GetTicks() - started > DAMAGE_FIXED_SECONDS * 1000 {
				fmt.eprintfln("FAIL damage %d: out of time", seed)
				failed += 1
				continue
			}
			if !damage_seed(seed, &counts) do failed += 1
		}
		fmt.printfln("%d %d %d %d", failed, counts.steps, counts.drawn, counts.partial)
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

	seeds := 0
	failed := 0
	started := sdl.GetTicks()
	seed := u64(intrinsics.read_cycle_counter()) >> 8
	for int((sdl.GetTicks() - started) / 1000) < seconds && failed < 20 {
		if !damage_seed(seed, &counts) do failed += 1
		seeds += 1
		seed += 1
	}
	damage_report(seeds, failed, counts)
	if failed > 0 || !damage_enough_partial(counts) do return 1
	return 0
}
