package todo

import "core:strings"
import "libs:dui"

Todo :: struct {
	text: string,
	done: bool,
}

State :: struct {
	todos: [dynamic]Todo,
	draft: strings.Builder,
}

app :: proc(ui: ^dui.Context, s: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow()}) {
		dui.heading(ui, "Todo", 22)
		if dui.row(ui, {gap = 8, width = dui.grow()}) {
			entered := dui.field(ui, &s.draft, {label = "New todo", width = dui.grow()}).submitted
			added := dui.button(ui, "Add", {variant = .Primary}).clicked
			if (entered || added) && strings.builder_len(s.draft) > 0 {
				append(&s.todos, Todo{text = strings.clone(strings.to_string(s.draft))})
				strings.builder_reset(&s.draft)
			}
		}
		for &todo, i in s.todos {
			if dui.row(ui, {gap = 8, align = .Center, width = dui.grow(), key = u64(i)}) {
				dui.checkbox(ui, todo.text, &todo.done, {key = u64(i)})
				if dui.box(ui, {width = dui.grow()}) {}
				if dui.icon_button(ui, .Close, "Delete", {key = u64(i)}).clicked {
					delete(todo.text)
					ordered_remove(&s.todos, i)
					break
				}
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "Todo", size = {480, 400}}, app, &state)
}
