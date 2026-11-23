package doui_web

import doui "../../doui"
import "base:runtime"
import "core:mem"
import "core:strings"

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
	ctx:      runtime.Context,
	ui:       doui.Context,
	out:      ^doui.Output,
	app:      App_Proc,
	data:     rawptr,
	stats:    Stats,
	size:     doui.Vec2,
	time:     f64,
	painted:  bool,
	cursor:   doui.Cursor,
	ime_rect: doui.Rect,
	ime_on:   bool,
	clip:     [dynamic]u8,
	metrics:  [3]f32,
}

MAX_RERUNS :: 5
INPUT_CAP :: 64 << 10

@(private)
host: ^Host

@(private)
input_buffer: [INPUT_CAP]u8

foreign import web "doui_web"

@(default_calling_convention = "contextless")
foreign web {
	web_add_font :: proc(index: i32, url: rawptr, url_len: int, family: rawptr, family_len: int, weight: i32, italic: bool) ---
	web_set_title :: proc(title: rawptr, title_len: int) ---
	web_platform :: proc() -> i32 ---
	web_now :: proc() -> f64 ---
	web_shape :: proc(font: i32, size: f32, text: rawptr, text_len: int, rtl: bool, clusters: rawptr, metrics: rawptr) -> i32 ---
	web_clipboard_set :: proc(text: rawptr, text_len: int) ---
	web_clipboard_get :: proc(buffer: rawptr, cap: int) -> int ---
	web_begin :: proc(r, g, b: u8) ---
	web_rect :: proc(x, y, w, h, radius: f32, fill, border: u32, border_width: f32) ---
	web_shadow :: proc(x, y, w, h, radius, blur: f32, color: u32) ---
	web_line :: proc(ax, ay, bx, by, width: f32, color: u32) ---
	web_text :: proc(font: i32, size, x, y: f32, color: u32, text: rawptr, text_len: int, rtl: bool) ---
	web_clip :: proc(x, y, w, h: f32) ---
	web_group_begin :: proc(opacity: f32) ---
	web_group_end :: proc() ---
	web_end :: proc() ---
	web_cursor :: proc(cursor: i32) ---
	web_ime :: proc(active: bool, x, y, w, h: f32) ---
	web_image_info :: proc(src: rawptr, src_len: int, out: rawptr) ---
	web_image :: proc(src: rawptr, src_len: int, x, y, w, h, u, v, uw, vh, radius, opacity: f32) ---
	web_svg :: proc(markup: rawptr, markup_len: int, x, y, w, h: f32, color: u32, opacity: f32) ---
	web_wake :: proc() ---
}

@(private)
rgba :: proc(color: doui.Color) -> u32 {
	return u32(color.r) << 24 | u32(color.g) << 16 | u32(color.b) << 8 | u32(color.a)
}

@(private)
shape :: proc(user: rawptr, font: doui.Font, size: f32, text: string, rtl: bool, out: ^doui.Shaped) {
	h := (^Host)(user)
	resize(&out.clusters, len(text) + 1)
	count := web_shape(i32(font), size, raw_data(text), len(text), rtl, raw_data(out.clusters), &h.metrics)
	resize(&out.clusters, int(count))
	if rtl {
		for &cluster in out.clusters {
			cluster.x = h.metrics[0] - cluster.x - cluster.w
		}
	}
	out.width = h.metrics[0]
	out.ascent = h.metrics[1]
	out.descent = h.metrics[2]
}

@(private)
image_info :: proc(user: rawptr, src: string) -> doui.Image_Info {
	h := (^Host)(user)
	web_image_info(raw_data(src), len(src), &h.metrics)
	return {state = doui.Image_State(h.metrics[0]), size = {h.metrics[1], h.metrics[2]}}
}

@(private)
wake :: proc(user: rawptr) {
	web_wake()
}

@(private)
clip_get :: proc(user: rawptr, allocator: mem.Allocator) -> string {
	n := web_clipboard_get(&input_buffer, INPUT_CAP)
	return strings.clone(string(input_buffer[:n]), allocator)
}

@(private)
clip_set :: proc(user: rawptr, text: string) {
	web_clipboard_set(raw_data(text), len(text))
}

