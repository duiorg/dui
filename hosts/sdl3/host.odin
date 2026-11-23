package doui_sdl3

import doui "../../doui"
import gr "../gpu"
import dr "../sdl_renderer"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import sdl "vendor:sdl3"

App_Proc :: proc(ui: ^doui.Context, data: rawptr)

Renderer_Kind :: enum {
	SDL,
	GPU,
}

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
	draw_host:        proc(renderer: ^sdl.Renderer, rect: doui.Rect, density: f32, user: rawptr),
	draw_gpu:         gr.Draw_Host,
	renderer:         Renderer_Kind,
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
	stats:        Stats,
	window:       ^sdl.Window,
	sdl_renderer: ^sdl.Renderer,
	renderer:     dr.Renderer,
	backend:      Renderer_Kind,
	gpu_device:   ^sdl.GPUDevice,
	gpu:          gr.Renderer,
	ui:           doui.Context,
	out:          ^doui.Output,
	cursors:      [doui.Cursor]^sdl.Cursor,
	cursor:       doui.Cursor,
	clip:         [dynamic]u8,
	use_fake:     bool,
	ime_on:       bool,
	ime_rect:     doui.Rect,
	quit:         bool,
	start:        u64,
	painted:      bool,
	more_frames:  bool,
	script:       Script,
	frames:       int,
	paints:       int,
	wake_user:    u32,
	a11y:         rawptr,
	announce:     [dynamic]string,
	app:          App_Proc,
	data:         rawptr,
	trace:        Trace,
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
shape_tramp :: proc(user: rawptr, font: doui.Font, size: f32, text: string, out: ^doui.Shaped) {
	host := (^Host)(user)
	if host.backend == .GPU {
		gr.shape(&host.gpu, font, size, text, out)
		return
	}
	dr.shape(&host.renderer, font, size, text, out)
}

@(private)
image_tramp :: proc(user: rawptr, src: string) -> doui.Image_Info {
	host := (^Host)(user)
	if host.backend == .GPU {
		return gr.image_info(&host.gpu, src)
	}
	return dr.image_info(&host.renderer, src)
}

@(private)
wake_tramp :: proc(user: rawptr) {
	wake_frame((^Host)(user))
}

