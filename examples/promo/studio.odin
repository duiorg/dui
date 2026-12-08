// Turns dui UIs into textures for the stage: a second, offscreen dui renderer. Every widget and
// letter in the video comes through here.
package promo

import "base:runtime"
import "core:fmt"
import "core:math"
import NS "core:sys/darwin/Foundation"
import "core:time"
import "libs:dui"
import MTL "vendor:darwin/Metal"

ORANGE :: 0xff5a1f

Tex :: struct {
	texture: ^MTL.Texture,
	size:    [2]f32, // in the points it was laid out in
	px:      [2]int,
	stale:   bool, // mipmaps to rebuild
}

Build :: proc(ui: ^dui.UI, data: rawptr)

Studio :: struct {
	renderer:    ^dui.Renderer,
	scratch:     ^dui.UI,
	clock:       f64,
	black, bold: dui.Font,
	code:        dui.Font,
	texts:       map[string]^Tex,
}

studio: Studio
all_textures: [dynamic]^Tex

// For compositing in linear light: sRGB bytes of the linear colour times alpha.
premultiplied: [256][256]u8

studio_init :: proc() {
	studio.renderer = new(dui.Renderer)
	assert(dui.offscreen_init(studio.renderer, 2), "promo: no GPU")
	studio.scratch = studio_ui()
	studio.black = dui.offscreen_font(studio.renderer, "/System/Library/Fonts/SFNS.ttf", 900)
	studio.bold = dui.offscreen_font(studio.renderer, "/System/Library/Fonts/SFNS.ttf", 650)
	studio.code = dui.offscreen_font(studio.renderer, "/System/Library/Fonts/SFNSMono.ttf", 600)

	for alpha in 0 ..< 256 {
		for value in 0 ..< 256 {
			c := f32(value) / 255
			linear := c / 12.92 if c <= 0.04045 else math.pow((c + 0.055) / 1.055, 2.4)
			linear *= f32(alpha) / 255
			encoded :=
				linear * 12.92 if linear <= 0.0031308 else 1.055 * math.pow(linear, 1.0 / 2.4) - 0.055
			premultiplied[alpha][value] = u8(clamp(encoded * 255 + 0.5, 0, 255))
		}
	}
}

// A UI with the video's accent colour.
studio_ui :: proc() -> ^dui.UI {
	ui := new(dui.UI)
	dui.offscreen_ui(ui, studio.renderer)

	accent := dui.rgb(ORANGE)
	styles := dui.default_styles()
	styles.button.variants[.Primary] = {
		fill  = accent,
		text  = dui.rgb(0xffffff),
		hover = dui.rgb(0xff7a45),
	}
	styles.focus_ring = {
		color  = accent,
		width  = 3,
		offset = 3,
	}
	styles.selection = dui.rgb(0xffc7ad)
	styles.checkbox.on_fill = accent
	styles.checkbox.on_border = accent
	styles.toggle.on = accent
	styles.slider.fill = accent
	styles.slider.thumb_border = accent
	styles.progress.fill = accent
	styles.radio.on_border = accent
	styles.radio.dot = accent
	styles.badge.variants[.Primary] = {
		fill = accent,
		text = dui.rgb(0xffffff),
	}
	ui.styles = styles
	return ui
}

// Draws commands into w*h pixels on a clear background.
paint :: proc(commands: []dui.Command, w, h: int) -> []u8 {
	started := time.tick_now()
	for {
		target := dui.offscreen_render(studio.renderer, commands, w, h, {})
		if !dui.offscreen_waiting(studio.renderer) || time.tick_since(started) > 5 * time.Second {
			pixels, _, _, ok := dui.texture_read(studio.renderer, target)
			assert(ok, "promo: read")
			return pixels
		}
		dui.offscreen_submit(studio.renderer)
	}
}

run_ui :: proc(
	ui: ^dui.UI,
	size: [2]f32,
	density: f32,
	at: f64,
	build: Build,
	data: rawptr,
) -> ^dui.Output {
	studio.renderer.density = density
	ui.density = density
	out: ^dui.Output
	for _ in 0 ..< dui.MAX_UNCULL_RERUNS {
		dui.frame_begin(ui, size, at)
		build(ui, data)
		out = dui.frame_end(ui)
		if !out.rerun do break
	}
	return out
}

