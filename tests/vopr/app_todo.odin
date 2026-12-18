package vopr

import dui "../../dui"
import "core:strings"
import todo "libs:examples/todo"

// The real todo example, against a plain list.
TODO := Scenario {
	name = "todo",
	size = {480, 400},
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 2,
		.Click = 8,
		.Key = 4,
		.Type = 8,
		.Compose = 1,
		.Wheel = 1,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 2,
	},
	app = proc(ui: ^dui.UI, state: rawptr) {
		todo.app(ui, (^todo.State)(state))
	},
	create = proc(config: Config) -> rawptr {
		return new(todo.State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Todo_Model)
	},
	generate = todo_generate,
	predict = todo_predict,
	check = todo_check,
	minimums = {{"adds", 24}, {"toggles", 16}, {"deletes", 18}, {"empty adds", 37}},
}

Todo_Model :: struct {
	texts: [dynamic]string,
	done:  [dynamic]bool,
	draft: string,
	// Typing is the text_area scenario's to check; here the draft may follow it.
	typed: bool,
}

todo_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	// Adding is two steps in the right order, which chance alone gets to too rarely.
	node, focused := node_focused(fast(run))
	in_field := focused && node.role == .Text_Field
	if in_field && node.value != "" && rng_chance(&run.rng, 25) {
		return {kind = .Key, key = .Enter}, true
	}
	if !in_field && rng_chance(&run.rng, 20) {
		field, ok := node_find(fast(run), .Text_Field, "New todo")
		if ok do return aimed_at(run, .Click, field), true
	}
	return {}, false
}

todo_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Todo_Model)(run.model)
	node, focused := node_focused(fast(run))
	in_field := focused && node.role == .Text_Field && !run.blurred

	model.typed = composing(fast(run)) || action.kind == .Type || action.kind == .Compose
	if in_field && action.kind == .Key do model.typed = true

	submits := in_field && action.kind == .Key && action.key == .Enter && action.mods == {}
	if submits && !composing(fast(run)) {
		todo_add(run, model)
		model.typed = false
	}
	if !effect.has_click do return

	switch effect.clicks.label {
	case "Add":
		if effect.clicks.role != .Button do break

		// Leaving the field, or a press by assistive technology, commits what the input method
		// still held.
		if node.marked != "" && (action.kind == .Click || action.kind == .A11y_Press) {
			before := node.value[:node.sel_start]
			after := node.value[node.sel_end:]
			model.draft = strings.concatenate({before, node.marked, after})
		}
		todo_add(run, model)
	case "Delete":
		if effect.clicks.role != .Button do break

		at := node_place(slow(run), effect.clicks)
		ordered_remove(&model.texts, at)
		ordered_remove(&model.done, at)
		count(run, "deletes")
	}
	if effect.clicks.role == .Checkbox {
		at := checkbox_place(slow(run), effect.clicks)
		model.done[at] = !model.done[at]
		count(run, "toggles")
	}
}

// Which checkbox it is, counting the ones pushed out of the window; each has its own label.
checkbox_place :: proc(world: ^World, wanted: dui.A11y_Node) -> int {
	place := 0
	for node in world.harness.out.a11y {
		if node.id == wanted.id do break
		if node.role == .Checkbox do place += 1
	}
	return place
}

todo_add :: proc(run: ^Run, model: ^Todo_Model) {
	if model.draft == "" {
		count(run, "empty adds")
		return
	}
	append(&model.texts, model.draft)
	append(&model.done, false)
	model.draft = ""
	count(run, "adds")
}

todo_check :: proc(run: ^Run, world: ^World) {
	model := (^Todo_Model)(run.model)
	state := (^todo.State)(world.state)
	if model.typed {
		model.draft = strings.clone(strings.to_string(state.draft), run.allocator)
	}

	RULE :: "todos match the model"
	check(
		run,
		len(state.todos) == len(model.texts),
		RULE,
		"%d, not %d",
		len(state.todos),
		len(model.texts),
	)
	check(
		run,
		strings.to_string(state.draft) == model.draft,
		RULE,
		"the draft is %q, not %q",
		strings.to_string(state.draft),
		model.draft,
	)
	if run.failed do return

	for item, i in state.todos {
		same := item.text == model.texts[i] && item.done == model.done[i]
		check(
			run,
			same,
			RULE,
			"todo %d is %q %v, not %q %v",
			i,
			item.text,
			item.done,
			model.texts[i],
			model.done[i],
		)
	}
}
