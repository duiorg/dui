package doui_sdl_renderer

import doui "../../doui"
import "core:math"
import "core:mem"
import "core:slice"
import "core:strings"
import sdl "vendor:sdl3"
import ttf "vendor:sdl3/ttf"
import stbi "vendor:stb/image"

Font_Spec :: struct {
	path:   cstring,
	bold:   bool,
	italic: bool,
}

Image_Source :: proc(src: string, allocator: mem.Allocator) -> ([]u8, bool)

Draw_Host :: proc(renderer: ^sdl.Renderer, rect: doui.Rect, density: f32, user: rawptr)

@(private)
Image_Entry :: struct {
	texture: ^sdl.Texture,
	info:    doui.Image_Info,
}

@(private)
Text_Entry :: struct {
	text:  ^ttf.Text,
	frame: u64,
}

Renderer :: struct {
	sdl_renderer:  ^sdl.Renderer,
	engine:        ^ttf.TextEngine,
	density:       f32,
	specs:         [dynamic]Font_Spec,
	fallbacks:     [dynamic]cstring,
	fonts:         map[u64]^ttf.Font,
	extra:         [dynamic]^ttf.Font,
	texts:         map[u64]Text_Entry,
	frame:         u64,
	vertices:      [dynamic]sdl.Vertex,
	indices:       [dynamic]i32,
	points:        [dynamic][2]f32,
	normals:       [dynamic][2]f32,
	inner_points:  [dynamic][2]f32,
	inner_normals: [dynamic][2]f32,
	group_targets: [dynamic]^sdl.Texture,
	groups:        [dynamic]Group,
	clip:          sdl.Rect,
	clipped:       bool,
	images:        map[string]Image_Entry,
	image_source:  Image_Source,
	draw_host:     Draw_Host,
}

@(private)
Group :: struct {
	texture: ^sdl.Texture,
	opacity: f32,
}

FONT_SIZE_KEY_SCALE :: 4
EVICT_EVERY_FRAMES :: 120
EVICT_MIN_TEXTS :: 512
EVICT_AFTER_FRAMES :: 240
FEATHER :: 0.5
MIN_LINE_LENGTH :: 0.001
LINE_CAP_EXTENSION :: 0.35

init :: proc(renderer: ^Renderer, sdl_renderer: ^sdl.Renderer, density: f32) -> bool {
	renderer.sdl_renderer = sdl_renderer
	renderer.density = density

	if !ttf.Init() {
		return false
	}

	renderer.engine = ttf.CreateRendererTextEngine(sdl_renderer)
	_ = sdl.SetRenderDrawBlendMode(sdl_renderer, {.BLEND})
	return renderer.engine != nil
}

destroy :: proc(renderer: ^Renderer) {
	for _, entry in renderer.texts {
		ttf.DestroyText(entry.text)
	}
	for _, font in renderer.fonts {
		ttf.CloseFont(font)
	}
	for font in renderer.extra {
		ttf.CloseFont(font)
	}

	delete(renderer.texts)
	delete(renderer.fonts)
	delete(renderer.extra)
	delete(renderer.specs)
	delete(renderer.fallbacks)
	delete(renderer.vertices)
	delete(renderer.indices)
	delete(renderer.points)
	delete(renderer.normals)
	delete(renderer.inner_points)
	delete(renderer.inner_normals)
	for texture in renderer.group_targets {
		if texture != nil {
			sdl.DestroyTexture(texture)
		}
	}
	delete(renderer.group_targets)
	delete(renderer.groups)
	for src, entry in renderer.images {
		if entry.texture != nil {
			sdl.DestroyTexture(entry.texture)
		}
		delete(src)
	}
	delete(renderer.images)

	if renderer.engine != nil {
		ttf.DestroyRendererTextEngine(renderer.engine)
	}
}

add_font :: proc(renderer: ^Renderer, path: cstring, bold := false, italic := false) -> doui.Font {
	append(&renderer.specs, Font_Spec{path, bold, italic})
	return doui.Font(len(renderer.specs) - 1)
}

add_fallback :: proc(renderer: ^Renderer, path: cstring) {
	append(&renderer.fallbacks, path)
}

