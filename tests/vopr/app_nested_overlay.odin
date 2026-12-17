package vopr

import dui "../../dui"
import "core:strings"

// Menus in a dialog that opens another: only the topmost gets input, Escape closes one at a time,
// and focus goes back to what opened each.
NESTED_OVERLAY := Scenario {
	name = "nested_overlay",
	size = {520, 420},
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Click = 10,
		.Key = 10,
		.Wheel = 1,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 3,
	},
	keys = {.Tab, .Enter, .Space, .Escape, .Escape, .Up, .Down, .Left, .Right},
	app = overlay_app,
	create = proc(config: Config) -> rawptr {
		return new(Overlay_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Overlay_Model)
	},
	generate = overlay_generate,
	predict = overlay_predict,
	// In a narrow window a submenu opens over its own item, under the pointer about to press it.
	allow = proc(run: ^Run, action: Action, effect: Effect) -> bool {
		return action.kind != .Resize || action.by.x >= 400
	},
	check = overlay_check,
	minimums = {
		{"dialogs opened", 21},
		{"dialogs on a dialog", 14},
		{"menus opened", 40},
		{"items picked", 22},
		{"escapes", 27},
		{"shortcuts held back", 14},
		{"folded from inside", 1},
	},
}

OVERLAY_LABELS := []string {
	"Behind",
	"First",
	"Second",
	"Deep",
	"Inside",
	"Alpha",
	"Beta",
	"Yes",
	"Shortcut",
	"Save",
	"Old",
	"Undo",
}

Overlay_State :: struct {
	dialog:   bool,
	inner:    bool,
	advanced: bool,
	counts:   [16]int,
	name:     strings.Builder,
}

Overlay_Model :: struct {
	dialog:      bool,
	inner:       bool,
	counts:      [16]int,
	// What had focus when each dialog opened.
	opener:      dui.Id,
	opener_in:   dui.Id,
	returned_to: dui.Id,
	menus:       int,
	escaped:     bool,
	picked:      bool,
	opened:      bool,
}

overlay_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Overlay_State)(data)
	tap :: proc(ui: ^dui.UI, state: ^Overlay_State, label: string, loc := #caller_location) {
		if dui.button(ui, label, {key = dui.hash_string(label)}, loc).clicked do overlay_count(&state.counts, label)
	}
	item :: proc(ui: ^dui.UI, state: ^Overlay_State, label: string, loc := #caller_location) {
		if dui.menu_item(ui, label, {key = dui.hash_string(label)}, loc) do overlay_count(&state.counts, label)
	}

	if dui.shortcut(ui, {dui.primary_mod(ui)}, .N) do overlay_count(&state.counts, "Shortcut")
	if dui.column(ui, {padding = dui.all(12), gap = 8, width = dui.grow(), height = dui.grow()}) {
		dui.field(ui, &state.name, {label = "Name"})
		tap(ui, state, "Behind")
		if dui.menu(ui, dui.menu_button(ui, "Actions")) {
			item(ui, state, "First")
			item(ui, state, "Second")
			if dui.submenu(ui, "More") do item(ui, state, "Deep")
		}
		if dui.button(ui, "Open dialog").clicked do state.dialog = true
		if dui.menubar(ui) {
			if dui.menubar_menu(ui, "File") {
				item(ui, state, "Save")
				if dui.submenu(ui, "Recent") do item(ui, state, "Old")
			}
			if dui.menubar_menu(ui, "Edit") do item(ui, state, "Undo")
		}
		// The button folds the disclosure it is in.
		if dui.disclosure(ui, "Advanced", &state.advanced) {
			if dui.button(ui, "Fold").clicked do state.advanced = false
		}
		if dui.dialog(ui, &state.dialog, {title = "Settings", no_close = true}) {
			tap(ui, state, "Inside")
			if dui.menu(ui, dui.menu_button(ui, "Choose")) {
				item(ui, state, "Alpha")
				item(ui, state, "Beta")
			}
			if dui.button(ui, "Open inner").clicked do state.inner = true
			if dui.dialog(ui, &state.inner, {title = "Sure?", no_close = true, alert = true}) {
				if dui.button(ui, "Yes").clicked {
					overlay_count(&state.counts, "Yes")
					state.inner = false
				}
				if dui.button(ui, "No").clicked do state.inner = false
			}
			if dui.button(ui, "Done").clicked do state.dialog = false
		}
	}
}

overlay_count :: proc(counts: ^[16]int, label: string) {
	for known, i in OVERLAY_LABELS {
		if known == label do counts[i] += 1
	}
}

