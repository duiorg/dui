package doui_sdl3

import doui "../../doui"
import dr "../sdl_renderer"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import sdl "vendor:sdl3"

App_Proc :: proc(ui: ^doui.Context, data: rawptr)

Config :: struct {
	title:       cstring,
	size:        [2]i32,
	font:        cstring,
	font_medium: cstring,
	font_bold:   cstring,
	font_mono:   cstring,
	font_italic: cstring,
	font_bold_italic: cstring,
	fallbacks:   []cstring,
	dark:        bool,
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
	stats:     Stats,
	window:    ^sdl.Window,
	renderer:  ^sdl.Renderer,
	rd:        dr.Renderer,
	ui:        doui.Context,
	out:       ^doui.Output,
	cursors:   [doui.Cursor]^sdl.Cursor,
	cursor:    doui.Cursor,
	clip:      [dynamic]u8,
	use_fake:  bool,
	ime_on:    bool,
	ime_rect:  doui.Rect,
	quit:      bool,
	start:     u64,
	painted:   bool,
	script:    Script,
	frames:    int,
	paints:    int,
	wake_user: u32,
	a11y:      rawptr,
	announce:  [dynamic]string,
	app:       App_Proc,
	data:      rawptr,
}

now :: proc(h: ^Host) -> f64 {
	return f64(sdl.GetTicksNS() - h.start) / 1e9
}

@(private)
clip_get :: proc(user: rawptr, allocator: mem.Allocator) -> string {
	h := (^Host)(user)
	if h.use_fake do return strings.clone(string(h.clip[:]), allocator)
	p := sdl.GetClipboardText()
	if p == nil do return ""
	defer sdl.free(p)
	return strings.clone(string(cstring(p)), allocator)
}

@(private)
clip_set :: proc(user: rawptr, text: string) {
	h := (^Host)(user)
	if h.use_fake {
		clear(&h.clip)
		append(&h.clip, text)
		return
	}
	c := strings.clone_to_cstring(text, context.temp_allocator)
	_ = sdl.SetClipboardText(c)
}

@(private)
shape_tramp :: proc(user: rawptr, font: doui.Font, size: f32, text: string, out: ^doui.Shaped) {
	h := (^Host)(user)
	dr.shape(&h.rd, font, size, text, out)
}

open :: proc(h: ^Host, cfg: Config) -> bool {
	_ = sdl.SetHint(sdl.HINT_MAC_SCROLL_MOMENTUM, "1")
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("SDL_Init:", sdl.GetError())
		return false
	}
	h.start = sdl.GetTicksNS()
	script_load(&h.script)
	h.use_fake = h.script.active
	flags: sdl.WindowFlags = {.RESIZABLE, .HIGH_PIXEL_DENSITY}
	show := len(os.get_env("DOUI_SHOW", context.temp_allocator)) > 0
	if h.script.active && !show do flags += {.HIDDEN}
	size := cfg.size
	if size == {} do size = {1100, 760}
	if h.script.size != {} do size = h.script.size
	h.window = sdl.CreateWindow(cfg.title, size.x, size.y, flags)
	if h.window == nil {
		fmt.eprintln("SDL_CreateWindow:", sdl.GetError())
		return false
	}
	if !h.script.active do _ = sdl.RaiseWindow(h.window)
	h.renderer = sdl.CreateRenderer(h.window, nil)
	if h.renderer == nil {
		fmt.eprintln("SDL_CreateRenderer:", sdl.GetError())
		return false
	}
	_ = sdl.SetRenderVSync(h.renderer, 1)
	if !dr.init(&h.rd, h.renderer, sdl.GetWindowPixelDensity(h.window)) {
		fmt.eprintln("TTF init:", sdl.GetError())
		return false
	}
	regular := cfg.font != nil ? cfg.font : "/System/Library/Fonts/SFNS.ttf"
	bold := cfg.font_bold != nil ? cfg.font_bold : regular
	mono := cfg.font_mono != nil ? cfg.font_mono : "/System/Library/Fonts/SFNSMono.ttf"
	f0 := dr.add_font(&h.rd, regular)
	f1 := dr.add_font(&h.rd, cfg.font_medium != nil ? cfg.font_medium : regular)
	f2 := dr.add_font(&h.rd, bold, cfg.font_bold == nil)
	f3 := dr.add_font(&h.rd, mono)
	f4 := dr.add_font(&h.rd, cfg.font_italic != nil ? cfg.font_italic : regular, false, cfg.font_italic == nil)
	f5 := cfg.font_bold_italic != nil ? dr.add_font(&h.rd, cfg.font_bold_italic) : dr.add_font(&h.rd, bold, cfg.font_bold == nil, true)
	fallbacks := cfg.fallbacks
	if fallbacks == nil do fallbacks = default_fallbacks[:]
	for f in fallbacks do dr.add_fallback(&h.rd, f)
	doui.init(&h.ui, {user = h, platform = host_platform(), shape = shape_tramp, clipboard_get = clip_get, clipboard_set = clip_set, native_menus = ODIN_OS == .Darwin && !h.script.active})
	if cfg.dark do doui.set_theme(&h.ui, doui.theme_dark())
	h.ui.theme.font = f0
	h.ui.theme.font_medium = f1
	h.ui.theme.font_bold = f2
	h.ui.theme.font_mono = f3
	h.ui.theme.font_italic = f4
	h.ui.theme.font_bold_italic = f5
	for c in doui.Cursor do h.cursors[c] = sdl.CreateSystemCursor(sdl_cursor(c))
	h.wake_user = sdl.RegisterEvents(1)
	_ = sdl.StartTextInput(h.window)
	h.ime_on = true
	a11y_attach(h)
	return true
}

