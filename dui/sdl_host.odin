#+build !js
#+private
package dui

import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import sdl "libs/sdl3"

when ODIN_OS != .Darwin {
	#panic("dui: the native host supports macOS only for now")
}

Sdl_Host :: struct {
	stats:         Stats,
	window:        ^sdl.Window,
	win:           Window,
	gpu_device:    ^sdl.GPUDevice,
	gpu:           Renderer,
	ui:            Context,
	out:           ^Output,
	use_fake:      bool,
	quit:          bool,
	start:         u64,
	painted:       bool,
	more_frames:   bool,
	script:        Script,
	frames:        int,
	paints:        int,
	paint_at:      f64,
	app:           App_Proc,
	data:          rawptr,
	trace:         Trace,
	saved_path:    string,
	normal_frame:  [4]i32,
	fullscreen_at: f64,
	handed_off:    bool,
	config:        Config,
	// No display is attached (a closed lid, a headless Mac); the app keeps running but draws nothing.
	headless:      bool,
	// Scripts simulate the last display going away.
	detached:      bool,
	// Windows opened with open_window; each runs the app with its own Context. main points
	// back from them to the first window's host.
	windows:       [dynamic]^Sdl_Host,
	main:          ^Sdl_Host,
	want_windows:  int,
}

DEFAULT_WINDOW_SIZE :: [2]i32{1100, 760}
SDL_MAX_RERUNS :: 5
NS_PER_SECOND :: 1e9
NS_PER_MS :: 1e6

now :: proc(host: ^Sdl_Host) -> f64 {
	return f64(sdl.GetTicksNS() - host.start) / NS_PER_SECOND
}

@(private)
clip_get :: proc(user: rawptr, allocator: mem.Allocator) -> string {
	host := (^Sdl_Host)(user)
	if host.use_fake do return script_clip_read(true, allocator)

	return board_text(clip_board(host), allocator)
}

@(private)
clip_set :: proc(user: rawptr, text: string) {
	host := (^Sdl_Host)(user)
	if host.use_fake && script_clip.fail do return

	board_write(clip_board(host), text, "")
}

@(private)
shape_tramp :: proc(user: rawptr, font: Font, size: f32, text: string, rtl: bool, out: ^Shaped) {
	host := (^Sdl_Host)(user)
	gpu_shape(&host.gpu, font, size, text, rtl, out)
}

@(private)
image_tramp :: proc(user: rawptr, src: string) -> Image_Info {
	host := (^Sdl_Host)(user)
	return gpu_image_info(&host.gpu, src)
}

@(private)
text_service_tramp :: proc(user: rawptr, service: Text_Service, name, text: string, rect: Rect) {
	host := (^Sdl_Host)(user)
	system_text_service(host.window, service, name, text, rect)
}

@(private)
services_tramp :: proc(user: rawptr, selected: string, allocator: mem.Allocator) -> []string {
	host := (^Sdl_Host)(user)
	return system_services(host.window, selected, allocator)
}

@(private)
wake_tramp :: proc(user: rawptr) {
	host := (^Sdl_Host)(user)
	wake_frame(host)
}

