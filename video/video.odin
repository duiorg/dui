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
import "core:path/slashpath"
import "core:strings"
import "core:sys/posix"
import "core:time"

Options :: struct {
	// In pixels, which are the scene's points; 1920x1080 by default.
	size:    [2]int,
	// 60 by default.
	fps:     int,
	seconds: f64,
	// The MP4 to write. A contact sheet of 12 frames goes beside it as name-sheet.png.
	out:     string,
}

// Builds the frame at t seconds, as an app builds its UI. Frames come in order from 0.
Scene :: proc(ui: ^dui.UI, t: f64)

SHEET_FRAMES :: 12
FRAME_TIMEOUT :: 10 * time.Second

// Call on the main thread. False when it failed, with the reason on stderr.
render :: proc(options: Options, scene: Scene) -> bool {
	size := options.size if options.size != {} else {1920, 1080}
	fps := options.fps if options.fps > 0 else 60
	frames := int(math.round(options.seconds * f64(fps)))
	if frames <= 0 || options.out == "" {
		fmt.eprintln("video: Options needs seconds and out")
		return false
	}

	// No Dock icon, and the focus stays where it is.
	_ = sdl.SetHint("SDL_MAC_BACKGROUND_APP", "1")
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("video: SDL_Init:", sdl.GetError())
		return false
	}
	defer sdl.Quit()

	renderer := new(dui.Renderer)
	defer free(renderer)
	if !dui.offscreen_init(renderer) {
		fmt.eprintln("video: no GPU device")
		return false
	}
	defer dui.offscreen_destroy(renderer)

	ui := new(dui.UI)
	defer free(ui)
	dui.offscreen_ui(ui, renderer)
	defer dui.ui_destroy(ui)

	if !encode(ui, renderer, scene, size, fps, frames, options.out) do return false

	sheet := fmt.tprintf(
		"%s-sheet.png",
		strings.trim_suffix(options.out, slashpath.ext(options.out)),
	)
	sheet_command := fmt.ctprintf(
		`ffmpeg -loglevel error -y -i %s -vf "select=not(mod(n\,%d)),scale=480:-2,tile=4x3" -frames:v 1 -fps_mode vfr %s`,
		quote(options.out),
		max(frames / SHEET_FRAMES, 1),
		quote(sheet),
	)
	if libc.system(sheet_command) != 0 {
		fmt.eprintln("video: no contact sheet")
		return false
	}

	return true
}

@(private)
encode :: proc(
	ui: ^dui.UI,
	renderer: ^dui.Renderer,
	scene: Scene,
	size: [2]int,
	fps, frames: int,
	out: string,
) -> bool {
	command := fmt.ctprintf(
		"ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgba -s %dx%d -framerate %d -i - -vf 'pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' -c:v libx264 -preset medium -crf 18 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart %s",
		size.x,
		size.y,
		fps,
		quote(out),
	)
	// A failed ffmpeg must fail the write, not kill the program.
	posix.signal(.SIGPIPE, auto_cast posix.SIG_IGN)
	pipe := posix.popen(command, "w")
	if pipe == nil {
		fmt.eprintln("video: can't start ffmpeg")
		return false
	}

	ok := true
	for frame_idx in 0 ..< frames {
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

		pixels, drawn := draw(ui, renderer, scene, size, f64(frame_idx) / f64(fps))
		if !drawn {
			fmt.eprintfln("video: frame %d could not be drawn", frame_idx)
			ok = false
			break
		}
		if libc.fwrite(raw_data(pixels), 1, uint(len(pixels)), (^libc.FILE)(pipe)) !=
		   uint(len(pixels)) {
			ok = false
			break
		}
	}

	if posix.pclose(pipe) != 0 || !ok {
		fmt.eprintln("video: ffmpeg did not finish", out)
		return false
	}
	return true
}

// The frame's pixels, once the images and glyphs it needs are there.
@(private)
draw :: proc(
	ui: ^dui.UI,
	renderer: ^dui.Renderer,
	scene: Scene,
	size: [2]int,
	t: f64,
) -> (
	[]u8,
	bool,
) {
	started := time.tick_now()
	for time.tick_since(started) < FRAME_TIMEOUT {
		out: ^dui.Output
		for _ in 0 ..< dui.MAX_UNCULL_RERUNS {
			dui.frame_begin(ui, {f32(size.x), f32(size.y)}, t)
			scene(ui, t)
			out = dui.frame_end(ui)
			if !out.rerun do break
		}

		target := dui.offscreen_render(renderer, out.commands, size.x, size.y, out.clear_color)
		if !dui.offscreen_waiting(renderer) {
			pixels, _, _, ok := dui.texture_read(renderer, target)
			return pixels, ok
		}
		dui.offscreen_submit(renderer)
		time.sleep(time.Millisecond)
	}
	return nil, false
}

@(private)
quote :: proc(text: string) -> string {
	escaped, _ := strings.replace_all(text, "'", `'\''`, context.temp_allocator)
	return strings.concatenate({"'", escaped, "'"}, context.temp_allocator)
}
