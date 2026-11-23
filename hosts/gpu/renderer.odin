package doui_gpu

import doui "../../doui"
import "core:math"
import "core:mem"
import "core:strings"
import sdl "vendor:sdl3"

Image_Source :: proc(src: string, allocator: mem.Allocator) -> ([]u8, bool)

Draw_Host :: proc(renderer: ^Renderer, rect_px: doui.Rect, density: f32, user: rawptr)

@(private)
Group :: struct {
	target:  Target,
	opacity: f32,
}

Renderer :: struct {
	device:         ^sdl.GPUDevice,
	window:         ^sdl.Window,
	format:         sdl.GPUTextureFormat,
	pipeline:       ^sdl.GPUGraphicsPipeline,
	attribs:        [dynamic]sdl.GPUVertexAttribute,
	sampler:        ^sdl.GPUSampler,
	textures:       [dynamic]Gpu_Texture,
	free_handles:   [dynamic]u32,
	doomed:         [dynamic]^sdl.GPUTexture,
	doomed_buffers: [dynamic]^sdl.GPUBuffer,
	empty:          ^sdl.GPUTexture,
	empty_storage:  ^sdl.GPUBuffer,
	instances:      ^sdl.GPUBuffer,
	instances_cap:  int,
	staging:        [dynamic]u8,
	uploads:        [dynamic]Upload,
	transfer:       ^sdl.GPUTransferBuffer,
	transfer_cap:   int,
	command_buffer: ^sdl.GPUCommandBuffer,
	pass:           ^sdl.GPURenderPass,
	fence:          ^sdl.GPUFence,
	main:           Target,
	frame_w:        u32,
	frame_h:        u32,
	ramps:          Ramps,
	batch:          Batch,
	density:        f32,
	clip:           [4]f32,
	groups:         [dynamic]Group,
	group_textures: [dynamic]u32,
	fonts:          Fonts,
	shaper:         Shaper,
	atlas:          Atlas,
	emoji:          Atlas,
	store:          Glyph_Store,
	raster_scratch: Raster_Scratch,
	frame:          u64,
	storage:        [2]^sdl.GPUBuffer,
	storage_cap:    [2]int,
	images:         Images,
	svgs:           Svgs,
	image_source:   Image_Source,
	draw_host:      Draw_Host,
	sched:          Scheduler,
	partial:        bool,
	held:           bool,
	held_since:     f64,
}

HOLD_MAX_MS :: 150

LINE_CAP_EXTENSION :: 0.35
MIN_LINE_LENGTH :: 0.001
QUAD_PAD :: 1

init :: proc(
	renderer: ^Renderer,
	device: ^sdl.GPUDevice,
	window: ^sdl.Window,
	format: sdl.GPUTextureFormat,
	density: f32,
) -> bool {
	renderer.density = density
	renderer.clip = NO_CLIP
	gpu_device_init(renderer, device, window, format)
	if !gpu_init(renderer) {
		return false
	}

	ramps_init(renderer, &renderer.ramps, ramps_reset, context.allocator)
	batch_init(&renderer.batch, context.allocator)
	images_init(renderer)
	renderer.sched.staging = &renderer.staging
	refresh_rate(renderer)
	return text_init(renderer)
}

refresh_rate :: proc(renderer: ^Renderer) {
	hz: f32
	if mode := sdl.GetCurrentDisplayMode(sdl.GetDisplayForWindow(renderer.window)); mode != nil {
		hz = mode.refresh_rate
	}
	sched_set_rate(&renderer.sched, f64(hz))
}

frame_begin :: proc(renderer: ^Renderer) -> (arrived: bool) {
	sched_begin(&renderer.sched, false)
	return images_poll(renderer)
}

frame_end :: proc(renderer: ^Renderer) -> (more: bool) {
	refused := sched_end(&renderer.sched)
	return refused || renderer.partial || images_waiting(renderer)
}

destroy :: proc(renderer: ^Renderer) {
	images_destroy(renderer)
	svgs_destroy(renderer)
	gpu_device_destroy(renderer)
	text_destroy(renderer)
	batch_destroy(&renderer.batch)
	ramps_destroy(&renderer.ramps)
	delete(renderer.groups)
	delete(renderer.group_textures)
}

push_instance :: proc(renderer: ^Renderer, instance: Instance) {
	batch_push(&renderer.batch, instance)
}

current_clip :: proc(renderer: ^Renderer) -> [4]f32 {
	return renderer.clip
}

