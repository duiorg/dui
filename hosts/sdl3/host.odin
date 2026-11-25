package doui_sdl3

import doui "../../doui"
import gpu "../gpu"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import sdl "../../libs/sdl3"

when ODIN_OS != .Darwin {
	#panic("doui: the native host supports macOS only for now")
}

App_Proc :: proc(ui: ^doui.Context, data: rawptr)

Config :: struct {
	title:            cstring,
	size:             [2]i32,
	font:             cstring,
	font_medium:      cstring,
	font_bold:        cstring,
	font_mono:        cstring,
	font_italic:      cstring,
	font_bold_italic: cstring,
	fallbacks:        []cstring,
	dark:             bool,
	image_source:     proc(src: string, allocator: mem.Allocator) -> ([]u8, bool),
	draw_host:        gpu.Draw_Host,
}

Stats :: struct {
	build_ms:   f64,
	end_ms:     f64,
	render_ms:  f64,
	present_ms: f64,
	builds:     int,
	paints:     int,
	nodes:      int,
	commands:   int,
}

Host :: struct {
	stats:       Stats,
	window:      ^sdl.Window,
	gpu_device:  ^sdl.GPUDevice,
	gpu:         gpu.Renderer,
	ui:          doui.Context,
	out:         ^doui.Output,
	cursors:     [doui.Cursor]^sdl.Cursor,
	cursor:      doui.Cursor,
	clip:        [dynamic]u8,
	use_fake:    bool,
	ime_on:      bool,
	ime_rect:    doui.Rect,
	quit:        bool,
	start:       u64,
	painted:     bool,
	more_frames: bool,
	script:      Script,
	frames:      int,
	paints:      int,
	wake_user:   u32,
	a11y:        rawptr,
	announce:    [dynamic]string,
	app:         App_Proc,
	data:        rawptr,
	trace:       Trace,
}

DEFAULT_WINDOW_SIZE :: [2]i32{1100, 760}
WHEEL_STEP :: 24
MAX_RERUNS :: 5
NS_PER_SECOND :: 1e9
NS_PER_MS :: 1e6

now :: proc(host: ^Host) -> f64 {
	return f64(sdl.GetTicksNS() - host.start) / NS_PER_SECOND
}

@(private)
clip_get :: proc(user: rawptr, allocator: mem.Allocator) -> string {
	host := (^Host)(user)
	if host.use_fake {
		return strings.clone(string(host.clip[:]), allocator)
	}

	clipboard_text := sdl.GetClipboardText()
	if clipboard_text == nil {
		return ""
	}
	defer sdl.free(clipboard_text)

	return strings.clone(string(cstring(clipboard_text)), allocator)
}

@(private)
clip_set :: proc(user: rawptr, text: string) {
	host := (^Host)(user)
	if host.use_fake {
		clear(&host.clip)
		append(&host.clip, text)
		return
	}

	ctext := strings.clone_to_cstring(text, context.temp_allocator)
	_ = sdl.SetClipboardText(ctext)
}

@(private)
shape_tramp :: proc(user: rawptr, font: doui.Font, size: f32, text: string, rtl: bool, out: ^doui.Shaped) {
	host := (^Host)(user)
	gpu.shape(&host.gpu, font, size, text, rtl, out)
}

@(private)
image_tramp :: proc(user: rawptr, src: string) -> doui.Image_Info {
	host := (^Host)(user)
	return gpu.image_info(&host.gpu, src)
}

@(private)
wake_tramp :: proc(user: rawptr) {
	wake_frame((^Host)(user))
}