host_open :: proc(host: ^Sdl_Host, config: Config) -> bool {
	_ = sdl.SetHint(sdl.HINT_MAC_SCROLL_MOMENTUM, "1")
	_ = sdl.SetHint(sdl.HINT_MOUSE_FOCUS_CLICKTHROUGH, "1")
	system_app_name(string(config.title))
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("SDL_Init:", sdl.GetError())
		return false
	}

	host.start = sdl.GetTicksNS()
	script_load(&host.script)
	host.use_fake = host.script.active
	os_drag.scripted = host.script.active
	// Scripted runs without their own state folder may run side by side.
	has_state_folder := os.get_env("DUI_STATE", context.temp_allocator) != ""
	side_by_side := host.script.active && !has_state_folder
	single := !config.multiple_instances && !side_by_side
	if single && !instance_claim() {
		host.handed_off = true
		script_free(&host.script)
		sdl.Quit()
		return false
	}

	flags: sdl.WindowFlags = {.RESIZABLE, .HIGH_PIXEL_DENSITY}
	show := len(os.get_env("DUI_SHOW", context.temp_allocator)) > 0
	if host.script.active && !show && !script_app_shows_window(&host.script) {
		flags += {.HIDDEN}
	}

	size := config.size
	if size == {} {
		size = DEFAULT_WINDOW_SIZE
	}
	if host.script.size != {} {
		size = host.script.size
	}
	size = saved_open(host, config, size)

	host.window = sdl.CreateWindow(config.title, size.x, size.y, flags)
	if host.window == nil {
		fmt.eprintln("SDL_CreateWindow:", sdl.GetError())
		return false
	}
	saved_place(host)
	density := sdl.GetWindowPixelDensity(host.window)
	if !open_gpu(host, density) do return false

	host.config = config
	fonts := host_gpu_setup(host)

	dui_host := Host {
		user               = host,
		platform           = .Mac,
		shape              = shape_tramp,
		clipboard_get      = clip_get,
		clipboard_set      = clip_set,
		primary_get        = window_primary_get,
		primary_set        = window_primary_set,
		misspelled         = system_misspelled,
		spell_guesses      = system_spell_guesses,
		spell_accept       = system_spell_accept,
		clipboard_set_html = clip_set_html,
		clipboard_files    = clip_files,
		clipboard_count    = clip_count,
		file_panel         = file_panel_show,
		image              = image_tramp,
		wake               = wake_tramp,
		text_service       = text_service_tramp,
		services           = services_tramp,
		native_menus       = !host.script.active,
	}
	context_init(&host.ui, dui_host)
	if styles, ok := config.styles.?; ok {
		host.ui.styles = styles
	}
	host.ui.fonts = fonts
	host.ui.vibrancy = config.vibrancy && system_vibrancy(host.window)

	host.ui.title = strings.clone(string(config.title))
	host.win.title = strings.clone(host.ui.title)
	host.win.fixed_prefs = host.script.active
	host.win.quit_on_close = config.quit_on_close
	host.win.single_instance = single
	window_attach(&host.win, host.window, &host.ui)
	host.ui.density = host.gpu.density
	trace_open(host)
	return true
}

// Hands the renderer what it needs from the config and loads the fonts, in the same order
// each time so the font handles stay valid after the GPU device is recreated.
@(private)
host_gpu_setup :: proc(host: ^Sdl_Host) -> Font_Set {
	host.gpu.image_source = host.config.image_source
	host.gpu.draw_host = host.config.draw_host
	host.gpu.images.decoder.wake = wake_tramp
	host.gpu.images.decoder.wake_user = host

	regular := first_font(default_fonts[:])
	if host.config.font != nil {
		regular = host.config.font
	}

	bold := regular
	if host.config.font_bold != nil {
		bold = host.config.font_bold
	}

	mono := first_font(default_mono_fonts[:])
	if host.config.font_mono != nil {
		mono = host.config.font_mono
	}

	medium := regular
	if host.config.font_medium != nil {
		medium = host.config.font_medium
	}

	italic := regular
	if host.config.font_italic != nil {
		italic = host.config.font_italic
	}

	medium_weight: u16 = MEDIUM_WEIGHT
	if host.config.font_medium != nil {
		medium_weight = AS_DESIGNED
	}

	bold_weight: u16 = BOLD_WEIGHT
	if host.config.font_bold != nil {
		bold_weight = AS_DESIGNED
	}

	regular_font := add_font(&host.gpu, regular, REGULAR_WEIGHT)
	medium_font := add_font(&host.gpu, medium, medium_weight)
	bold_font := add_font(&host.gpu, bold, bold_weight)
	mono_font := add_font(&host.gpu, mono, REGULAR_WEIGHT)
	italic_font := add_font(&host.gpu, italic, REGULAR_WEIGHT, host.config.font_italic == nil)

	bold_italic_font: Font
	if host.config.font_bold_italic != nil {
		bold_italic_font = add_font(&host.gpu, host.config.font_bold_italic, AS_DESIGNED)
	} else {
		bold_italic_font = add_font(&host.gpu, bold, bold_weight, true)
	}

	fallbacks := host.config.fallbacks
	if fallbacks == nil {
		fallbacks = default_fallbacks[:]
	}
	for fallback in fallbacks {
		add_fallback(&host.gpu, fallback)
	}
	if host.config.fallbacks == nil && os.exists(string(DEFAULT_EMOJI_FONT)) {
		add_fallback(&host.gpu, DEFAULT_EMOJI_FONT)
	}

	return {
		regular = regular_font,
		medium = medium_font,
		bold = bold_font,
		mono = mono_font,
		italic = italic_font,
		bold_italic = bold_italic_font,
	}
}