push_rect :: proc(
	renderer: ^Renderer,
	rect: doui.Rect,
	fill: Color,
	radius: f32 = 0,
	border: Color = {},
	border_width: f32 = 0,
) {
	stroke_width := border_width
	if border.a == 0 {
		stroke_width = 0
	}
	if fill.a == 0 && stroke_width <= 0 {
		return
	}
	if rect.w <= 0 || rect.h <= 0 {
		return
	}

	fill_kind := Instance_Fill.None
	if fill.a > 0 {
		fill_kind = .Solid
	}

	instance := Instance {
		rect   = {rect.x, rect.y, rect.w, rect.h},
		radii  = radius,
		clip   = renderer.clip,
		color0 = fill,
		color1 = border,
		params = {QUAD_PAD, stroke_width, 0, 1},
		meta   = {u8(Instance_Kind.Rect), u8(fill_kind), 0, u8(Stroke_Align.Inside)},
	}
	batch_push(&renderer.batch, instance)
}

push_shadow :: proc(renderer: ^Renderer, rect: doui.Rect, radius, blur: f32, color: Color) {
	if color.a == 0 || rect.w <= 0 || rect.h <= 0 {
		return
	}

	sigma := blur * 0.5
	instance := Instance {
		rect   = {rect.x, rect.y, rect.w, rect.h},
		radii  = radius,
		clip   = renderer.clip,
		uv     = {-1e6, -1e6, 0, 0},
		color0 = color,
		params = {3 * sigma + QUAD_PAD, 0, sigma, 1},
		meta   = {u8(Instance_Kind.Shadow), 0, 0, 0},
	}
	batch_push(&renderer.batch, instance)
}

push_line :: proc(renderer: ^Renderer, from, to: [2]f32, width: f32, color: Color) {
	delta := to - from
	length := math.sqrt(delta.x * delta.x + delta.y * delta.y)
	if length < MIN_LINE_LENGTH || color.a == 0 || width <= 0 {
		return
	}

	tangent := delta / length
	normal := [2]f32{-tangent.y, tangent.x}
	extension := width * LINE_CAP_EXTENSION
	local_x := from.x * tangent.x + from.y * tangent.y
	local_y := from.x * normal.x + from.y * normal.y

	instance := Instance {
		rect   = {local_x - extension, local_y - width / 2, length + 2 * extension, width},
		clip   = renderer.clip,
		color0 = color,
		params = {QUAD_PAD, 0, 0, 1},
		meta   = {u8(Instance_Kind.Rect), u8(Instance_Fill.Solid), 0, 0},
	}

	saved_space := renderer.batch.space
	renderer.batch.space.xform = {tangent.x, tangent.y, normal.x, normal.y}
	batch_push(&renderer.batch, instance)
	renderer.batch.space = saved_space
}

push_texture :: proc(
	renderer: ^Renderer,
	texture: u32,
	rect: doui.Rect,
	uv: [4]f32,
	radius, opacity: f32,
	clip: [4]f32,
) {
	if texture == 0 || opacity <= 0 || rect.w <= 0 || rect.h <= 0 {
		return
	}

	slot := batch_slot(&renderer.batch, texture)
	instance := Instance {
		rect   = {rect.x, rect.y, rect.w, rect.h},
		radii  = radius,
		clip   = clip,
		uv     = uv,
		params = {QUAD_PAD, 0, 0, opacity},
		meta   = {u8(Instance_Kind.Rect), u8(Instance_Fill.Image), slot, 0},
	}
	batch_push(&renderer.batch, instance)
}

@(private)
scale_rect :: proc(rect: doui.Rect, density: f32) -> doui.Rect {
	return {rect.x * density, rect.y * density, rect.w * density, rect.h * density}
}

@(private)
current_target :: proc(renderer: ^Renderer) -> ^Target {
	if group_count := len(renderer.groups); group_count > 0 {
		return &renderer.groups[group_count - 1].target
	}
	return &renderer.main
}

@(private)
flush :: proc(renderer: ^Renderer) {
	sched_unit_begin(&renderer.sched, UNIT_UPLOAD)
	text_upload(renderer)
	sched_unit_end(&renderer.sched)
	batch_flush(renderer, current_target(renderer))
}

