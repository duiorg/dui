package vopr

import dui "../../dui"
import "core:strings"
import "core:unicode/utf8"

// Typing a letter in a list, menu or tree moves to the next row that starts with it, as natively:
// the same letter again goes on to the next, more letters soon after refine the search from the
// current row, and a pause, or typing into another list, starts afresh. Disabled rows are passed.
TYPEAHEAD := Scenario {
	name = "typeahead",
	size = {520, 460},
	steps = 500,
	// The fruit list builds only the rows in view; the rest replay on whole pixels.
	slack = PIXEL,
	weights = #partial{
		.Wait = 6,
		.Move = 1,
		.Click = 6,
		.Key = 6,
		.Type = 2,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 1,
	},
	keys = {.Tab, .Tab, .Up, .Down, .Home, .End, .Escape, .Enter, .Space, .Left, .Right},
	app = typeahead_app,
	create = proc(config: Config) -> rawptr {
		return new(Typeahead_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Typeahead_Model)
	},
	generate = typeahead_generate,
	predict = typeahead_predict,
	check = typeahead_check,
	minimums = {
		{"typeahead moves", 120},
		{"typeahead cycles", 16},
		{"typeahead refines", 60},
		{"typeahead after a pause", 100},
		{"typeahead in another list", 40},
		{"typeahead past a disabled row", 20},
		{"space starts no search", 20},
	},
}

TYPEAHEAD_FRUITS := []string {
	"Apple",
	"Apricot",
	"Avocado",
	"Banana",
	"Blackberry",
	"Blueberry",
	"Cherry",
	"Cranberry",
	"Date",
	"Durian",
	"Elderberry",
	"Fig",
	"Grape",
	"Guava",
	"Kiwi",
	"Lemon",
	"Lime",
	"Mango",
	"Melon",
	"Nectarine",
	"Orange",
	"Papaya",
	"Peach",
	"Pear",
}

TYPEAHEAD_COLORS := []string{"Amber", "Black", "Blue", "Brown", "Cyan", "Gold"}
TYPEAHEAD_MENU := []string{"Alpha", "Almond", "Beta", "Bravo", "Charlie"}
TYPEAHEAD_TEXTS := []string{"a", "a", "a", "b", "b", "b", "c", "l", "p", "p", "m", "ap", "bl", "pe", " ", " ", "x"}

Typeahead_State :: struct {
	fruit: int,
	color: int,
	files: dui.Tree_State,
}

Typeahead_Model :: struct {
	buffer: strings.Builder,
	owner:  dui.Id,
	time:   f64,
	// The row focus should be on after a Type, 0 when typing was not into a list.
	expect: dui.Id,
	label:  string,
	// Space picked a menu item, with no search going on in that menu.
	picked: bool,
}

typeahead_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Typeahead_State)(data)
	if dui.row(ui, {padding = dui.all(8), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {gap = 8, width = dui.grow()}) {
			fruits := dui.Listbox {
				label   = "Fruits",
				height  = dui.fixed(130),
				virtual = true,
			}
			if dui.listbox(ui, &state.fruit, fruits) {
				for label in TYPEAHEAD_FRUITS {
					disabled := label == "Apricot" || label == "Blackberry" || label == "Date" || label == "Lime"
					dui.option(ui, label, {disabled = disabled})
				}
			}
			if dui.listbox(ui, &state.color, {label = "Colors", height = dui.fixed(110)}) {
				for label in TYPEAHEAD_COLORS {
					dui.option(ui, label)
				}
			}
			if dui.menu(ui, dui.menu_button(ui, "Pick")) {
				for label in TYPEAHEAD_MENU {
					_ = dui.menu_item(ui, label)
				}
			}
		}
		if dui.tree(ui, &state.files, {label = "Files", height = dui.fixed(200)}) {
			if dui.tree_item(ui, "assets", {branch = true}) {
				dui.tree_item(ui, "about")
				dui.tree_item(ui, "art")
			}
			dui.tree_item(ui, "bin")
			dui.tree_item(ui, "build", {disabled = true})
			if dui.tree_item(ui, "src", {branch = true}) {
				dui.tree_item(ui, "api")
				dui.tree_item(ui, "app")
			}
			dui.tree_item(ui, "styles")
		}
	}
}

