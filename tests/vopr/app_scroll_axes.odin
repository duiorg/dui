package vopr

import dui "../../dui"
import "core:fmt"

// A grid of buttons that scrolls both ways. Where it is follows from where its cells are drawn,
// which must add up to what the wheel asked for and never go past an edge.
SCROLL_AXES := Scenario {
	name = "scroll_axes",
	size = {420, 360},
	slack = PIXEL,
	weights = #partial{
		.Wait = 2,
		.Move = 3,
		.Press = 4,
		.Click = 4,
		.Key = 3,
		.Wheel = 10,
		.Resize = 2,
		.Blur = 1,
		.Cancel = 2,
		.A11y_Press = 1,
		.App = 2,
	},
	keys = {.Tab, .Enter, .Space, .Up, .Down, .Left, .Right, .Page_Up, .Page_Down, .Home, .End},
	app = grid_app,
	create = proc(config: Config) -> rawptr {
		state := new(Grid_State)
		state.jump = {-1, -1}
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Grid_Model)
	},
	generate = grid_generate,
	predict = grid_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		(^Grid_State)(world.state).jump = grid_jump(action.value)
	},
	check = grid_check,
	minimums = {
		{"scrolls", 83},
		{"places checked", 209},
		{"scrolls to an edge", 72},
		{"jumps", 15},
		{"presses scrolled away", 7},
		{"clicks", 35},
	},
}

GRID_COLUMNS :: 12
GRID_ROWS :: 14
CELL_W :: 80
CELL_H :: 34
CELL_GAP :: 6
ALERT_ROW :: 11

Grid_State :: struct {
	clicks:  [GRID_ROWS * GRID_COLUMNS]int,
	jump:    dui.Vec2,
	grid_id: dui.Id,
}

Grid_Model :: struct {
	clicks:       [GRID_ROWS * GRID_COLUMNS]int,
	offset:       dui.Vec2,
	// Keys, bars, focus and glides move it by what dui decides; until then only the edges are checked.
	unsure_until: f64,
	// It moved while no cell showed whole, so where it went hasn't been seen.
	unseen:       bool,
	lost:         bool,
	// A gesture keeps to the axis it starts on, while its events are close together.
	axis:         int,
	latched:      bool,
	latch_until:  f64,
}

grid_jump :: proc(value: int) -> dui.Vec2 {
	return {f32(value % 1200), f32(value / 1200 % 700)}
}

grid_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Grid_State)(data)
	if dui.column(ui, {padding = dui.all(10), width = dui.grow(), height = dui.grow()}) {
		box := dui.Box {
			width  = dui.grow(),
			height = dui.grow(),
			gap    = CELL_GAP,
			role   = .Scroll_Area,
			label  = "Grid",
		}
		if dui.scroll(ui, box, horizontal = true, bars = .Hide) {
			state.grid_id = dui.current_node(ui).id
			for row in 0 ..< GRID_ROWS {
				row_box := dui.Box {
					key = u64(row) + 1,
					gap = CELL_GAP,
				}
				// Read out once as it first shows, not again each time it scrolls back.
				if row == ALERT_ROW {
					row_box.role = .Alert
					row_box.label = "Low stock"
				}
				if dui.row(ui, row_box) {
					for column in 0 ..< GRID_COLUMNS {
						cell := row * GRID_COLUMNS + column
						options := dui.Button {
							key   = u64(column) + 1,
							width = dui.fixed(CELL_W),
						}
						if dui.button(ui, fmt.tprintf("%d", cell), options).clicked do state.clicks[cell] += 1
					}
				}
			}
		}
		if state.jump.x >= 0 {
			dui.scroll_to(ui, state.grid_id, state.jump, animate = false)
			state.jump = {-1, -1}
		}
	}
}

grid_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	// Comes to rest often enough to say where it must be.
	unsure := fast(run).harness.time <= (^Grid_Model)(run.model).unsure_until
	if unsure && rng_chance(rng, 25) do return {kind = .Wait, ms = 1600}, true
	if run.blurred || !rng_chance(rng, 25) do return {}, false

	size := fast(run).harness.size
	action := Action {
		kind  = .Wheel,
		at    = {rng_range(rng, 12, int(size.x) - 12), rng_range(rng, 12, int(size.y) - 12)},
		by    = {rng_range(rng, -300, 300), rng_range(rng, -300, 300)},
		value = 1,
	}
	if rng_chance(rng, 30) do action.by.x = 0
	if rng_chance(rng, 30) do action.by.y = 0
	return action, true
}

grid_limit :: proc(world: ^World) -> dui.Vec2 {
	view := world.harness.size - {20, 20}
	content := dui.Vec2 {
		GRID_COLUMNS * (CELL_W + CELL_GAP) - CELL_GAP,
		GRID_ROWS * (grid_cell_h(world) + CELL_GAP) - CELL_GAP,
	}
	return {max(0, content.x - view.x), max(0, content.y - view.y)}
}