@(private)
add_font :: proc(index: ^i32, url: cstring, family: string, weight: i32, italic := false) -> doui.Font {
	u := string(url)
	web_add_font(index^, raw_data(u), len(u), raw_data(family), len(family), weight, italic)
	index^ += 1
	return doui.Font(index^ - 1)
}

@(private)
platform :: proc() -> doui.Platform {
	switch web_platform() {
	case 0:
		return .Mac
	case 1:
		return .Windows
	}
	return .Linux
}

run :: proc(config: Config, app: App_Proc, data: rawptr = nil) -> int {
	host = new(Host)
	host.ctx = context
	host.app = app
	host.data = data

	if config.title != nil {
		title := string(config.title)
		web_set_title(raw_data(title), len(title))
	}

	doui.init(
		&host.ui,
		{
			user = host,
			platform = platform(),
			shape = shape,
			clipboard_get = clip_get,
			clipboard_set = clip_set,
			image = image_info,
			wake = wake,
		},
	)
	if config.dark {
		doui.set_theme(&host.ui, doui.theme_dark())
	}

	sans :: "system-ui, -apple-system, Segoe UI, sans-serif"
	mono :: "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace"

	index: i32
	theme := &host.ui.theme
	theme.font = add_font(&index, config.font, sans, 400)
	theme.font_medium = add_font(&index, config.font_medium != nil ? config.font_medium : config.font, sans, 500)
	theme.font_bold = add_font(
		&index,
		config.font_bold != nil ? config.font_bold : config.font,
		sans,
		config.font_bold != nil ? 400 : 700,
	)
	theme.font_mono = add_font(&index, config.font_mono, mono, 400)
	theme.font_italic = add_font(
		&index,
		config.font_italic != nil ? config.font_italic : config.font,
		sans,
		400,
		config.font_italic == nil,
	)
	if config.font_bold_italic != nil {
		theme.font_bold_italic = add_font(&index, config.font_bold_italic, sans, 400)
	} else if config.font_bold != nil {
		theme.font_bold_italic = add_font(&index, config.font_bold, sans, 400, true)
	} else {
		theme.font_bold_italic = add_font(&index, config.font, sans, 700, true)
	}
	return 0
}

stats :: proc(ui: ^doui.Context) -> Stats {
	return (^Host)(ui.host.user).stats
}

@(private)
render :: proc(out: ^doui.Output) {
	web_begin(out.clear_color.r, out.clear_color.g, out.clear_color.b)
	for command in out.commands {
		switch command.kind {
		case .Rect:
			r := command.rect
			web_rect(
				r.x,
				r.y,
				r.w,
				r.h,
				command.radius,
				rgba(command.color),
				rgba(command.border),
				command.border_width,
			)
		case .Shadow:
			r := command.rect
			web_shadow(r.x, r.y, r.w, r.h, command.radius, command.width, rgba(command.color))
		case .Line:
			web_line(command.a.x, command.a.y, command.b.x, command.b.y, command.width, rgba(command.color))
		case .Text:
			web_text(
				i32(command.font),
				command.size,
				command.rect.x,
				command.rect.y,
				rgba(command.color),
				raw_data(command.text),
				len(command.text),
				command.rtl,
			)
		case .Clip:
			r := command.rect
			web_clip(r.x, r.y, r.w, r.h)
		case .Group_Begin:
			web_group_begin(command.opacity)
		case .Group_End:
			web_group_end()
		case .Image:
			r := command.rect
			uv := command.uv
			web_image(
				raw_data(command.image),
				len(command.image),
				r.x,
				r.y,
				r.w,
				r.h,
				uv.x,
				uv.y,
				uv.w,
				uv.h,
				command.radius,
				command.opacity,
			)
		case .Svg:
			r := command.rect
			web_svg(
				raw_data(command.text),
				len(command.text),
				r.x,
				r.y,
				r.w,
				r.h,
				rgba(command.color),
				command.opacity,
			)
		case .Host:
		}
	}
	web_end()
}