open :: proc(host: ^Host, config: Config) -> bool {
	_ = sdl.SetHint(sdl.HINT_MAC_SCROLL_MOMENTUM, "1")
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("SDL_Init:", sdl.GetError())
		return false
	}

	host.start = sdl.GetTicksNS()
	script_load(&host.script)
	host.use_fake = host.script.active

	flags: sdl.WindowFlags = {.RESIZABLE, .HIGH_PIXEL_DENSITY}
	show := len(os.get_env("DOUI_SHOW", context.temp_allocator)) > 0
	if host.script.active && !show {
		flags += {.HIDDEN}
	}

	size := config.size
	if size == {} {
		size = DEFAULT_WINDOW_SIZE
	}
	if host.script.size != {} {
		size = host.script.size
	}

	host.window = sdl.CreateWindow(config.title, size.x, size.y, flags)
	if host.window == nil {
		fmt.eprintln("SDL_CreateWindow:", sdl.GetError())
		return false
	}
	if !host.script.active {
		_ = sdl.RaiseWindow(host.window)
	}

	density := sdl.GetWindowPixelDensity(host.window)
	if !open_gpu(host, density) {
		return false
	}
	host.gpu.image_source = config.image_source
	host.gpu.draw_host = config.draw_host
	host.gpu.images.decoder.wake = wake_tramp
	host.gpu.images.decoder.wake_user = host

	regular := first_font(default_fonts[:])
	if config.font != nil {
		regular = config.font
	}

	bold := regular
	if config.font_bold != nil {
		bold = config.font_bold
	}

	mono := first_font(default_mono_fonts[:])
	if config.font_mono != nil {
		mono = config.font_mono
	}

	medium := regular
	if config.font_medium != nil {
		medium = config.font_medium
	}

	italic := regular
	if config.font_italic != nil {
		italic = config.font_italic
	}

	medium_weight: u16 = gpu.AS_DESIGNED if config.font_medium != nil else MEDIUM_WEIGHT
	bold_weight: u16 = gpu.AS_DESIGNED if config.font_bold != nil else BOLD_WEIGHT
	regular_font := gpu.add_font(&host.gpu, regular, REGULAR_WEIGHT)
	medium_font := gpu.add_font(&host.gpu, medium, medium_weight)
	bold_font := gpu.add_font(&host.gpu, bold, bold_weight)
	mono_font := gpu.add_font(&host.gpu, mono, REGULAR_WEIGHT)
	italic_font := gpu.add_font(&host.gpu, italic, REGULAR_WEIGHT, config.font_italic == nil)

	bold_italic_font: doui.Font
	if config.font_bold_italic != nil {
		bold_italic_font = gpu.add_font(&host.gpu, config.font_bold_italic, gpu.AS_DESIGNED)
	} else {
		bold_italic_font = gpu.add_font(&host.gpu, bold, bold_weight, true)
	}

	fallbacks := config.fallbacks
	if fallbacks == nil {
		fallbacks = default_fallbacks[:]
	}
	for fallback in fallbacks {
		gpu.add_fallback(&host.gpu, fallback)
	}
	if config.fallbacks == nil && os.exists(string(DEFAULT_EMOJI_FONT)) {
		gpu.add_fallback(&host.gpu, DEFAULT_EMOJI_FONT)
	}

	doui_host := doui.Host {
		user          = host,
		platform      = .Mac,
		shape         = shape_tramp,
		clipboard_get = clip_get,
		clipboard_set = clip_set,
		image         = image_tramp,
		wake          = wake_tramp,
		native_menus  = !host.script.active,
	}
	doui.init(&host.ui, doui_host)
	if config.dark {
		doui.set_theme(&host.ui, doui.theme_dark())
	}

	theme := &host.ui.theme
	theme.font = regular_font
	theme.font_medium = medium_font
	theme.font_bold = bold_font
	theme.font_mono = mono_font
	theme.font_italic = italic_font
	theme.font_bold_italic = bold_italic_font

	for cursor in doui.Cursor {
		host.cursors[cursor] = sdl.CreateSystemCursor(sdl_cursor(cursor))
	}

	host.wake_user = sdl.RegisterEvents(1)
	_ = sdl.StartTextInput(host.window)
	host.ime_on = true

	host.ui.reduce_motion = system_reduce_motion()
	a11y_attach(host)
	trace_open(host)
	return true
}

REGULAR_WEIGHT :: gpu.REGULAR_WEIGHT
MEDIUM_WEIGHT :: 500
BOLD_WEIGHT :: gpu.BOLD_WEIGHT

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
open_gpu :: proc(host: ^Host, density: f32) -> bool {
	host.gpu_device = sdl.CreateGPUDevice(gpu.SHADER_FORMAT, false, nil)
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
	return gpu.init(&host.gpu, host.gpu_device, host.window, swapchain_format, density)
}

