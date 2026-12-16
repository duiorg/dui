package vopr

import dui "../../dui"
import "core:fmt"

// Boxes in boxes that the app adds, takes out and moves at will. Each has the parent the app
// gave it, sits where a plain layout puts it, and keeps its own state while it stays there.
RUNTIME_TREE := Scenario {
	name = "runtime_tree",
	size = {500, 420},
	weights = #partial{
		.Wait = 2,
		.Move = 1,
		.Press = 2,
		.Click = 6,
		.Key = 2,
		.Wheel = 6,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 2,
		.App = 8,
	},
	app = tree_app,
	create = proc(config: Config) -> rawptr {
		return tree_create(config)
	},
	model = proc(run: ^Run) -> rawptr {
		return tree_create(run.config)
	},
	generate = tree_generate,
	allow = tree_allow,
	predict = tree_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		_ = tree_change((^Tree_State)(world.state), action.value)
	},
	check = tree_check,
	sync = sizes_follow,
	minimums = {
		{"boxes added", 43},
		{"leaves added", 70},
		{"taken out", 28},
		{"moved", 44},
		{"clicks", 55},
		{"deep", 1},
	},
}

TREE_MOST :: 90

Tree_Node :: struct {
	id:       int,
	children: [dynamic]^Tree_Node,
	parent:   ^Tree_Node,
	leaf:     bool,
	dir:      dui.Dir,
	align:    dui.Align,
	gap:      int,
	pad:      int,
	size:     [2]int,
	memo:     bool,
	// The model's: how often this leaf was clicked since it got its place.
	clicks:   int,
	// The model's: where the layout below puts it.
	at:       [2]f32,
	measured: [2]f32,
}

Tree_State :: struct {
	root:    ^Tree_Node,
	last_id: int,
}

Leaf_Local :: struct {
	id:     int,
	clicks: int,
}

tree_create :: proc(config: Config) -> ^Tree_State {
	tree := new(Tree_State)
	tree.root = new(Tree_Node)
	tree.root.gap = 4
	tree.root.pad = 6
	if config.seed % 4 == 0 {
		// Starts deep, past what short names of nested boxes hold.
		into := tree.root
		for _ in 0 ..< 17 {
			tree.last_id += 1
			node := new(Tree_Node)
			node.id = tree.last_id
			node.parent = into
			node.pad = 1
			append(&into.children, node)
			into = node
		}
	}
	for value in 0 ..< 12 do _ = tree_change(tree, value * 7919 * 8 + value % 2)
	return tree
}

tree_list :: proc(node: ^Tree_Node, list: ^[dynamic]^Tree_Node) {
	append(list, node)
	for child in node.children do tree_list(child, list)
}

tree_depth :: proc(node: ^Tree_Node) -> int {
	depth := 0
	for above := node.parent; above != nil; above = above.parent do depth += 1
	return depth
}

// What a change is about: the box something goes into, and the node that is taken or moved.
tree_pick :: proc(tree: ^Tree_State, rng: ^Rng) -> (into, picked: ^Tree_Node, size: int) {
	all := make([dynamic]^Tree_Node, context.temp_allocator)
	tree_list(tree.root, &all)
	boxes := make([dynamic]^Tree_Node, context.temp_allocator)
	for node in all {
		if !node.leaf do append(&boxes, node)
	}
	// Half the time the newest box, so some branches grow deep.
	into = rng_pick(rng, boxes[:])
	if rng_chance(rng, 50) do into = boxes[len(boxes) - 1]
	return into, rng_pick(rng, all[:]), len(all)
}

tree_rng :: proc(value: int) -> Rng {
	return {u64(value) * 0x9e3779b97f4a7c15}
}

// Known gap: a box out of view keeps the size it last had there, so what changes inside one moves
// its neighbours only once it is back in view. Changes here go where boxes are built.
tree_allow :: proc(run: ^Run, action: Action, effect: Effect) -> bool {
	if action.kind != .App do return true

	rng := tree_rng(action.value)
	into, picked, _ := tree_pick((^Tree_State)(run.model), &rng)
	return tree_built(run, into) && (picked.parent == nil || tree_built(run, picked.parent))
}

tree_built :: proc(run: ^Run, node: ^Tree_Node) -> bool {
	_, built := node_find(fast(run), .Group, fmt.tprintf("Box %d", node.id))
	return built
}

