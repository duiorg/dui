package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"

// An editor's toolbar over a list of layers: icon buttons with tooltips, a split button with a
// menu, a popover that adds a layer, a help button with an interactive tooltip, a spinner while
// saving, toasts that go after their time and one with an Undo, and a floating panel with an svg.
// Layers are added, taken out and moved by buttons and by a server.
TOOLBAR := Scenario {
	name = "toolbar",
	size = {640, 480},
	steps = 120,
	weights = #partial{
		.Wait = 6,
		.Move = 4,
		.Press = 1,
		.Click = 10,
		.Key = 4,
		.Type = 2,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 3,
		.App = 2,
	},
	keys = {.Tab, .Enter, .Space, .Escape, .Down, .Up, .F6},
	app = layers_app,
	create = proc(config: Config) -> rawptr {
		state := new(Layers_State)
		for _ in 0 ..< 3 do layers_add(state, "")
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Layers_Model)
	},
	generate = layers_generate,
	predict = layers_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		layers_change((^Layers_State)(world.state), action.value)
	},
	check = layers_check,
	minimums = {
		{"toasts made", 26},
		{"toasts timed out", 14},
		{"toasts seen before their time", 156},
		{"popovers opened", 19},
		{"layers moved", 32},
		{"spinners seen", 118},
		{"tooltips seen", 54},
	},
}

LAYERS_MAX :: 8
LAYERS_SAVE_TIME :: 1.5
LAYERS_SAVED_TOAST :: 2.0
LAYERS_UNDO_TOAST :: 3.0
LAYERS_TIP_GRACE :: 1.5
LAYERS_NAMES := []string{"Sky", "Hills", "Trees", "House", "Road", "Cloud", "Sun", "Lake"}
LAYERS_TIPS := []string {
	"Add a layer",
	"Delete the last layer",
	"Opens the guide",
	"Insert a named layer",
}
LAYERS_LOGO :: `<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><circle cx="12" cy="12" r="9" fill="#2563eb"/><path d="M7 13l3 3 7-7" stroke="#fff" stroke-width="2" fill="none"/></svg>`

Layers_Layer :: struct {
	key:  u64,
	name: string,
}

Layers_State :: struct {
	layers:      [dynamic]Layers_Layer,
	next_key:    u64,
	insert_open: bool,
	insert_name: strings.Builder,
	busy_until:  f64,
	saves:       int,
	guides:      int,
	deleted:     Maybe(Layers_Layer),
	deleted_at:  int,
	undo_key:    u64,
}

Layers_Toast :: struct {
	message:  string,
	// Its time started between made and made_by: after a wait, the check can't see when.
	made:     f64,
	made_by:  f64,
	duration: f64,
	// The window lost focus, or the pointer or keyboard was on a toast: its time stood still.
	paused:   bool,
	// Its time started: one that doesn't fit waits, its time not started, until room frees.
	seen:     bool,
	gone:     bool,
}

Layers_Model :: struct {
	// Messages the step's clicks make, which take their time once seen.
	making:     [dynamic]Layers_Toast,
	toasts:     [dynamic]Layers_Toast,
	insert:     Maybe(bool),
	move:       string,
	move_by:    int,
	order:      [dynamic]string,
	// The tooltip the last step showed, and the last time one may have been shown.
	tip:        string,
	tip_at:     f64,
	checked_at: f64,
	resized:    bool,
}

layers_add :: proc(state: ^Layers_State, name: string) {
	if len(state.layers) >= LAYERS_MAX do return

	state.next_key += 1
	layer_name := name
	if layer_name == "" {
		layer_name = fmt.aprintf(
			"%s %d",
			LAYERS_NAMES[int(state.next_key) % len(LAYERS_NAMES)],
			state.next_key,
		)
	}
	// Names stay unique, so the screen says which layer is which.
	for layer in state.layers {
		if layer.name == layer_name {
			layer_name = fmt.aprintf("%s %d", layer_name, state.next_key)
			break
		}
	}
	append(&state.layers, Layers_Layer{state.next_key, layer_name})
}

