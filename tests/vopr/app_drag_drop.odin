package vopr

import dui "../../dui"
import "core:fmt"
import "core:slice"

// Items dragged between two lists and reordered in a third, with drops outside, cancels, and
// items that go away while they are dragged: none is ever lost or doubled.
DRAG_DROP := Scenario {
	name = "drag_drop",
	size = {600, 320},
	by_color = true,
	weights = #partial{
		.Wait = 2,
		.Move = 3,
		.Press = 6,
		.Click = 2,
		.Key = 2,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.App = 2,
	},
	app = drag_app,
	create = drag_create,
	model = proc(run: ^Run) -> rawptr {
		model := new(Drag_Model)
		model.lists = (^Drag_State)(drag_create(run.config)).lists
		return model
	},
	generate = drag_generate,
	allow = drag_allow,
	predict = drag_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		state := (^Drag_State)(world.state)
		if action.value >= DRAG_ALERT {
			state.alert = true
			return
		}
		drag_change(&state.lists, action.value)
	},
	check = drag_check,
	minimums = {
		{"moved over", 10},
		{"dropped outside", 10},
		{"reordered", 8},
		{"called off", 10},
		{"gone while dragged", 1},
		{"called off by a dialog", 1},
	},
}

LISTS := [3]string{"Left", "Right", "Order"}

// How far odd items in the order list are turned, in radians.
DRAG_TURN :: 0.02

// An App action at or past this opens an alert, whatever the pointer is doing.
DRAG_ALERT :: 1 << 20

Drag_Lists :: [3][dynamic]int

Drag_State :: struct {
	lists:   Drag_Lists,
	reorder: dui.Reorder,
	alert:   bool,
}

Drag_Item :: struct {
	id: int,
}

Drag_Model :: struct {
	lists:     Drag_Lists,
	dragged:   int,
	press:     dui.Vec2,
	active:    bool,
	cancelled: bool,
	// A reorder just ended, which only the list says where.
	reordered: bool,
	next_id:   int,
}

drag_create :: proc(config: Config) -> rawptr {
	state := new(Drag_State)
	for id in 1 ..= 4 do append(&state.lists[0], id)
	for id in 5 ..= 6 do append(&state.lists[1], id)
	for id in 7 ..= 11 do append(&state.lists[2], id)
	return state
}

// The app takes an item away or brings a new one, whatever is being dragged.
drag_change :: proc(lists: ^Drag_Lists, value: int) {
	list := &lists[value % 2]
	if value / 2 % 2 == 0 && len(list) > 0 {
		ordered_remove(list, value / 4 % len(list))
		return
	}
	highest := 11
	for items in lists {
		for id in items do highest = max(highest, id)
	}
	if len(list) < 6 do append(list, highest + 1)
}

drag_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Drag_State)(data)
	if dui.row(ui, {padding = dui.all(12), gap = 20, width = dui.grow(), height = dui.grow()}) {
		for list_idx in 0 ..< 2 {
			box := dui.Box {
				key     = u64(list_idx) + 1,
				width   = dui.grow(),
				height  = dui.grow(),
				gap     = 4,
				padding = dui.all(8),
				fill    = {235, 235, 240, 255},
				role    = .Group,
				label   = LISTS[list_idx],
			}
			if dui.column(ui, box) {
				for id in state.lists[list_idx] {
					drag_item(ui, id)
					dui.drag_source(ui, Drag_Item{id})
				}
			}
			if dropped, ok := dui.drop_target(ui, Drag_Item); ok {
				drag_move(&state.lists, dropped.id, list_idx)
			}
		}
		order_box := dui.Box {
			width   = dui.grow(),
			height  = dui.grow(),
			gap     = 4,
			padding = dui.all(8),
			role    = .Group,
			label   = LISTS[2],
		}
		if dui.reorder(ui, &state.reorder, order_box, {cancel_outside = true}) {
			for id, i in state.lists[2] {
				item_box := drag_item_box(id)
				if id % 2 == 1 do item_box.transform.rotate = DRAG_TURN
				if dui.reorder_item(ui, i, item_box) do dui.text(ui, fmt.tprintf("%d", id))
			}
		}
		dui.reorder_apply(&state.lists[2], state.reorder)
	}
	if dui.dialog(ui, &state.alert, {title = "Connection lost", alert = true}) {
		if dui.button(ui, "OK").clicked do state.alert = false
	}
}