tree_change :: proc(tree: ^Tree_State, value: int) -> string {
	rng := tree_rng(value)
	into, picked, size := tree_pick(tree, &rng)

	switch value % 8 {
	case 0 ..< 4:
		if size >= TREE_MOST do break

		tree.last_id += 1
		node := new(Tree_Node)
		node.id = tree.last_id
		node.parent = into
		node.leaf = value % 8 != 1
		if value % 8 == 3 do node.leaf = rng_chance(&rng, 50)
		node.dir = rng_pick(&rng, []dui.Dir{.Column, .Row})
		node.align = rng_pick(&rng, []dui.Align{.Start, .Center, .End})
		// Even, so nothing centred lands on half a pixel.
		node.gap = rng_range(&rng, 0, 4) * 2
		node.pad = rng_range(&rng, 1, 5)
		node.size = {rng_range(&rng, 15, 45) * 2, rng_range(&rng, 12, 22) * 2}
		node.memo = rng_chance(&rng, 25)
		inject_at(&into.children, rng_below(&rng, len(into.children) + 1), node)
		if tree_depth(node) > 18 do return "deep"
		if node.leaf do return "leaves added"
		return "boxes added"
	case 4:
		if picked == tree.root do break

		tree_take(picked)
		return "taken out"
	case 5:
		if len(into.children) < 2 do break

		child := into.children[len(into.children) - 1]
		pop(&into.children)
		inject_at(&into.children, 0, child)
		return "brothers reordered"
	case 6, 7:
		if picked == tree.root do break
		for above := into; above != nil; above = above.parent {
			if above == picked do return "left alone"
		}
		// It starts anew under another parent.
		if picked.parent != into do tree_forget(picked)
		tree_take(picked)
		picked.parent = into
		append(&into.children, picked)
		return "moved"
	}
	return "left alone"
}

tree_take :: proc(node: ^Tree_Node) {
	for child, i in node.parent.children {
		if child != node do continue

		ordered_remove(&node.parent.children, i)
		break
	}
}

tree_forget :: proc(node: ^Tree_Node) {
	node.clicks = 0
	for child in node.children do tree_forget(child)
}

tree_app :: proc(ui: ^dui.UI, data: rawptr) {
	tree := (^Tree_State)(data)
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}, horizontal = true, bars = .Hide) {
		tree_build(ui, tree.root)
	}
}

tree_build :: proc(ui: ^dui.UI, node: ^Tree_Node) {
	box := dui.Box {
		key = u64(node.id) + 1,
	}
	if node.leaf {
		box.width = dui.fixed(f32(node.size.x))
		box.height = dui.fixed(f32(node.size.y))
		box.clickable = true
		box.focusable = true
		box.role = .Button
		box.label = fmt.tprintf("Leaf %d", node.id)
		box.fill = {220, 230, 250, 255}
		if dui.box(ui, box) {
			local := dui.state(ui, Leaf_Local)
			local.id = node.id
			if dui.interact(ui, dui.current_id(ui)).clicked do local.clicks += 1
		}
		return
	}

	box.dir = node.dir
	box.align = node.align
	box.gap = f32(node.gap)
	box.padding = dui.all(f32(node.pad))
	box.role = .Group
	box.label = fmt.tprintf("Box %d", node.id)
	box.border = {180, 180, 190, 255}
	box.border_width = 1
	if node.memo {
		if dui.memo(ui, tree_hash(node), box) {
			for child in node.children do tree_build(ui, child)
		}
	} else if dui.box(ui, box) {
		for child in node.children do tree_build(ui, child)
	}
}

tree_hash :: proc(node: ^Tree_Node) -> u64 {
	hash := dui.mix(u64(node.id), u64(len(node.children)))
	for child in node.children do hash = dui.mix(hash, tree_hash(child))
	return hash
}

tree_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	if run.down || run.blurred do return {}, false

	if rng_chance(rng, 45) {
		for _ in 0 ..< 10 {
			action := Action {
				kind  = .App,
				value = rng_below(rng, 1 << 20),
			}
			if tree_allow(run, action, {}) do return action, true
		}
	}
	if rng_chance(rng, 15) {
		action := aimed(run, .Wheel)
		action.by = {rng_range(rng, -300, 300), 0}
		action.value = 1
		return action, true
	}
	return {}, false
}

tree_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	tree := (^Tree_State)(run.model)
	if action.kind == .App do count(run, tree_change(tree, action.value))
	if !effect.has_click do return

	all := make([dynamic]^Tree_Node, context.temp_allocator)
	tree_list(tree.root, &all)
	id := card_of(effect.clicks.label)
	for node in all {
		if node.id == id do node.clicks += 1
	}
	count(run, "clicks")
}

