package co_171_outline

import "libs:dui"

Line :: struct {
	name:  string,
	level: int,
}

State :: struct {
	lines:   [dynamic]Line,
	outline: dui.Tree_State,
}

key :: proc(line: Line) -> u64 {
	return dui.tree_key(line.name)
}

has_children :: proc(lines: []Line, line_idx: int) -> bool {
	return line_idx + 1 < len(lines) && lines[line_idx + 1].level > lines[line_idx].level
}

// Emits lines[line_idx] and its children; returns the index after them.
emit :: proc(ui: ^dui.UI, lines: []Line, line_idx: int) -> int {
	line := lines[line_idx]
	next_idx := line_idx + 1

	if dui.tree_item(ui, line.name, {key = key(line), branch = has_children(lines, line_idx)}) {
		for next_idx < len(lines) && lines[next_idx].level > line.level {
			next_idx = emit(ui, lines, next_idx)
		}
	}

	for next_idx < len(lines) && lines[next_idx].level > line.level {
		next_idx += 1
	}

	return next_idx
}

shift :: proc(state: ^State, request: u64, by: int) {
	for line, line_idx in state.lines {
		if key(line) != request do continue

		level := line.level + by
		if by > 0 && (line_idx == 0 || state.lines[line_idx - 1].level < line.level) {
			return
		}
		if level < 0 do return

		end_idx := line_idx + 1
		for end_idx < len(state.lines) && state.lines[end_idx].level > line.level {
			end_idx += 1
		}
		for i in line_idx ..< end_idx {
			state.lines[i].level += by
		}

		for parent_idx := line_idx - 1; parent_idx >= 0; parent_idx -= 1 {
			parent := state.lines[parent_idx]
			if parent.level < level {
				dui.tree_set_expanded(&state.outline, key(parent), true)
				break
			}
		}

		return
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 8, width = dui.fixed(320)}) {
		dui.heading(ui, "Outline")
		if dui.tree(
			ui,
			&state.outline,
			{label = "Outline", height = dui.fixed(220), outline = true},
		) {
			for line_idx := 0; line_idx < len(state.lines); {
				line_idx = emit(ui, state.lines[:], line_idx)
			}
		}
		shift(state, state.outline.indent, 1)
		shift(state, state.outline.outdent, -1)
	}
}

main :: proc() {
	state: State
	append(&state.lines, Line{"Ideas", 0}, Line{"Draft", 1}, Line{"Notes", 0}, Line{"Later", 0})
	dui.tree_set_expanded(&state.outline, dui.tree_key("Ideas"), true)
	dui.run({title = "Outline", size = {420, 360}}, app, &state)
}