set_density :: proc(renderer: ^Renderer, density: f32) {
	if density == renderer.density {
		return
	}

	renderer.density = density
	for _, entry in renderer.texts {
		ttf.DestroyText(entry.text)
	}
	clear(&renderer.texts)
}

@(private)
get_font :: proc(renderer: ^Renderer, font: doui.Font, px: f32) -> ^ttf.Font {
	key := u64(font) << 32 | u64(u32(px * FONT_SIZE_KEY_SCALE))
	if cached, ok := renderer.fonts[key]; ok {
		return cached
	}

	spec_idx := int(font)
	if spec_idx >= len(renderer.specs) {
		spec_idx = 0
	}
	if len(renderer.specs) == 0 {
		return nil
	}

	spec := renderer.specs[spec_idx]
	ttf_font := ttf.OpenFont(spec.path, px)
	if ttf_font == nil {
		return nil
	}

	style: ttf.FontStyleFlags
	if spec.bold {
		style += {.BOLD}
	}
	if spec.italic {
		style += {.ITALIC}
	}
	if style != {} {
		ttf.SetFontStyle(ttf_font, style)
	}
	ttf.SetFontHinting(ttf_font, .LIGHT_SUBPIXEL)

	for fallback_path in renderer.fallbacks {
		fallback_font := ttf.OpenFont(fallback_path, px)
		if fallback_font == nil {
			continue
		}
		append(&renderer.extra, fallback_font)
		_ = ttf.AddFallbackFont(ttf_font, fallback_font)
	}

	renderer.fonts[key] = ttf_font
	return ttf_font
}

shape :: proc(user: rawptr, font: doui.Font, size: f32, text: string, out: ^doui.Shaped) {
	renderer := (^Renderer)(user)
	density := renderer.density

	ttf_font := get_font(renderer, font, size * density)
	if ttf_font == nil {
		doui.fallback_shape(size, text, out)
		return
	}

	out.ascent = f32(ttf.GetFontAscent(ttf_font)) / density
	out.descent = f32(-ttf.GetFontDescent(ttf_font)) / density
	if len(text) == 0 {
		return
	}

	ttf_text := ttf.CreateText(nil, ttf_font, raw_data(text), uint(len(text)))
	if ttf_text == nil {
		doui.fallback_shape(size, text, out)
		return
	}
	defer ttf.DestroyText(ttf_text)

	text_width, text_height: i32
	_ = ttf.GetTextSize(ttf_text, &text_width, &text_height)
	out.width = f32(text_width) / density

	substring: ttf.SubString
	ok := ttf.GetTextSubString(ttf_text, 0, &substring)
	for step := 0; ok && step <= len(text); step += 1 {
		if substring.length > 0 {
			cluster := doui.Cluster {
				offset = substring.offset,
				x      = f32(substring.rect.x) / density,
				w      = f32(substring.rect.w) / density,
			}
			append(&out.clusters, cluster)
		}

		reached_end := substring.flags.text_end || int(substring.offset + substring.length) >= len(text)
		if reached_end {
			break
		}

		next_substring: ttf.SubString
		ok = ttf.GetNextTextSubString(ttf_text, substring, &next_substring)
		if next_substring.offset <= substring.offset {
			break
		}
		substring = next_substring
	}

	slice.sort_by(out.clusters[:], proc(a, b: doui.Cluster) -> bool {
		return a.offset < b.offset
	})

	for cluster_idx in 0 ..< len(out.clusters) {
		cluster_end := out.width
		if cluster_idx + 1 < len(out.clusters) {
			cluster_end = out.clusters[cluster_idx + 1].x
		}

		cluster := &out.clusters[cluster_idx]
		if cluster_end > cluster.x {
			cluster.w = cluster_end - cluster.x
		}
	}
}