@(private)
first_font :: proc(paths: []cstring) -> cstring {
	for path in paths {
		if os.exists(string(path)) {
			return path
		}
	}
	return paths[0]
}

close :: proc(host: ^Host) {
	trace_close(host)
	a11y_detach(host)
	doui.destroy(&host.ui)
	gpu.destroy(&host.gpu)

	for cursor in host.cursors {
		if cursor != nil {
			sdl.DestroyCursor(cursor)
		}
	}

	delete(host.clip)
	delete(host.announce)
	script_free(&host.script)

	if host.gpu_device != nil {
		sdl.ReleaseWindowFromGPUDevice(host.gpu_device, host.window)
		sdl.DestroyGPUDevice(host.gpu_device)
	}
	sdl.DestroyWindow(host.window)
	sdl.Quit()
}

@(private)
sdl_cursor :: proc(cursor: doui.Cursor) -> sdl.SystemCursor {
	switch cursor {
	case .Default:
		return .DEFAULT
	case .Pointer:
		return .POINTER
	case .Text:
		return .TEXT
	case .Grab:
		return .POINTER
	case .Grabbing, .Move:
		return .MOVE
	case .Resize_EW:
		return .EW_RESIZE
	case .Resize_NS:
		return .NS_RESIZE
	case .Not_Allowed:
		return .NOT_ALLOWED
	}
	return .DEFAULT
}

mods_of :: proc(keymod: sdl.Keymod) -> doui.Mods {
	mods: doui.Mods
	if keymod & {.LSHIFT, .RSHIFT} != {} {
		mods += {.Shift}
	}
	if keymod & {.LCTRL, .RCTRL} != {} {
		mods += {.Ctrl}
	}
	if keymod & {.LALT, .RALT} != {} {
		mods += {.Alt}
	}
	if keymod & {.LGUI, .RGUI} != {} {
		mods += {.Cmd}
	}
	return mods
}

key_of :: proc(keycode: sdl.Keycode) -> doui.Key {
	switch keycode {
	case 'a' ..= 'z':
		return doui.Key(int(doui.Key.A) + int(keycode - 'a'))
	case '0' ..= '9':
		return doui.Key(int(doui.Key.N0) + int(keycode - '0'))
	case sdl.K_RETURN, sdl.K_KP_ENTER:
		return .Enter
	case sdl.K_ESCAPE:
		return .Escape
	case sdl.K_TAB:
		return .Tab
	case sdl.K_BACKSPACE:
		return .Backspace
	case sdl.K_DELETE:
		return .Delete
	case sdl.K_SPACE:
		return .Space
	case sdl.K_LEFT:
		return .Left
	case sdl.K_RIGHT:
		return .Right
	case sdl.K_UP:
		return .Up
	case sdl.K_DOWN:
		return .Down
	case sdl.K_HOME:
		return .Home
	case sdl.K_END:
		return .End
	case sdl.K_PAGEUP:
		return .Page_Up
	case sdl.K_PAGEDOWN:
		return .Page_Down
	case sdl.K_F10:
		return .F10
	case sdl.K_COMMA:
		return .Comma
	case sdl.K_PERIOD:
		return .Period
	case sdl.K_SLASH:
		return .Slash
	case sdl.K_MINUS:
		return .Minus
	case sdl.K_EQUALS:
		return .Equals
	case sdl.K_APPLICATION, sdl.K_MENU:
		return .Menu
	case sdl.K_INSERT:
		return .Insert
	}
	return .None
}

@(private)
char_to_byte :: proc(text: string, chars: int) -> int {
	char_count := 0
	for _, byte_offset in text {
		if char_count == chars {
			return byte_offset
		}
		char_count += 1
	}
	return len(text)
}

