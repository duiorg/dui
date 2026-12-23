package vopr

// An app nobody wrote: each seed makes up a UI from dui's widgets (random_widgets.odin) with
// options picked at random (random_options.odin), uses it as any other app is used, and goes on
// changing it. It knows nothing of what a widget should do, only what every UI must keep to: the
// rules in solo.odin, and two about values in random_check.
//
// Each change is an App action in words, so a saved scenario holds the whole UI, and the reducer
// takes it apart like any other:
//   add 5 3 slider              node 5, a slider in node 3; -1 is the window
//   set 5 options.min 1e8       one value of what the app passes it
//   reset 5 options.min         back to what it starts with
//   raise 5                     after its siblings
//   drop 5

import dui "../../dui"
import dt "../../dui/testing"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:strconv"
import "core:strings"

RANDOM := Scenario {
	name = "random",
	size = {420, 360},
	steps = 60,
	seeds = 120,
	motion = 1,
	solo = true,
	weights = #partial{
		.Wait = 3,
		.Move = 5,
		.Press = 2,
		.Click = 6,
		.Key = 5,
		.Type = 2,
		.Compose = 1,
		.Wheel = 6,
		.Resize = 2,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 2,
		.A11y_Set = 1,
	},
	keys = {
		.Tab,
		.Tab,
		.Enter,
		.Space,
		.Up,
		.Up,
		.Down,
		.Down,
		.Left,
		.Right,
		.Right,
		.Page_Up,
		.Page_Down,
		.Home,
		.End,
		.Escape,
		.Backspace,
		.Menu,
	},
	app = random_app,
	create = proc(config: Config) -> rawptr {
		widgets_init()
		return new(Random_Ui)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Random_Model)
	},
	generate = random_generate,
	apply = random_apply,
	predict = random_predict,
	check = random_check,
	sync = random_sync,
}

RANDOM_LONG_TEXT :: "1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n13\n14\n15\n16"

// With this value a Click is one of the right button.
RIGHT_BUTTON :: 2

Random_Node :: struct {
	ui:     ^Random_Ui,
	number: int,
	parent: int,
	widget: ^Widget,
	args:   rawptr,
	// Its place among its siblings.
	place:  int,
	// What it last built.
	shown:  dui.Id,
	// The fields set so far, by path.
	fields: [dynamic]string,
	// The edit that last changed it or what is in it, and the last one it was built after.
	edited: int,
	built:  int,
}

Random_Ui :: struct {
	nodes: [dynamic]^Random_Node,
	edits: int,
}

Random_Model :: struct {
	started:     bool,
	next_number: int,
	// Edits still to come, the next one first.
	queue:       [dynamic]string,
	// Fields set for a while only.
	passing:     [dynamic]Random_Passing,
	// A seed's habits.
	only_boxes:  bool,
	// How often a kind of widget is left out, in percent, and what picks those: a few kinds that
	// meet again and again go further than one of each.
	kinds_out:   int,
	kinds_salt:  u64,
	hostile:     int,
	most_fields: int,
	in_play:     int,
	salt:        u64,
	number:      f64,
	disables:    int,
	edits:       int,
	// The node that changes most, by number; -1 until there is one.
	favourite:   int,
	// Before the action, by node number.
	before:      map[int]Random_Before,
	stepped:     dui.Key,
}

Random_Passing :: struct {
	edit:  string,
	steps: int,
}

Random_Before :: struct {
	locked: bool,
	values: u64,
	steps:  bool,
	value:  f64,
}

random_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Random_Ui)(data)
	harness := (^dt.Harness)(ui.host.user)
	if OPTION_PICTURE not_in harness.images do harness.images[OPTION_PICTURE] = {40, 30}

	random_children_of(ui, state, -1)
	dui.toasts(ui)
}

random_children :: proc(ui: ^dui.UI, node: ^Random_Node) {
	random_children_of(ui, node.ui, node.number)
}