@(private)
text_for :: proc(renderer: ^Renderer, font: doui.Font, size: f32, text: string) -> ^ttf.Text {
	px := size * renderer.density

	font_key := doui.mix(u64(font) + 1, u64(u32(px * FONT_SIZE_KEY_SCALE)))
	key := doui.mix(font_key, doui.hash_string(text)) ~ u64(len(text))
	if entry, ok := &renderer.texts[key]; ok {
		entry.frame = renderer.frame
		return entry.text
	}

	ttf_font := get_font(renderer, font, px)
	if ttf_font == nil {
		return nil
	}

	doui.count(.Text_Misses)
	ttf_text := ttf.CreateText(renderer.engine, ttf_font, raw_data(text), uint(len(text)))
	if ttf_text == nil {
		return nil
	}

	renderer.texts[key] = {ttf_text, renderer.frame}
	return ttf_text
}

@(private)
evict :: proc(renderer: ^Renderer) {
	if renderer.frame % EVICT_EVERY_FRAMES != 0 || len(renderer.texts) < EVICT_MIN_TEXTS {
		return
	}

	stale_keys := make([dynamic]u64, 0, 64, context.temp_allocator)
	for key, entry in renderer.texts {
		if entry.frame + EVICT_AFTER_FRAMES < renderer.frame {
			append(&stale_keys, key)
		}
	}

	for key in stale_keys {
		ttf.DestroyText(renderer.texts[key].text)
		delete_key(&renderer.texts, key)
	}
}

@(private)
fcol :: proc(color: doui.Color, alpha: f32 = 1) -> sdl.FColor {
	return {f32(color.r) / 255, f32(color.g) / 255, f32(color.b) / 255, f32(color.a) / 255 * alpha}
}

image_info :: proc(renderer: ^Renderer, src: string) -> doui.Image_Info {
	if entry, ok := renderer.images[src]; ok {
		return entry.info
	}

	entry := load_image(renderer, src)
	renderer.images[strings.clone(src)] = entry
	return entry.info
}

@(private)
load_image :: proc(renderer: ^Renderer, src: string) -> Image_Entry {
	failed := Image_Entry {
		info = {state = .Failed},
	}
	if renderer.image_source == nil {
		return failed
	}

	bytes, ok := renderer.image_source(src, context.temp_allocator)
	if !ok || len(bytes) == 0 {
		return failed
	}

	width, height, channels: i32
	pixels := stbi.load_from_memory(raw_data(bytes), i32(len(bytes)), &width, &height, &channels, 4)
	if pixels == nil {
		return failed
	}
	defer stbi.image_free(pixels)

	texture := sdl.CreateTexture(renderer.sdl_renderer, .RGBA32, .STATIC, width, height)
	if texture == nil {
		return failed
	}
	if !sdl.UpdateTexture(texture, nil, pixels, width * 4) {
		sdl.DestroyTexture(texture)
		return failed
	}
	_ = sdl.SetTextureBlendMode(texture, {.BLEND})
	_ = sdl.SetTextureScaleMode(texture, .LINEAR)

	return {texture = texture, info = {state = .Ready, size = {f32(width), f32(height)}}}
}

@(private)
flush :: proc(renderer: ^Renderer, texture: ^sdl.Texture = nil) {
	if len(renderer.indices) == 0 {
		return
	}

	_ = sdl.RenderGeometry(
		renderer.sdl_renderer,
		texture,
		raw_data(renderer.vertices),
		i32(len(renderer.vertices)),
		raw_data(renderer.indices),
		i32(len(renderer.indices)),
	)
	clear(&renderer.vertices)
	clear(&renderer.indices)
}

@(private)
vert :: proc(renderer: ^Renderer, pos: [2]f32, color: sdl.FColor, tex: [2]f32 = {}) -> i32 {
	append(&renderer.vertices, sdl.Vertex{position = {pos.x, pos.y}, color = color, tex_coord = {tex.x, tex.y}})
	return i32(len(renderer.vertices) - 1)
}

@(private)
map_uv :: proc(pos: [2]f32, rect, uv: doui.Rect) -> [2]f32 {
	if rect.w <= 0 || rect.h <= 0 {
		return {uv.x, uv.y}
	}
	return {uv.x + clamp((pos.x - rect.x) / rect.w, 0, 1) * uv.w, uv.y + clamp((pos.y - rect.y) / rect.h, 0, 1) * uv.h}
}