layers_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Layers_State)(data)
	// Past the clock's start, as a real host's clock starts near 0: no tip yet is no grace.
	ui.styles.tooltip.grace = LAYERS_TIP_GRACE
	busy := ui.time < state.busy_until
	if busy do dui.wake(ui, state.busy_until)

	if dui.column(ui, {padding = dui.all(10), gap = 10, width = dui.grow(), height = dui.grow()}) {
		bar := dui.Box {
			dir     = .Row,
			gap     = 6,
			align   = .Center,
			wrap    = true,
			row_gap = 6,
			width   = dui.grow(),
			role    = .Toolbar,
			label   = "Editor",
		}
		if dui.box(ui, bar) {
			if dui.icon_button(ui, .Plus, "New layer").clicked do layers_add(state, "")
			dui.tooltip(ui, LAYERS_TIPS[0])
			if dui.icon_button(ui, .Minus, "Delete layer", {disabled = len(state.layers) == 0}).clicked {
				layers_delete(ui, state, len(state.layers) - 1)
			}
			dui.tooltip(ui, LAYERS_TIPS[1])

			action, more := dui.split_button(ui, "Save", {icon = .Check, action_disabled = busy})
			if action.clicked do layers_save(ui, state, "Saved")
			if dui.menu(ui, more) {
				if dui.menu_item(ui, "Save a copy") do layers_save(ui, state, "Copy saved")
				if dui.menu_item(ui, "Save all") do layers_save(ui, state, "All saved")
			}
			if busy do dui.spinner(ui, {label = "Saving"})

			if dui.button(ui, "Insert", {variant = .Outline}).clicked {
				state.insert_open = !state.insert_open
			}
			if dui.popover(
				ui,
				&state.insert_open,
				{label = "Insert layer", width = dui.fixed(220)},
			) {
				dui.field(
					ui,
					&state.insert_name,
					{label = "Layer name", placeholder = "Name", width = dui.grow()},
				)
				if dui.button(ui, "Add", {variant = .Primary}).clicked {
					name := strings.clone(strings.to_string(state.insert_name))
					layers_add(state, name)
					strings.builder_reset(&state.insert_name)
					state.insert_open = false
				}
			}
			dui.tooltip(ui, LAYERS_TIPS[3])

			dui.icon_button(ui, .Search, "Help")
			if dui.interactive_tooltip(ui, LAYERS_TIPS[2]) {
				if dui.link(ui, "Read the guide").clicked do state.guides += 1
			}
		}

		if dui.column(ui, {gap = 4, width = dui.fixed(360), role = .Region, label = "Layers"}) {
			for layer, i in state.layers {
				dui.scope(ui, int(layer.key))
				row := dui.Box {
					dir     = .Row,
					gap     = 6,
					align   = .Center,
					padding = {8, 4, 8, 4},
					width   = dui.grow(),
					radius  = 6,
					fill    = {244, 244, 245, 255},
					role    = .Group,
					label   = layer.name,
				}
				if dui.box(ui, row) {
					dui.icon(ui, .Grip, 14)
					dui.svg(ui, LAYERS_LOGO, {width = dui.fixed(16), height = dui.fixed(16)})
					dui.text(ui, layer.name, {width = dui.grow()})
					up := fmt.tprintf("Move %s up", layer.name)
					down := fmt.tprintf("Move %s down", layer.name)
					if dui.icon_button(ui, .Chevron_Up, up, {size = .Icon, disabled = i == 0}).clicked {
						layers_swap(state, i, i - 1)
					}
					last := i == len(state.layers) - 1
					if dui.icon_button(ui, .Chevron_Down, down, {size = .Icon, disabled = last}).clicked {
						layers_swap(state, i, i + 1)
					}
				}
			}
		}
	}

	if dui.floating_panel(ui, {title = "Summary", at = {420, 300}}) {
		if dui.column(ui, {padding = dui.all(10), gap = 6}) {
			dui.svg(ui, LAYERS_LOGO, {width = dui.fixed(24), height = dui.fixed(24), alt = "Logo"})
			dui.text(ui, fmt.tprintf("%d layers", len(state.layers)))
			dui.text(ui, fmt.tprintf("%d saves", state.saves))
		}
	}

	key, acted := dui.toasts(ui)
	if acted && key == state.undo_key {
		if layer, ok := state.deleted.?; ok {
			inject_at(&state.layers, min(state.deleted_at, len(state.layers)), layer)
			state.deleted = nil
		}
	}
}

