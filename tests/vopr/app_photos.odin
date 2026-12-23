package vopr

import dui "../../dui"
import "core:fmt"

// A long gallery that goes from one number of columns to another, with captions replayed from
// memory at any fraction of a pixel. What was left out of view, or replayed, shows as if built.
PHOTOS := Scenario {
	name = "photos",
	size = {460, 360},
	weights = #partial{
		.Wait = 2,
		.Move = 1,
		.Click = 2,
		.Key = 2,
		.Wheel = 8,
		.Resize = 2,
		.App = 8,
	},
	app = photos_app,
	create = proc(config: Config) -> rawptr {
		return new_clone(Photos_State{columns = 1})
	},
	model = proc(run: ^Run) -> rawptr {
		return new_clone(Photos_State{columns = 1})
	},
	predict = photos_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		photos_change((^Photos_State)(world.state), action.value)
	},
	check = photos_check,
	minimums = {
		{"other columns", 100},
		{"moved by part of a pixel", 100},
	},
}

PHOTOS_COUNT :: 60

Photos_State :: struct {
	columns: int,
	// Above the gallery, in eighths of a pixel.
	space:   int,
}

photos_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Photos_State)(data)
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {width = dui.grow(), height = dui.fixed(60)}) {
			dui.gap(ui, 10 + f32(state.space) / 8)
			photos_caption(ui, "Gallery", 40)
		}

		if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
			columns := []dui.Size{dui.grow(), dui.grow(), dui.grow()}
			grid := dui.Box {
				width   = dui.grow(),
				columns = columns[:state.columns],
				gap     = 10,
			}
			if dui.grid(ui, grid) {
				for photo in 0 ..< PHOTOS_COUNT do photos_cell(ui, photo)
			}
		}
	}
}

photos_cell :: proc(ui: ^dui.UI, photo: int) {
	cell := dui.Box {
		key    = u64(photo) + 1,
		height = dui.fixed(90 + f32(photo % 4) * 7.25),
		fill   = {219, 234, 254, 255},
		role   = .Group,
		label  = fmt.tprintf("Photo %d", photo),
	}
	if dui.column(ui, cell) do photos_caption(ui, fmt.tprintf("Caption %d", photo), 35)
}

photos_caption :: proc(ui: ^dui.UI, text: string, height: f32) {
	caption := dui.Box {
		dir    = .Row,
		width  = dui.grow(),
		height = dui.fixed(height),
		align  = .Center,
	}
	if dui.memo(ui, 1, caption) do dui.text(ui, text, {size = 13})
}

photos_change :: proc(state: ^Photos_State, value: int) -> string {
	pick := value / 2
	if value % 2 == 0 {
		state.columns = (state.columns + pick % 2) % 3 + 1
		return "other columns"
	}
	state.space = pick % 40
	return "moved by part of a pixel"
}

photos_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	if action.kind != .App do return
	count(run, photos_change((^Photos_State)(run.model), action.value))
}

// The gallery starts with a photo in each of its columns, side by side.
photos_check :: proc(run: ^Run, world: ^World) {
	model := (^Photos_State)(run.model)
	first, has_first := node_find(world, .Group, "Photo 0")
	last, has_last := node_find(world, .Group, fmt.tprintf("Photo %d", model.columns - 1))
	if !has_first || !has_last do return

	check(
		run,
		last.rect.y == first.rect.y && last.rect.x + last.rect.w <= world.harness.size.x + 1,
		"every column is in view",
		"photo %d of %d columns is at %v",
		model.columns - 1,
		model.columns,
		last.rect,
	)
}