// Fixed leaves in boxes that fit them: simple enough to lay out here in a few lines.
tree_measure :: proc(node: ^Tree_Node) {
	if node.leaf {
		node.measured = {f32(node.size.x), f32(node.size.y)}
		return
	}
	main, cross := tree_axes(node)
	size: [2]f32
	for child, i in node.children {
		tree_measure(child)
		size[main] += child.measured[main]
		if i > 0 do size[main] += f32(node.gap)
		size[cross] = max(size[cross], child.measured[cross])
	}
	// The border sits inside the padding's edge and takes its own room.
	node.measured = size + f32(node.pad) * 2 + tree_border(node) * 2
}

tree_border :: proc(node: ^Tree_Node) -> f32 {
	return 0
}

tree_axes :: proc(node: ^Tree_Node) -> (main, cross: int) {
	if node.dir == .Row do return 0, 1
	return 1, 0
}

tree_place :: proc(node: ^Tree_Node, at: [2]f32) {
	node.at = at
	main, cross := tree_axes(node)
	inset := f32(node.pad) + tree_border(node)
	pen := at + inset
	inner := node.measured[cross] - inset * 2
	for child in node.children {
		child_at := pen
		spare := inner - child.measured[cross]
		#partial switch node.align {
		case .Center:
			child_at[cross] += spare / 2
		case .End:
			child_at[cross] += spare
		}
		tree_place(child, child_at)
		pen[main] += child.measured[main] + f32(node.gap)
	}
}

tree_check :: proc(run: ^Run, world: ^World) {
	tree := (^Tree_State)(run.model)
	tree_measure(tree.root)
	tree_place(tree.root, {})
	all := make([dynamic]^Tree_Node, context.temp_allocator)
	tree_list(tree.root, &all)
	wanted := make(map[int]^Tree_Node, context.temp_allocator)
	for node in all do wanted[node.id] = node

	nodes := world.harness.out.a11y
	offset: dui.Vec2
	for _, entry in world.harness.ui.states {
		if entry.type == dui.Scroll_State do offset = (^dui.Scroll_State)(entry.data).offset
	}
	window := dui.Rect{0, 0, world.harness.size.x, world.harness.size.y}
	built := 0
	for node in nodes {
		if node.role != .Group && node.role != .Button do continue

		id := card_of(node.label)
		model, ok := wanted[id]
		check(run, ok, "only the app's boxes are built", "%q", node.label)
		if run.failed do return

		built += 1
		if model != tree.root {
			parent := -1
			above := node.parent
			for above >= 0 && parent < 0 {
				up := nodes[above]
				if up.role == .Group do parent = card_of(up.label)
				above = up.parent
			}
			check(
				run,
				parent == model.parent.id,
				"a box has its parent",
				"%q is in %d, not %d",
				node.label,
				parent,
				model.parent.id,
			)
		}
		if !node_shown(node) do continue

		full := dui.Rect {
			model.at.x - offset.x,
			model.at.y - offset.y,
			model.measured.x,
			model.measured.y,
		}
		left := max(full.x, window.x)
		top := max(full.y, window.y)
		seen := dui.Rect {
			left,
			top,
			min(full.x + full.w, window.w) - left,
			min(full.y + full.h, window.h) - top,
		}
		check(
			run,
			rects_near(node.rect, seen),
			"a box is where a plain layout puts it",
			"%q is at %v, not %v",
			node.label,
			node.rect,
			seen,
		)
	}
	if !world.slow {
		for node in all {
			seen := dui.Rect {
				node.at.x - offset.x,
				node.at.y - offset.y,
				node.measured.x,
				node.measured.y,
			}
			in_view := seen.x + seen.w > 2 && seen.y + seen.h > 2
			in_view &&= seen.x < window.w - 2 && seen.y < window.h - 2
			if !in_view do continue

			role := dui.Role.Group
			name := fmt.tprintf("Box %d", node.id)
			if node.leaf {
				role = .Button
				name = fmt.tprintf("Leaf %d", node.id)
			}
			_, there := node_find(world, role, name)
			check(run, there, "what is in view is built", "%q at %v", name, seen)
		}
	}
	if world.slow {
		check(run, built == len(all), "every box is built", "%d of %d", built, len(all))
	}

	states := make(map[int]int, context.temp_allocator)
	for _, entry in world.harness.ui.states {
		if entry.type != Leaf_Local do continue

		local := (^Leaf_Local)(entry.data)
		check(run, local.id not_in states, "a box has one state", "leaf %d has two", local.id)
		check(run, local.id in wanted, "state goes with its box", "leaf %d is gone", local.id)
		states[local.id] = local.clicks
	}
	for node in all {
		if !node.leaf do continue
		check(
			run,
			states[node.id] == node.clicks,
			"a box keeps its state",
			"leaf %d has %d clicks, not %d",
			node.id,
			states[node.id],
			node.clicks,
		)
	}
}
