package vopr

// What is on screen, as pixels. Text is placed by the harness's made-up font and drawn in Inter.

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"

SHOT_FONT :: "examples/gallery/assets/Inter-Regular.ttf"
// How far apart two channels may be and still look the same.
SHOT_SLACK :: 24
// How many pixels off something may be and still look in place.
SHOT_REACH :: 2

Shot :: struct {
	hash:     u64,
	commands: []dui.Command,
	size:     [2]int,
}

// Where a failure leaves its two pictures: this with "-before.png" and "-after.png" after it.
shot_path: string

@(private = "file")
renderer: dui.Renderer
@(private = "file")
renderer_tried: bool
@(private = "file")
renderer_font: dui.Font

// The commands last as long as the temp allocator, unlike dui's own.
shot_take :: proc(world: ^World) -> Shot {
	out := world.harness.out
	commands := make([]dui.Command, len(out.commands), context.temp_allocator)
	copy(commands, out.commands)
	hash := u64(len(commands))
	for &command in commands {
		bytes := ([^]u8)(&command)[:offset_of(dui.Command, rtl) + 1]
		hash = dui.mix(hash, dui.hash_string(string(bytes)))
		#partial switch command.kind {
		case .Text:
			command.text = strings.clone(command.text, context.temp_allocator)
			hash = dui.mix(hash ~ u64(transmute(u32)command.size), dui.hash_string(command.text))
		case .Image, .Svg:
			command.image = strings.clone(command.image, context.temp_allocator)
			hash = dui.mix(hash, dui.hash_string(command.image))
			hash = dui.mix(hash, transmute(u64)[2]f32{command.uv.x, command.uv.y})
			hash = dui.mix(hash, transmute(u64)[2]f32{command.uv.w, command.uv.h})
		case .Rect:
			if command.gradient != nil do command.gradient = new_clone(command.gradient^, context.temp_allocator)
			hash = shot_mix(hash, command.gradient)
			hash = shot_mix(hash, &command.border_sides)
			hash = shot_mix(hash, &command.border)
			hash = shot_mix(hash, &command.border_width)
		case .Line:
			hash = shot_mix(hash, &command._line)
		case .Transform_Begin:
			hash = shot_mix(hash, &command.mat)
		case .Clip:
			hash = shot_mix(hash, &command.clip_radii)
		}
	}
	return {hash, commands, {int(world.harness.size.x), int(world.harness.size.y)}}
}

@(private = "file")
shot_mix :: proc(hash: u64, value: ^$T) -> u64 {
	if value == nil do return hash

	bytes := ([^]u8)(value)[:size_of(T)]
	return dui.mix(hash, dui.hash_string(string(bytes)))
}

// Where the two look different, if they do.
shots_differ :: proc(before, after: Shot) -> (where_at: dui.Rect, differ: bool) {
	if !shot_renderer_open() do return {}, require_pixels

	old := shot_draw(before)
	new := shot_draw(after)
	if len(old) == 0 || len(new) == 0 do return {}, require_pixels
	if len(old) != len(new) do return {}, true
	if require_pixels do pixel_checks += 1

	low := before.size
	high := [2]int{-1, -1}
	for y in 0 ..< before.size.y {
		for x in 0 ..< before.size.x {
			at := (y * before.size.x + x) * 4
			if (^[4]u8)(&old[at])^ == (^[4]u8)(&new[at])^ do continue
			if pixel_near(old, new, before.size, x, y) && pixel_near(new, old, before.size, x, y) do continue

			low = {min(low.x, x), min(low.y, y)}
			high = {max(high.x, x), max(high.y, y)}
		}
	}
	if high.x < 0 do return {}, false

	if shot_path != "" {
		shot_save(old, before.size, "before")
		shot_save(new, after.size, "after")
	}
	size := high - low + 1
	return {f32(low.x), f32(low.y), f32(size.x), f32(size.y)}, true
}

@(private = "file")
shot_renderer_open :: proc() -> bool {
	if !renderer_tried {
		renderer_tried = true
		context.allocator = runtime.heap_allocator()
		_ = sdl.SetHint(sdl.HINT_MAC_BACKGROUND_APP, "1")
		if sdl.Init({.VIDEO}) && dui.offscreen_init(&renderer) {
			renderer_font = dui.font_load(&renderer, SHOT_FONT)
			fmt.assertf(os.exists(SHOT_FONT), "can't load %s: run this from the repository", SHOT_FONT)
		}
	}
	return renderer.device != nil
}

@(private = "file")
shot_draw :: proc(shot: Shot) -> []u8 {
	context.allocator = runtime.heap_allocator()
	for &command in shot.commands {
		if command.kind == .Text do command.font = renderer_font
	}
	// The first render may lack glyphs.
	for _ in 0 ..< 8 {
		dui.offscreen_render(&renderer, shot.commands, shot.size.x, shot.size.y, {255, 255, 255, 255})
		if !dui.offscreen_waiting(&renderer) do break
	}
	target := dui.offscreen_render(&renderer, shot.commands, shot.size.x, shot.size.y, {255, 255, 255, 255})
	pixels, _, _, ok := dui.texture_read(&renderer, target)
	if !ok do return nil
	return pixels
}

// Whether the pixel of one lies within what is around it in the other.
@(private = "file")
pixel_near :: proc(one, other: []u8, size: [2]int, x, y: int) -> bool {
	at := (y * size.x + x) * 4
	for channel in 0 ..< 3 {
		low := 255
		high := 0
		for near_y in max(y - SHOT_REACH, 0) ..= min(y + SHOT_REACH, size.y - 1) {
			for near_x in max(x - SHOT_REACH, 0) ..= min(x + SHOT_REACH, size.x - 1) {
				value := int(other[(near_y * size.x + near_x) * 4 + channel])
				low = min(low, value)
				high = max(high, value)
			}
		}
		value := int(one[at + channel])
		if value < low - SHOT_SLACK || value > high + SHOT_SLACK do return false
	}
	return true
}

@(private = "file")
shot_save :: proc(pixels: []u8, size: [2]int, name: string) {
	surface := sdl.CreateSurfaceFrom(i32(size.x), i32(size.y), .RGBA32, raw_data(pixels), i32(size.x * 4))
	defer sdl.DestroySurface(surface)
	path := fmt.ctprintf("%s-%s.png", shot_path, name)
	if sdl.SavePNG(surface, path) do say("picture %s", path)
}