// After the GPU device is lost (a GPU switch, eGPU removal, a driver reset) this recreates the
// device and every resource on it. The UI state lives in the Context, so it carries over.
@(private)
gpu_recover :: proc(host: ^Sdl_Host) -> bool {
	density := host.gpu.density
	scale := host.gpu.scale
	device := host.gpu_device
	renderer_destroy(&host.gpu)
	host.gpu = {}
	if device != nil {
		sdl.ReleaseWindowFromGPUDevice(device, host.window)
		sdl.DestroyGPUDevice(device)
	}
	host.gpu_device = nil
	host.gpu.scale = scale
	if !open_gpu(host, density) do return false

	_ = host_gpu_setup(host)
	clear(&host.ui.shapes)
	host.ui.dirty = true
	host.painted = false
	return true
}

MEDIUM_WEIGHT :: 500

default_fonts := [?]cstring{"/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"}
default_mono_fonts := [?]cstring{"/System/Library/Fonts/SFNSMono.ttf", "/System/Library/Fonts/Menlo.ttc"}
default_fallbacks := [?]cstring {
	"/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc",
	"/System/Library/Fonts/GeezaPro.ttc",
	"/System/Library/Fonts/SFHebrew.ttf",
	"/System/Library/Fonts/Apple Symbols.ttf",
}
DEFAULT_EMOJI_FONT :: cstring("/System/Library/Fonts/Apple Color Emoji.ttc")

@(private)
open_gpu :: proc(host: ^Sdl_Host, density: f32) -> bool {
	host.gpu_device = sdl.CreateGPUDevice(SHADER_FORMAT, false, nil)
	if host.gpu_device == nil {
		fmt.eprintln("SDL_CreateGPUDevice:", sdl.GetError())
		return false
	}
	if !sdl.ClaimWindowForGPUDevice(host.gpu_device, host.window) {
		fmt.eprintln("SDL_ClaimWindowForGPUDevice:", sdl.GetError())
		return false
	}

	_ = sdl.SetGPUSwapchainParameters(host.gpu_device, host.window, .SDR, .VSYNC)
	swapchain_format := sdl.GetGPUSwapchainTextureFormat(host.gpu_device, host.window)
	return renderer_init(&host.gpu, host.gpu_device, host.window, swapchain_format, density)
}

@(private)
first_font :: proc(paths: []cstring) -> cstring {
	for path in paths {
		if os.exists(string(path)) do return path
	}
	return paths[0]
}

host_close :: proc(host: ^Sdl_Host) {
	for extra in host.windows {
		extra_close(extra)
	}
	delete(host.windows)
	trace_close(host)
	saved_close(host)
	window_close_gpu(host)
	script_free(&host.script)
	sdl.Quit()
}

@(private)
window_close_gpu :: proc(host: ^Sdl_Host) {
	window_detach(&host.win)
	clip_promise_resolve()
	context_destroy(&host.ui)
	renderer_destroy(&host.gpu)
	if host.gpu_device != nil {
		sdl.ReleaseWindowFromGPUDevice(host.gpu_device, host.window)
		sdl.DestroyGPUDevice(host.gpu_device)
	}
	sdl.DestroyWindow(host.window)
}

@(private)
extra_close :: proc(extra: ^Sdl_Host) {
	window_close_gpu(extra)
	free(extra)
}

