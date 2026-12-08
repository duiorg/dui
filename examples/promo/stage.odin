// The 3D renderer: textured and solid quads seen by a camera with a real lens. Each frame is drawn
// SAMPLES times over the shutter, which gives motion blur, depth of field and antialiasing, then
// bloom and grading. It runs as a dui gpu_box.
package promo

import "core:math"
import la "core:math/linalg"
import "core:slice"
import NS "core:sys/darwin/Foundation"
import "libs:dui"
import MTL "vendor:darwin/Metal"

SAMPLES :: 32
SHUTTER :: 0.55 // of a frame
BLOOM_LEVELS :: 6
SHADERS := #load("promo.metal", string)

Mat :: matrix[4, 4]f32

Quad :: struct {
	m:      Mat, // centre and orientation
	size:   [2]f32,
	tex:    ^Tex, // nil: solid
	uv:     [4]f32, // x, y, w, h; zero is the whole texture
	color:  [3]f32, // linear; above 1 glows
	alpha:  f32,
	radius: f32,
	border: f32, // outline only
	soft:   f32, // blurred edge
	fade:   f32, // fades out over this part of its height
	add:    bool,
	layer:  int, // painted before higher layers
	depth:  f32, // sorts within the layer instead of the distance, when not 0
}

Camera :: struct {
	eye, target: [3]f32,
	roll:        f32,
	fov:         f32,
	aperture:    f32,
	focus:       f32, // distance; 0 focuses on the target
}

Look :: struct {
	glow:          [4]f32,
	glow_at:       [2]f32,
	grid:          f32,
	grid_scroll:   f32,
	floor_y:       f32,
	streaks:       f32,
	ripple_at:     [2]f32,
	ripple_radius: f32,
	ripple:        f32,
	aberration:    f32,
	flash:         f32,
	dim:           f32,
	glitch:        f32,
}

Shot :: struct {
	camera: Camera,
	look:   Look,
	world:  [dynamic]Quad,
	hud:    [dynamic]Quad, // screen pixels from the centre, y up
}

@(private = "file")
Gpu_Quad :: struct {
	model_view:                                Mat,
	uv:                                        [4]f32,
	tint:                                      [4]f32,
	size:                                      [2]f32,
	radius, border, soft, add, textured, fade: f32,
}

@(private = "file")
Lens :: struct #align (16) {
	proj:   Mat,
	offset: [2]f32,
	jitter: [2]f32,
	focus:  f32,
}

@(private = "file")
Sky :: struct #align (16) {
	eye, right, up, forward: [4]f32,
	glow, line:              [4]f32,
	tan_half:                [2]f32,
	lens:                    [2]f32,
	glow_at:                 [2]f32,
	focus, floor_y:          f32,
	grid, scroll:            f32,
	streaks, time:           f32,
}

@(private = "file")
Grade :: struct {
	ripple_at:                                 [2]f32,
	ripple_radius, ripple:                     f32,
	aberration, flash, vignette, bloom, grain: f32,
	frame, dim, glitch:                        f32,
}

Stage :: struct {
	frame:                                  int,
	t:                                      f64,
	quad, sky, accumulate, down, up, grade: ^MTL.RenderPipelineState,
	sample, sum:                            ^MTL.Texture,
	bloom:                                  [BLOOM_LEVELS]^MTL.Texture,
	shots:                                  [SAMPLES]Shot,
}

@(private = "file")
ns :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
Blend :: enum {
	None,
	Over,
	Add,
}

@(private = "file")
pipeline :: proc(
	device: ^MTL.Device,
	library: ^MTL.Library,
	vertex, fragment: string,
	format: MTL.PixelFormat,
	blend: Blend,
) -> ^MTL.RenderPipelineState {
	descriptor := MTL.RenderPipelineDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setVertexFunction(library->newFunctionWithName(ns(vertex)))
	descriptor->setFragmentFunction(library->newFunctionWithName(ns(fragment)))

	color := descriptor->colorAttachments()->objectAtIndexedSubscript(0)
	color->setPixelFormat(format)
	if blend != .None {
		destination: MTL.BlendFactor = .One if blend == .Add else .OneMinusSourceAlpha
		color->setBlendingEnabled(true)
		color->setSourceRGBBlendFactor(.One)
		color->setSourceAlphaBlendFactor(.One)
		color->setDestinationRGBBlendFactor(destination)
		color->setDestinationAlphaBlendFactor(destination)
	}
	state, error := device->newRenderPipelineStateWithDescriptor(descriptor)
	assert(error == nil, "promo: pipeline")
	return state
}