@(private = "file")
random_children_of :: proc(ui: ^dui.UI, state: ^Random_Ui, parent: int) {
	place := 0
	for node in state.nodes {
		if node.parent != parent do continue

		dui.scope(ui, node.number + 1)
		node.place = place
		node.widget.call(node.widget.build, ui, node)
		node.shown = ui.last_id
		skipped := len(ui.cull_items) > 0 && ui.cull_items[len(ui.cull_items) - 1].id == node.shown
		if !skipped do node.built = state.edits
		place += 1
	}
}

// What the parts inside a node are built from, for a memo around them.
random_hash :: proc(node: ^Random_Node) -> u64 {
	hash := u64(1)
	for child in node.ui.nodes {
		if child.parent != node.number do continue

		hash = dui.mix(hash, u64(child.number))
		hash = option_hash(child.args, child.widget.args, hash)
		hash = dui.mix(hash, random_hash(child))
	}
	return hash
}

random_find :: proc(state: ^Random_Ui, number: int) -> ^Random_Node {
	for node in state.nodes {
		if node.number == number do return node
	}
	return nil
}

@(private = "file")
random_args :: proc(widget: ^Widget) -> rawptr {
	args, _ := mem.alloc(max(widget.args.size, 1), 16)
	for edit in widget.defaults {
		edit := edit
		edit.value, _ = strings.replace_all(edit.value, "_", " ", context.temp_allocator)
		ok := option_set({args, widget.args}, edit, nil)
		fmt.assertf(ok, "%s has no %s to set to %q", widget.name, edit.path, edit.value)
	}
	return args
}

@(private = "file")
random_apply :: proc(run: ^Run, world: ^World, action: Action) {
	run.extreme ||= option_extreme(action.text)
	run.lasts ||= option_lasts(action.text)
	run.unheard ||= strings.has_suffix(action.text, "clickable true")
	context.allocator = mem.dynamic_arena_allocator(&world.app_arena)
	if !random_edit((^Random_Ui)(world.state), action.text) {
		check(run, false, "an edit names what dui has", "%q", action.text)
	}
	run.extreme ||= random_tip_closes_itself((^Random_Ui)(world.state))
}

// A modal in a tooltip takes the focus that keeps the tooltip open, which closes both, and so on.
@(private = "file")
random_tip_closes_itself :: proc(state: ^Random_Ui) -> bool {
	for node in state.nodes {
		if !random_flag(node, "options.modal") do continue
		for at := node; at != nil; at = random_find(state, at.parent) {
			if at.widget.name == "interactive_tooltip" do return true
		}
	}
	return false
}

// False for an edit that can't be made in any UI. One to a node that isn't there does nothing,
// so that a reduced scenario may leave the node out.
@(private = "file")
random_edit :: proc(state: ^Random_Ui, text: string) -> bool {
	rest := text
	verb := strings.split_iterator(&rest, " ") or_return
	number := random_number_next(&rest) or_return
	node := random_find(state, number)
	random_edited(state, node)
	if verb == "add" {
		parent := random_number_next(&rest) or_return
		found := widget_find(rest)
		if found == nil do return false
		if node != nil || (parent >= 0 && random_find(state, parent) == nil) do return true

		node = new(Random_Node)
		node^ = {
			ui     = state,
			number = number,
			parent = parent,
			widget = found,
			args   = random_args(found),
		}
		append(&state.nodes, node)
		random_edited(state, node)
		return true
	}
	if node == nil do return true

	args := Option_Place{node.args, node.widget.args}
	switch verb {
	case "set":
		path := strings.split_iterator(&rest, " ") or_return
		@(static) looked_in: ^Random_Ui
		looked_in = state
		id_of :: proc(number: int) -> dui.Id {
			named := random_find(looked_in, number)
			if named == nil do return 0
			return named.shown
		}
		return option_set(args, {path, rest}, id_of)
	case "reset":
		return option_reset(args, {random_args(node.widget), node.widget.args}, rest)
	case "raise":
		for other, i in state.nodes {
			if other != node do continue

			ordered_remove(&state.nodes, i)
			append(&state.nodes, node)
			break
		}
		return true
	case "drop":
		random_drop(state, number)
		return true
	}
	return false
}