@(private)
contour :: proc(points, normals: ^[dynamic][2]f32, rect: doui.Rect, radius: f32, segments: int) {
	clear(points)
	clear(normals)

	corner_radius := clamp(radius, 0, min(rect.w, rect.h) / 2)
	corner_centers := [4][2]f32 {
		{rect.x + rect.w - corner_radius, rect.y + rect.h - corner_radius},
		{rect.x + corner_radius, rect.y + rect.h - corner_radius},
		{rect.x + corner_radius, rect.y + corner_radius},
		{rect.x + rect.w - corner_radius, rect.y + corner_radius},
	}

	for corner_center, corner_idx in corner_centers {
		start_angle := f32(corner_idx) * math.PI / 2

		if corner_radius < 0.01 {
			diagonal_angle := start_angle + math.PI / 4
			diagonal := [2]f32{math.cos(diagonal_angle), math.sin(diagonal_angle)}
			append(points, corner_center)
			append(normals, diagonal * math.SQRT_TWO)
			continue
		}

		for segment in 0 ..= segments {
			angle := start_angle + f32(segment) / f32(segments) * math.PI / 2
			normal := [2]f32{math.cos(angle), math.sin(angle)}
			append(points, corner_center + normal * corner_radius)
			append(normals, normal)
		}
	}
}

@(private)
segs_for :: proc(radius: f32) -> int {
	return clamp(int(radius / 2) + 2, 2, 12)
}

@(private)
fill_rrect :: proc(renderer: ^Renderer, rect: doui.Rect, radius: f32, color: sdl.FColor, uv := doui.Rect{}) {
	if rect.w <= 0 || rect.h <= 0 || color.a <= 0 {
		return
	}

	segments := segs_for(radius)
	contour(&renderer.points, &renderer.normals, rect, radius, segments)
	point_count := len(renderer.points)

	transparent := sdl.FColor{color.r, color.g, color.b, 0}
	middle := [2]f32{rect.x + rect.w / 2, rect.y + rect.h / 2}
	center := vert(renderer, middle, color, map_uv(middle, rect, uv))
	for point_idx in 0 ..< point_count {
		point := renderer.points[point_idx]
		normal := renderer.normals[point_idx]
		inner_point := point - normal * FEATHER
		outer_point := point + normal * FEATHER
		_ = vert(renderer, inner_point, color, map_uv(inner_point, rect, uv))
		_ = vert(renderer, outer_point, transparent, map_uv(outer_point, rect, uv))
	}

	for point_idx in 0 ..< point_count {
		next_idx := (point_idx + 1) % point_count
		inner := center + 1 + i32(point_idx) * 2
		next_inner := center + 1 + i32(next_idx) * 2
		append(&renderer.indices, center, inner, next_inner)
		append(&renderer.indices, inner, inner + 1, next_inner + 1, inner, next_inner + 1, next_inner)
	}
}

@(private)
stroke_rrect :: proc(renderer: ^Renderer, rect: doui.Rect, radius, border_width: f32, color: sdl.FColor) {
	if rect.w <= 0 || rect.h <= 0 || color.a <= 0 || border_width <= 0 {
		return
	}

	segments := segs_for(radius)
	contour(&renderer.points, &renderer.normals, rect, radius, segments)

	inner_rect := doui.Rect {
		rect.x + border_width,
		rect.y + border_width,
		rect.w - 2 * border_width,
		rect.h - 2 * border_width,
	}
	inner_radius := max(0, radius - border_width)
	contour(&renderer.inner_points, &renderer.inner_normals, inner_rect, inner_radius, segments)

	contours_differ := len(renderer.inner_points) != len(renderer.points)
	if contours_differ || inner_rect.w <= 0 || inner_rect.h <= 0 {
		fill_rrect(renderer, rect, radius, color)
		return
	}

	point_count := len(renderer.points)
	transparent := sdl.FColor{color.r, color.g, color.b, 0}
	solid := color
	if border_width < 1 {
		solid.a *= border_width
	}

	first := i32(len(renderer.vertices))
	for point_idx in 0 ..< point_count {
		outer_point := renderer.points[point_idx]
		outer_normal := renderer.normals[point_idx]
		inner_point := renderer.inner_points[point_idx]
		inner_normal := renderer.inner_normals[point_idx]
		_ = vert(renderer, outer_point + outer_normal * FEATHER, transparent)
		_ = vert(renderer, outer_point - outer_normal * FEATHER, solid)
		_ = vert(renderer, inner_point + inner_normal * FEATHER, solid)
		_ = vert(renderer, inner_point - inner_normal * FEATHER, transparent)
	}

	for point_idx in 0 ..< point_count {
		next_idx := (point_idx + 1) % point_count
		ring := first + i32(point_idx) * 4
		next_ring := first + i32(next_idx) * 4
		for band in i32(0) ..< 3 {
			append(
				&renderer.indices,
				ring + band,
				ring + band + 1,
				next_ring + band + 1,
				ring + band,
				next_ring + band + 1,
				next_ring + band,
			)
		}
	}
}

