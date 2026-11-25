package todo

import "core:strings"
import "libs:doui"

Todo :: struct {
	text: string,
	done: bool,
}

State :: struct {
	todos: [dynamic]Todo,
	draft: strings.Builder,
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.column(ui, {padding = doui.all(24), gap = 12, width = doui.grow()}) {
		doui.heading(ui, "Todo", 22)
		if doui.row(ui, {gap = 8, width = doui.grow()}) {
			entered := doui.field(ui, &s.draft, {label = "New todo", width = doui.grow()}).submitted
			added := doui.button(ui, "Add", {variant = .Primary}).clicked
			if (entered || added) && strings.builder_len(s.draft) > 0 {
				append(&s.todos, Todo{text = strings.clone(strings.to_string(s.draft))})
				strings.builder_reset(&s.draft)
			}
		}
		for &todo, i in s.todos {
			if doui.row(ui, {gap = 8, align = .Center, width = doui.grow(), key = u64(i)}) {
				doui.checkbox(ui, todo.text, &todo.done, {key = u64(i)})
				if doui.box(ui, {width = doui.grow()}) {}
				if doui.icon_button(ui, .Close, "Delete", {key = u64(i)}).clicked {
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
	doui.run({title = "Todo", size = {480, 400}, theme = doui.theme_light()}, app, &state)
}