drag_item_box :: proc(id: int) -> dui.Box {
	return {
		key = u64(id) + 100,
		width = dui.grow(),
		height = dui.fixed(30),
		padding = dui.all(5),
		fill = {255, 255, 255, 255},
		role = .Group,
		label = fmt.tprintf("Item %d", id),
	}
}

drag_item :: proc(ui: ^dui.UI, id: int) {
	if dui.box(ui, drag_item_box(id)) do dui.text(ui, fmt.tprintf("%d", id))
}

// An item the app has taken away since is not there to move.
drag_move :: proc(lists: ^Drag_Lists, id, to: int) -> bool {
	for &list, list_idx in lists {
		at, found := slice.linear_search(list[:], id)
		if !found do continue
		if list_idx == to do return false

		ordered_remove(&list, at)
		append(&lists[to], id)
		return true
	}
	return false
}

drag_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Drag_Model)(run.model)
	rng := &run.rng
	if run.blurred do return {}, false

	if !run.down {
		if !rng_chance(rng, 50) do return {}, false

		items := make([dynamic]dui.A11y_Node, context.temp_allocator)
		for node in fast(run).harness.out.a11y {
			if drag_item_id(node) > 0 && node.rect.h > 20 do append(&items, node)
		}
		if len(items) == 0 do return {}, false
		return aimed_at(run, .Press, rng_pick(rng, items[:])), true
	}

	if model.active && rng_chance(rng, 15) {
		return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	}
	if rng_chance(rng, 1) do return {kind = .App, value = DRAG_ALERT}, true
	kind := Action_Kind.Move
	switch rng_below(rng, 12) {
	case 0 ..< 7:
	case 7 ..< 11:
		kind = .Release
	case 11:
		return {kind = .Key, key = .Escape}, true
	}
	if rng_chance(rng, 15) do return aimed(run, kind), true
	if model.dragged == 0 do return {}, false

	list, ok := node_find(fast(run), .Group, rng_pick(rng, LISTS[:]))
	if !ok do return {}, false
	return aimed_at(run, kind, list), true
}

drag_item_id :: proc(node: dui.A11y_Node) -> int {
	PREFIX :: "Item "
	if node.role != .Group || len(node.label) <= len(PREFIX) || !node_shown(node) do return 0
	if node.label[:len(PREFIX)] != PREFIX do return 0

	id := 0
	for c in node.label[len(PREFIX):] do id = id * 10 + int(c - '0')
	return id
}

// An item cut short by the window is still taken from a little outside it, and which list a drop
// on the line between two belongs to is anyone's guess.
drag_allow :: proc(run: ^Run, action: Action, effect: Effect) -> bool {
	#partial switch action.kind {
	case .Press, .Release, .Click:
	case:
		return true
	}
	for node in fast(run).harness.out.a11y {
		if node.role != .Group || !node_shown(node) do continue

		// A turned item's bounds take in its corners and the empty space beside them, which grows
		// with its width.
		edge: f32 = 1
		if drag_item_id(node) % 2 == 1 do edge = node.rect.w * DRAG_TURN + 2
		reach := max(0, dui.MIN_TARGET - node.rect.h) / 2
		near_cut := reach > 0 && rect_has(rect_grown(node.rect, reach + 1), effect.pos)
		on_edge :=
			rect_has(rect_grown(node.rect, edge), effect.pos) &&
			!rect_has(rect_grown(node.rect, -edge), effect.pos)
		if near_cut || on_edge do return false
	}
	return true
}

drag_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Drag_Model)(run.model)
	model.reordered = false
	#partial switch action.kind {
	case .Press:
		model.dragged = 0
		model.active = false
		model.cancelled = false
		model.press = effect.pos
		for node in fast(run).harness.out.a11y {
			id := drag_item_id(node)
			if id > 0 && rect_has(node.rect, effect.pos) do model.dragged = id
		}
	case .Move:
		if run.down do drag_moves(model, effect.pos)
	case .Release:
		drag_moves(model, effect.pos)
		if model.dragged > 0 && model.active do drag_drops(run, model, effect.pos)
		model.dragged = 0
		model.active = false
	case .Cancel, .Blur:
		if model.active do count(run, "called off")
		model.dragged = 0
		model.active = false
	case .Key:
		if action.key == .Escape && model.active {
			count(run, "called off")
			model.dragged = 0
			model.active = false
		}
	case .App:
		if action.value >= DRAG_ALERT {
			// A modal dialog calls off the drag, and a press that could still become one.
			if model.active do count(run, "called off by a dialog")
			model.dragged = 0
			model.active = false
			return
		}
		drag_change(&model.lists, action.value)
		gone := model.active
		for list in model.lists {
			if slice.contains(list[:], model.dragged) do gone = false
		}
		if gone do count(run, "gone while dragged")
	}
}

