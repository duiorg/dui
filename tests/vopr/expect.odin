package vopr

import dui "../../dui"
import "core:fmt"
import "core:math"

// Whether a popup is open: a click outside it may only close it.
popup_open :: proc(world: ^World) -> bool {
	for node in world.harness.out.a11y {
		if .Has_Popup in node.states && .Expanded in node.states do return true
		// A date field that opens its calendar on a click.
		if node.role == .Group && .Expanded in node.states do return true

		#partial switch node.role {
		case .Menu, .Popover:
			if node_shown(node) do return true
		case .Dialog:
			// A floating panel stays open beside the page.
			if node_shown(node) && .Modal in node.states do return true
		}
	}
	return false
}

// Whether the node at child_idx lies anywhere inside the one at parent_idx.
node_inside :: proc(nodes: []dui.A11y_Node, child_idx, parent_idx: i32) -> bool {
	for at := nodes[child_idx].parent; at >= 0; at = nodes[at].parent {
		if at == parent_idx do return true
	}
	return false
}

node_index :: proc(world: ^World, role: dui.Role, label: string) -> i32 {
	for node, node_idx in world.harness.out.a11y {
		if node.role == role && node.label == label do return i32(node_idx)
	}
	return -1
}

// The nodes with this role inside the first one with that role and label, in tree order.
nodes_inside :: proc(
	world: ^World,
	parent_role: dui.Role,
	parent_label: string,
	role: dui.Role,
) -> [dynamic]dui.A11y_Node {
	nodes := world.harness.out.a11y
	found := make([dynamic]dui.A11y_Node, context.temp_allocator)
	parent_idx := node_index(world, parent_role, parent_label)
	if parent_idx < 0 do return found

	for node, node_idx in nodes {
		if node.role == role && node_inside(nodes, i32(node_idx), parent_idx) do append(&found, node)
	}
	return found
}

// Checks a shown node's number, when the node is there to see.
expect_num :: proc(
	run: ^Run,
	world: ^World,
	role: dui.Role,
	label: string,
	wanted: f64,
	rule: string,
) {
	node, found := node_find(world, role, label)
	if !found do return

	check(
		run,
		math.abs(node.num - wanted) < 0.001,
		rule,
		"%v %q shows %v, not %v",
		role,
		label,
		node.num,
		wanted,
	)
}

expect_value :: proc(
	run: ^Run,
	world: ^World,
	role: dui.Role,
	label: string,
	wanted: string,
	rule: string,
) {
	node, found := node_find(world, role, label)
	if !found do return

	check(
		run,
		node.value == wanted,
		rule,
		"%v %q shows %q, not %q",
		role,
		label,
		node.value,
		wanted,
	)
}

expect_state :: proc(
	run: ^Run,
	world: ^World,
	role: dui.Role,
	label: string,
	state: dui.A11y_State,
	wanted: bool,
	rule: string,
) {
	node, found := node_find(world, role, label)
	if !found do return

	check(
		run,
		(state in node.states) == wanted,
		rule,
		"%v %q is %v, wanted %v %v",
		role,
		label,
		node.states,
		state,
		wanted,
	)
}

// Prints the accessibility tree, while working on a scenario.
a11y_dump :: proc(world: ^World) {
	for node, node_idx in world.harness.out.a11y {
		depth := 0
		for at := node.parent; at >= 0; at = world.harness.out.a11y[at].parent do depth += 1
		for _ in 0 ..< depth do fmt.eprint("  ")
		fmt.eprintfln(
			"%d %v %q %q %v %v num=%v",
			node_idx,
			node.role,
			node.label,
			node.value,
			node.states,
			node.rect,
			node.num,
		)
	}
}