@(private)
shadow_rrect :: proc(renderer: ^Renderer, rect: doui.Rect, radius, blur: f32, color: sdl.FColor) {
	spread := max(blur, 1)

	inner_rect := doui.Rect{rect.x + spread / 2, rect.y + spread / 2, rect.w - spread, rect.h - spread}
	if inner_rect.w <= 0 || inner_rect.h <= 0 {
		inner_rect = {rect.x + rect.w / 2 - 0.5, rect.y + rect.h / 2 - 0.5, 1, 1}
	}

	segments := segs_for(radius + spread)
	contour(&renderer.points, &renderer.normals, inner_rect, max(0, radius - spread / 2), segments)
	point_count := len(renderer.points)

	falloff := [5][2]f32{{0, 1}, {0.25, 0.62}, {0.5, 0.3}, {0.75, 0.1}, {1, 0}}
	center := vert(renderer, {rect.x + rect.w / 2, rect.y + rect.h / 2}, color)
	first := center + 1
	for point_idx in 0 ..< point_count {
		point := renderer.points[point_idx]
		normal := renderer.normals[point_idx]
		for stop in falloff {
			stop_color := color
			stop_color.a *= stop[1]
			_ = vert(renderer, point + normal * spread * stop[0], stop_color)
		}
	}

	ring_size := i32(len(falloff))
	for point_idx in 0 ..< point_count {
		next_idx := (point_idx + 1) % point_count
		ring := first + i32(point_idx) * ring_size
		next_ring := first + i32(next_idx) * ring_size
		append(&renderer.indices, center, ring, next_ring)
		for band in i32(0) ..< ring_size - 1 {
			append(
				&renderer.indices,
				ring + band,
				ring + band + 1,
				next_ring + band + 1,
				ring + band,
				next_ring + band + 1,
				next_ring + band,
			)
		}
	}
}

@(private)
line :: proc(renderer: ^Renderer, from, to: [2]f32, width: f32, color: sdl.FColor) {
	delta := to - from
	length := math.sqrt(delta.x * delta.x + delta.y * delta.y)
	if length < MIN_LINE_LENGTH {
		return
	}

	tangent := delta / length
	normal := [2]f32{-tangent.y, tangent.x}
	extension := tangent * (width * LINE_CAP_EXTENSION)
	start := from - extension
	end := to + extension

	half_width := width / 2
	transparent := sdl.FColor{color.r, color.g, color.b, 0}
	solid := color
	if width < 1 {
		solid.a *= width
	}

	inner := max(half_width - FEATHER, 0)
	outer := half_width + FEATHER
	first := i32(len(renderer.vertices))
	for offset in ([4]f32{-outer, -inner, inner, outer}) {
		offset_color := solid
		if offset == -outer || offset == outer {
			offset_color = transparent
		}
		_ = vert(renderer, start + normal * offset, offset_color)
		_ = vert(renderer, end + normal * offset, offset_color)
	}

	for band in i32(0) ..< 3 {
		pair := first + band * 2
		append(&renderer.indices, pair, pair + 1, pair + 3, pair, pair + 3, pair + 2)
	}
}

