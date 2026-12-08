#+build darwin, linux
// VIDEO_PREVIEW=1 plays the video in a window instead of rendering it: frames are drawn as you
// watch. When the program is built again, it starts itself anew at the same moment.
package video

import dui "../dui"
import sdl "../dui/libs/sdl3"
import "base:runtime"
import "core:c"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "core:sys/posix"
import "core:time"

// After a jump the UI is built from this long before, so what it animates on its own has settled.
@(private)
SETTLE_SECONDS :: 2
// The controls under the picture, for a 1920 wide video.
@(private)
BAR_HEIGHT :: 96
@(private)
TRACK_LEFT :: 420
@(private)
TRACK_RIGHT :: 40

@(private)
Player :: struct {
	frame:       int, // the one to show, at the video's fps
	built:       int, // the last one the UI saw
	first, end:  int,
	loop:        bool,
	playing:     bool,
	dirty:       bool,
	since:       time.Tick, // playback counts from this frame at this time
	since_frame: int,
}

@(private)
play :: proc(scene: Scene, plan: Plan, out: string, loop: bool) -> bool {
	program, _ := os.get_executable_path(context.allocator)
	built_at, _ := os.modification_time_by_path(program)
	state_path := fmt.aprintf("%s.player", out)

	// A reload must not take the keyboard from what you are typing in.
	reloaded := os.get_env("VIDEO_RELOADED", context.temp_allocator) != ""
	if reloaded {
		_ = sdl.SetHint(sdl.HINT_WINDOW_ACTIVATE_WHEN_SHOWN, "0")
	}
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("video: SDL_Init:", sdl.GetError())
		return false
	}
	defer sdl.Quit()

	size := [2]f32{f32(plan.size.x), f32(plan.size.y)}
	unit := size.x / 1920
	whole := [2]f32{size.x, size.y + BAR_HEIGHT * unit}

	bounds: sdl.Rect
	fit: f32 = 1
	if sdl.GetDisplayUsableBounds(sdl.GetPrimaryDisplay(), &bounds) {
		fit = min(f32(bounds.w) * 0.85 / whole.x, f32(bounds.h) * 0.85 / whole.y, 1)
	}
	window := sdl.CreateWindow(
		fmt.ctprintf("preview: %s", out),
		c.int(whole.x * fit),
		c.int(whole.y * fit),
		{.HIGH_PIXEL_DENSITY},
	)
	if window == nil {
		fmt.eprintln("video: no window:", sdl.GetError())
		return false
	}
	defer sdl.DestroyWindow(window)

	window_size, window_pixels: [2]c.int
	sdl.GetWindowSize(window, &window_size.x, &window_size.y)
	sdl.GetWindowSizeInPixels(window, &window_pixels.x, &window_pixels.y)
	density := f32(window_pixels.x) / size.x

	renderer := new(dui.Renderer)
	defer free(renderer)
	if !dui.offscreen_init(renderer, density) {
		fmt.eprintln("video: no GPU device")
		return false
	}
	defer dui.offscreen_destroy(renderer)
	if !dui.offscreen_show(renderer, window) {
		fmt.eprintln("video: can't draw in the window:", sdl.GetError())
		return false
	}

	ui, bar := new(dui.UI), new(dui.UI)
	defer free(ui)
	defer free(bar)
	dui.offscreen_ui(ui, renderer)
	dui.offscreen_ui(bar, renderer)
	defer dui.ui_destroy(ui)
	defer dui.ui_destroy(bar)

	player := Player {
		first   = plan.first,
		end     = plan.end,
		loop    = loop,
		frame   = plan.first,
		built   = -1,
		playing = true,
		dirty   = true,
	}
	restore(&player, window, state_path)
	defer save(player, window, state_path)
	seek(&player, player.frame)

	checked := time.tick_now()
	behind := true
	for {
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
		if !player.playing && !player.dirty do _ = sdl.WaitEventTimeout(nil, 100)

		event: sdl.Event
		for sdl.PollEvent(&event) {
			#partial switch event.type {
			case .QUIT, .WINDOW_CLOSE_REQUESTED:
				return true
			case .WINDOW_EXPOSED:
				player.dirty = true
			case .KEY_DOWN:
				if event.key.key == sdl.K_ESCAPE || event.key.key == sdl.K_Q do return true

				key_down(&player, event.key, plan.fps)
			case .MOUSE_BUTTON_DOWN:
				if event.button.button != sdl.BUTTON_LEFT do continue

				at := [2]f32{event.button.x, event.button.y} * (size.x / f32(window_size.x))
				if at.y < size.y {
					toggle(&player)
				} else {
					scrub(&player, at.x, size.x, unit)
				}
			case .MOUSE_MOTION:
				at := [2]f32{event.motion.x, event.motion.y} * (size.x / f32(window_size.x))
				if .LEFT in event.motion.state && at.y >= size.y do scrub(&player, at.x, size.x, unit)
			}
		}

		if player.playing {
			frame :=
				player.since_frame +
				int(time.duration_seconds(time.tick_since(player.since)) * f64(plan.fps))
			if frame >= player.end {
				if player.loop {
					seek(&player, player.first)
					frame = player.frame
				} else {
					player.playing = false
					frame = player.end - 1
				}
				player.dirty = true
			}
			if frame != player.frame {
				player.frame = frame
				player.dirty = true
			}
		}

		if player.dirty {
			player.dirty = false
			show(&player, renderer, ui, bar, scene, plan, window_pixels)
			// Only after a frame and the first events, or recent macOS leaves it behind the
			// terminal.
			if behind {
				behind = false
				sdl.PumpEvents()
				if reloaded {
					show_above(window)
				} else {
					_ = sdl.RaiseWindow(window)
				}
			}
		} else if player.playing {
			time.sleep(time.Millisecond)
		}

		if time.tick_since(checked) < 300 * time.Millisecond do continue

		checked = time.tick_now()
		if !rebuilt(program, built_at) do continue

		save(player, window, state_path)
		_ = os.set_env("VIDEO_RELOADED", "1")
		args := make([]cstring, len(os.args) + 1, context.temp_allocator)
		for arg, arg_idx in os.args do args[arg_idx] = strings.clone_to_cstring(arg, context.temp_allocator)
		posix.execv(strings.clone_to_cstring(program, context.temp_allocator), raw_data(args))
		fmt.eprintln("video: can't start the new build")
		return false
	}
}