@(private = "file")
random_edited :: proc(state: ^Random_Ui, node: ^Random_Node) {
	state.edits += 1
	for at := node; at != nil; at = random_find(state, at.parent) do at.edited = state.edits
}

// What is edited out of view keeps the size it had until the UI is at rest.
@(private = "file")
random_sync :: proc(run: ^Run) {
	world := fast(run)
	for node in (^Random_Ui)(world.state).nodes {
		if node.edited <= node.built do continue

		count(run, "sizes caught up")
		// Else it is in what isn't open.
		if len(world.harness.ui.cull_items) > 0 do sizes_check_due(run)
		world.harness.ui.full_next = true
		world_frame(run, world)
		world_frame(run, world)
		return
	}
}

@(private = "file")
random_number_next :: proc(rest: ^string) -> (number: int, ok: bool) {
	word := strings.split_iterator(rest, " ") or_return
	return strconv.parse_int(word)
}

@(private = "file")
random_drop :: proc(state: ^Random_Ui, number: int) {
	for i := len(state.nodes) - 1; i >= 0; i -= 1 {
		if i < len(state.nodes) && state.nodes[i].number == number do ordered_remove(&state.nodes, i)
	}
	for {
		child := -1
		for node in state.nodes {
			if node.parent == number do child = node.number
		}
		if child < 0 do break
		random_drop(state, child)
	}
}

@(private = "file")
random_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Random_Model)(run.model)
	rng := &run.rng
	context.allocator = run.allocator
	if !model.started {
		model.started = true
		random_start(run, model)
	}
	for &passing in model.passing do passing.steps -= 1
	if len(model.queue) == 0 {
		for passing, i in model.passing {
			if passing.steps > 0 do continue

			append(&model.queue, passing.edit)
			unordered_remove(&model.passing, i)
			break
		}
	}
	if len(model.queue) == 0 && rng_chance(rng, model.edits) do random_change(run, model)
	if len(model.queue) > 0 {
		text := model.queue[0]
		ordered_remove(&model.queue, 0)
		return {kind = .App, text = text, burst = len(model.queue) > 0}, true
	}

	focus, focused := node_focused(fast(run))
	if focused && .Has_Menu in focus.states && !run.blurred && rng_chance(rng, 12) {
		return {kind = .Key, key = .Menu}, true
	}
	if focused && !run.blurred && rng_chance(rng, 12) {
		STEPS := []dui.Key{.Up, .Up, .Down, .Left, .Right, .Enter, .Space}
		return {kind = .Key, key = rng_pick(rng, STEPS)}, true
	}
	if !run.down && !run.blurred && rng_chance(rng, 8) {
		if target, ok := random_menu_target(run); ok {
			click := aimed_at(run, .Click, target)
			click.value = RIGHT_BUTTON
			return click, true
		}
	}
	// What is open over the page is what a user goes on with.
	if !run.down && rng_chance(rng, 50) {
		if target, ok := random_popup_target(run); ok do return aimed_at(run, .Click, target), true
	}
	return {}, false
}

// What a menu opens on, mostly, by the right button or, when it has focus, the keyboard.
@(private = "file")
random_menu_target :: proc(run: ^Run) -> (dui.A11y_Node, bool) {
	found := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in fast(run).harness.out.a11y {
		if .Has_Menu in node.states && node_shown(node) && node.rect.w >= 4 do append(&found, node)
	}
	if len(found) == 0 || rng_chance(&run.rng, 25) do return target_pick(run)
	return rng_pick(&run.rng, found[:]), true
}

// A control in a popup that shows, if there is one.
@(private = "file")
random_popup_target :: proc(run: ^Run) -> (dui.A11y_Node, bool) {
	nodes := fast(run).harness.out.a11y
	found := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in nodes {
		if !node.clickable || !node_shown(node) do continue

		for at := node.parent; at >= 0; at = nodes[at].parent {
			#partial switch nodes[at].role {
			case .Menu, .Popover, .Dialog, .Listbox:
				append(&found, node)
				at = 0
			}
		}
	}
	if len(found) == 0 do return {}, false
	return rng_pick(&run.rng, found[:]), true
}

