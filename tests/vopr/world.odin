package vopr

import dui "../../dui"
import dt "../../dui/testing"
import "core:math"
import "core:mem"
import "core:strings"

// More builds than any one step should need: a burst of keys takes one each.
MAX_BUILDS :: 64
TICK :: 0.016
WAKE_SLACK :: 0.002
// Frames an endless animation gets at 60 Hz in one wait before they come further apart.
SMOOTH_FRAMES :: 60

// One running copy of the app. A run drives two with the same input: the fast one as apps run
// it, and the slow one with culling and memo off, which must show the same.
World :: struct {
	harness:   dt.Harness,
	run:       ^Run,
	state:     rawptr,
	// What the app allocates; freed as a whole, so cases and example apps need no clean-up.
	app_arena: mem.Dynamic_Arena,
	slow:      bool,
	// What it read out since the last step was checked.
	announced: [dynamic]string,
	// The accessibility tree as the host last sent it.
	a11y_sent: u64,
}

world_app :: proc(ui: ^dui.UI, data: rawptr) {
	world := (^World)(data)
	ui.cull_disabled = world.slow
	ui.check_skips = world.slow
	context.allocator = mem.dynamic_arena_allocator(&world.app_arena)
	world.run.scenario.app(ui, world.state)
}

world_start :: proc(run: ^Run, world: ^World, slow: bool) {
	world.run = run
	world.slow = slow
	world.announced = make([dynamic]string, run.allocator)
	mem.dynamic_arena_init(&world.app_arena)
	{
		context.allocator = mem.dynamic_arena_allocator(&world.app_arena)
		world.state = run.scenario.create(run.config)
	}
	dt.start(
		&world.harness,
		world_app,
		world,
		{f32(run.config.size.x), f32(run.config.size.y)},
		run.config.platform,
	)
	world.harness.ui.styles.motion = f32(run.config.motion)
	world.harness.ui.system.forced_colors = run.config.forced
	world.a11y_sent = a11y_full_hash(world.harness.out.a11y)
	digest_build(run, world)
	world_frame(run, world)
}

world_stop :: proc(world: ^World) {
	dt.stop(&world.harness)
	mem.dynamic_arena_destroy(&world.app_arena)
}

// Builds until dui asks for no more, as a host does, so what is checked is what a user would see.
world_frame :: proc(run: ^Run, world: ^World) {
	if run.failed do return

	harness := &world.harness
	ui := &harness.ui
	for _ in 0 ..< MAX_BUILDS {
		dui.frame_begin(ui, harness.size, harness.time)
		world_app(ui, world)
		harness.out = dui.frame_end(ui)
		digest_build(run, world)
		run.builds += 1
		for message in harness.out.announce {
			append(&world.announced, strings.clone(message.text, run.allocator))
		}
		if !run.scenario.solo do check_output(run, world)
		if run.failed do return
		catching_up := ui.reruns > 0 && harness.out.next_frame
		if !harness.out.rerun && !catching_up do break
	}
	harness.frames += 1
	if run.scenario.solo {
		solo_settles(run, world)
		return
	}

	check(
		run,
		!harness.out.rerun,
		"a frame settles",
		"still rebuilding after %d builds",
		MAX_BUILDS,
	)
	check(run, ui.reruns == 0, "a frame settles", "dui gave up after %d rebuilds", ui.reruns)
}

// Lets time pass up to `until`, running only the frames dui asked for. Then a frame nothing
// asked for must change nothing: an app that waits to be woken would have missed the change.
world_wait :: proc(run: ^Run, world: ^World, until: f64) {
	harness := &world.harness
	smooth := 0
	for !run.failed {
		next := harness.out.wake_at
		if harness.out.next_frame {
			step := TICK
			if smooth > SMOOTH_FRAMES do step = 0.25
			smooth += 1
			next = harness.time + step
		}
		if next <= harness.time || next > until do break

		harness.time = next
		world_frame(run, world)
	}
	if run.failed do return

	harness.time = max(harness.time, until)
	// Wakes come a little after the moment they are for.
	wake_at := harness.out.wake_at
	due := wake_at > 0 && wake_at <= harness.time + WAKE_SLACK
	// Between two frames of an animation.
	if run.scenario.motion > 0 && wake_at > 0 && wake_at <= harness.time + TICK do due = true
	if due || harness.out.next_frame {
		world_frame(run, world)
	} else {
		check_idle(run, world, "nothing changes without a wake")
	}
}

world_tick :: proc(world: ^World) {
	world.harness.time += TICK
}