layers_swap :: proc(state: ^Layers_State, a, b: int) {
	if a < 0 || b < 0 || a >= len(state.layers) || b >= len(state.layers) do return
	state.layers[a], state.layers[b] = state.layers[b], state.layers[a]
}

layers_save :: proc(ui: ^dui.UI, state: ^Layers_State, message: string) {
	state.saves += 1
	state.busy_until = ui.time + LAYERS_SAVE_TIME
	dui.toast(ui, fmt.tprintf("%s %d", message, state.saves), {duration = LAYERS_SAVED_TOAST})
}

layers_delete :: proc(ui: ^dui.UI, state: ^Layers_State, at: int) {
	if at < 0 || at >= len(state.layers) do return

	state.deleted = state.layers[at]
	state.deleted_at = at
	ordered_remove(&state.layers, at)
	state.undo_key += 1
	message := fmt.tprintf("Deleted %s", state.deleted.?.name)
	dui.toast(ui, message, {action = "Undo", duration = LAYERS_UNDO_TOAST, key = state.undo_key})
}

layers_change :: proc(state: ^Layers_State, value: int) {
	pick := value / 8
	switch value % 8 {
	case 0, 1, 2:
		layers_add(state, "")
	case 3, 4:
		if len(state.layers) > 0 do ordered_remove(&state.layers, pick % len(state.layers))
	case 5, 6:
		if len(state.layers) < 2 do break
		from := pick % len(state.layers)
		layer := state.layers[from]
		ordered_remove(&state.layers, from)
		inject_at(&state.layers, pick / 9 % (len(state.layers) + 1), layer)
	case 7:
		if len(state.layers) > 0 {
			layer := &state.layers[pick % len(state.layers)]
			layer.name = fmt.aprintf(
				"%s %d",
				LAYERS_NAMES[pick / 3 % len(LAYERS_NAMES)],
				layer.key,
			)
		}
	}
}

layers_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	if rng_chance(rng, 6) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if rng_chance(rng, 8) {
		// Long enough for a toast to go, or a tooltip to come.
		return {kind = .Wait, ms = rng_pick(rng, []int{300, 900, 2100, 3200})}, true
	}
	if rng_chance(rng, 18) {
		labels := []string {
			"New layer",
			"Delete layer",
			"Save",
			"Save options",
			"Insert",
			"Help",
			"Add",
			"Undo",
		}
		label := rng_pick(rng, labels)
		if node, ok := node_find(fast(run), .Button, label); ok {
			kind := Action_Kind.Click
			if rng_chance(rng, 30) do kind = .Move
			return aimed_at(run, kind, node), true
		}
	}
	return {}, false
}

// Whether the pointer or the keyboard is on a toast, or the window is in the background.
layers_toasts_held :: proc(run: ^Run, world: ^World) -> bool {
	if run.blurred do return true

	// As toasts go, the stack moves under a pointer resting anywhere over it.
	stack: dui.Rect
	for node in world.harness.out.a11y {
		if node.role != .Status || !node_shown(node) do continue
		if stack == {} {
			stack = node.rect
		} else {
			stack = dui.rect_union(stack, node.rect)
		}
	}
	if stack != {} && rect_has(rect_grown(stack, 2), run.pointer) do return true
	focused, ok := node_focused(world)
	return ok && focused.label == "Undo"
}

