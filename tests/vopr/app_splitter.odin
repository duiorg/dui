package vopr

import dui "../../dui"

// Two split panes, dragged, stepped with keys and closed. The sizes are worked out from the
// pointer and the keys alone.
SPLITTER := Scenario {
	name = "splitter",
	size = {600, 400},
	weights = #partial{
		.Wait = 2,
		.Move = 3,
		.Press = 5,
		.Click = 2,
		.Key = 6,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
	},
	keys = {.Tab, .Left, .Right, .Up, .Down, .Home, .End, .Enter, .Escape},
	app = split_app,
	create = proc(config: Config) -> rawptr {
		return new_clone(Split_Sizes{side = 150, bottom = 100})
	},
	model = proc(run: ^Run) -> rawptr {
		return new_clone(Split_Model{sizes = {side = 150, bottom = 100}})
	},
	generate = split_generate,
	predict = split_predict,
	check = split_check,
	minimums = {
		{"drags", 59},
		{"drags stopped at a limit", 8},
		{"drags taken back", 7},
		{"steps", 501},
		{"closes", 2},
	},
}

SIDE :: "Side bar"
BOTTOM :: "Log"
SIDE_MIN :: 100
SIDE_MAX :: 300
BOTTOM_MIN :: 60
BOTTOM_MAX :: 200

Split_Sizes :: struct {
	side:   f32,
	bottom: f32,
	closed: bool,
}

Split_Model :: struct {
	using sizes: Split_Sizes,
	from:        Split_Sizes,
	press:       dui.Vec2,
	press_time:  f64,
	dragged:     string,
	cancelled:   bool,
	// A quick second press may count as a double click, which the splitter decides.
	unsure:      bool,
}

split_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Split_Sizes)(data)
	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if !state.closed {
			split_pane(
				ui,
				{
					width = dui.fixed(state.side),
					height = dui.grow(),
					clip = true,
					role = .Group,
					label = "Left",
				},
			)
		}
		dui.splitter(
			ui,
			&state.side,
			{
				label = SIDE,
				min = SIDE_MIN,
				max = SIDE_MAX,
				default = 150,
				collapsed = &state.closed,
			},
		)
		if dui.column(ui, {width = dui.grow(), height = dui.grow(), clip = true}) {
			split_pane(
				ui,
				{width = dui.grow(), height = dui.grow(), role = .Group, label = "Main"},
			)
			dui.splitter(
				ui,
				&state.bottom,
				{
					label = BOTTOM,
					min = BOTTOM_MIN,
					max = BOTTOM_MAX,
					default = 100,
					horizontal = true,
					secondary = true,
					step = 7,
				},
			)
			split_pane(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(state.bottom),
					role = .Group,
					label = "Bottom",
				},
			)
		}
	}
}

split_pane :: proc(ui: ^dui.UI, box: dui.Box, loc := #caller_location) {
	if dui.box(ui, box, loc = loc) {}
}

split_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Split_Model)(run.model)
	rng := &run.rng
	if run.down && model.dragged != "" {
		size := fast(run).harness.size
		switch rng_below(rng, 10) {
		case 0 ..< 6:
			return {kind = .Move, at = {rng_below(rng, int(size.x)), rng_below(rng, int(size.y))}},
				true
		case 6:
			// All the way to the left, which closes the side bar.
			return {kind = .Move, at = {rng_below(rng, 40), rng_below(rng, int(size.y))}}, true
		case 7:
			return {kind = .Key, key = .Escape}, true
		}
		return {kind = .Release}, true
	}
	if !run.down && !run.blurred && rng_chance(rng, 30) {
		// Mostly late enough not to be a double click, whose drag the model leaves to dui.
		quick := fast(run).harness.time - model.press_time < 1
		if quick && rng_chance(rng, 80) do return {kind = .Wait, ms = 1000}, true
		if node, ok := target_pick(run, .Separator); ok do return aimed_at(run, .Press, node), true
	}
	return {}, false
}

split_set_side :: proc(model: ^Split_Model, value: f32, closed: bool) {
	model.side = clamp(value, SIDE_MIN, SIDE_MAX)
	model.closed = closed
}

