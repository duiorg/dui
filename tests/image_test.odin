package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

Img_App :: struct {
	options:  doui.Image_Options,
	src:      string,
	boxed:    bool,
	disabled: bool,
}

img_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Img_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, disabled = state.disabled}) {
		if state.boxed {
			_ = doui.leaf(
				ui,
				{
					width = doui.fixed(100),
					height = doui.fixed(100),
					fill = {10, 20, 30, 255},
					image = state.src,
					border = {200, 0, 0, 255},
					border_width = 2,
				},
			)
		} else {
			doui.image(ui, state.src, state.options)
		}
	}
}

@(private)
img_setup :: proc(harness: ^dt.Harness, state: ^Img_App) {
	if state.src == "" {
		state.src = "cat.png"
	}
	dt.set_image(harness, "cat.png", {200, 100})
	dt.start(harness, img_app, state)
}

@(private)
img_commands :: proc(harness: ^dt.Harness) -> [dynamic]doui.Command {
	found := make([dynamic]doui.Command, context.temp_allocator)
	for command in harness.out.commands {
		if command.kind == .Image {
			append(&found, command)
		}
	}
	return found
}

@(private)
img_one :: proc(t: ^testing.T, harness: ^dt.Harness, loc := #caller_location) -> doui.Command {
	found := img_commands(harness)
	testing.expect_value(t, len(found), 1, loc)
	if len(found) == 0 {
		return {}
	}
	return found[0]
}

@(test)
image_intrinsic_size :: proc(t: ^testing.T) {
	state: Img_App
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 200, 100})
	testing.expect_value(t, command.uv, doui.Rect{0, 0, 1, 1})
	testing.expect_value(t, command.image, "cat.png")
	testing.expect_value(t, command.opacity, 1)
}

@(test)
image_aspect_height_from_width :: proc(t: ^testing.T) {
	state := Img_App {
		options = {width = doui.fixed(100)},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 100, 50})
}

@(test)
image_aspect_width_from_height :: proc(t: ^testing.T) {
	state := Img_App {
		options = {height = doui.fixed(50)},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 100, 50})
}

@(test)
image_cover_crops_uv :: proc(t: ^testing.T) {
	state := Img_App {
		options = {width = doui.fixed(100), height = doui.fixed(100), fit = .Cover, radius = 8},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 100, 100})
	testing.expect_value(t, command.uv, doui.Rect{0.25, 0, 0.5, 1})
	testing.expect_value(t, command.radius, 8)
}

@(test)
image_contain_letterboxes :: proc(t: ^testing.T) {
	state := Img_App {
		options = {width = doui.fixed(100), height = doui.fixed(100), fit = .Contain},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 45, 100, 50})
	testing.expect_value(t, command.uv, doui.Rect{0, 0, 1, 1})
}

@(test)
image_fill_stretches :: proc(t: ^testing.T) {
	state := Img_App {
		options = {width = doui.fixed(100), height = doui.fixed(100), fit = .Fill},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 100, 100})
	testing.expect_value(t, command.uv, doui.Rect{0, 0, 1, 1})
}

@(test)
image_loading_draws_nothing :: proc(t: ^testing.T) {
	state := Img_App {
		src = "dog.png",
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, len(img_commands(&harness)), 0)

	dt.set_image(&harness, "dog.png", {40, 30})
	dt.frame(&harness)
	testing.expect(t, harness.out.changed, "a loaded image repaints")
	command := img_one(t, &harness)
	testing.expect_value(t, command.rect, doui.Rect{20, 20, 40, 30})
}

@(test)
image_box_fill_order :: proc(t: ^testing.T) {
	state := Img_App {
		boxed = true,
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	fill_idx, image_idx, border_idx := -1, -1, -1
	for command, command_idx in harness.out.commands {
		if command.kind == .Rect && command.color == {10, 20, 30, 255} {
			fill_idx = command_idx
			testing.expect_value(t, command.border_width, 0)
		}
		if command.kind == .Image {
			image_idx = command_idx
		}
		if command.kind == .Rect && command.border == {200, 0, 0, 255} {
			border_idx = command_idx
			testing.expect_value(t, command.color.a, 0)
		}
	}
	testing.expect(t, fill_idx >= 0 && image_idx > fill_idx && border_idx > image_idx, "fill, image, border")
}

@(test)
image_a11y_alt :: proc(t: ^testing.T) {
	state := Img_App {
		options = {alt = "A cat"},
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	node := dt.find(&harness, .Image, "A cat")
	testing.expect_value(t, node.rect, doui.Rect{20, 20, 200, 100})

	state.options.alt = ""
	dt.frame(&harness)
	for a11y_node in harness.out.a11y {
		testing.expect(t, a11y_node.role != .Image, "no image node without alt")
	}
}

@(test)
image_fades_when_disabled :: proc(t: ^testing.T) {
	state := Img_App {
		disabled = true,
	}
	harness: dt.Harness
	img_setup(&harness, &state)
	defer dt.stop(&harness)

	command := img_one(t, &harness)
	testing.expect_value(t, command.opacity, 0.5)
}

img_narrow_app :: proc(ui: ^doui.Context, data: rawptr) {
	if doui.column(ui, {width = doui.fixed(100)}) {
		doui.image(ui, "wide.png", {alt = "Wide"})
	}
}

@(test)
image_shrinks_to_narrow_parent :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.set_image(&harness, "wide.png", {400, 200})
	dt.start(&harness, img_narrow_app)
	defer dt.stop(&harness)

	rect := dt.find(&harness, .Image, "Wide").rect
	testing.expect_value(t, rect.w, 100)
	testing.expect_value(t, rect.h, 50)
}