@(private = "file")
render_texture :: proc(device: ^MTL.Device, w, h: int) -> ^MTL.Texture {
	descriptor := MTL.TextureDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setPixelFormat(.RGBA16Float)
	descriptor->setWidth(NS.UInteger(w))
	descriptor->setHeight(NS.UInteger(h))
	descriptor->setUsage({.RenderTarget, .ShaderRead})
	descriptor->setStorageMode(.Private)
	return device->newTextureWithDescriptor(descriptor)
}

@(private = "file")
setup :: proc(stage: ^Stage, device: ^MTL.Device, format: MTL.PixelFormat, size: [2]int) {
	library, error := device->newLibraryWithSource(ns(SHADERS), nil)
	if library == nil {
		panic(error->localizedDescription()->odinString())
	}

	stage.quad = pipeline(device, library, "quad_vs", "quad_fs", .RGBA16Float, .Over)
	stage.sky = pipeline(device, library, "screen_vs", "sky_fs", .RGBA16Float, .None)
	stage.accumulate = pipeline(device, library, "screen_vs", "add_fs", .RGBA16Float, .Add)
	stage.down = pipeline(device, library, "screen_vs", "down_fs", .RGBA16Float, .None)
	stage.up = pipeline(device, library, "screen_vs", "up_fs", .RGBA16Float, .Add)
	stage.grade = pipeline(device, library, "screen_vs", "grade_fs", format, .None)

	stage.sample = render_texture(device, size.x, size.y)
	stage.sum = render_texture(device, size.x, size.y)
	for &level, level_idx in stage.bloom {
		level = render_texture(
			device,
			max(size.x >> uint(level_idx + 1), 1),
			max(size.y >> uint(level_idx + 1), 1),
		)
	}
}

@(private = "file")
pass_begin :: proc(
	commands: ^MTL.CommandBuffer,
	target: ^MTL.Texture,
	load: MTL.LoadAction,
) -> ^MTL.RenderCommandEncoder {
	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	attachment := pass->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setTexture(target)
	attachment->setLoadAction(load)
	attachment->setStoreAction(.Store)
	attachment->setClearColor({0, 0, 0, 1})
	return commands->renderCommandEncoderWithDescriptor(pass)
}

@(private = "file")
full_screen :: proc(
	commands: ^MTL.CommandBuffer,
	state: ^MTL.RenderPipelineState,
	source, target: ^MTL.Texture,
	load: MTL.LoadAction,
	value: f32,
) {
	value := value
	encoder := pass_begin(commands, target, load)
	encoder->setRenderPipelineState(state)
	encoder->setFragmentTexture(source, 0)
	encoder->setFragmentBytes(&value, size_of(value), 0)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()
}

@(private = "file")
Sorted :: struct {
	layer: int,
	depth: f32,
	idx:   int,
}

@(private = "file")
draw_quads :: proc(encoder: ^MTL.RenderCommandEncoder, quads: []Quad, view: Mat, sort: bool) {
	order := make([]Sorted, len(quads), context.temp_allocator)
	for quad, quad_idx in quads {
		depth := quad.depth
		if depth == 0 {
			depth = (view * quad.m * [4]f32{0, 0, 0, 1}).z
		}
		order[quad_idx] = {quad.layer, depth, quad_idx}
	}
	if sort {
		slice.sort_by(order, proc(a, b: Sorted) -> bool {
			if a.layer != b.layer do return a.layer < b.layer
			if a.depth != b.depth do return a.depth < b.depth
			return a.idx < b.idx
		})
	}

	for item in order {
		quad := quads[item.idx]
		if quad.alpha <= 0.002 || quad.size.x <= 0 || quad.size.y <= 0 do continue

		data := Gpu_Quad {
			model_view = view * quad.m,
			uv         = quad.uv if quad.uv != {} else {0, 0, 1, 1},
			tint       = {quad.color.r, quad.color.g, quad.color.b, quad.alpha},
			size       = quad.size,
			radius     = quad.radius,
			border     = quad.border,
			soft       = quad.soft,
			add        = 1 if quad.add else 0,
			fade       = quad.fade,
		}
		if quad.tex != nil {
			if quad.tex.texture == nil do continue
			data.textured = 1
			encoder->setFragmentTexture(quad.tex.texture, 0)
		}
		encoder->setVertexBytes(&data, size_of(data), 0)
		encoder->setFragmentBytes(&data, size_of(data), 0)
		encoder->drawPrimitives(.TriangleStrip, 0, 4)
	}
}

// The van der Corput sequence, to spread the samples' jitter evenly.
@(private = "file")
radical :: proc(i, base: int) -> f32 {
	i := i
	f, r: f32 = 1, 0
	for i > 0 {
		f /= f32(base)
		r += f * f32(i % base)
		i /= base
	}
	return r
}