default_fallbacks := [?]cstring{"/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc", "/System/Library/Fonts/Apple Symbols.ttf"}

close :: proc(h: ^Host) {
	a11y_detach(h)
	doui.destroy(&h.ui)
	dr.destroy(&h.rd)
	for c in h.cursors do if c != nil do sdl.DestroyCursor(c)
	delete(h.clip)
	delete(h.announce)
	script_free(&h.script)
	sdl.DestroyRenderer(h.renderer)
	sdl.DestroyWindow(h.window)
	sdl.Quit()
}

@(private)
sdl_cursor :: proc(c: doui.Cursor) -> sdl.SystemCursor {
	switch c {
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

mods_of :: proc(m: sdl.Keymod) -> doui.Mods {
	r: doui.Mods
	if m & {.LSHIFT, .RSHIFT} != {} do r += {.Shift}
	if m & {.LCTRL, .RCTRL} != {} do r += {.Ctrl}
	if m & {.LALT, .RALT} != {} do r += {.Alt}
	if m & {.LGUI, .RGUI} != {} do r += {.Cmd}
	return r
}

key_of :: proc(k: sdl.Keycode) -> doui.Key {
	switch k {
	case 'a' ..= 'z':
		return doui.Key(int(doui.Key.A) + int(k - 'a'))
	case '0' ..= '9':
		return doui.Key(int(doui.Key.N0) + int(k - '0'))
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
char_to_byte :: proc(s: string, chars: int) -> int {
	n := 0
	for _, i in s {
		if n == chars do return i
		n += 1
	}
	return len(s)
}

handle :: proc(h: ^Host, ev: ^sdl.Event) {
	ui := &h.ui
	#partial switch ev.type {
	case .QUIT, .WINDOW_CLOSE_REQUESTED:
		h.quit = true
	case .MOUSE_MOTION:
		doui.input_pointer_move(ui, {ev.motion.x, ev.motion.y})
	case .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP:
		b: doui.Mouse_Button
		switch ev.button.button {
		case sdl.BUTTON_LEFT:
			b = .Left
		case sdl.BUTTON_RIGHT:
			b = .Right
		case sdl.BUTTON_MIDDLE:
			b = .Middle
		case:
			return
		}
		doui.input_mods(ui, mods_of(sdl.GetModState()))
		doui.input_pointer_button(ui, b, ev.type == .MOUSE_BUTTON_DOWN, {ev.button.x, ev.button.y})
	case .MOUSE_WHEEL:
		dx, dy := ev.wheel.x, ev.wheel.y
		if ev.wheel.direction == .FLIPPED {
			dx = -dx
			dy = -dy
		}
		doui.input_wheel(ui, {dx * 24, dy * 24}, {ev.wheel.mouse_x, ev.wheel.mouse_y})
	case .WINDOW_MOUSE_LEAVE:
		doui.input_pointer_leave(ui)
	case .WINDOW_FOCUS_GAINED:
		doui.input_window_focus(ui, true)
		a11y_window_focus(h, true)
	case .WINDOW_FOCUS_LOST:
		doui.input_window_focus(ui, false)
		a11y_window_focus(h, false)
	case .WINDOW_PIXEL_SIZE_CHANGED, .WINDOW_DISPLAY_SCALE_CHANGED:
		dr.set_density(&h.rd, sdl.GetWindowPixelDensity(h.window))
		clear(&ui.shapes)
		h.painted = false
		a11y_update(h)
	case .WINDOW_RESIZED, .WINDOW_EXPOSED:
		h.painted = false
	case .KEY_DOWN, .KEY_UP:
		k := key_of(ev.key.key)
		m := mods_of(ev.key.mod)
		doui.input_mods(ui, m)
		if k == .None do return
		doui.input_key(ui, k, m, ev.type == .KEY_DOWN, ev.key.repeat)
	case .TEXT_INPUT:
		doui.input_text(ui, string(ev.text.text))
	case .TEXT_EDITING:
		s := string(ev.edit.text)
		cur := len(s)
		if ev.edit.start >= 0 do cur = char_to_byte(s, int(ev.edit.start))
		doui.input_compose(ui, s, cur)
	}
}

frame :: proc(h: ^Host) {
	w, hh: i32
	_ = sdl.GetWindowSize(h.window, &w, &hh)
	a11y_dirty := false
	clear(&h.announce)
	build_ns, end_ns: u64
	for _ in 0 ..< 5 {
		doui.begin(&h.ui, {f32(w), f32(hh)}, now(h))
		t0 := sdl.GetTicksNS()
		h.app(&h.ui, h.data)
		t1 := sdl.GetTicksNS()
		h.out = doui.end(&h.ui)
		end_ns += sdl.GetTicksNS() - t1
		build_ns += t1 - t0
		h.frames += 1
		h.stats.builds += 1
		a11y_dirty ||= h.out.a11y_changed
		for m in h.out.announce do append(&h.announce, strings.clone(m, context.temp_allocator))
		if !h.out.rerun do break
	}
	out := h.out
	h.stats.build_ms = f64(build_ns) / 1e6
	h.stats.end_ms = f64(end_ns) / 1e6
	h.stats.nodes = len(h.ui.nodes)
	h.stats.commands = len(out.commands)
	if out.changed || !h.painted {
		t2 := sdl.GetTicksNS()
		dr.render(&h.rd, out.commands, out.clear_color)
		t3 := sdl.GetTicksNS()
		if h.script.pending_shot != "" {
			if dr.screenshot(&h.rd, h.script.pending_shot) {
				fmt.println("shot", h.script.pending_shot)
			} else {
				fmt.println("FAIL shot", h.script.pending_shot, sdl.GetError())
				h.script.fails += 1
			}
			delete(h.script.pending_shot)
			h.script.pending_shot = ""
		}
		_ = sdl.RenderPresent(h.renderer)
		h.stats.render_ms = f64(t3 - t2) / 1e6
		h.stats.present_ms = f64(sdl.GetTicksNS() - t3) / 1e6
		h.stats.paints += 1
		h.painted = true
		h.paints += 1
	}
	if out.cursor != h.cursor {
		h.cursor = out.cursor
		_ = sdl.SetCursor(h.cursors[out.cursor])
	}
	if out.ime.active {
		r := out.ime.rect
		if r != h.ime_rect {
			h.ime_rect = r
			rr := sdl.Rect{i32(r.x), i32(r.y), i32(max(r.w, 1)), i32(r.h)}
			_ = sdl.SetTextInputArea(h.window, &rr, 0)
		}
	}
	if a11y_dirty || len(h.announce) > 0 do a11y_update(h)
	if out.menu != nil {
		pick := menu_popup(h, out.menu)
		doui.input_menu_result(&h.ui, pick)
		if h.ui.pointer.down[.Right] do doui.input_pointer_button(&h.ui, .Right, false, h.ui.pointer.pos)
		frame(h)
	}
}

stats :: proc(ui: ^doui.Context) -> Stats {
	return (^Host)(ui.host.user).stats
}

wake_frame :: proc(h: ^Host) {
	ev: sdl.Event
	ev.type = sdl.EventType(h.wake_user)
	_ = sdl.PushEvent(&ev)
}

run :: proc(cfg: Config, app: App_Proc, data: rawptr = nil) -> int {
	h := new(Host)
	defer free(h)
	h.app = app
	h.data = data
	if !open(h, cfg) do return 1
	defer close(h)
	frame(h)
	ev: sdl.Event
	for !h.quit {
		timeout: i32 = -1
		if h.out.rerun do timeout = 0
		if h.out.wake_at > 0 {
			ms := i32((h.out.wake_at - now(h)) * 1000) + 1
			timeout = timeout < 0 ? max(ms, 0) : min(timeout, max(ms, 0))
		}
		if h.script.active {
			st := script_timeout(h)
			timeout = timeout < 0 ? st : min(timeout, st)
		}
		got := sdl.WaitEventTimeout(&ev, timeout)
		if got {
			handle(h, &ev)
			for sdl.PollEvent(&ev) do handle(h, &ev)
		}
		if h.quit do break
		frame(h)
		if h.script.active do script_step(h)
		free_all(context.temp_allocator)
	}
	return h.script.fails > 0 ? 1 : 0
}