@(private = "file")
random_start :: proc(run: ^Run, model: ^Random_Model) {
	rng := &run.rng
	model.only_boxes = rng_chance(rng, 40)
	model.kinds_out = rng_pick(rng, []int{0, 70, 90})
	model.kinds_salt = rng_next(rng)
	// Once an app passes one, its pictures no longer count, so most never do.
	model.hostile = rng_pick(rng, []int{0, 0, 0, 25})
	model.most_fields = rng_pick(rng, []int{2, 3, 8, 15})
	model.in_play = rng_pick(rng, []int{100, 40, 20})
	if model.in_play < 100 do model.most_fields *= 2
	model.salt = rng_next(rng)
	model.number = rng_pick(rng, OPTION_HOSTILE_NUMBERS)
	model.edits = rng_pick(rng, []int{20, 40, 60})
	model.favourite = -1

	// What was added so far, as the app will have it.
	plan: Random_Ui
	// Most apps have more than fits in the window.
	if rng_chance(rng, 50) {
		page := random_node(model, &plan, nil, widget_find("long"))
		random_queue(model, "set %d at %d", page.number, rng_pick(rng, []int{0, 2, 15, 20, 39}))
	}
	if model.salt % 8 == 0 do random_panel(run, model, &plan)
	for _ in 0 ..< rng_range(rng, 1, 12) do random_add(run, model, &plan)
}

// A panel that scrolls, with a text in it that scrolls too, as an inspector has. Picked one by one,
// a text longer than its area hardly ever ends up in a scroll area that has somewhere to go.
@(private = "file")
random_panel :: proc(run: ^Run, model: ^Random_Model, plan: ^Random_Ui) {
	rng := &run.rng
	panel := random_node(model, plan, nil, widget_find("scroll"))
	random_queue(model, "set %d box.height.kind Fixed", panel.number)
	random_queue(model, "set %d box.height.value %d", panel.number, rng_range(rng, 120, 340))
	area := random_node(model, plan, panel, widget_find("text_area"))
	random_queue(model, "set %d text %s", area.number, RANDOM_LONG_TEXT)
	random_queue(model, "set %d options.rows %d", area.number, rng_range(rng, 1, 5))
	random_node(model, plan, panel, widget_find("long"))
}

@(private = "file")
random_change :: proc(run: ^Run, model: ^Random_Model) {
	rng := &run.rng
	state := (^Random_Ui)(fast(run).state)
	if len(state.nodes) == 0 || rng_chance(rng, 15) {
		plan := Random_Ui {
			nodes = make([dynamic]^Random_Node, context.temp_allocator),
		}
		append(&plan.nodes, ..state.nodes[:])
		random_add(run, model, &plan)
		return
	}

	model.disables = 15
	node := random_find(state, model.favourite)
	// What was just used, or what it is in, changes next, as when a click starts something.
	if used := random_used(run, state); used != nil && rng_chance(rng, 50) do node = used
	if node == nil || rng_chance(rng, 50) do node = rng_pick(rng, state.nodes[:])
	model.favourite = node.number
	switch rng_below(rng, 10) {
	case 0:
		random_queue(model, "drop %d", node.number)
	case 1:
		random_queue(model, "raise %d", node.number)
	case 2, 3:
		if len(node.fields) > 0 do random_queue(model, "reset %d %s", node.number, rng_pick(rng, node.fields[:]))
	case:
		path := random_field(run, model, node, state)
		if path == "" do return
		append(&node.fields, path)
		// Options come and go while a widget is in use, as one disabled while something loads.
		if rng_chance(rng, 50) {
			reset := fmt.aprintf("reset %d %s", node.number, path)
			append(&model.passing, Random_Passing{reset, rng_range(rng, 1, 6)})
		}
	}
}

// The node the last action went to, or one of those around it.
@(private = "file")
random_used :: proc(run: ^Run, state: ^Random_Ui) -> ^Random_Node {
	nodes := fast(run).harness.out.a11y
	target := fast(run).harness.ui.hot
	if run.last.kind == .Key || target == 0 do target = fast(run).harness.ui.focus
	found: ^Random_Node
	for node in nodes {
		if node.id != target do continue

		for at := node; found == nil; at = nodes[at.parent] {
			for known in state.nodes {
				if known.shown == at.id do found = known
			}
			if at.parent < 0 do break
		}
		break
	}
	for found != nil && rng_chance(&run.rng, 40) {
		around := random_find(state, found.parent)
		if around == nil do break
		found = around
	}
	return found
}