@(private)
read_image_file :: proc(src: string, allocator: mem.Allocator) -> ([]u8, bool) {
	data, err := os.read_entire_file(src, allocator)
	return data, err == nil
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

	host.backend = config.renderer
	switch os.get_env("DOUI_RENDERER", context.temp_allocator) {
	case "gpu":
		host.backend = .GPU
	case "sdl":
		host.backend = .SDL
	}

	image_source := config.image_source
	if image_source == nil {
		image_source = read_image_file
	}

	density := sdl.GetWindowPixelDensity(host.window)
	if host.backend == .GPU {
		if !open_gpu(host, density) {
			return false
		}
		host.gpu.image_source = config.image_source
		host.gpu.draw_host = config.draw_gpu
		gr.set_wake(&host.gpu, wake_tramp, host)
	} else {
		host.sdl_renderer = sdl.CreateRenderer(host.window, nil)
		if host.sdl_renderer == nil {
			fmt.eprintln("SDL_CreateRenderer:", sdl.GetError())
			return false
		}
		_ = sdl.SetRenderVSync(host.sdl_renderer, 1)

		if !dr.init(&host.renderer, host.sdl_renderer, density) {
			fmt.eprintln("TTF init:", sdl.GetError())
			return false
		}
		host.renderer.image_source = image_source
		host.renderer.draw_host = config.draw_host
	}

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
	} else if host.backend == .GPU {
		medium = weight_file(regular, MEDIUM_WEIGHT)
	}
	if config.font_bold == nil && host.backend == .GPU {
		bold = weight_file(regular, BOLD_WEIGHT)
	}

	italic := regular
	if config.font_italic != nil {
		italic = config.font_italic
	}

	synthetic_bold := config.font_bold == nil
	medium_weight: u16 = gr.AS_DESIGNED if config.font_medium != nil else MEDIUM_WEIGHT
	bold_weight: u16 = gr.AS_DESIGNED if config.font_bold != nil else BOLD_WEIGHT
	regular_font := add_font(host, regular, REGULAR_WEIGHT)
	medium_font := add_font(host, medium, medium_weight)
	bold_font := add_font(host, bold, bold_weight, synthetic_bold)
	mono_font := add_font(host, mono, REGULAR_WEIGHT)
	italic_font := add_font(host, italic, REGULAR_WEIGHT, false, config.font_italic == nil)

	bold_italic_font: doui.Font
	if config.font_bold_italic != nil {
		bold_italic_font = add_font(host, config.font_bold_italic, gr.AS_DESIGNED)
	} else {
		bold_italic_font = add_font(host, bold, bold_weight, synthetic_bold, true)
	}

	fallbacks := config.fallbacks
	if fallbacks == nil {
		fallbacks = default_fallbacks[:]
	}
	for fallback in fallbacks {
		if host.backend == .GPU {
			gr.add_fallback(&host.gpu, fallback)
		} else {
			dr.add_fallback(&host.renderer, fallback)
		}
	}
	if host.backend == .GPU && config.fallbacks == nil {
		for emoji in default_emoji_fonts {
			if os.exists(string(emoji)) {
				gr.add_fallback(&host.gpu, emoji)
				break
			}
		}
	}

	doui_host := doui.Host {
		user          = host,
		platform      = host_platform(),
		shape         = shape_tramp,
		clipboard_get = clip_get,
		clipboard_set = clip_set,
		image         = image_tramp,
		wake          = wake_tramp,
		native_menus  = ODIN_OS == .Darwin && !host.script.active,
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

REGULAR_WEIGHT :: gr.REGULAR_WEIGHT
MEDIUM_WEIGHT :: 500
BOLD_WEIGHT :: gr.BOLD_WEIGHT

@(private)
Weight_File :: struct {
	regular: cstring,
	weight:  u16,
	path:    cstring,
}

when ODIN_OS == .Darwin {
	default_fonts := [?]cstring{"/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"}
	default_mono_fonts := [?]cstring{"/System/Library/Fonts/SFNSMono.ttf", "/System/Library/Fonts/Menlo.ttc"}
	default_fallbacks := [?]cstring {
		"/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc",
		"/System/Library/Fonts/Apple Symbols.ttf",
	}
	default_emoji_fonts := [?]cstring{"/System/Library/Fonts/Apple Color Emoji.ttc"}
	weight_files: []Weight_File
} else when ODIN_OS == .Windows {
	default_fonts := [?]cstring{"C:\\Windows\\Fonts\\segoeui.ttf", "C:\\Windows\\Fonts\\arial.ttf"}
	default_mono_fonts := [?]cstring{"C:\\Windows\\Fonts\\consola.ttf", "C:\\Windows\\Fonts\\cour.ttf"}
	default_fallbacks := [?]cstring{"C:\\Windows\\Fonts\\YuGothM.ttc", "C:\\Windows\\Fonts\\seguisym.ttf"}
	default_emoji_fonts := [?]cstring{"C:\\Windows\\Fonts\\seguiemj.ttf"}
	weight_files := []Weight_File {
		{"C:\\Windows\\Fonts\\segoeui.ttf", 600, "C:\\Windows\\Fonts\\seguisb.ttf"},
		{"C:\\Windows\\Fonts\\segoeui.ttf", 700, "C:\\Windows\\Fonts\\segoeuib.ttf"},
		{"C:\\Windows\\Fonts\\arial.ttf", 700, "C:\\Windows\\Fonts\\arialbd.ttf"},
	}
} else {
	default_fonts := [?]cstring {
		"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
		"/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf",
		"/usr/share/fonts/TTF/DejaVuSans.ttf",
		"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
		"/usr/share/fonts/noto/NotoSans-Regular.ttf",
	}
	default_mono_fonts := [?]cstring {
		"/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
		"/usr/share/fonts/dejavu-sans-mono-fonts/DejaVuSansMono.ttf",
		"/usr/share/fonts/TTF/DejaVuSansMono.ttf",
		"/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf",
		"/usr/share/fonts/noto/NotoSansMono-Regular.ttf",
	}
	default_fallbacks := [?]cstring {
		"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
		"/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
		"/usr/share/fonts/google-noto-cjk/NotoSansCJK-Regular.ttc",
	}
	default_emoji_fonts := [?]cstring {
		"/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf",
		"/usr/share/fonts/noto/NotoColorEmoji.ttf",
		"/usr/share/fonts/google-noto-emoji/NotoColorEmoji.ttf",
		"/usr/share/fonts/google-noto-color-emoji-fonts/NotoColorEmoji.ttf",
		"/usr/share/fonts/noto-emoji/NotoColorEmoji.ttf",
	}
	weight_files := []Weight_File {
		{
			"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
			700,
			"/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
		},
		{
			"/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf",
			700,
			"/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf",
		},
		{"/usr/share/fonts/TTF/DejaVuSans.ttf", 700, "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"},
		{
			"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
			500,
			"/usr/share/fonts/truetype/noto/NotoSans-Medium.ttf",
		},
		{
			"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
			600,
			"/usr/share/fonts/truetype/noto/NotoSans-SemiBold.ttf",
		},
		{
			"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
			700,
			"/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
		},
		{"/usr/share/fonts/noto/NotoSans-Regular.ttf", 500, "/usr/share/fonts/noto/NotoSans-Medium.ttf"},
		{"/usr/share/fonts/noto/NotoSans-Regular.ttf", 600, "/usr/share/fonts/noto/NotoSans-SemiBold.ttf"},
		{"/usr/share/fonts/noto/NotoSans-Regular.ttf", 700, "/usr/share/fonts/noto/NotoSans-Bold.ttf"},
	}
}

@(private)
weight_file :: proc(regular: cstring, weight: u16) -> cstring {
	best := regular
	best_weight: u16 = REGULAR_WEIGHT
	for candidate in weight_files {
		heavier := candidate.weight > best_weight && candidate.weight <= weight
		if heavier && candidate.regular == regular && os.exists(string(candidate.path)) {
			best = candidate.path
			best_weight = candidate.weight
		}
	}
	return best
}

@(private)
open_gpu :: proc(host: ^Host, density: f32) -> bool {
	host.gpu_device = sdl.CreateGPUDevice(gr.SHADER_FORMAT, false, nil)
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
	return gr.init(&host.gpu, host.gpu_device, host.window, swapchain_format, density)
}

@(private)
add_font :: proc(host: ^Host, path: cstring, weight: u16, bold := false, italic := false) -> doui.Font {
	if host.backend == .GPU {
		return gr.add_font(&host.gpu, path, weight, italic)
	}
	return dr.add_font(&host.renderer, path, bold, italic)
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
	if host.backend == .GPU {
		gr.destroy(&host.gpu)
	} else {
		dr.destroy(&host.renderer)
	}

	for cursor in host.cursors {
		if cursor != nil {
			sdl.DestroyCursor(cursor)
		}
	}

	delete(host.clip)
	delete(host.announce)
	script_free(&host.script)

	if host.sdl_renderer != nil {
		sdl.DestroyRenderer(host.sdl_renderer)
	}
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

host_platform :: proc() -> doui.Platform {
	#partial switch ODIN_OS {
	case .Darwin:
		return .Mac
	case .Windows:
		return .Windows
	}
	return .Linux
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

		doui.input_mods(ui, mods_of(sdl.GetModState()))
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
		doui.input_mods(ui, mods_of(sdl.GetModState()))
		doui.input_zoom(ui, event.pinch.scale, ui.pointer.pos)

	case .WINDOW_MOUSE_LEAVE:
		doui.input_pointer_leave(ui)

	case .WINDOW_FOCUS_GAINED:
		ui.reduce_motion = system_reduce_motion()
		doui.input_window_focus(ui, true)
		a11y_window_focus(host, true)

	case .WINDOW_FOCUS_LOST:
		doui.input_window_focus(ui, false)
		a11y_window_focus(host, false)

	case .WINDOW_PIXEL_SIZE_CHANGED, .WINDOW_DISPLAY_SCALE_CHANGED:
		if host.backend == .GPU {
			gr.set_density(&host.gpu, sdl.GetWindowPixelDensity(host.window))
		} else {
			dr.set_density(&host.renderer, sdl.GetWindowPixelDensity(host.window))
		}
		clear(&ui.shapes)
		host.painted = false
		a11y_update(host)

	case .WINDOW_RESIZED, .WINDOW_EXPOSED:
		host.painted = false

	case .WINDOW_DISPLAY_CHANGED:
		if host.backend == .GPU {
			gr.refresh_rate(&host.gpu)
		}

	case .KEY_DOWN, .KEY_UP:
		key := key_of(event.key.key)
		mods := mods_of(event.key.mod)
		doui.input_mods(ui, mods)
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
	if host.backend == .GPU {
		gr.present(&host.gpu)
		return
	}
	_ = sdl.RenderPresent(host.sdl_renderer)
}

frame :: proc(host: ^Host) {
	if host.backend == .GPU && gr.frame_begin(&host.gpu) {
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
		if host.backend == .GPU {
			gr.render(&host.gpu, out.commands, out.clear_color)
		} else {
			dr.render(&host.renderer, out.commands, out.clear_color)
		}
		render_end := sdl.GetTicksNS()

		held := host.backend == .GPU && host.gpu.held
		if host.script.pending_shot != "" && !held {
			shot_ok: bool
			if host.backend == .GPU {
				shot_ok = gr.screenshot(&host.gpu, host.script.pending_shot)
			} else {
				shot_ok = dr.screenshot(&host.renderer, host.script.pending_shot)
			}
			if shot_ok {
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

	if host.backend == .GPU {
		host.more_frames = gr.frame_end(&host.gpu)
		if host.more_frames {
			host.painted = false
		}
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
		frame(host)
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