drag_moves :: proc(model: ^Drag_Model, pos: dui.Vec2) {
	if model.dragged == 0 do return

	away := pos - model.press
	if away.x * away.x + away.y * away.y > 16 do model.active = true
}

drag_drops :: proc(run: ^Run, model: ^Drag_Model, pos: dui.Vec2) {
	if slice.contains(model.lists[2][:], model.dragged) {
		model.reordered = true
		return
	}
	for list_idx in 0 ..< 2 {
		list, ok := node_find(fast(run), .Group, LISTS[list_idx])
		if !ok || !rect_has(list.rect, pos) do continue
		if drag_move(&model.lists, model.dragged, list_idx) do count(run, "moved over")
		return
	}
	count(run, "dropped outside")
}

drag_check :: proc(run: ^Run, world: ^World) {
	model := (^Drag_Model)(run.model)
	state := (^Drag_State)(world.state)
	if model.reordered {
		// Any order will do, as long as the rest stay in theirs.
		_, only_one := drag_one_moved(model.lists[2][:], state.lists[2][:])
		RULE :: "a reorder moves one item"
		check(run, only_one, RULE, "%v from %v", state.lists[2][:], model.lists[2][:])
		if !slice.equal(model.lists[2][:], state.lists[2][:]) do count(run, "reordered")
		clear(&model.lists[2])
		append(&model.lists[2], ..state.lists[2][:])
		model.reordered = false
	}
	for list_idx in 0 ..< 3 {
		same := slice.equal(state.lists[list_idx][:], model.lists[list_idx][:])
		check(
			run,
			same,
			"no item is lost or doubled",
			"%s is %v, not %v",
			LISTS[list_idx],
			state.lists[list_idx][:],
			model.lists[list_idx][:],
		)
	}
	drag_check_paint(run, world)
	check(
		run,
		world.harness.ui.drag.active == model.active,
		"a drag is on while it should be",
		"it is %v",
		world.harness.ui.drag.active,
	)
}

drag_without :: proc(list: []int, id: int) -> []int {
	rest := make([dynamic]int, context.temp_allocator)
	for item in list {
		if item != id do append(&rest, item)
	}
	return rest[:]
}

// Whether taking one item out of both leaves the same.
drag_one_moved :: proc(before, after: []int) -> (int, bool) {
	if slice.equal(before, after) do return 0, true
	for id in before {
		if slice.equal(drag_without(before, id), drag_without(after, id)) do return id, true
	}
	return 0, false
}

// Each item but the one a drag hides is painted where the accessibility tree says it is, through
// the transforms around it.
drag_check_paint :: proc(run: ^Run, world: ^World) {
	window := dui.Rect{0, 0, world.harness.ui.size.x, world.harness.ui.size.y}
	painted := make([dynamic]dui.Rect, context.temp_allocator)
	worlds := make([dynamic]dui.Mat3, context.temp_allocator)
	append(&worlds, dui.MAT3_IDENTITY)
	for command in world.harness.out.commands {
		#partial switch command.kind {
		case .Transform_Begin:
			append(&worlds, dui.mat3_mul(worlds[len(worlds) - 1], command.mat))
		case .Transform_End:
			if len(worlds) > 1 do pop(&worlds)
		case .Rect:
			if command.color != {255, 255, 255, 255} || command.rect.h != 30 do continue

			bounds := dui.mat3_bounds(worlds[len(worlds) - 1], command.rect) or_continue
			append(&painted, dui.rect_intersect(bounds, window))
		}
	}

	hidden := 0
	if world.harness.ui.drag.active && world.harness.ui.drag.hide {
		hidden = (^Drag_Model)(run.model).dragged
	}
	for node in world.harness.out.a11y {
		id := drag_item_id(node)
		if id == 0 || id == hidden do continue

		found := false
		for bounds in painted {
			near := abs(bounds.x - node.rect.x) < 1 && abs(bounds.y - node.rect.y) < 1
			same_size := abs(bounds.w - node.rect.w) < 1 && abs(bounds.h - node.rect.h) < 1
			if near && same_size do found = true
		}
		check(run, found, "an item is painted where it is", "item %d at %v", id, node.rect)
	}
}
