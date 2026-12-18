#+build darwin, linux
// Videos from code: a dui UI drawn as a function of time, rendered without a window and encoded
// by ffmpeg.
package video

import dui "../dui"
import sdl "../dui/libs/sdl3"
import "base:runtime"
import "core:c/libc"
import "core:fmt"
import "core:math"
import "core:os"
import "core:path/slashpath"
import "core:strconv"
import "core:strings"
import "core:sync"
import "core:sync/chan"
import "core:sys/posix"
import "core:thread"
import "core:time"

// How much time to spend on a render.
Quality :: enum {
	// The scene's size and every frame.
	Standard,
	// To check timing and layout: half the size each way and every second frame.
	Draft,
	// To publish: twice the size each way (4K for 1920x1080) and a slower encoder.
	Best,
}

Options :: struct {
	// The scene's size in points; 1920x1080 by default.
	size:    [2]int,
	// 60 by default.
	fps:     int,
	seconds: f64,
	// The MP4 to write. A contact sheet of 12 frames goes beside it as name-sheet.png.
	out:     string,
	// VIDEO_QUALITY=draft, standard or best overrides it.
	quality: Quality,
	// Only these seconds, as {from, to}; to = 0 is the end. VIDEO_RANGE=from:to overrides it.
	range:   [2]f64,
	// Processes that share the frames; 0 picks. VIDEO_JOBS overrides it. Each extra one starts the
	// program again, up to its render call, so the scene must depend on t alone.
	jobs:    int,
}

// Builds the frame at t seconds, as an app builds its UI. Frames come in order from 0.
Scene :: proc(ui: ^dui.UI, t: f64)

SHEET_FRAMES :: 12
FRAME_TIMEOUT :: 10 * time.Second
// Drawn frames that can wait for ffmpeg.
QUEUED_FRAMES :: 4
// When Options.jobs picks: at most this many processes, with at least this many frames each.
AUTO_JOBS :: 3
JOB_FRAMES :: 150

@(private)
Level :: struct {
	density: f32, // pixels per point
	step:    int, // draws one frame in this many
	x264:    string,
}

@(private)
LEVELS := [Quality]Level {
	.Standard = {1, 1, "-preset medium -crf 18"},
	.Draft    = {0.5, 2, "-preset ultrafast -crf 23"},
	.Best     = {2, 1, "-preset slow -crf 16"},
}

@(private)
Plan :: struct {
	size:        [2]int, // in points
	pixels:      [2]int,
	fps:         int, // of the scene; the file has fps / step
	first, end:  int, // frames at fps, first a multiple of the step
	// The contact sheet takes every nth frame written, counted from the video's first one.
	sheet_from:  int,
	sheet_every: int,
	sheet_base:  string, // where those frames wait
	no_sheet:    bool,
	using level: Level,
}