// Opens a window like the first: same app, config and size, with its own Context and GPU device,
// cascaded down and right from the key window as AppKit places new document windows.
@(private)
extra_open :: proc(host: ^Sdl_Host) -> ^Sdl_Host {
	from := key_host(host)
	w, h: i32
	_ = sdl.GetWindowSize(from.window, &w, &h)
	flags: sdl.WindowFlags = {.RESIZABLE, .HIGH_PIXEL_DENSITY}
	if .HIDDEN in sdl.GetWindowFlags(host.window) {
		flags += {.HIDDEN}
	}

	extra := new(Sdl_Host)
	extra^ = {
		main     = host,
		app      = host.app,
		data     = host.data,
		config   = host.config,
		start    = host.start,
		use_fake = host.use_fake,
	}
	extra.window = sdl.CreateWindow(host.config.title, w, h, flags)
	if extra.window == nil {
		fmt.eprintln("SDL_CreateWindow:", sdl.GetError())
		free(extra)
		return nil
	}
	window_cascade(extra.window, from.window)
	extra.gpu.scale = host.gpu.scale
	if !open_gpu(extra, sdl.GetWindowPixelDensity(extra.window)) {
		sdl.DestroyWindow(extra.window)
		free(extra)
		return nil
	}
	fonts := host_gpu_setup(extra)
	dui_host := host.ui.host
	dui_host.user = extra
	context_init(&extra.ui, dui_host)
	extra.ui.styles = host.ui.styles
	extra.ui.fonts = fonts
	extra.ui.title = strings.clone(host.ui.title)
	extra.win = {
		title          = strings.clone(host.ui.title),
		fixed_prefs    = host.win.fixed_prefs,
		quit_on_close  = host.win.quit_on_close,
		scale          = host.win.scale,
		wake_event     = host.win.wake_event,
		settings_event = host.win.settings_event,
		extra          = true,
	}
	window_attach(&extra.win, extra.window, &extra.ui)
	extra.ui.density = extra.gpu.density
	append(&host.windows, extra)
	return extra
}

// The window that has focus, else the newest one.
@(private)
key_host :: proc(host: ^Sdl_Host) -> ^Sdl_Host {
	if host.ui.window_focused do return host

	for extra in host.windows {
		if extra.ui.window_focused do return extra
	}
	if len(host.windows) > 0 {
		return host.windows[len(host.windows) - 1]
	}
	return host
}

// Events for one window go to its host. Input with no window goes to the key one, and app-wide
// changes reach every window.
@(private)
dispatch :: proc(host: ^Sdl_Host, event: ^sdl.Event) {
	if len(host.windows) == 0 {
		handle(host, event)
		return
	}
	id: sdl.WindowID
	input := true
	#partial switch event.type {
	case .WINDOW_FIRST ..= .WINDOW_LAST:
		id = event.window.windowID
	case .KEY_DOWN, .KEY_UP:
		id = event.key.windowID
	case .TEXT_INPUT:
		id = event.text.windowID
	case .TEXT_EDITING:
		id = event.edit.windowID
	case .MOUSE_MOTION:
		id = event.motion.windowID
	case .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP:
		id = event.button.windowID
	case .MOUSE_WHEEL:
		id = event.wheel.windowID
	case .DROP_BEGIN, .DROP_POSITION, .DROP_TEXT, .DROP_COMPLETE:
		id = event.drop.windowID
	case .SYSTEM_THEME_CHANGED, .DISPLAY_FIRST ..= .DISPLAY_LAST:
		handle(host, event)
		for extra in host.windows {
			handle(extra, event)
		}
		return
	case:
		input = false
	}
	if u32(event.type) == host.win.settings_event {
		handle(host, event)
		for extra in host.windows {
			handle(extra, event)
		}
		return
	}
	target := host
	if id != 0 {
		for extra in host.windows {
			if sdl.GetWindowID(extra.window) == id {
				target = extra
			}
		}
	} else if input {
		target = key_host(host)
	}
	handle(target, event)
}

// Runs a frame in every extra window, opens the ones asked for and closes the closed ones.
@(private)
extra_frames :: proc(host: ^Sdl_Host) {
	for host.want_windows > 0 {
		host.want_windows -= 1
		if extra := extra_open(host); extra != nil {
			frame(extra)
			if !host.script.active {
				_ = sdl.ShowWindow(extra.window)
				_ = sdl.RaiseWindow(extra.window)
			}
		}
	}
	for extra_idx := len(host.windows) - 1; extra_idx >= 0; extra_idx -= 1 {
		extra := host.windows[extra_idx]
		if extra.win.closed {
			ordered_remove(&host.windows, extra_idx)
			extra_close(extra)
			continue
		}
		frame(extra)
	}
}

