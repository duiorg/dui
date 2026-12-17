package vopr

import dui "../../dui"

// A seed's habits. Each seed leans to some actions and leaves others out, so a batch has fast
// typists and people who only resize, not a hundred average users.
Swarm :: struct {
	weights:    [Action_Kind]int,
	// How often the pointer goes for a control rather than any point.
	aim:        int,
	burst:      int,
	// An idle check after every so many steps.
	idle_every: int,
	wait_long:  int,
}

TEXTS := []string {
	"a",
	"b",
	"Z",
	"1",
	" ",
	"é",
	"milk",
	"call mum",
	"日本",
	"👨‍👩‍👧",
	"é",
	"שלום",
}

KEYS := []dui.Key {
	.Tab,
	.Enter,
	.Space,
	.Escape,
	.Left,
	.Right,
	.Up,
	.Down,
	.Home,
	.End,
	.Backspace,
}

swarm_pick :: proc(run: ^Run) -> Swarm {
	rng := &run.rng
	swarm: Swarm
	for weight, kind in run.scenario.weights {
		swarm.weights[kind] = weight * rng_range(rng, 1, 8)
		// Waiting always stays in, or nothing would ever finish.
		if kind != .Wait && rng_chance(rng, 20) do swarm.weights[kind] = 0
	}
	if swarm.weights[.Click] + swarm.weights[.A11y_Press] + swarm.weights[.Key] == 0 {
		swarm.weights[.Click] = 8
	}
	swarm.aim = rng_pick(rng, []int{50, 85, 98})
	swarm.burst = rng_pick(rng, []int{0, 20, 70})
	swarm.idle_every = rng_pick(rng, []int{1, 2, 5})
	swarm.wait_long = rng_pick(rng, []int{5, 25, 60})
	return swarm
}

config_pick :: proc(scenario: ^Scenario, seed: u64) -> Config {
	rng := Rng{seed ~ 0x5eed}
	platform := rng_pick(&rng, []dui.Platform{.Mac, .Mac, .Windows, .Linux})
	return {
		scenario = scenario.name,
		seed = seed,
		platform = platform,
		size = scenario.size,
		motion = scenario.motion,
		forced = platform == .Windows && !scenario.by_color && rng_chance(&rng, 50),
	}
}

action_next :: proc(run: ^Run) -> Action {
	if run.scenario.generate != nil {
		if action, ok := run.scenario.generate(run); ok do return action
	}
	return action_any(run)
}

action_any :: proc(run: ^Run) -> Action {
	rng := &run.rng
	if run.down {
		switch rng_below(rng, 10) {
		case 0 ..< 5:
			return aimed(run, .Move)
		case 5 ..< 8:
			// Mostly where it went down; sometimes over something else.
			if rng_chance(rng, 70) do return {kind = .Release}
			return aimed(run, .Release)
		}
	}
	if run.blurred && rng_chance(rng, 50) do return {kind = .Activate}

	weights := swarm_weights(run)
	kind := Action_Kind(rng_weighted(rng, weights[:]))
	action := Action {
		kind  = kind,
		burst = rng_chance(rng, run.swarm.burst),
	}
	switch kind {
	case .Wait:
		action.ms = rng_range(rng, 1, 120)
		if rng_chance(rng, run.swarm.wait_long) do action.ms = rng_range(rng, 200, 4000)
	case .Move, .Press, .Release, .Click:
		aim := aimed(run, kind)
		aim.burst = action.burst
		return aim
	case .A11y_Press:
		node, ok := target_pick(run)
		if !ok do return {kind = .Wait, ms = 16}
		return aimed_at(run, .A11y_Press, node)
	case .A11y_Set:
		node, ok := target_pick(run, .Slider)
		if !ok do return {kind = .Wait, ms = 16}
		set := aimed_at(run, .A11y_Set, node)
		set.at = {}
		set.value = rng_range(rng, int(node.min) - 10, int(node.max) + 10)
		return set
	case .Key, .Key_Down, .Key_Up:
		keys := run.scenario.keys
		if len(keys) == 0 do keys = KEYS
		action.key = rng_pick(rng, keys)
		if action.key == .Tab && rng_chance(rng, 30) do action.mods = {.Shift}
	case .Type, .Compose:
		action.text = rng_pick(rng, TEXTS)
		if kind == .Compose && rng_chance(rng, 20) do action.text = ""
	case .Wheel:
		aim := aimed(run, .Wheel)
		aim.by = {0, rng_range(rng, -400, 400)}
		if rng_chance(rng, 40) do aim.value = 1
		return aim
	case .Resize:
		size := run.scenario.size
		action.by = {
			rng_range(rng, size.x * 4 / 10, size.x * 14 / 10),
			rng_range(rng, size.y * 4 / 10, size.y * 14 / 10),
		}
	case .App:
		action.value = rng_below(rng, 1 << 20)
	case .Blur, .Activate, .Cancel:
	}
	return action
}

@(private = "file")
swarm_weights :: proc(run: ^Run) -> [len(Action_Kind)]int {
	weights: [len(Action_Kind)]int
	for weight, kind in run.swarm.weights do weights[int(kind)] = weight
	return weights
}

target_pick :: proc(run: ^Run, role := dui.Role.None) -> (dui.A11y_Node, bool) {
	nodes := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in fast(run).harness.out.a11y {
		if node.rect.w < 4 || node.rect.h < 4 || node.role == .Window do continue
		if role != .None && node.role != role do continue
		if role == .None && !node.clickable && .Focusable not_in node.states do continue

		append(&nodes, node)
	}
	if len(nodes) == 0 do return {}, false
	return rng_pick(&run.rng, nodes[:]), true
}

aimed_at :: proc(run: ^Run, kind: Action_Kind, node: dui.A11y_Node) -> Action {
	rng := &run.rng
	return {
		kind = kind,
		role = node.role,
		label = node.label,
		nth = node_nth(fast(run), node),
		at = {rng_range(rng, 16, 84), rng_range(rng, 16, 84)},
	}
}

aimed :: proc(run: ^Run, kind: Action_Kind) -> Action {
	if rng_chance(&run.rng, run.swarm.aim) {
		if node, ok := target_pick(run); ok do return aimed_at(run, kind, node)
	}
	size := fast(run).harness.size
	x := rng_below(&run.rng, int(size.x))
	y := rng_below(&run.rng, int(size.y))
	return {kind = kind, at = {x, y}}
}