// Call on the main thread. False when it failed, with the reason on stderr.
render :: proc(options: Options, scene: Scene) -> bool {
	options := options
	read_environment(&options) or_return

	plan := Plan {
		size  = options.size if options.size != {} else {1920, 1080},
		fps   = options.fps if options.fps > 0 else 60,
		level = LEVELS[options.quality],
	}
	// VIDEO_X264 replaces the encoder settings, e.g. "-qp 0" for a lossless file.
	if x264 := os.get_env("VIDEO_X264", context.temp_allocator); x264 != "" do plan.x264 = x264
	plan.pixels = {
		int(math.round(f32(plan.size.x) * plan.density)),
		int(math.round(f32(plan.size.y) * plan.density)),
	}
	to := options.range[1] if options.range[1] > 0 else options.seconds
	plan.end = int(math.round(min(to, options.seconds) * f64(plan.fps)))
	first := int(math.round(max(options.range[0], 0) * f64(plan.fps)))
	plan.first = (first + plan.step - 1) / plan.step * plan.step
	frames := (plan.end - plan.first + plan.step - 1) / plan.step
	if frames <= 0 || options.out == "" {
		fmt.eprintln("video: Options needs seconds and out, and a range inside the seconds")
		return false
	}

	plan.sheet_from = plan.first
	plan.sheet_every = max(frames / SHEET_FRAMES, 1)
	plan.sheet_base = options.out
	plan.no_sheet = os.get_env("VIDEO_NO_SHEET", context.temp_allocator) != ""

	if os.get_env("VIDEO_PREVIEW", context.temp_allocator) != "" {
		// Nothing after render runs: there is no file for it to work on.
		os.exit(0 if play(scene, plan, options.out, options.range != {}) else 1)
	}

	// Only the first render of a program is split, so an extra process never runs past it.
	part := os.get_env("VIDEO_PART", context.temp_allocator)
	jobs := options.jobs if options.jobs > 0 else clamp(frames / JOB_FRAMES, 1, AUTO_JOBS)
	jobs = 1 if rendered else min(jobs, frames)
	rendered = true

	if part != "" && jobs > 1 {
		index, _ := strconv.parse_int(part)
		ok := render_frames(scene, part_plan(plan, jobs, index), part_path(options.out, index))
		os.exit(0 if ok else 1)
	}

	sheet := fmt.tprintf(
		"%s-sheet.png",
		strings.trim_suffix(options.out, slashpath.ext(options.out)),
	)
	defer for index in 0 ..< SHEET_FRAMES do os.remove(sheet_path(options.out, index))

	if jobs == 1 {
		render_frames(scene, plan, options.out) or_return
	} else {
		render_split(scene, plan, jobs, options.out) or_return
	}
	if !plan.no_sheet && !contact_sheet(plan, sheet) {
		fmt.eprintln("video: no contact sheet")
		return false
	}
	return true
}

@(private)
rendered: bool

@(private)
render_frames :: proc(scene: Scene, plan: Plan, out: string) -> bool {
	// No Dock icon, and the focus stays where it is.
	_ = sdl.SetHint("SDL_MAC_BACKGROUND_APP", "1")
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("video: SDL_Init:", sdl.GetError())
		return false
	}
	defer sdl.Quit()

	renderer := new(dui.Renderer)
	defer free(renderer)
	if !dui.offscreen_init(renderer, plan.density) {
		fmt.eprintln("video: no GPU device")
		return false
	}
	defer dui.offscreen_destroy(renderer)

	ui := new(dui.UI)
	defer free(ui)
	dui.offscreen_ui(ui, renderer)
	defer dui.ui_destroy(ui)

	return encode(ui, renderer, scene, plan, out)
}

@(private)
part_plan :: proc(plan: Plan, jobs, index: int) -> Plan {
	frames := (plan.end - plan.first + plan.step - 1) / plan.step
	part := plan
	part.first = plan.first + frames * index / jobs * plan.step
	part.end = min(plan.first + frames * (index + 1) / jobs * plan.step, plan.end)
	return part
}

@(private)
part_path :: proc(out: string, index: int) -> string {
	return fmt.tprintf("%s.part%d.mp4", out, index)
}

@(private)
sheet_path :: proc(out: string, index: int) -> string {
	return fmt.tprintf("%s.sheet%d", out, index)
}

// This process draws the first part while the others draw theirs, then ffmpeg joins them without
// encoding again.
@(private)
render_split :: proc(scene: Scene, plan: Plan, jobs: int, out: string) -> bool {
	program, error := os.get_executable_path(context.temp_allocator)
	if error != nil {
		fmt.eprintln("video: can't find the program to start again:", error)
		return false
	}
	command := make([dynamic]string, context.temp_allocator)
	append(&command, program)
	append(&command, ..os.args[1:])

	env := make([dynamic]string, context.temp_allocator)
	inherited, _ := os.environ(context.temp_allocator)
	for entry in inherited {
		if strings.has_prefix(entry, "VIDEO_JOBS=") || strings.has_prefix(entry, "VIDEO_PART=") do continue

		append(&env, entry)
	}
	append(&env, fmt.tprintf("VIDEO_JOBS=%d", jobs), "")

	workers := make([dynamic]os.Process, context.temp_allocator)
	ok := true
	for index in 1 ..< jobs {
		env[len(env) - 1] = fmt.tprintf("VIDEO_PART=%d", index)
		worker, started := os.process_start(
			{command = command[:], env = env[:], stderr = os.stderr},
		)
		if started != nil {
			fmt.eprintln("video: can't start another process:", started)
			ok = false
			break
		}
		append(&workers, worker)
	}

	if ok do ok = render_frames(scene, part_plan(plan, jobs, 0), part_path(out, 0))
	for worker in workers {
		state, waited := os.process_wait(worker)
		if waited != nil || !state.success do ok = false
	}

	list := fmt.tprintf("%s.parts", out)
	defer {
		for index in 0 ..< jobs do os.remove(part_path(out, index))
		os.remove(list)
	}
	if !ok do return false

	// Names in the list are relative to it.
	lines := strings.builder_make(context.temp_allocator)
	for index in 0 ..< jobs {
		fmt.sbprintfln(&lines, "file %s", quote(slashpath.base(part_path(out, index))))
	}
	join := fmt.ctprintf(
		"ffmpeg -loglevel error -y -f concat -safe 0 -i %s -c copy -movflags +faststart %s",
		quote(list),
		quote(out),
	)
	if os.write_entire_file(list, strings.to_string(lines)) != nil || libc.system(join) != 0 {
		fmt.eprintln("video: can't join the parts into", out)
		return false
	}
	return true
}