handle :: proc(host: ^Host, event: ^sdl.Event) {
	ui := &host.ui
	#partial switch event.type {
	case .QUIT, .WINDOW_CLOSE_REQUESTED:
		host.quit = true

	case .MOUSE_MOTION:
		doui.input_pointer_move(ui, {event.motion.x, event.motion.y})

	case .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP:
		button: doui.Mouse_Button
		switch event.button.button {
		case sdl.BUTTON_LEFT:
			button = .Left
		case sdl.BUTTON_RIGHT:
			button = .Right
		case sdl.BUTTON_MIDDLE:
			button = .Middle
		case:
			return
		}

		ui.mods = mods_of(sdl.GetModState())
		is_down := event.type == .MOUSE_BUTTON_DOWN
		doui.input_pointer_button(ui, button, is_down, {event.button.x, event.button.y})

	case .MOUSE_WHEEL:
		delta_x := -event.wheel.x
		delta_y := event.wheel.y
		if event.wheel.direction == .FLIPPED {
			delta_x = -delta_x
			delta_y = -delta_y
		}

		delta := doui.Vec2{delta_x * WHEEL_STEP, delta_y * WHEEL_STEP}
		doui.input_wheel(ui, delta, {event.wheel.mouse_x, event.wheel.mouse_y})

	case .PINCH_UPDATE:
		ui.mods = mods_of(sdl.GetModState())
		doui.input_zoom(ui, event.pinch.scale, ui.pointer.pos)

	case .WINDOW_MOUSE_LEAVE:
		ui.pointer.inside = false
		ui.pointer.moved = true

	case .WINDOW_FOCUS_GAINED:
		ui.reduce_motion = system_reduce_motion()
		doui.input_window_focus(ui, true)
		a11y_window_focus(host, true)

	case .WINDOW_FOCUS_LOST:
		doui.input_window_focus(ui, false)
		a11y_window_focus(host, false)

	case .WINDOW_PIXEL_SIZE_CHANGED, .WINDOW_DISPLAY_SCALE_CHANGED:
		gpu.set_density(&host.gpu, sdl.GetWindowPixelDensity(host.window))
		clear(&ui.shapes)
		host.painted = false
		a11y_update(host)

	case .WINDOW_RESIZED, .WINDOW_EXPOSED:
		host.painted = false

	case .WINDOW_DISPLAY_CHANGED:
		gpu.refresh_rate(&host.gpu)

	case .KEY_DOWN, .KEY_UP:
		key := key_of(event.key.key)
		mods := mods_of(event.key.mod)
		ui.mods = mods
		if key == .None {
			return
		}
		doui.input_key(ui, key, mods, event.type == .KEY_DOWN, event.key.repeat)

	case .TEXT_INPUT:
		doui.input_text(ui, string(event.text.text))

	case .TEXT_EDITING:
		composition := string(event.edit.text)
		cursor := len(composition)
		if event.edit.start >= 0 {
			cursor = char_to_byte(composition, int(event.edit.start))
		}
		doui.input_compose(ui, composition, cursor)
	}
}

@(private)
run_app :: proc(host: ^Host) {
	doui.zone(.App)
	doui.count(.Builds)
	host.app(&host.ui, host.data)
}

@(private)
present :: proc(host: ^Host) {
	doui.zone(.Present)
	gpu.present(&host.gpu)
}