@(private)
scale_rect :: proc(rect: doui.Rect, density: f32) -> doui.Rect {
	return {rect.x * density, rect.y * density, rect.w * density, rect.h * density}
}

@(private)
draw_text :: proc(renderer: ^Renderer, command: doui.Command) {
	doui.zone(.Render_Text)

	ttf_text := text_for(renderer, command.font, command.size, command.text)
	if ttf_text == nil {
		return
	}

	_ = ttf.SetTextColor(ttf_text, command.color.r, command.color.g, command.color.b, command.color.a)
	text_x := math.round(command.rect.x * renderer.density)
	text_y := math.round(command.rect.y * renderer.density)
	_ = ttf.DrawRendererText(ttf_text, text_x, text_y)
}

@(private)
draw_image :: proc(renderer: ^Renderer, command: doui.Command) {
	if command.opacity <= 0 || image_info(renderer, command.image).state != .Ready {
		return
	}

	entry := renderer.images[command.image]
	if entry.texture == nil {
		return
	}

	flush(renderer)
	rect := scale_rect(command.rect, renderer.density)
	fill_rrect(renderer, rect, command.radius * renderer.density, {1, 1, 1, command.opacity}, command.uv)
	flush(renderer, entry.texture)
}

@(private)
draw_host :: proc(renderer: ^Renderer, command: doui.Command) {
	if renderer.draw_host == nil {
		return
	}

	flush(renderer)
	sdl_renderer := renderer.sdl_renderer
	color: sdl.FColor
	blend: sdl.BlendMode
	_ = sdl.GetRenderDrawColorFloat(sdl_renderer, &color.r, &color.g, &color.b, &color.a)
	_ = sdl.GetRenderDrawBlendMode(sdl_renderer, &blend)
	target := sdl.GetRenderTarget(sdl_renderer)

	renderer.draw_host(sdl_renderer, scale_rect(command.rect, renderer.density), renderer.density, command.user)

	_ = sdl.SetRenderTarget(sdl_renderer, target)
	_ = sdl.SetRenderViewport(sdl_renderer, nil)
	_ = sdl.SetRenderScale(sdl_renderer, 1, 1)
	_ = sdl.SetRenderDrawColorFloat(sdl_renderer, color.r, color.g, color.b, color.a)
	_ = sdl.SetRenderDrawBlendMode(sdl_renderer, blend)
	apply_clip(renderer)
}

render :: proc(renderer: ^Renderer, commands: []doui.Command, clear_color: doui.Color) {
	doui.zone(.Render)

	renderer.frame += 1
	density := renderer.density

	background := fcol(clear_color)
	_ = sdl.SetRenderDrawColorFloat(renderer.sdl_renderer, background.r, background.g, background.b, 1)
	_ = sdl.SetRenderClipRect(renderer.sdl_renderer, nil)
	_ = sdl.RenderClear(renderer.sdl_renderer)
	renderer.clipped = false

	for command in commands {
		switch command.kind {
		case .Rect:
			rect := scale_rect(command.rect, density)
			radius := command.radius * density
			if command.color.a > 0 {
				fill_rrect(renderer, rect, radius, fcol(command.color))
			}
			if command.border.a > 0 && command.border_width > 0 {
				stroke_rrect(renderer, rect, radius, command.border_width * density, fcol(command.border))
			}

		case .Shadow:
			rect := scale_rect(command.rect, density)
			shadow_rrect(renderer, rect, command.radius * density, command.width * density, fcol(command.color))

		case .Line:
			line(renderer, command.a * density, command.b * density, command.width * density, fcol(command.color))

		case .Text:
			flush(renderer)
			draw_text(renderer, command)

		case .Clip:
			flush(renderer)
			if command.rect.w < 0 {
				renderer.clipped = false
				_ = sdl.SetRenderClipRect(renderer.sdl_renderer, nil)
			} else {
				x0 := i32(math.floor(command.rect.x * density))
				y0 := i32(math.floor(command.rect.y * density))
				x1 := i32(math.ceil((command.rect.x + command.rect.w) * density))
				y1 := i32(math.ceil((command.rect.y + command.rect.h) * density))
				clip_rect := sdl.Rect{x0, y0, max(0, x1 - x0), max(0, y1 - y0)}
				if clip_rect.w == 0 || clip_rect.h == 0 {
					clip_rect = {-10, -10, 1, 1}
				}
				renderer.clip = clip_rect
				renderer.clipped = true
				_ = sdl.SetRenderClipRect(renderer.sdl_renderer, &clip_rect)
			}

		case .Image:
			draw_image(renderer, command)

		case .Group_Begin:
			begin_group(renderer, command.opacity)

		case .Group_End:
			end_group(renderer)

		case .Host:
			draw_host(renderer, command)
		}
	}

	for len(renderer.groups) > 0 {
		end_group(renderer)
	}
	flush(renderer)
	_ = sdl.SetRenderClipRect(renderer.sdl_renderer, nil)
	evict(renderer)
}