@(private)
set_clip :: proc(renderer: ^Renderer, rect: doui.Rect) {
	if rect.w < 0 {
		renderer.clip = NO_CLIP
		return
	}

	density := renderer.density
	x0 := math.floor(rect.x * density)
	y0 := math.floor(rect.y * density)
	x1 := math.ceil((rect.x + rect.w) * density)
	y1 := math.ceil((rect.y + rect.h) * density)
	renderer.clip = {x0, y0, max(0, x1 - x0), max(0, y1 - y0)}
}

@(private)
group_texture :: proc(renderer: ^Renderer, depth: int) -> u32 {
	for len(renderer.group_textures) <= depth {
		append(&renderer.group_textures, 0)
	}

	texture := renderer.group_textures[depth]
	existing := renderer.textures[texture]
	if texture != 0 && (existing.w != renderer.frame_w || existing.h != renderer.frame_h) {
		gpu_delete_texture(renderer, texture)
		texture = 0
	}
	if texture == 0 {
		texture = gpu_create_target(renderer, renderer.frame_w, renderer.frame_h)
		renderer.group_textures[depth] = texture
	}
	return texture
}

@(private)
begin_group :: proc(renderer: ^Renderer, opacity: f32) {
	flush(renderer)
	texture := group_texture(renderer, len(renderer.groups))
	append(&renderer.groups, Group{target = {texture = texture}, opacity = opacity})
}

@(private)
end_group :: proc(renderer: ^Renderer) {
	flush(renderer)
	group := pop(&renderer.groups)
	full := doui.Rect{0, 0, f32(renderer.frame_w), f32(renderer.frame_h)}
	push_texture(renderer, group.target.texture, full, {0, 0, 1, 1}, 0, group.opacity, NO_CLIP)
}

@(private)
draw_host :: proc(renderer: ^Renderer, command: doui.Command) {
	if renderer.draw_host == nil {
		return
	}

	flush(renderer)
	renderer.draw_host(renderer, scale_rect(command.rect, renderer.density), renderer.density, command.user)
}

render :: proc(renderer: ^Renderer, commands: []doui.Command, clear_color: doui.Color) {
	doui.zone(.Render)

	density := renderer.density
	width, height: i32
	_ = sdl.GetWindowSizeInPixels(renderer.window, &width, &height)
	background := sdl.FColor{f32(clear_color.r) / 255, f32(clear_color.g) / 255, f32(clear_color.b) / 255, 1}
	gpu_begin_frame(renderer, width, height, background)
	batch_begin(&renderer.batch)
	renderer.clip = NO_CLIP
	renderer.partial = false
	text_begin_frame(renderer)

	for command in commands {
		switch command.kind {
		case .Rect:
			rect := scale_rect(command.rect, density)
			push_rect(
				renderer,
				rect,
				command.color,
				command.radius * density,
				command.border,
				command.border_width * density,
			)

		case .Shadow:
			rect := scale_rect(command.rect, density)
			push_shadow(renderer, rect, command.radius * density, command.width * density, command.color)

		case .Line:
			push_line(renderer, command.a * density, command.b * density, command.width * density, command.color)

		case .Text:
			draw_text(renderer, command)

		case .Clip:
			set_clip(renderer, command.rect)

		case .Image:
			draw_image(renderer, command)

		case .Svg:
			draw_svg(renderer, command)

		case .Group_Begin:
			begin_group(renderer, command.opacity)

		case .Group_End:
			if len(renderer.groups) > 0 {
				end_group(renderer)
			}

		case .Host:
			draw_host(renderer, command)
		}
	}

	for len(renderer.groups) > 0 {
		end_group(renderer)
	}
	flush(renderer)
	text_end_frame(renderer)
	images_end_frame(renderer)
	svgs_end_frame(renderer)

	if !renderer.partial {
		renderer.held = false
		renderer.held_since = 0
		return
	}

	now := real_ms()
	if renderer.held_since == 0 {
		renderer.held_since = now
	}
	renderer.held = now - renderer.held_since <= HOLD_MAX_MS
}

present :: proc(renderer: ^Renderer) {
	gpu_end_frame(renderer, !renderer.held)
}

screenshot :: proc(renderer: ^Renderer, path: string) -> bool {
	pixels, width, height, ok := gpu_capture(renderer)
	if !ok {
		return false
	}

	surface := sdl.CreateSurfaceFrom(i32(width), i32(height), .RGBA32, raw_data(pixels), i32(width * 4))
	if surface == nil {
		return false
	}
	defer sdl.DestroySurface(surface)

	cpath := strings.clone_to_cstring(path, context.temp_allocator)
	return sdl.SavePNG(surface, cpath)
}