// True once a new build has finished writing the program.
@(private)
rebuilt :: proc(program: string, built_at: time.Time) -> bool {
	now, error := os.modification_time_by_path(program)
	if error != nil || now == built_at do return false

	return time.since(now) > 500 * time.Millisecond
}

@(private)
seek :: proc(player: ^Player, frame: int) {
	player.frame = clamp(frame, 0, player.end - 1)
	player.since = time.tick_now()
	player.since_frame = player.frame
	player.dirty = true
}

@(private)
toggle :: proc(player: ^Player) {
	player.playing = !player.playing
	at_end := player.frame >= player.end - 1
	seek(player, player.first if player.playing && at_end else player.frame)
}

@(private)
key_down :: proc(player: ^Player, key: sdl.KeyboardEvent, fps: int) {
	jump := fps * (5 if key.mod & sdl.KMOD_SHIFT != {} else 1)
	switch key.key {
	case sdl.K_SPACE, sdl.K_K:
		toggle(player)
	case sdl.K_LEFT:
		seek(player, player.frame - jump)
	case sdl.K_RIGHT:
		seek(player, player.frame + jump)
	case sdl.K_COMMA:
		player.playing = false
		seek(player, player.frame - 1)
	case sdl.K_PERIOD:
		player.playing = false
		seek(player, player.frame + 1)
	case sdl.K_HOME, sdl.K_0:
		seek(player, player.first)
	}
}

@(private)
scrub :: proc(player: ^Player, x, width, unit: f32) {
	left, right := TRACK_LEFT * unit, width - TRACK_RIGHT * unit
	along := clamp((x - left) / (right - left), 0, 1)
	seek(player, int(along * f32(player.end - 1)))
}