stage_prepare :: proc(gpu: ^dui.Gpu_Region, stage: ^Stage) -> bool {
	device := (^MTL.Device)(gpu.device)
	commands := (^MTL.CommandBuffer)(gpu.command_buffer)
	size := [2]int{int(gpu.size.x), int(gpu.size.y)}
	if stage.quad == nil do setup(stage, device, MTL.PixelFormat(gpu.format), size)

	textures_mipmap(commands)

	width, height := f32(size.x), f32(size.y)
	for sample_idx in 0 ..< SAMPLES {
		shot := &stage.shots[sample_idx]
		camera := shot.camera

		forward := la.normalize(camera.target - camera.eye)
		up := [3]f32{math.sin(camera.roll), math.cos(camera.roll), 0}
		right := la.normalize(la.cross(forward, up))
		up = la.cross(right, forward)
		focus := camera.focus if camera.focus > 0 else la.length(camera.target - camera.eye)

		// A point on the lens, spread over a disc.
		radius := camera.aperture * math.sqrt((f32(sample_idx) + 0.5) / SAMPLES)
		angle := f32(sample_idx) * 2.39996323
		offset := [2]f32{math.cos(angle), math.sin(angle)} * radius
		jitter := [2]f32 {
			(radical(sample_idx + 1, 2) - 0.5) * 2 / width,
			(radical(sample_idx + 1, 3) - 0.5) * 2 / height,
		}

		view := la.matrix4_look_at_f32(camera.eye, camera.target, up)
		proj := la.matrix4_perspective_f32(camera.fov, width / height, 1, 100000)
		lens := Lens {
			proj   = proj,
			offset = offset,
			jitter = jitter,
			focus  = focus,
		}

		tan := math.tan(camera.fov / 2)
		look := shot.look
		sky := Sky {
			eye      = {camera.eye.x, camera.eye.y, camera.eye.z, 0},
			right    = {right.x, right.y, right.z, 0},
			up       = {up.x, up.y, up.z, 0},
			forward  = {forward.x, forward.y, forward.z, 0},
			glow     = look.glow,
			line     = {0.07, 0.055, 0.06, 1},
			tan_half = {tan * width / height, tan},
			lens     = offset,
			glow_at  = look.glow_at,
			focus    = focus,
			floor_y  = look.floor_y,
			grid     = look.grid,
			scroll   = look.grid_scroll,
			streaks  = look.streaks,
			time     = f32(stage.t),
		}

		encoder := pass_begin(commands, stage.sample, .Clear)
		encoder->setRenderPipelineState(stage.sky)
		encoder->setFragmentBytes(&sky, size_of(sky), 0)
		encoder->drawPrimitives(.Triangle, 0, 3)

		encoder->setRenderPipelineState(stage.quad)
		encoder->setVertexBytes(&lens, size_of(lens), 1)
		draw_quads(encoder, shot.world[:], view, true)

		// The overlays are placed in points, whatever the video's size in pixels.
		half := [2]f32{width, height} / gpu.density / 2
		flat := Lens {
			proj   = la.matrix_ortho3d_f32(-half.x, half.x, -half.y, half.y, -1, 1),
			jitter = jitter,
			focus  = 1,
		}
		encoder->setVertexBytes(&flat, size_of(flat), 1)
		draw_quads(encoder, shot.hud[:], 1, false)
		encoder->endEncoding()

		full_screen(
			commands,
			stage.accumulate,
			stage.sample,
			stage.sum,
			.Clear if sample_idx == 0 else .Load,
			1.0 / SAMPLES,
		)
	}

	source := stage.sum
	for level, level_idx in stage.bloom {
		full_screen(commands, stage.down, source, level, .DontCare, 1.08 if level_idx == 0 else 0)
		source = level
	}
	for level_idx := BLOOM_LEVELS - 1; level_idx > 0; level_idx -= 1 {
		full_screen(
			commands,
			stage.up,
			stage.bloom[level_idx],
			stage.bloom[level_idx - 1],
			.Load,
			0,
		)
	}

	look := stage.shots[SAMPLES / 2].look
	grade := Grade {
		ripple_at     = look.ripple_at,
		ripple_radius = look.ripple_radius,
		ripple        = look.ripple,
		aberration    = 0.012 + look.aberration,
		flash         = look.flash,
		vignette      = 0.55,
		bloom         = 0.34,
		grain         = 0.022,
		frame         = f32(stage.frame),
		dim           = look.dim,
		glitch        = look.glitch,
	}
	encoder := pass_begin(commands, (^MTL.Texture)(gpu.texture), .DontCare)
	encoder->setRenderPipelineState(stage.grade)
	encoder->setFragmentTexture(stage.sum, 0)
	encoder->setFragmentTexture(stage.bloom[0], 1)
	encoder->setFragmentBytes(&grade, size_of(grade), 0)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()

	return true
}