frame :: proc(host: ^Host) {
	if gpu.frame_begin(&host.gpu) {
		host.painted = false
	}

	window_width, window_height: i32
	_ = sdl.GetWindowSize(host.window, &window_width, &window_height)
	window_size := doui.Vec2{f32(window_width), f32(window_height)}

	a11y_dirty := false
	clear(&host.announce)

	build_ns, end_ns: u64
	for _ in 0 ..< MAX_RERUNS {
		doui.begin(&host.ui, window_size, now(host))

		build_start := sdl.GetTicksNS()
		run_app(host)
		build_end := sdl.GetTicksNS()
		host.out = doui.end(&host.ui)
		end_ns += sdl.GetTicksNS() - build_end
		build_ns += build_end - build_start

		host.frames += 1
		host.stats.builds += 1
		a11y_dirty ||= host.out.a11y_changed
		for message in host.out.announce {
			append(&host.announce, strings.clone(message, context.temp_allocator))
		}

		if !host.out.rerun {
			break
		}
	}

	out := host.out
	host.stats.build_ms = f64(build_ns) / NS_PER_MS
	host.stats.end_ms = f64(end_ns) / NS_PER_MS
	host.stats.nodes = len(host.ui.nodes)
	host.stats.commands = len(out.commands)

	if out.changed || !host.painted {
		render_start := sdl.GetTicksNS()
		gpu.render(&host.gpu, out.commands, out.clear_color)
		render_end := sdl.GetTicksNS()

		if host.script.pending_shot != "" && !host.gpu.held {
			if gpu.screenshot(&host.gpu, host.script.pending_shot) {
				fmt.println("shot", host.script.pending_shot)
			} else {
				fmt.println("FAIL shot", host.script.pending_shot, sdl.GetError())
				host.script.fails += 1
			}
			delete(host.script.pending_shot)
			host.script.pending_shot = ""
		}

		present(host)
		host.stats.render_ms = f64(render_end - render_start) / NS_PER_MS
		host.stats.present_ms = f64(sdl.GetTicksNS() - render_end) / NS_PER_MS
		host.stats.paints += 1
		host.painted = true
		host.paints += 1
	}

	host.more_frames = gpu.frame_end(&host.gpu)
	if host.more_frames {
		host.painted = false
	}

	if out.cursor != host.cursor {
		host.cursor = out.cursor
		_ = sdl.SetCursor(host.cursors[out.cursor])
	}

	if out.ime.active {
		ime_rect := out.ime.rect
		if ime_rect != host.ime_rect {
			host.ime_rect = ime_rect
			input_area := sdl.Rect{i32(ime_rect.x), i32(ime_rect.y), i32(max(ime_rect.w, 1)), i32(ime_rect.h)}
			_ = sdl.SetTextInputArea(host.window, &input_area, 0)
		}
	}

	if a11y_dirty || len(host.announce) > 0 {
		doui.zone(.A11y_Update)
		a11y_update(host)
	}

	if out.menu != nil {
		pick := menu_popup(host, out.menu)
		doui.input_menu_result(&host.ui, pick)
		if host.ui.pointer.down[.Right] {
			doui.input_pointer_button(&host.ui, .Right, false, host.ui.pointer.pos)
		}
		host.more_frames = true
	}
}

stats :: proc(ui: ^doui.Context) -> Stats {
	host := (^Host)(ui.host.user)
	return host.stats
}

wake_frame :: proc(host: ^Host) {
	event: sdl.Event
	event.type = sdl.EventType(host.wake_user)
	_ = sdl.PushEvent(&event)
}

run :: proc(config: Config, app: App_Proc, data: rawptr = nil) -> int {
	host := new(Host)
	defer free(host)

	host.app = app
	host.data = data
	if !open(host, config) {
		return 1
	}
	defer close(host)

	trace_work_start(host)
	frame(host)
	trace_work_end(host)

	event: sdl.Event
	for !host.quit {
		timeout: i32 = -1
		if host.out.rerun || host.more_frames {
			timeout = 0
		}

		if host.out.wake_at > 0 {
			wake_ms := i32((host.out.wake_at - now(host)) * 1000) + 1
			wake_timeout := max(wake_ms, 0)
			if timeout < 0 {
				timeout = wake_timeout
			} else {
				timeout = min(timeout, wake_timeout)
			}
		}

		if host.script.active {
			script_wait := script_timeout(host)
			if timeout < 0 {
				timeout = script_wait
			} else {
				timeout = min(timeout, script_wait)
			}
		}

		got_event := sdl.WaitEventTimeout(&event, timeout)
		trace_work_start(host)
		if got_event {
			handle(host, &event)
			for sdl.PollEvent(&event) {
				handle(host, &event)
			}
		}

		if host.quit {
			break
		}

		frame(host)
		trace_work_end(host)
		if host.script.active {
			script_step(host)
		}
		free_all(context.temp_allocator)
	}

	if host.script.fails > 0 {
		return 1
	}
	return 0
}