@(private)
apply_clip :: proc(renderer: ^Renderer) {
	if renderer.clipped {
		_ = sdl.SetRenderClipRect(renderer.sdl_renderer, &renderer.clip)
	} else {
		_ = sdl.SetRenderClipRect(renderer.sdl_renderer, nil)
	}
}

@(private)
group_target :: proc(renderer: ^Renderer, depth: int) -> ^sdl.Texture {
	width, height: i32
	if !sdl.GetRenderOutputSize(renderer.sdl_renderer, &width, &height) || width <= 0 || height <= 0 {
		return nil
	}

	for len(renderer.group_targets) <= depth {
		append(&renderer.group_targets, nil)
	}

	texture := renderer.group_targets[depth]
	if texture != nil && (texture.w != width || texture.h != height) {
		sdl.DestroyTexture(texture)
		texture = nil
	}
	if texture == nil {
		texture = sdl.CreateTexture(renderer.sdl_renderer, .ARGB8888, .TARGET, width, height)
		if texture != nil {
			_ = sdl.SetTextureBlendMode(texture, sdl.BLENDMODE_BLEND_PREMULTIPLIED)
			_ = sdl.SetTextureScaleMode(texture, .NEAREST)
		}
		renderer.group_targets[depth] = texture
	}
	return texture
}

@(private)
begin_group :: proc(renderer: ^Renderer, opacity: f32) {
	flush(renderer)
	texture := group_target(renderer, len(renderer.groups))
	append(&renderer.groups, Group{texture = texture, opacity = opacity})
	if texture == nil {
		return
	}

	_ = sdl.SetRenderTarget(renderer.sdl_renderer, texture)
	_ = sdl.SetRenderDrawColorFloat(renderer.sdl_renderer, 0, 0, 0, 0)
	_ = sdl.RenderClear(renderer.sdl_renderer)
	apply_clip(renderer)
}

@(private)
end_group :: proc(renderer: ^Renderer) {
	flush(renderer)
	group := pop(&renderer.groups)
	if group.texture == nil {
		return
	}

	parent: ^sdl.Texture = nil
	for group_idx := len(renderer.groups) - 1; group_idx >= 0; group_idx -= 1 {
		if renderer.groups[group_idx].texture != nil {
			parent = renderer.groups[group_idx].texture
			break
		}
	}

	_ = sdl.SetRenderTarget(renderer.sdl_renderer, parent)
	_ = sdl.SetRenderClipRect(renderer.sdl_renderer, nil)
	_ = sdl.SetTextureColorModFloat(group.texture, group.opacity, group.opacity, group.opacity)
	_ = sdl.SetTextureAlphaModFloat(group.texture, group.opacity)
	_ = sdl.RenderTexture(renderer.sdl_renderer, group.texture, nil, nil)
	apply_clip(renderer)
}

screenshot :: proc(renderer: ^Renderer, path: string) -> bool {
	surface := sdl.RenderReadPixels(renderer.sdl_renderer, nil)
	if surface == nil {
		return false
	}
	defer sdl.DestroySurface(surface)

	cpath := strings.clone_to_cstring(path, context.temp_allocator)
	return sdl.SavePNG(surface, cpath)
}
