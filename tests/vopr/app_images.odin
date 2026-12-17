package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"

// Pages of pictures that load late, out of order, or not at all: each cell shows its own picture
// once it is there, and nothing until then.
IMAGES := Scenario {
	name = "images",
	size = {460, 360},
	slack = PIXEL,
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 1,
		.Click = 8,
		.Key = 2,
		.Wheel = 3,
		.Resize = 2,
		.Blur = 1,
		.A11y_Press = 2,
		.App = 10,
	},
	app = gallery_app,
	create = proc(config: Config) -> rawptr {
		return new(Gallery_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Gallery_Model)
	},
	predict = gallery_predict,
	apply = gallery_apply,
	check = gallery_check,
	minimums = {
		{"loaded", 77},
		{"loaded for another page", 56},
		{"failed", 25},
		{"pages turned", 76},
		{"tried again", 8},
		{"pictures checked", 3104},
	},
}

GALLERY_PAGES :: 4
GALLERY_CELLS :: 12
GALLERY_SIDE :: 90

// Each page's badge; past the first, sizes no picture can have, which it must not take.
GALLERY_BADGES := [GALLERY_PAGES]string {
	`<svg viewBox="0 0 24 24"></svg>`,
	`<svg viewBox="0 0 nan 24"></svg>`,
	`<svg width="inf" height="24"></svg>`,
	`<svg height="24" viewBox="0 0 1e30 1e-30"></svg>`,
}

Gallery_State :: struct {
	page: int,
}

Picture :: enum u8 {
	Loading,
	Ready,
	Failed,
}

Gallery_Model :: struct {
	page:     int,
	pictures: [GALLERY_PAGES * GALLERY_CELLS]Picture,
}

picture_name :: proc(picture: int) -> string {
	return fmt.tprintf("picture-%d", picture)
}

gallery_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Gallery_State)(data)
	world := (^World)(ui.host.user)
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Before").clicked do state.page = max(state.page - 1, 0)
			if dui.button(ui, "After").clicked do state.page = min(state.page + 1, GALLERY_PAGES - 1)
			dui.text(ui, fmt.tprintf("Page %d", state.page + 1))
			_ = dui.svg(ui, GALLERY_BADGES[state.page], {height = dui.fixed(24), alt = "Badge"})
		}
		grid := dui.Box {
			width  = dui.grow(),
			height = dui.grow(),
			gap    = 6,
		}
		if dui.scroll(ui, grid) {
			for row in 0 ..< GALLERY_CELLS / 4 {
				if dui.row(ui, {key = u64(row) + 1, gap = 6}) {
					for column in 0 ..< 4 do gallery_cell(ui, world, state, row * 4 + column)
				}
			}
		}
	}
}

// The cells stay as the pages turn under them.
gallery_cell :: proc(ui: ^dui.UI, world: ^World, state: ^Gallery_State, cell: int) {
	picture := state.page * GALLERY_CELLS + cell
	source := picture_name(picture)
	box := dui.Box {
		key    = u64(cell) + 1,
		width  = dui.fixed(GALLERY_SIDE),
		height = dui.fixed(GALLERY_SIDE),
		fill   = {235, 235, 235, 255},
		role   = .Group,
		label  = fmt.tprintf("Cell %d", picture),
	}
	options := dui.Image_Options {
		width  = dui.fixed(GALLERY_SIDE),
		height = dui.fixed(GALLERY_SIDE),
		alt    = source,
		fit    = .Fill,
	}
	if cell % 3 == 0 {
		// Replayed from memory, also when the picture comes in while it is.
		if dui.memo(ui, u64(picture), box) do dui.image(ui, source, options)
	} else if dui.box(ui, box) {
		if dui.image_info(ui, source).state == .Failed {
			if dui.button(ui, fmt.tprintf("Again %d", picture)).clicked {
				delete_key(&world.harness.images_failed, source)
			}
		} else {
			dui.image(ui, source, options)
		}
	}
}

// Which picture an App action is about, and whether it loads.
gallery_pick :: proc(model: ^Gallery_Model, value: int) -> (picture: int, ok: bool) {
	picture = value / 4 % len(model.pictures)
	for _ in 0 ..< len(model.pictures) {
		if model.pictures[picture] == .Loading do return picture, true
		picture = (picture + 1) % len(model.pictures)
	}
	return 0, false
}

gallery_apply :: proc(run: ^Run, world: ^World, action: Action) {
	model := (^Gallery_Model)(run.model)
	// The model has it already.
	for picture, i in model.pictures {
		name := picture_name(i)
		switch picture {
		case .Loading:
		case .Ready:
			if name not_in world.harness.images {
				world.harness.images[fmt.aprint(name, allocator = run.allocator)] = {60, 40}
			}
		case .Failed:
			if name not_in world.harness.images_failed {
				world.harness.images_failed[fmt.aprint(name, allocator = run.allocator)] = true
			}
		}
	}
}

gallery_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Gallery_Model)(run.model)
	if action.kind == .App {
		picture, ok := gallery_pick(model, action.value)
		if !ok do return

		if action.value % 4 == 0 {
			model.pictures[picture] = .Failed
			count(run, "failed")
			return
		}
		model.pictures[picture] = .Ready
		count(run, "loaded")
		if picture / GALLERY_CELLS != model.page do count(run, "loaded for another page")
	}
	if !effect.has_click do return

	label := effect.clicks.label
	switch label {
	case "Before":
		if model.page > 0 do count(run, "pages turned")
		model.page = max(model.page - 1, 0)
	case "After":
		if model.page < GALLERY_PAGES - 1 do count(run, "pages turned")
		model.page = min(model.page + 1, GALLERY_PAGES - 1)
	case:
		if !strings.has_prefix(label, "Again") do return

		model.pictures[card_of(label)] = .Loading
		count(run, "tried again")
	}
}

gallery_check :: proc(run: ^Run, world: ^World) {
	model := (^Gallery_Model)(run.model)
	state := (^Gallery_State)(world.state)
	check(
		run,
		state.page == model.page,
		"the page is the one turned to",
		"%d, not %d",
		state.page,
		model.page,
	)
	if run.failed do return

	drawn := make(map[string]dui.Rect, context.temp_allocator)
	for command in world.harness.out.commands {
		if command.kind != .Image do continue

		check(run, command.image not_in drawn, "a picture shows once", "%s", command.image)
		drawn[command.image] = command.rect
	}
	for node in world.harness.out.a11y {
		if node.role != .Group || !node_shown(node) do continue

		picture := card_of(node.label)
		name := picture_name(picture)
		check(
			run,
			picture / GALLERY_CELLS == model.page,
			"a cell shows its page's picture",
			"%q on page %d",
			node.label,
			model.page,
		)
		rect, has := drawn[name]
		wanted := model.pictures[picture] == .Ready
		// A picture all but out of view may or may not be drawn.
		if !sliver(node.rect, PIXEL) {
			check(
				run,
				has == wanted,
				"a picture shows once it is there",
				"%s is %v, drawn %v",
				name,
				model.pictures[picture],
				has,
			)
		}
		if has && wanted {
			near_x := near(rect.x, node.rect.x, PIXEL)
			check(
				run,
				near_x && rect.w == GALLERY_SIDE,
				"a picture is in its own cell",
				"%s at %v, not %v",
				name,
				rect,
				node.rect,
			)
			count(run, "pictures checked")
		}
		delete_key(&drawn, name)
	}
	check(run, len(drawn) == 0 || run.failed, "only this page's pictures show", "%v", drawn)
}