@(private = "file")
random_queue :: proc(model: ^Random_Model, format: string, args: ..any) {
	append(&model.queue, fmt.aprintf(format, ..args))
}

// A widget that fits somewhere in the UI, and where only certain widgets go, some of those.
@(private = "file")
random_add :: proc(run: ^Run, model: ^Random_Model, plan: ^Random_Ui) {
	rng := &run.rng
	parents := make([dynamic]^Random_Node, context.temp_allocator)
	for node in plan.nodes {
		if node.widget.holds != .None do append(&parents, node)
	}
	parent: ^Random_Node
	if len(parents) > 0 && rng_chance(rng, 75) {
		parent = rng_pick(rng, parents[:])
		// Deeper more often than wider.
		if rng_chance(rng, 50) do parent = parents[len(parents) - 1]
	}
	random_add_in(run, model, plan, parent, 0)
}

@(private = "file")
random_node :: proc(model: ^Random_Model, plan: ^Random_Ui, parent: ^Random_Node, widget: ^Widget) -> ^Random_Node {
	node := new(Random_Node)
	node.number = model.next_number
	node.parent = -1
	if parent != nil do node.parent = parent.number
	node.widget = widget
	model.next_number += 1
	append(&plan.nodes, node)
	random_queue(model, "add %d %d %s", node.number, node.parent, widget.name)
	return node
}

@(private = "file")
random_add_in :: proc(run: ^Run, model: ^Random_Model, plan: ^Random_Ui, parent: ^Random_Node, depth: int) {
	rng := &run.rng
	place := Widget_Place.Page
	if parent != nil do place = parent.widget.holds
	all := make([dynamic]^Widget, context.temp_allocator)
	fitting := make([dynamic]^Widget, context.temp_allocator)
	for &known, i in WIDGETS {
		if known.place != place do continue
		if place == .Page && model.only_boxes && !random_boxy(&known) do continue
		append(&all, &known)
		if int(dui.mix(model.kinds_salt, u64(i)) % 100) < model.kinds_out do continue
		// What holds the rest, most of all; the many ways to draw one's own, least.
		weight := 2
		if known.holds != .None && place != .Page do weight = 4
		if random_has_box(&known) do weight = 1
		if random_has_box(&known) && known.holds != .None do weight = 4
		for _ in 0 ..< weight do append(&fitting, &known)
	}

	if len(fitting) == 0 do fitting = all
	node := random_node(model, plan, parent, rng_pick(rng, fitting[:]))
	for _ in 0 ..< rng_range(rng, 0, model.most_fields) do random_field(run, model, node, plan)
	// A box that paints nothing looks right wherever it ends up.
	if random_has_box(node.widget) && rng_chance(rng, 50) {
		random_queue(model, "set %d box.border.%d 255", node.number, rng_range(rng, 0, 2))
		random_queue(model, "set %d box.border.3 255", node.number)
		random_queue(model, "set %d box.border_width 2", node.number)
	}

	needs_its_own := node.widget.holds != .None && node.widget.holds != .Page
	if needs_its_own && depth < 4 {
		for _ in 0 ..< rng_range(rng, 1, 3) do random_add_in(run, model, plan, node, depth + 1)
	}
}

// What layout and painting are made of, without the widgets.
@(private = "file")
random_boxy :: proc(widget: ^Widget) -> bool {
	if widget.name == "text" || widget.name == "button" || widget.name == "rows" do return true

	return random_has_box(widget)
}

@(private = "file")
random_has_box :: proc(widget: ^Widget) -> bool {
	args := option_info(widget.args).variant.(^runtime.Type_Info_Struct)
	return args.field_count > 0 && args.names[0] == "box"
}