@(export, link_name = "doui_resize")
doui_resize :: proc "c" (w, h: f32, density_changed: bool) {
	context = host.ctx
	host.size = {w, h}
	if density_changed {
		clear(&host.ui.shapes)
	}
	host.painted = false
}

@(export, link_name = "doui_invalidate")
doui_invalidate :: proc "c" () {
	host.painted = false
}

@(export, link_name = "doui_frame")
doui_frame :: proc "c" () -> f64 {
	context = host.ctx
	defer free_all(context.temp_allocator)

	build_ms, end_ms: f64
	for _ in 0 ..< MAX_RERUNS {
		start := web_now()
		doui.begin(&host.ui, host.size, start / 1000)
		host.app(&host.ui, host.data)
		built := web_now()
		host.out = doui.end(&host.ui)
		build_ms += built - start
		end_ms += web_now() - built
		host.stats.builds += 1
		if !host.out.rerun {
			break
		}
	}

	out := host.out
	host.stats.build_ms = build_ms
	host.stats.end_ms = end_ms
	host.stats.nodes = len(host.ui.nodes)
	host.stats.commands = len(out.commands)

	if out.changed || !host.painted {
		start := web_now()
		render(out)
		host.stats.render_ms = web_now() - start
		host.stats.paints += 1
		host.painted = true
	}

	if out.cursor != host.cursor {
		host.cursor = out.cursor
		web_cursor(i32(out.cursor))
	}

	if out.ime.active != host.ime_on || (out.ime.active && out.ime.rect != host.ime_rect) {
		host.ime_on = out.ime.active
		host.ime_rect = out.ime.rect
		r := out.ime.rect
		web_ime(out.ime.active, r.x, r.y, r.w, r.h)
	}

	if out.rerun {
		return 0
	}
	if out.wake_at > 0 {
		return max(out.wake_at * 1000 - web_now(), 0)
	}
	return -1
}

@(export, link_name = "doui_input_buffer")
doui_input_buffer :: proc "c" () -> rawptr {
	return &input_buffer
}

@(private)
mods_of :: proc "contextless" (bits: u8) -> doui.Mods {
	return transmute(doui.Mods)bits
}

@(export, link_name = "doui_pointer_move")
doui_pointer_move :: proc "c" (x, y: f32) {
	context = host.ctx
	doui.input_pointer_move(&host.ui, {x, y})
}

@(export, link_name = "doui_pointer_button")
doui_pointer_button :: proc "c" (button: u8, down: bool, x, y: f32, mods: u8) {
	context = host.ctx
	host.ui.mods = mods_of(mods)
	doui.input_pointer_button(&host.ui, doui.Mouse_Button(button), down, {x, y})
}

@(export, link_name = "doui_pointer_leave")
doui_pointer_leave :: proc "c" () {
	context = host.ctx
	host.ui.pointer.inside = false
	host.ui.pointer.moved = true
}

@(export, link_name = "doui_wheel")
doui_wheel :: proc "c" (dx, dy, x, y: f32) {
	context = host.ctx
	doui.input_wheel(&host.ui, {dx, dy}, {x, y})
}

@(export, link_name = "doui_zoom")
doui_zoom :: proc "c" (scale, x, y: f32) {
	context = host.ctx
	doui.input_zoom(&host.ui, scale, {x, y})
}

@(export, link_name = "doui_key")
doui_key :: proc "c" (key: u8, mods: u8, down, repeat: bool) {
	context = host.ctx
	host.ui.mods = mods_of(mods)
	if key != 0 {
		doui.input_key(&host.ui, doui.Key(key), mods_of(mods), down, repeat)
	}
}

@(export, link_name = "doui_text")
doui_text :: proc "c" (n: int) {
	context = host.ctx
	doui.input_text(&host.ui, string(input_buffer[:n]))
}

@(export, link_name = "doui_compose")
doui_compose :: proc "c" (n: int, cursor: int) {
	context = host.ctx
	doui.input_compose(&host.ui, string(input_buffer[:n]), cursor)
}

@(export, link_name = "doui_window_focus")
doui_window_focus :: proc "c" (focused: bool) {
	context = host.ctx
	doui.input_window_focus(&host.ui, focused)
}