// What is on screen at a point: the topmost clickable node of the accessibility tree that holds
// it. Worked out from the tree rather than dui's hit list, so the two check each other.
hit_at :: proc(world: ^World, pos: dui.Vec2) -> (hit: dui.A11y_Node, found, clear: bool) {
	clear = true
	nodes := world.harness.out.a11y
	layers := make([]int, len(nodes), context.temp_allocator)
	depths := make([]int, len(nodes), context.temp_allocator)
	top, top_depth := -1, 0
	for node, node_idx in nodes {
		layers[node_idx] = -1
		if node.parent >= 0 {
			layers[node_idx] = layers[node.parent]
			depths[node_idx] = depths[node.parent]
		}
		#partial switch node.role {
		case .Menu, .Popover, .Dialog:
		case:
			continue
		}
		layers[node_idx] = node_idx
		depths[node_idx] += 1
		outside := !rect_has(rect_grown(node.rect, 2), pos)
		if outside || !node_shown(node) do continue
		if !rect_has(rect_grown(node.rect, -2), pos) do clear = false
		if depths[node_idx] >= top_depth {
			top = node_idx
			top_depth = depths[node_idx]
		}
	}
	for node, node_idx in nodes {
		// A menu or a dialog covers what is under it.
		if layers[node_idx] != top do continue
		if node.role == .Scroll_Bar && rect_has(node.rect, pos) {
			// It comes and goes as the pointer nears it, and what is under it takes the click then.
			if found do clear = false
		}
		if !node.clickable || node.rect.w <= 0 || node.rect.h <= 0 do continue

		if rect_has(rect_shrunk(node.rect), pos) {
			hit = node
			found = true
		} else if rect_has(rect_reach(node.rect), pos) {
			// Rounded corners and the extra reach of small targets: too close to call.
			clear = false
		}
	}
	return hit, found, clear
}

rect_has :: proc(rect: dui.Rect, pos: dui.Vec2) -> bool {
	return pos.x >= rect.x && pos.y >= rect.y && pos.x < rect.x + rect.w && pos.y < rect.y + rect.h
}

rect_grown :: proc(rect: dui.Rect, by: f32) -> dui.Rect {
	return {rect.x - by, rect.y - by, rect.w + by * 2, rect.h + by * 2}
}

@(private = "file")
rect_shrunk :: proc(rect: dui.Rect) -> dui.Rect {
	// Past the corners of a round button: (1 - 1/√2) / 2 of it.
	inset := dui.Vec2{rect.w, rect.h} * 0.15
	return {rect.x + inset.x, rect.y + inset.y, rect.w - inset.x * 2, rect.h - inset.y * 2}
}

@(private = "file")
rect_reach :: proc(rect: dui.Rect) -> dui.Rect {
	grow := dui.Vec2 {
		max(0, dui.MIN_TARGET - rect.w) / 2 + 1,
		max(0, dui.MIN_TARGET - rect.h) / 2 + 1,
	}
	return {rect.x - grow.x, rect.y - grow.y, rect.w + grow.x * 2, rect.h + grow.y * 2}
}

node_shown :: proc(node: dui.A11y_Node) -> bool {
	return node.rect.w > 0 && node.rect.h > 0
}

node_find :: proc(
	world: ^World,
	role: dui.Role,
	label: string,
	nth := 0,
) -> (
	dui.A11y_Node,
	bool,
) {
	seen := 0
	for node in world.harness.out.a11y {
		if node.role != role || node.label != label || !node_shown(node) do continue
		if seen == nth do return node, true
		seen += 1
	}
	return {}, false
}

node_by_id :: proc(world: ^World, id: dui.Id) -> (dui.A11y_Node, bool) {
	for node in world.harness.out.a11y {
		if node.id == id do return node, true
	}
	return {}, false
}

// Which of the nodes on screen with the same role and label this one is.
node_nth :: proc(world: ^World, wanted: dui.A11y_Node) -> int {
	nth := 0
	for node in world.harness.out.a11y {
		if node.id == wanted.id do return nth
		if node.role == wanted.role && node.label == wanted.label && node_shown(node) do nth += 1
	}
	return -1
}

// The same, counting the ones out of view: ask the slow copy, which builds them all.
node_place :: proc(world: ^World, wanted: dui.A11y_Node) -> int {
	place := 0
	for node in world.harness.out.a11y {
		if node.id == wanted.id do return place
		if node.role == wanted.role && node.label == wanted.label do place += 1
	}
	return -1
}

node_focused :: proc(world: ^World) -> (dui.A11y_Node, bool) {
	for node in world.harness.out.a11y {
		if .Focused in node.states do return node, true
	}
	return {}, false
}

// Whether a field holds text an input method has not committed yet.
composing :: proc(world: ^World) -> bool {
	node, ok := node_focused(world)
	return ok && node.marked != ""
}

near :: proc(a, b: f32, slack: f32 = 0.6) -> bool {
	return math.abs(a - b) <= slack
}
