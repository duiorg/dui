package sevenguis

import "core:fmt"
import "core:strings"
import "libs:dui"

Person :: struct {
	name, surname: string,
}

Crud :: struct {
	people:                [dynamic]Person,
	filter, name, surname: strings.Builder,
	selected, picked:      int,
}

crud :: proc(ui: ^dui.UI, crud_state: ^Crud) {
	visible := make([dynamic]int, context.temp_allocator)
	crud_state.picked = -1

	for person, i in crud_state.people {
		if !strings.has_prefix(person.surname, strings.to_string(crud_state.filter)) do continue

		if i == crud_state.selected {
			crud_state.picked = len(visible)
		}
		append(&visible, i)
	}
	if crud_state.picked < 0 do crud_state.selected = -1

	if dui.column(ui, {gap = 12, width = dui.fixed(480)}) {
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.text(ui, "Filter prefix:")
			dui.field(ui, &crud_state.filter, {label = "Filter prefix", width = dui.fixed(140)})
		}

		if dui.row(ui, {gap = 12, width = dui.grow()}) {
			picked_before := crud_state.picked
			if dui.listbox(
				ui,
				&crud_state.picked,
				{label = "People", width = dui.grow(), height = dui.fixed(180)},
			) {
				for i in visible {
					person := crud_state.people[i]
					dui.option(
						ui,
						fmt.tprintf("%s, %s", person.surname, person.name),
						{key = u64(i)},
					)
				}
			}

			if crud_state.picked != picked_before && crud_state.picked >= 0 {
				crud_state.selected = visible[crud_state.picked]
				selected_person := crud_state.people[crud_state.selected]
				strings.builder_reset(&crud_state.name)
				strings.builder_reset(&crud_state.surname)
				strings.write_string(&crud_state.name, selected_person.name)
				strings.write_string(&crud_state.surname, selected_person.surname)
			}

			if dui.column(ui, {gap = 4, width = dui.fixed(180)}) {
				dui.label(ui, "Name")
				dui.field(ui, &crud_state.name, {label = "Name", width = dui.grow()})
				dui.label(ui, "Surname")
				dui.field(ui, &crud_state.surname, {label = "Surname", width = dui.grow()})
			}
		}

		if dui.row(ui, {gap = 8}) {
			entered := Person {
				strings.to_string(crud_state.name),
				strings.to_string(crud_state.surname),
			}
			if dui.button(ui, "Create").clicked {
				append(&crud_state.people, clone_person(entered))
			}
			if dui.button(ui, "Update", {disabled = crud_state.selected < 0}).clicked {
				delete_person(crud_state.people[crud_state.selected])
				crud_state.people[crud_state.selected] = clone_person(entered)
			}
			if dui.button(ui, "Delete", {disabled = crud_state.selected < 0}).clicked {
				delete_person(crud_state.people[crud_state.selected])
				ordered_remove(&crud_state.people, crud_state.selected)
				crud_state.selected = -1
			}
		}
	}
}

clone_person :: proc(person: Person) -> Person {
	return {strings.clone(person.name), strings.clone(person.surname)}
}

delete_person :: proc(person: Person) {
	delete(person.name)
	delete(person.surname)
}