@(private)
show :: proc(
	player: ^Player,
	renderer: ^dui.Renderer,
	ui, bar: ^dui.UI,
	scene: Scene,
	plan: Plan,
	pixels: [2]c.int,
) {
	settle := SETTLE_SECONDS * plan.fps
	if player.frame < player.built || player.frame - player.built > settle {
		fonts := ui.fonts
		dui.ui_destroy(ui)
		ui^ = {}
		dui.offscreen_ui(ui, renderer)
		ui.fonts = fonts
		player.built = max(player.frame - settle, 0) - 1
	}
	for frame in player.built + 1 ..< player.frame {
		build(ui, scene, plan.size, f64(frame) / f64(plan.fps))
	}
	player.built = player.frame
	out := build(ui, scene, plan.size, f64(player.frame) / f64(plan.fps))
	controls := draw_bar(bar, player^, plan)

	commands := make([dynamic]dui.Command, context.temp_allocator)
	append(&commands, ..out.commands)
	append(&commands, ..controls.commands)
	target := dui.offscreen_render(
		renderer,
		commands[:],
		int(pixels.x),
		int(pixels.y),
		out.clear_color,
	)
	// Images or glyphs still on their way: draw it again.
	if dui.offscreen_waiting(renderer) do player.dirty = true
	dui.offscreen_present(renderer, target)
}

@(private)
draw_bar :: proc(ui: ^dui.UI, player: Player, plan: Plan) -> ^dui.Output {
	size := [2]f32{f32(plan.size.x), f32(plan.size.y)}
	unit := size.x / 1920
	height := BAR_HEIGHT * unit
	left, right := TRACK_LEFT * unit, size.x - TRACK_RIGHT * unit
	along := f32(player.frame) / f32(max(player.end - 1, 1))

	clock :: proc(frame, fps: int) -> string {
		tenths := frame * 10 / fps
		return fmt.tprintf("%d:%02d.%d", tenths / 600, tenths / 10 % 60, tenths % 10)
	}
	at :: proc(x, y, w, h: f32, fill: dui.Color, key: u64) -> dui.Box {
		return {
			position = .Absolute,
			offset = {x, y},
			width = dui.fixed(w),
			height = dui.fixed(h),
			radius = h / 2,
			fill = fill,
			key = key,
		}
	}

	dui.frame_begin(ui, {size.x, size.y + height}, 0)
	if dui.box(ui, {width = dui.grow(), height = dui.grow()}) {
		strip := at(0, size.y, size.x, height, {18, 19, 24, 255}, 1)
		strip.radius = 0
		if dui.box(ui, strip) {}

		label := at(32 * unit, size.y + 24 * unit, 340 * unit, 48 * unit, {}, 2)
		if dui.box(ui, label) {
			dui.text(
				ui,
				fmt.tprintf(
					"%s %s / %s",
					"> " if player.playing else "||",
					clock(player.frame, plan.fps),
					clock(player.end, plan.fps),
				),
				{size = 32 * unit, mono = true, color = {230, 232, 240, 255}},
			)
		}

		y := size.y + height / 2 - 5 * unit
		if dui.box(ui, at(left, y, right - left, 10 * unit, {70, 73, 86, 255}, 3)) {}
		if dui.box(
			ui,
			at(left, y, max((right - left) * along, 1), 10 * unit, {120, 150, 255, 255}, 4),
		) {}
		knob := 26 * unit
		if dui.box(
			ui,
			at(
				left + (right - left) * along - knob / 2,
				y + 5 * unit - knob / 2,
				knob,
				knob,
				{255, 255, 255, 255},
				5,
			),
		) {}
	}
	return dui.frame_end(ui)
}

// Where you were, for the next start: the frame, whether it played, and the window's place.
@(private)
save :: proc(player: Player, window: ^sdl.Window, path: string) {
	position: [2]c.int
	sdl.GetWindowPosition(window, &position.x, &position.y)
	text := fmt.tprintf("%d %d %d %d", player.frame, int(player.playing), position.x, position.y)
	_ = os.write_entire_file(path, text)
}

@(private)
restore :: proc(player: ^Player, window: ^sdl.Window, path: string) {
	data, error := os.read_entire_file(path, context.temp_allocator)
	if error != nil do return

	words := strings.fields(string(data), context.temp_allocator)
	if len(words) != 4 do return

	numbers: [4]int
	for word, word_idx in words {
		numbers[word_idx] = strconv.parse_int(word) or_else 0
	}
	player.frame = clamp(numbers[0], 0, player.end - 1)
	player.playing = numbers[1] != 0
	sdl.SetWindowPosition(window, c.int(numbers[2]), c.int(numbers[3]))
}