// From the drawn frames, so the video is not decoded again.
@(private)
contact_sheet :: proc(plan: Plan, sheet: string) -> bool {
	command := fmt.ctprintf(
		"ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgba -s %dx%d -i - -vf 'format=rgb24,scale=480:-2,tile=4x3' -frames:v 1 %s",
		plan.pixels.x,
		plan.pixels.y,
		quote(sheet),
	)
	pipe := posix.popen(command, "w")
	if pipe == nil do return false

	for index in 0 ..< SHEET_FRAMES {
		pixels, error := os.read_entire_file(sheet_path(plan.sheet_base, index), context.allocator)
		defer delete(pixels)
		if error != nil do break

		libc.fwrite(raw_data(pixels), 1, uint(len(pixels)), (^libc.FILE)(pipe))
	}
	return posix.pclose(pipe) == 0
}

@(private)
read_environment :: proc(options: ^Options) -> bool {
	switch name := os.get_env("VIDEO_QUALITY", context.temp_allocator); name {
	case "":
	case "draft":
		options.quality = .Draft
	case "standard":
		options.quality = .Standard
	case "best":
		options.quality = .Best
	case:
		fmt.eprintfln("video: VIDEO_QUALITY is draft, standard or best, not %q", name)
		return false
	}

	if text := os.get_env("VIDEO_JOBS", context.temp_allocator); text != "" {
		jobs, parsed := strconv.parse_int(text)
		if !parsed || jobs < 1 {
			fmt.eprintfln("video: VIDEO_JOBS is a number of processes, not %q", text)
			return false
		}
		options.jobs = jobs
	}

	text := os.get_env("VIDEO_RANGE", context.temp_allocator)
	if text == "" || text == ":" do return true

	from, colon, to := strings.partition(text, ":")
	range: [2]f64
	ok := colon != ""
	if ok && from != "" do range[0], ok = strconv.parse_f64(from)
	if ok && to != "" do range[1], ok = strconv.parse_f64(to)
	if !ok {
		fmt.eprintfln("video: VIDEO_RANGE is from:to in seconds, not %q", text)
		return false
	}
	options.range = range
	return true
}

// Drawn frames go round between the render loop and the thread that feeds ffmpeg.
@(private)
Writer :: struct {
	pipe:        ^libc.FILE,
	frames:      [QUEUED_FRAMES][]u8,
	empty, full: chan.Chan(int), // indexes into frames
	failed:      bool,
}

@(private)
write_frames :: proc(data: rawptr) {
	writer := (^Writer)(data)
	for {
		slot := chan.recv(writer.full) or_break
		pixels := writer.frames[slot]
		if !sync.atomic_load(&writer.failed) {
			written := libc.fwrite(raw_data(pixels), 1, uint(len(pixels)), writer.pipe)
			if written != uint(len(pixels)) do sync.atomic_store(&writer.failed, true)
		}
		chan.send(writer.empty, slot)
	}
}