split_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Split_Model)(run.model)
	now := fast(run).harness.time
	if !run.down do model.unsure = false
	#partial switch action.kind {
	case .Press, .Click:
		hit, found, _ := hit_at(fast(run), effect.pos)
		model.dragged = ""
		if found && hit.role == .Separator {
			// The label lives in the frame that showed it.
			model.dragged = SIDE
			if hit.label == BOTTOM do model.dragged = BOTTOM
			model.unsure = now - model.press_time < 1 && action.kind == .Press
			count(run, "drags")
		}
		model.from = model.sizes
		model.press = effect.pos
		model.press_time = now
		model.cancelled = model.unsure
		if action.kind == .Click do model.dragged = ""
	case .Move:
		if run.down && !model.cancelled do split_drag(run, model, effect.pos)
	case .Release:
		if !model.cancelled do split_drag(run, model, effect.pos)
		model.dragged = ""
	case .Cancel, .Blur:
		model.dragged = ""
	case .Key:
		split_key(run, model, action)
	}
}

split_drag :: proc(run: ^Run, model: ^Split_Model, pos: dui.Vec2) {
	if pos == run.pointer do return

	moved := pos - model.press
	switch model.dragged {
	case SIDE:
		wanted := model.from.side + moved.x
		if wanted < SIDE_MIN / 2 {
			split_set_side(model, model.from.side, true)
			count(run, "closes")
		} else {
			split_set_side(model, wanted, false)
			if wanted != model.side do count(run, "drags stopped at a limit")
		}
	case BOTTOM:
		wanted := model.from.bottom - moved.y
		model.bottom = clamp(wanted, BOTTOM_MIN, BOTTOM_MAX)
	}
}

split_key :: proc(run: ^Run, model: ^Split_Model, action: Action) {
	if run.down && model.dragged != "" && action.key == .Escape && !model.cancelled {
		model.sizes = model.from
		model.cancelled = true
		count(run, "drags taken back")
		return
	}
	node, focused := node_focused(fast(run))
	if !focused || node.role != .Separator do return
	if action.mods - {.Shift} != {} do return

	steps: f32 = 1
	if action.mods == {.Shift} do steps = 5
	before := model.sizes
	switch node.label {
	case SIDE:
		#partial switch action.key {
		case .Left:
			split_set_side(model, model.side - 10 * steps, false)
		case .Right:
			split_set_side(model, model.side + 10 * steps, false)
		case .Home:
			if steps == 1 do split_set_side(model, SIDE_MIN, false)
		case .End:
			if steps == 1 do split_set_side(model, SIDE_MAX, false)
		case .Enter:
			if steps == 1 do model.closed = !model.closed
		}
	case BOTTOM:
		// It sizes the pane after it, so up makes that one larger.
		wanted := model.bottom
		#partial switch action.key {
		case .Up:
			wanted += 7 * steps
		case .Down:
			wanted -= 7 * steps
		case .Home:
			if steps == 1 do wanted = BOTTOM_MIN
		case .End:
			if steps == 1 do wanted = BOTTOM_MAX
		}
		model.bottom = clamp(wanted, BOTTOM_MIN, BOTTOM_MAX)
	}
	if before != model.sizes do count(run, "steps")
}

split_check :: proc(run: ^Run, world: ^World) {
	model := (^Split_Model)(run.model)
	state := (^Split_Sizes)(world.state)
	if model.unsure {
		// Either the drag goes on or the default came back; only the range is sure.
		if world == fast(run) do model.sizes = state^
		in_range := model.side >= SIDE_MIN && model.side <= SIDE_MAX
		in_range &&= model.bottom >= BOTTOM_MIN && model.bottom <= BOTTOM_MAX
		check(run, in_range, "the panes keep to their limits", "%v", state^)
	}
	RULE :: "the panes follow the pointer and the keys"
	same := near(state.side, model.side, 0.01) && near(state.bottom, model.bottom, 0.01)
	check(run, same && state.closed == model.closed, RULE, "%v, not %v", state^, model.sizes)

	left, left_shown := node_find(world, .Group, "Left")
	main, main_shown := node_find(world, .Group, "Main")
	if left_shown && world.harness.size.x > SIDE_MAX + 20 {
		check(
			run,
			near(left.rect.w, model.side, PIXEL),
			RULE,
			"the side bar is %v wide",
			left.rect.w,
		)
		if main_shown {
			between := main.rect.x - (left.rect.x + left.rect.w)
			check(
				run,
				near(between, dui.SPLITTER_HIT, PIXEL),
				RULE,
				"%v between the panes",
				between,
			)
		}
	}
	check(
		run,
		left_shown == !model.closed || world.harness.size.x < SIDE_MAX,
		RULE,
		"closed is %v",
		model.closed,
	)
}