grid_cell_h :: proc(world: ^World) -> f32 {
	return world.harness.ui.styles.button.sizes[.Medium].height
}

grid_clamp :: proc(world: ^World, offset: dui.Vec2) -> dui.Vec2 {
	limit := grid_limit(world)
	return {clamp(offset.x, 0, limit.x), clamp(offset.y, 0, limit.y)}
}

grid_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Grid_Model)(run.model)
	world := fast(run)
	now := world.harness.ui.time
	model.lost = false
	if effect.has_click {
		cell := grid_cell(effect.clicks.label)
		model.clicks[cell] += 1
		count(run, "clicks")
		// A cell that shows in part comes into view as it takes focus.
		model.unsure_until = now + 1.5
	}
	#partial switch action.kind {
	case .Wheel:
		inside := rect_has(
			{10, 10, world.harness.size.x - 20, world.harness.size.y - 20},
			effect.pos,
		)
		if model.latched && now < model.latch_until do inside = true
		if !inside {
			// Its bars reach past its edge.
			model.unsure_until = now + 1
			break
		}

		if action.value == 0 do model.unsure_until = now + 1

		by := dui.Vec2{f32(action.by.x), f32(action.by.y)}
		if by == {} do break

		if !model.latched || now >= model.latch_until {
			model.axis = -1
			if abs(by.x) > 2 * abs(by.y) do model.axis = 0
			if abs(by.y) > 2 * abs(by.x) do model.axis = 1
		}
		model.latched = true
		model.latch_until = now + 0.3
		if model.axis >= 0 do by[1 - model.axis] = 0

		before := model.offset
		wanted := model.offset - by
		model.offset = grid_clamp(world, wanted)
		if model.offset != before do count(run, "scrolls")
		if model.offset != wanted do count(run, "scrolls to an edge")
		if run.down && run.press != 0 {
			model.lost = true
			count(run, "presses scrolled away")
		}
	case .App:
		model.offset = grid_clamp(world, grid_jump(action.value))
		count(run, "jumps")
	case .Resize, .Key, .Press, .Click, .A11y_Press, .Release:
		if action.kind == .Press || action.kind == .Click do model.latched = false
		model.unsure_until = now + 1.5
	}
}

grid_cell :: proc(label: string) -> int {
	cell := 0
	for c in label do cell = cell * 10 + int(c - '0')
	return cell
}

grid_check :: proc(run: ^Run, world: ^World) {
	model := (^Grid_Model)(run.model)
	state := (^Grid_State)(world.state)
	for clicks, cell in state.clicks {
		check(
			run,
			clicks == model.clicks[cell],
			"clicks reach their cell",
			"cell %d has %d, not %d",
			cell,
			clicks,
			model.clicks[cell],
		)
	}
	if model.lost {
		check(run, world.harness.ui.active == 0, "scrolling lets go of a press", "it is still on")
	}

	cell_h := grid_cell_h(world)
	offset: dui.Vec2
	seen := 0
	for node in world.harness.out.a11y {
		if node.role != .Button || !node_shown(node) do continue

		// Cells cut off by an edge don't say where they are.
		whole := near(node.rect.w, CELL_W, 0.1) && near(node.rect.h, cell_h, 0.1)
		if !whole do continue

		cell := grid_cell(node.label)
		column := f32(cell % GRID_COLUMNS)
		row := f32(cell / GRID_COLUMNS)
		at := dui.Vec2{column * (CELL_W + CELL_GAP), row * (cell_h + CELL_GAP)}
		cell_offset := at + {10, 10} - {node.rect.x, node.rect.y}
		if seen > 0 {
			same := near(cell_offset.x, offset.x) && near(cell_offset.y, offset.y)
			check(
				run,
				same,
				"cells are in one grid",
				"%q is off by %v",
				node.label,
				cell_offset - offset,
			)
		}
		offset = cell_offset
		seen += 1
	}
	unsure := world.harness.ui.time <= model.unsure_until
	if seen == 0 && unsure do model.unseen = true
	if seen == 0 || run.failed do return

	limit := grid_limit(world)
	in_range := offset.x >= -0.6 && offset.y >= -0.6
	in_range &&= offset.x <= limit.x + 0.6 && offset.y <= limit.y + 0.6
	check(run, in_range, "scrolling stops at the edges", "it is at %v of %v", offset, limit)
	if unsure || model.unseen {
		if world == slow(run) {
			model.offset = offset
			model.unseen = false
		}
		return
	}
	if world == fast(run) do count(run, "places checked")
	same := near(offset.x, model.offset.x, 1) && near(offset.y, model.offset.y, 1)
	check(run, same, "the grid is where the wheel put it", "at %v, not %v", offset, model.offset)
}