// How long the loop may sleep before some window needs a frame; -1 waits for an event.
@(private)
extra_timeout :: proc(host: ^Sdl_Host, timeout: i32) -> i32 {
	timeout := timeout
	for extra in host.windows {
		if extra.out == nil || extra.out.rerun || extra.more_frames || extra.want_windows > 0 {
			return 0
		}
		if extra.out.wake_at > 0 {
			wake_in := extra.out.wake_at - now(extra)
			wake_ms := max(i32(wake_in * 1000) + 1, 0)
			if timeout < 0 {
				timeout = wake_ms
			} else {
				timeout = min(timeout, wake_ms)
			}
		}
	}
	if host.want_windows > 0 do return 0

	return timeout
}

handle :: proc(host: ^Sdl_Host, event: ^sdl.Event) {
	changes := window_event(&host.win, event)
	if .Quit in changes {
		host.quit = true
	}
	if .Density in changes {
		set_density(&host.gpu, host.ui.density)
		host.ui.density = host.gpu.density
	}
	if .Repaint in changes {
		host.painted = false
	}
	if .Display in changes {
		displays_changed(host)
	}
}

@(private)
displays_changed :: proc(host: ^Sdl_Host) {
	count: i32
	if !host.detached {
		displays := sdl.GetDisplays(&count)
		sdl.free(displays)
	}
	was_headless := host.headless
	host.headless = count == 0
	if host.headless do return

	refresh_rate(&host.gpu)
	if was_headless {
		window_reattach(&host.win)
		host.painted = false
	}
}

@(private)
run_app :: proc(host: ^Sdl_Host) {
	zone(.App)
	count(.Builds)
	host.app(&host.ui, host.data)
}

@(private)
sdl_present :: proc(host: ^Sdl_Host) {
	zone(.Present)
	present(&host.gpu)
}

frame :: proc(host: ^Sdl_Host) {
	if renderer_frame_begin(&host.gpu) {
		host.painted = false
	}

	window_width, window_height: i32
	_ = sdl.GetWindowSize(host.window, &window_width, &window_height)
	window_size := Vec2{f32(window_width), f32(window_height)}

	build_ns, end_ns: u64
	for _ in 0 ..< SDL_MAX_RERUNS {
		frame_begin(&host.ui, window_size, now(host))

		build_start := sdl.GetTicksNS()
		run_app(host)
		build_end := sdl.GetTicksNS()
		host.out = frame_end(&host.ui)
		end_ns += sdl.GetTicksNS() - build_end
		build_ns += build_end - build_start

		host.frames += 1
		host.stats.builds += 1
		window_collect(&host.win, host.out)
		script_access_frame(host)

		if !host.out.rerun do break
	}

	out := host.out
	host.stats.build_ms = f64(build_ns) / NS_PER_MS
	host.stats.end_ms = f64(end_ns) / NS_PER_MS
	host.stats.nodes = len(host.ui.nodes)
	host.stats.commands = len(out.commands)

	if (out.changed || !host.painted) && !host.headless {
		render_start := sdl.GetTicksNS()
		render(&host.gpu, out.commands, out.clear_color)
		render_end := sdl.GetTicksNS()

		if host.script.pending_shot != "" && !host.gpu.held {
			if screenshot(&host.gpu, host.script.pending_shot) {
				fmt.println("shot", host.script.pending_shot)
			} else {
				fmt.println("FAIL shot", host.script.pending_shot, sdl.GetError())
				host.script.fails += 1
			}
			delete(host.script.pending_shot)
			host.script.pending_shot = ""
		}

		sdl_present(host)
		host.stats.render_ms = f64(render_end - render_start) / NS_PER_MS
		host.stats.present_ms = f64(sdl.GetTicksNS() - render_end) / NS_PER_MS
		host.stats.paints += 1
		host.painted = true
		host.paints += 1
		host.paint_at = now(host)
	}

	host.more_frames = renderer_frame_end(&host.gpu)
	if host.more_frames {
		host.painted = false
	}

	if window_flush(&host.win) {
		host.more_frames = true
	}
	if host.main == nil {
		saved_frame(host)
	}

	if host.gpu.lost {
		if !gpu_recover(host) {
			fmt.eprintln("dui: could not recreate the GPU device:", sdl.GetError())
			host.quit = true
			return
		}
		host.more_frames = true
	}
}

wake_frame :: proc(host: ^Sdl_Host) {
	window_wake(&host.win)
}