layers_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Layers_Model)(run.model)
	world := fast(run)
	clear(&model.making)
	model.insert = nil
	model.move = ""
	model.resized = action.kind == .Resize
	if layers_toasts_held(run, world) {
		for &toast in model.toasts do toast.paused = true
	}
	// Escape or F6 on a toast's action acts on it outside the model.
	if action.kind == .Key && (action.key == .Escape || action.key == .F6) {
		for &toast in model.toasts do toast.paused = true
	}

	// A toast lies over the floating panel, which the hit test here doesn't know.
	#partial switch action.kind {
	case .Click, .Press, .Release, .Move, .A11y_Press:
		for node in world.harness.out.a11y {
			if node.role != .Status || !node_shown(node) do continue
			if rect_has(rect_grown(node.rect, 2), effect.pos) || effect.target.label == "Undo" {
				for &toast in model.toasts do toast.paused = true
			}
		}
	}
	if !effect.has_click || popup_open(world) || layers_covered(world, action, effect) do return

	clicked := effect.clicks
	#partial switch clicked.role {
	case .Button:
		switch clicked.label {
		case "Insert":
			model.insert = true
			count(run, "popovers opened")
		case "Save":
			// The split button's action half is the group's first button.
			state := (^Layers_State)(world.state)
			append(
				&model.making,
				Layers_Toast {
					message = fmt.aprintf("Saved %d", state.saves + 1),
					duration = LAYERS_SAVED_TOAST,
				},
			)
		case "Delete layer":
			state := (^Layers_State)(world.state)
			if len(state.layers) == 0 do break
			name := state.layers[len(state.layers) - 1].name
			append(
				&model.making,
				Layers_Toast {
					message = fmt.aprintf("Deleted %s", name),
					duration = LAYERS_UNDO_TOAST,
				},
			)
		case "Undo":
			for &toast in model.toasts do toast.paused = true
		}
		if strings.has_prefix(clicked.label, "Move ") {
			model.move_by = 1
			if strings.has_suffix(clicked.label, " up") do model.move_by = -1
			name := clicked.label[len("Move "):strings.last_index_byte(clicked.label, ' ')]
			model.move = strings.clone(name)
			clear(&model.order)
			for node in nodes_inside(slow(run), .Region, "Layers", .Group) {
				append(&model.order, strings.clone(node.label))
			}
			count(run, "layers moved")
		}
	}
}

// Toasts, tooltips and the floating panel lie over the page, which the hit test here doesn't know.
layers_covered :: proc(world: ^World, action: Action, effect: Effect) -> bool {
	#partial switch action.kind {
	case .Click, .Press, .Release:
	case:
		return false
	}
	for node in world.harness.out.a11y {
		if !node_shown(node) do continue

		#partial switch node.role {
		case .Status, .Dialog:
			if rect_has(rect_grown(node.rect, 2), effect.pos) do return true
		case .Tooltip:
			// Where an interactive tooltip's box reaches, around its text and link, isn't known.
			return true
		}
	}
	return false
}