@(private)
encode :: proc(
	ui: ^dui.UI,
	renderer: ^dui.Renderer,
	scene: Scene,
	plan: Plan,
	out: string,
) -> bool {
	command := fmt.ctprintf(
		"ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgba -s %dx%d -framerate %d/%d -i - -vf 'pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' -c:v libx264 %s -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart %s",
		plan.pixels.x,
		plan.pixels.y,
		plan.fps,
		plan.step,
		plan.x264,
		quote(out),
	)
	// A failed ffmpeg must fail the write, not kill the program.
	posix.signal(.SIGPIPE, auto_cast posix.SIG_IGN)
	pipe := posix.popen(command, "w")
	if pipe == nil {
		fmt.eprintln("video: can't start ffmpeg")
		return false
	}

	writer := Writer {
		pipe = (^libc.FILE)(pipe),
	}
	writer.empty, _ = chan.create_buffered(chan.Chan(int), QUEUED_FRAMES, context.allocator)
	writer.full, _ = chan.create_buffered(chan.Chan(int), QUEUED_FRAMES, context.allocator)
	defer chan.destroy(writer.empty)
	defer chan.destroy(writer.full)
	for &frame, slot in writer.frames {
		frame = make([]u8, plan.pixels.x * plan.pixels.y * 4)
		chan.send(writer.empty, slot)
	}
	defer for frame in writer.frames do delete(frame)

	writing := thread.create_and_start_with_data(&writer, write_frames)

	ok := true
	for frame_idx := 0; frame_idx < plan.end; frame_idx += plan.step {
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
		t := f64(frame_idx) / f64(plan.fps)

		// Before the range only the UI runs, for what it keeps from frame to frame.
		if frame_idx < plan.first {
			build(ui, scene, plan.size, t)
			continue
		}

		slot := chan.recv(writer.empty) or_break
		if sync.atomic_load(&writer.failed) do break

		if !draw(ui, renderer, scene, plan, t, writer.frames[slot]) {
			fmt.eprintfln("video: frame %d could not be drawn", frame_idx)
			ok = false
			break
		}
		if !plan.no_sheet {
			written := (frame_idx - plan.sheet_from) / plan.step
			index := written / plan.sheet_every
			if written % plan.sheet_every == 0 && index < SHEET_FRAMES {
				path := sheet_path(plan.sheet_base, index)
				if os.write_entire_file(path, writer.frames[slot]) != nil {
					fmt.eprintln("video: can't write", path)
					ok = false
					break
				}
			}
		}
		chan.send(writer.full, slot)
	}

	chan.close(writer.full)
	thread.join(writing)
	thread.destroy(writing)

	if posix.pclose(pipe) != 0 || writer.failed || !ok {
		fmt.eprintln("video: ffmpeg did not finish", out)
		return false
	}
	return true
}

@(private)
build :: proc(ui: ^dui.UI, scene: Scene, size: [2]int, t: f64) -> (out: ^dui.Output) {
	for _ in 0 ..< dui.MAX_UNCULL_RERUNS {
		dui.frame_begin(ui, {f32(size.x), f32(size.y)}, t)
		scene(ui, t)
		out = dui.frame_end(ui)
		if !out.rerun do break
	}
	return
}

// Draws the frame at t into pixels, once the images and glyphs it needs are there.
@(private)
draw :: proc(
	ui: ^dui.UI,
	renderer: ^dui.Renderer,
	scene: Scene,
	plan: Plan,
	t: f64,
	pixels: []u8,
) -> bool {
	started := time.tick_now()
	for time.tick_since(started) < FRAME_TIMEOUT {
		out := build(ui, scene, plan.size, t)
		target := dui.offscreen_render(
			renderer,
			out.commands,
			plan.pixels.x,
			plan.pixels.y,
			out.clear_color,
		)
		if !dui.offscreen_waiting(renderer) {
			_, _, _, ok := dui.texture_read(renderer, target, pixels)
			return ok
		}
		dui.offscreen_submit(renderer)
		time.sleep(time.Millisecond)
	}
	return false
}

@(private)
quote :: proc(text: string) -> string {
	escaped, _ := strings.replace_all(text, "'", `'\''`, context.temp_allocator)
	return strings.concatenate({"'", escaped, "'"}, context.temp_allocator)
}
