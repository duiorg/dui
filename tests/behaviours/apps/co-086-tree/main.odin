package co_086_tree

import "core:fmt"
import "core:slice"
import "core:strings"
import "libs:dui"

Item :: struct {
	name:     string,
	children: [dynamic]^Item,
	branch:   bool,
}

State :: struct {
	roots:   [dynamic]^Item,
	files:   dui.Tree_State,
	library: dui.Tree_State,
	filter:  strings.Builder,
	sorted:  bool,
}

item :: proc(name: string, children: ..string) -> ^Item {
	node := new(Item)
	node.name = name
	node.branch = len(children) > 0
	for child in children {
		append(&node.children, item(child))
	}
	return node
}

matches :: proc(node: ^Item, query: string) -> bool {
	if query == "" ||
	   strings.contains(strings.to_lower(node.name, context.temp_allocator), query) {
		return true
	}

	for child in node.children {
		if matches(child, query) do return true
	}

	return false
}

by_name :: proc(a, b: ^Item) -> bool {
	return a.name < b.name
}

sort_items :: proc(items: [dynamic]^Item) {
	slice.sort_by(items[:], by_name)
	for node in items {
		sort_items(node.children)
	}
}

emit :: proc(ui: ^dui.UI, node: ^Item, query: string) {
	if !matches(node, query) do return

	if dui.tree_item(ui, node.name, {branch = node.branch}) {
		for child in node.children {
			emit(ui, child, query)
		}
	}
}

find :: proc(items: ^[dynamic]^Item, key: u64, parent: u64 = 0) -> (^[dynamic]^Item, int) {
	for node, node_idx in items {
		node_key := dui.tree_key(node.name, parent)
		if node_key == key do return items, node_idx

		if list, child_idx := find(&node.children, key, node_key); list != nil {
			return list, child_idx
		}
	}
	return nil, -1
}

find_item :: proc(items: ^[dynamic]^Item, key: u64) -> ^Item {
	list, node_idx := find(items, key)

	found: ^Item
	if list != nil {
		found = list[node_idx]
	}
	return found
}

drop :: proc(state: ^State, request: dui.Tree_Drop) {
	if request.key == 0 do return

	onto := find_item(&state.roots, request.onto)
	list, node_idx := find(&state.roots, request.key)
	if onto == nil || list == nil || !onto.branch do return

	moved := list[node_idx]
	ordered_remove(list, node_idx)
	append(&onto.children, moved)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {padding = dui.all(24), gap = 24, width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {gap = 8, width = dui.fixed(300)}) {
			dui.heading(ui, "Files")
			if dui.row(ui, {gap = 8, width = dui.grow()}) {
				if dui.button(ui, "Sort by name").clicked {
					sort_items(state.roots)
					state.sorted = true
				}
				dui.field(
					ui,
					&state.filter,
					{label = "Filter", placeholder = "Filter", width = dui.grow()},
				)
			}
			query := strings.to_lower(strings.to_string(state.filter), context.temp_allocator)
			if dui.tree(
				ui,
				&state.files,
				{label = "Files", height = dui.fixed(300), multi = true, drag = true},
			) {
				for node in state.roots {
					emit(ui, node, query)
				}
			}
			drop(state, state.files.drop)
			dui.text(ui, fmt.tprintf("Selected: %d", len(state.files.selected)))
		}

		if dui.column(ui, {gap = 8, width = dui.fixed(300)}) {
			dui.heading(ui, "Library")
			if dui.tree(ui, &state.library, {label = "Library", height = dui.fixed(240)}) {
				if dui.tree_item(ui, "Library", {branch = true}) {
					for track_number in 1 ..= 1000 {
						dui.tree_item(ui, fmt.tprintf("Track %d", track_number))
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	append(&state.roots, item("Projects", "Alpha", "Bravo"))
	append(&state.roots, item("Music", "Jazz", "Rock"))
	append(&state.roots, item("Photos"))
	dui.run({title = "Tree", size = {760, 520}}, app, &state)
}