layers_check :: proc(run: ^Run, world: ^World) {
	state := (^Layers_State)(world.state)
	model := (^Layers_Model)(run.model)
	now := world.harness.time
	nodes := world.harness.out.a11y

	// What the app holds is on screen.
	SHOWN :: "the editor shows the app's state"
	// The fast copy leaves out layers below the window.
	groups := nodes_inside(world, .Region, "Layers", .Group)
	if world.slow {
		check(
			run,
			len(groups) == len(state.layers),
			SHOWN,
			"%d layers shown, not %d",
			len(groups),
			len(state.layers),
		)
	}
	next := 0
	for group in groups {
		found := false
		for next < len(state.layers) && !found {
			found = state.layers[next].name == group.label
			next += 1
		}
		check(run, found, SHOWN, "layer %q is out of place", group.label)
	}
	if run.failed do return
	_, spinning := node_find(world, .Progress_Bar, "Saving")
	busy := now < state.busy_until
	check(run, spinning == busy, SHOWN, "the spinner shows %v while busy %v", spinning, busy)
	if spinning && !world.slow do count(run, "spinners seen")
	_, popover := node_find(world, .Popover, "Insert layer")
	check(
		run,
		popover == state.insert_open,
		SHOWN,
		"the popover shows %v while open %v",
		popover,
		state.insert_open,
	)
	summary := fmt.tprintf("%d layers", len(state.layers))
	_, summed := node_find(world, .Static_Text, summary)
	check(
		run,
		summed || !node_find_any(world, .Dialog, "Summary"),
		SHOWN,
		"the panel doesn't say %q",
		summary,
	)
	tip_shown := ""
	for node in nodes {
		if node.role != .Tooltip || !node_shown(node) || node.label == "" do continue

		known := false
		for tip in LAYERS_TIPS do known ||= tip == node.label
		check(run, known, SHOWN, "a tooltip says %q", node.label)
		if !world.slow do count(run, "tooltips seen")
		tip_shown = node.label
	}
	if run.failed do return

	// A move gets no time to wait out a tip's delay, so a tip it brings must come in the grace
	// after another one.
	if !world.slow {
		lone_move := run.last.kind == .Move && now - model.checked_at <= 2 * TICK
		if lone_move && tip_shown != "" && tip_shown != model.tip {
			grace := world.harness.ui.styles.tooltip.grace
			in_grace := model.tip_at > 0 && now - model.tip_at <= grace
			check(run, in_grace, "a tooltip waits its delay", "%q came at once", tip_shown)
		}

		// A tip seen may last into the next step, and any other step may show and hide one
		// unseen.
		first_check := run.last == {}
		if tip_shown != "" || (!lone_move && !first_check) do model.tip_at = now
		model.tip = strings.clone(tip_shown, run.allocator)
		model.checked_at = now
	}
	if run.failed do return

	CLICKED :: "a click does what it says"
	if wanted, ok := model.insert.?; ok {
		check(run, popover == wanted, CLICKED, "the popover is open %v", popover)
	}
	if model.move != "" && len(model.order) == len(groups) && world.slow {
		wanted := make([dynamic]string, context.temp_allocator)
		append(&wanted, ..model.order[:])
		for name, i in wanted {
			to := i + model.move_by
			if name != model.move || to < 0 || to >= len(wanted) do continue
			wanted[i], wanted[to] = wanted[to], wanted[i]
			break
		}
		for group, i in groups {
			check(
				run,
				group.label == wanted[i],
				CLICKED,
				"layer %d is %q, not %q",
				i,
				group.label,
				wanted[i],
			)
		}
	}

	// Toasts come when made and go when their time is up. The slow copy's check sees them second.
	if world.slow do return
	for &toast in model.making {
		toast.made = now
		toast.made_by = now
		append(&model.toasts, toast)
		count(run, "toasts made")
	}
	clear(&model.making)
	if layers_toasts_held(run, world) {
		for &toast in model.toasts do toast.paused = true
	}
	TIMED :: "a toast shows for its time"
	stack := 0
	for node in nodes {
		if node.role == .Status && layers_toast_in_window(world, node) do stack += 1
	}
	for &toast in model.toasts {
		if toast.gone do continue

		shown := false
		for node in nodes {
			if node.role == .Status && node.label == toast.message && layers_toast_in_window(world, node) {
				shown = true
			}
		}
		// Behind others it waits; with room freed since the last check, it may have come and gone.
		if !shown && !toast.seen && stack > 0 {
			toast.made = now
			continue
		}
		if !toast.seen do toast.made_by = now
		toast.seen = true
		age := now - toast.made
		if !shown && (toast.paused || age >= toast.duration) {
			toast.gone = true
			if !toast.paused do count(run, "toasts timed out")
			continue
		}
		if toast.paused do continue
		// A window made smaller has room for fewer: the ones that no longer fit wait again.
		if !shown && model.resized && stack > 0 {
			toast.paused = true
			continue
		}
		if age < toast.duration - 0.05 {
			check(
				run,
				shown,
				TIMED,
				"%q is gone after %.2f s of %.2f",
				toast.message,
				age,
				toast.duration,
			)
			if shown do count(run, "toasts seen before their time")
		} else if now - toast.made_by > toast.duration + 0.05 {
			check(
				run,
				!shown,
				TIMED,
				"%q still shows after %.2f s of %.2f",
				toast.message,
				now - toast.made_by,
				toast.duration,
			)
		}
	}
}

layers_toast_in_window :: proc(world: ^World, node: dui.A11y_Node) -> bool {
	window := dui.Rect{0, 0, world.harness.size.x, world.harness.size.y}
	return node_shown(node) && dui.rect_intersect(node.rect, window) == node.rect
}

node_find_any :: proc(world: ^World, role: dui.Role, label: string) -> bool {
	_, ok := node_find(world, role, label)
	return ok
}