overlay_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down || run.blurred do return {}, false
	if rng_chance(&run.rng, 5) {
		return {kind = .Key, key = .N, mods = {run_primary(run)}}, true
	}
	if overlay_menus(fast(run)) > 0 && rng_chance(&run.rng, 40) {
		if node, ok := target_pick(run, .Menu_Item); ok do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

overlay_menus :: proc(world: ^World) -> int {
	menus := 0
	for node in world.harness.out.a11y {
		if node.role == .Menu do menus += 1
	}
	return menus
}

overlay_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Overlay_Model)(run.model)
	model.menus = overlay_menus(fast(run))
	model.escaped = false
	model.picked = false
	model.opened = false
	model.returned_to = 0
	node, focused := node_focused(fast(run))

	if action.kind == .Key && action.key == .Escape {
		model.escaped = true
		count(run, "escapes")
		switch {
		case model.menus > 0:
		case model.inner:
			model.inner = false
			model.returned_to = model.opener_in
		case model.dialog:
			model.dialog = false
			model.returned_to = model.opener
		}
		return
	}
	if action.kind == .Key && action.key == .N && action.mods != {} {
		if model.dialog {
			count(run, "shortcuts held back")
		} else {
			overlay_count(&model.counts, "Shortcut")
		}
		return
	}

	clicked := effect.clicks
	has_click := effect.has_click
	if action.kind == .Key && focused && node.role == .Menu_Item {
		clicked = node
		has_click = action.key == .Enter || action.key == .Space
	}
	if !has_click do return

	if clicked.role == .Menu_Item {
		switch clicked.label {
		case "More", "Recent", "File", "Edit":
			return
		}

		overlay_count(&model.counts, clicked.label)
		model.picked = true
		count(run, "items picked")
		return
	}
	// A press outside an open menu only closes it.
	if model.menus > 0 && action.kind == .Click && clicked.label != "Actions" && clicked.label != "Choose" do return
	switch clicked.label {
	case "Open dialog":
		model.dialog = true
		model.opened = true
		model.opener = clicked.id
		count(run, "dialogs opened")
	case "Open inner":
		model.inner = true
		model.opened = true
		model.opener_in = clicked.id
		count(run, "dialogs on a dialog")
	case "Yes", "No":
		model.inner = false
		model.returned_to = model.opener_in
	case "Done":
		model.dialog = false
		model.returned_to = model.opener
	case "Actions", "Choose":
		count(run, "menus opened")
	case "Fold":
		count(run, "folded from inside")
	}
	overlay_count(&model.counts, clicked.label)
}

overlay_check :: proc(run: ^Run, world: ^World) {
	model := (^Overlay_Model)(run.model)
	state := (^Overlay_State)(world.state)
	for label, i in OVERLAY_LABELS {
		check(
			run,
			state.counts[i] == model.counts[i],
			"only the topmost gets input",
			"%q ran %d times, not %d",
			label,
			state.counts[i],
			model.counts[i],
		)
	}
	RULE :: "dialogs open and close one at a time"
	same := state.dialog == model.dialog && state.inner == model.inner
	check(
		run,
		same,
		RULE,
		"dialog %v inner %v, not %v %v",
		state.dialog,
		state.inner,
		model.dialog,
		model.inner,
	)

	menus := overlay_menus(world)
	// One step opens a menu, never its submenu along with it.
	if model.menus == 0 do check(run, menus <= 1, "a menu opens on its own", "%d are open", menus)
	if model.picked do check(run, menus == 0, "picking an item closes the menus", "%d are open", menus)
	if model.escaped && model.menus > 0 {
		check(
			run,
			menus == model.menus - 1,
			"Escape closes one menu",
			"%d of %d are open",
			menus,
			model.menus,
		)
	}
	if run.failed do return

	// Under a modal dialog, nothing of the rest can be reached.
	top := ""
	if model.dialog do top = "Settings"
	if model.inner do top = "Sure?"
	node, focused := node_focused(world)
	if top != "" {
		_, behind := node_find(world, .Button, "Behind")
		check(run, !behind, "a dialog hides what is behind it")
		inside := false
		parent := i32(-1)
		if focused do parent = node.parent
		if node.role == .Dialog && node.label == top do inside = true
		for parent >= 0 {
			above := world.harness.out.a11y[parent]
			if above.role == .Dialog && above.label == top do inside = true
			parent = above.parent
		}
		check(
			run,
			inside || !focused,
			"focus stays in the topmost dialog",
			"it is on %v %q",
			node.role,
			node.label,
		)
		if model.opened do check(run, focused, "a dialog takes focus", "nothing has it")
	}
	if model.returned_to != 0 {
		back := world.harness.ui.focus
		check(
			run,
			back == model.returned_to,
			"focus goes back to what opened a dialog",
			"it is on %v %q",
			node.role,
			node.label,
		)
	}
}