// Copies the w*h area at x, y of straight RGBA pixels into the texture.
upload :: proc(tex: ^Tex, pixels: []u8, stride, x, y, w, h: int, density: f32) {
	if tex.texture == nil || tex.px != {w, h} {
		if tex.texture == nil {
			append(&all_textures, tex)
		} else {
			tex.texture->release()
		}

		descriptor := MTL.TextureDescriptor.alloc()->init()
		defer descriptor->release()
		descriptor->setPixelFormat(.RGBA8Unorm_sRGB)
		descriptor->setWidth(NS.UInteger(w))
		descriptor->setHeight(NS.UInteger(h))
		descriptor->setMipmapLevelCount(NS.UInteger(1 + int(math.log2(f32(max(w, h))))))
		descriptor->setUsage({.ShaderRead, .RenderTarget})
		descriptor->setStorageMode(.Shared)
		tex.texture = (^MTL.Device)(studio.renderer.device)->newTextureWithDescriptor(descriptor)
		tex.px = {w, h}
	}

	out := make([]u8, w * h * 4, context.temp_allocator)
	for row in 0 ..< h {
		source := pixels[((y + row) * stride + x) * 4:][:w * 4]
		target := out[row * w * 4:][:w * 4]
		for i := 0; i < w * 4; i += 4 {
			alpha := source[i + 3]
			target[i + 0] = premultiplied[alpha][source[i + 0]]
			target[i + 1] = premultiplied[alpha][source[i + 1]]
			target[i + 2] = premultiplied[alpha][source[i + 2]]
			target[i + 3] = alpha
		}
	}
	tex.texture->replaceRegion(
		{size = {NS.UInteger(w), NS.UInteger(h), 1}},
		0,
		raw_data(out),
		NS.UInteger(w * 4),
	)
	tex.size = {f32(w) / density, f32(h) / density}
	tex.stale = true
}

textures_mipmap :: proc(commands: ^MTL.CommandBuffer) {
	blit: ^MTL.BlitCommandEncoder
	for tex in all_textures {
		if !tex.stale do continue
		if blit == nil do blit = commands->blitCommandEncoder()
		blit->generateMipmapsForTexture(tex.texture)
		tex.stale = false
	}
	if blit != nil do blit->endEncoding()
}

// The part of w*h pixels that isn't transparent.
bounds :: proc(pixels: []u8, w, h: int) -> (x, y, bw, bh: int, ok: bool) {
	x0, y0, x1, y1 := w, h, -1, -1
	for row in 0 ..< h {
		line := pixels[row * w * 4:][:w * 4]
		for col in 0 ..< w {
			if line[col * 4 + 3] == 0 do continue
			x0, x1 = min(x0, col), max(x1, col)
			y0, y1 = min(y0, row), max(y1, row)
		}
	}
	if x1 < 0 do return
	return x0, y0, x1 - x0 + 1, y1 - y0 + 1, true
}

// A still UI as a texture, trimmed to what it draws. It runs twice, far apart in time, so
// transitions have finished.
sprite :: proc(size: [2]f32, density: f32, build: Build, data: rawptr) -> ^Tex {
	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	studio.clock += 10
	run_ui(studio.scratch, size, density, studio.clock, build, data)
	studio.clock += 10
	out := run_ui(studio.scratch, size, density, studio.clock, build, data)

	w, h := int(size.x * density), int(size.y * density)
	pixels := paint(out.commands, w, h)
	x, y, bw, bh, ok := bounds(pixels, w, h)
	if !ok {
		fmt.eprintln("promo: empty sprite")
		bw, bh = 1, 1
	}

	tex := new(Tex)
	upload(tex, pixels, w, x, y, bw, bh, density)
	return tex
}

Words :: struct {
	text:  string,
	style: dui.Text_Options,
	fill:  dui.Color, // a slab behind the words
	pad:   dui.Pad,
}

// A line of type, cached.
words :: proc(
	text: string,
	size: f32,
	color: dui.Color = {255, 255, 255, 255},
	font: dui.Font = 0,
	fill: dui.Color = {},
) -> ^Tex {
	key := fmt.tprint(text, size, color, font, fill)
	if tex, found := studio.texts[key]; found do return tex

	line := Words {
		text = text,
		style = {
			size = size,
			color = color,
			font = font if font != 0 else studio.black,
			nowrap = true,
		},
		fill = fill,
	}
	if fill != {} do line.pad = {size * 0.35, size * 0.12, size * 0.35, size * 0.12}

	build :: proc(ui: ^dui.UI, data: rawptr) {
		line := (^Words)(data)
		if dui.row(ui, {padding = dui.all(20)}) {
			if dui.box(ui, {fill = line.fill, padding = line.pad, radius = 10}) {
				dui.text(ui, line.text, line.style)
			}
		}
	}
	width := size * f32(len(text)) * 0.8 + size + 60
	density: f32 = 1 if size > 200 else 2
	tex := sprite({width, size * 1.8 + 60}, density, build, &line)

	persistent := make([]u8, len(key))
	copy(persistent, key)
	studio.texts[string(persistent)] = tex
	return tex
}