typeahead_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down || run.blurred do return {}, false

	_, _, _, found := typeahead_rows(slow(run))
	if found && rng_chance(&run.rng, 60) {
		return {kind = .Type, text = rng_pick(&run.rng, TYPEAHEAD_TEXTS)}, true
	}
	if found && rng_chance(&run.rng, 15) {
		return {kind = .Wait, ms = rng_pick(&run.rng, []int{100, 400, 800})}, true
	}
	if !found && rng_chance(&run.rng, 40) {
		role := rng_pick(&run.rng, []dui.Role{.Option, .Option, .Tree_Item, .Button})
		node, picked := target_pick(run, role)
		if picked do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

// The focused row's list, menu or tree, its enabled rows and where the focused one is.
typeahead_rows :: proc(world: ^World) -> (owner: dui.A11y_Node, rows: [dynamic]dui.A11y_Node, at: int, ok: bool) {
	nodes := world.harness.out.a11y
	focused, focused_ok := node_focused(world)
	if !focused_ok do return {}, nil, -1, false

	container_of :: proc(nodes: []dui.A11y_Node, node_idx: i32) -> i32 {
		for parent := nodes[node_idx].parent; parent >= 0; parent = nodes[parent].parent {
			#partial switch nodes[parent].role {
			case .Listbox, .Menu, .Tree:
				return parent
			}
		}
		return -1
	}

	focused_idx := i32(-1)
	for node, node_idx in nodes {
		if node.id == focused.id do focused_idx = i32(node_idx)
	}

	owner_idx := i32(-1)
	#partial switch focused.role {
	case .Option, .Menu_Item, .Tree_Item:
		owner_idx = container_of(nodes, focused_idx)
	case .Menu:
		owner_idx = focused_idx
	}
	if owner_idx < 0 do return {}, nil, -1, false

	rows = make([dynamic]dui.A11y_Node, context.temp_allocator)
	at = -1
	for node, node_idx in nodes {
		#partial switch node.role {
		case .Option, .Menu_Item, .Tree_Item:
		case:
			continue
		}
		if .Disabled in node.states || container_of(nodes, i32(node_idx)) != owner_idx do continue

		if node.id == focused.id do at = len(rows)
		append(&rows, node)
	}
	if len(rows) == 0 do return {}, nil, -1, false

	// A menu with nothing focused searches from its first row.
	if at < 0 do at = len(rows) - 1
	return nodes[owner_idx], rows, at, true
}

typeahead_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Typeahead_Model)(run.model)
	model.expect = 0
	model.picked = false
	if action.kind == .Key && action.key == .Space && action.mods == {} {
		typeahead_predict_space(run, model)
		return
	}
	if action.kind != .Type || composing(slow(run)) do return

	owner, rows, at, ok := typeahead_rows(slow(run))
	if !ok do return
	// In a tree, * opens the siblings.
	if owner.role == .Tree && action.text == "*" do return

	now := slow(run).harness.time + TICK
	if now - model.time > dui.TYPEAHEAD_RESET {
		if strings.builder_len(model.buffer) > 0 do count(run, "typeahead after a pause")
		strings.builder_reset(&model.buffer)
	}
	if model.owner != owner.id {
		if strings.builder_len(model.buffer) > 0 do count(run, "typeahead in another list")
		strings.builder_reset(&model.buffer)
	}

	focused, _ := node_focused(slow(run))
	model.expect = focused.id
	model.label = strings.clone(focused.label, run.allocator)
	if strings.builder_len(model.buffer) == 0 && strings.trim_space(action.text) == "" {
		count(run, "space starts no search")
		return
	}
	model.owner = owner.id
	model.time = now
	strings.write_string(&model.buffer, action.text)

	query := strings.to_lower(strings.to_string(model.buffer), context.temp_allocator)
	first_rune, first_size := utf8.decode_rune_in_string(query)
	same_rune := true
	for query_rune in query {
		same_rune &&= query_rune == first_rune
	}

	start := at
	prefix := query
	if same_rune {
		start = at + 1
		prefix = query[:first_size]
		if len(query) > first_size do count(run, "typeahead cycles")
	} else {
		count(run, "typeahead refines")
	}

	for step in 0 ..< len(rows) {
		row := rows[(start + step) % len(rows)]
		label := strings.to_lower(row.label, context.temp_allocator)
		if !strings.has_prefix(label, prefix) do continue

		if row.id != focused.id do count(run, "typeahead moves")
		if owner.role != .Menu && typeahead_passes_disabled(slow(run), rows[at], row) {
			count(run, "typeahead past a disabled row")
		}
		model.expect = row.id
		model.label = strings.clone(row.label, run.allocator)
		return
	}
}

// Space in a menu picks the focused item, unless it goes on with a search in that menu.
typeahead_predict_space :: proc(run: ^Run, model: ^Typeahead_Model) {
	focused, focused_ok := node_focused(slow(run))
	if !focused_ok || focused.role != .Menu_Item do return

	owner, _, _, ok := typeahead_rows(slow(run))
	if !ok do return

	now := slow(run).harness.time + TICK
	searching := strings.builder_len(model.buffer) > 0 && now - model.time <= dui.TYPEAHEAD_RESET
	if searching && model.owner == owner.id do return

	model.picked = true
	if searching do count(run, "space picks after a search elsewhere")
}

// Whether a disabled row that starts with the same letter lies between the two.
typeahead_passes_disabled :: proc(world: ^World, from, to: dui.A11y_Node) -> bool {
	inside := false
	for node in world.harness.out.a11y {
		if node.id == from.id || node.id == to.id {
			if inside do return false
			inside = true
			continue
		}
		same_letter := len(node.label) > 0 && len(to.label) > 0 && node.label[0] == to.label[0]
		if inside && .Disabled in node.states && same_letter do return true
	}
	return false
}

typeahead_check :: proc(run: ^Run, world: ^World) {
	model := (^Typeahead_Model)(run.model)
	if model.picked {
		menu_open := false
		for node in world.harness.out.a11y {
			if node.role == .Menu do menu_open = true
		}
		check(run, !menu_open, "space picks the focused menu item", "the menu is still open")
	}
	if model.expect == 0 do return

	node, _ := node_focused(world)
	check(
		run,
		world.harness.ui.focus == model.expect,
		"typing goes to the row that starts with it",
		"focus is on %v %q, not %q",
		node.role,
		node.label,
		model.label,
	)
}