// Queues setting one field of what the app passes the widget; returns the path to the field.
@(private = "file")
random_field :: proc(run: ^Run, model: ^Random_Model, node: ^Random_Node, plan: ^Random_Ui) -> string {
	rng := &run.rng
	args := node.widget.args
	fields := option_info(args).variant.(^runtime.Type_Info_Struct)
	if fields.field_count == 0 do return ""

	maker := Option_Maker {
		rng     = rng,
		hostile = model.hostile,
		in_play = model.in_play,
		salt    = model.salt,
		number  = model.number,
		disables = model.disables,
		nodes   = make([dynamic]int, context.temp_allocator),
		edits   = make([dynamic]Option_Edit, context.temp_allocator),
	}
	for other in plan.nodes do append(&maker.nodes, other.number)

	path: string
	last := int(fields.field_count) - 1
	nested := fields.names[last] == "options" && rng_chance(rng, 75)
	if nested {
		path = option_field_random(&maker, fields.types[last], "options")
	} else {
		path = option_field_random(&maker, args, "")
	}
	for edit in maker.edits do random_queue(model, "set %d %s %s", node.number, edit.path, edit.value)
	return strings.clone(path)
}

// Rules every UI keeps to, whatever is in it.

@(private = "file")
random_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Random_Model)(run.model)
	clear(&model.before)
	model.stepped = .None
	if action.kind == .Key && action.mods == {} do model.stepped = action.key
	for node in (^Random_Ui)(fast(run).state).nodes {
		before: Random_Before
		// Building it for the first time may put a value in its range.
		if _, built := dui.prev_get(&fast(run).harness.ui, node.shown); built {
			before.locked = random_flag(node, "options.disabled") || random_flag(node, "options.read_only")
		}
		if before.locked do before.values = random_values_hash(node)
		if .Steps in node.widget.rules {
			before.value = random_number(node, "value")
			lowest := random_number(node, "options.min")
			highest := random_number(node, "options.max")
			before.steps = random_number(node, "options.step") > 0
			// With its text cleared, a step starts from there.
			focused, _ := node_focused(fast(run))
			before.steps &&= focused.role != .Spin_Button || focused.value != ""
			// Out of its range, a step brings it in, whichever way that is.
			before.steps &&= lowest < highest && before.value >= lowest && before.value <= highest
		}
		model.before[node.number] = before
	}
}

@(private = "file")
random_check :: proc(run: ^Run, world: ^World) {
	model := (^Random_Model)(run.model)
	for node in (^Random_Ui)(world.state).nodes {
		before := model.before[node.number] or_continue
		name := node.widget.name
		if before.locked {
			same := random_values_hash(node) == before.values
			check(run, same, "what is disabled keeps its value", "%s %d", name, node.number)
		}
		if before.steps {
			value := random_number(node, "value")
			steps_right := true
			if model.stepped == .Up do steps_right = value >= before.value
			if model.stepped == .Down do steps_right = value <= before.value
			check(run, steps_right, "Up never lowers a number, nor Down raises it", "%s went from %v to %v on %v", name, before.value, value, model.stepped)
		}
	}
}

// What dui can write to: all the app hands it but the settings, which it gets a copy of and the
// test itself goes on changing.
@(private = "file")
random_values_hash :: proc(node: ^Random_Node) -> u64 {
	fields := option_info(node.widget.args).variant.(^runtime.Type_Info_Struct)
	hash: u64
	for i in 0 ..< int(fields.field_count) {
		if fields.names[i] == "options" || fields.names[i] == "box" do continue

		field := rawptr(uintptr(node.args) + fields.offsets[i])
		hash = option_hash(field, fields.types[i], hash)
	}
	return hash
}

@(private = "file")
random_flag :: proc(node: ^Random_Node, path: string) -> bool {
	at, ok := option_at({node.args, node.widget.args}, path)
	return ok && at.info.id == bool && (^bool)(at.data)^
}

@(private = "file")
random_number :: proc(node: ^Random_Node, path: string) -> f64 {
	at, ok := option_at({node.args, node.widget.args}, path)
	if !ok do return 0
	if at.info.size == 4 do return f64((^f32)(at.data)^)
	return (^f64)(at.data)^
}
