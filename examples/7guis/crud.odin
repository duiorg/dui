package sevenguis

import doui "../../doui"
import "core:fmt"
import "core:strings"

Person :: struct {
	name, surname: string,
}

Crud :: struct {
	people:                [dynamic]Person,
	filter, name, surname: strings.Builder,
	selected, picked:      int,
}

crud :: proc(ui: ^doui.Context, s: ^Crud) {
	visible := make([dynamic]int, context.temp_allocator)
	s.picked = -1
	for person, i in s.people {
		if !strings.has_prefix(person.surname, strings.to_string(s.filter)) do continue
		if i == s.selected do s.picked = len(visible)
		append(&visible, i)
	}
	if s.picked < 0 do s.selected = -1

	if doui.column(ui, {gap = 12, width = doui.fixed(480)}) {
		if doui.row(ui, {gap = 8, align = .Center}) {
			doui.text(ui, "Filter prefix:")
			doui.field(ui, &s.filter, {label = "Filter prefix", width = doui.fixed(140)})
		}
		if doui.row(ui, {gap = 12, width = doui.grow()}) {
			was := s.picked
			if doui.listbox(ui, &s.picked, {label = "People", width = doui.grow(), height = doui.fixed(180)}) {
				for i in visible do doui.option(ui, fmt.tprintf("%s, %s", s.people[i].surname, s.people[i].name), {key = u64(i)})
			}
			if s.picked != was && s.picked >= 0 {
				s.selected = visible[s.picked]
				strings.builder_reset(&s.name)
				strings.builder_reset(&s.surname)
				strings.write_string(&s.name, s.people[s.selected].name)
				strings.write_string(&s.surname, s.people[s.selected].surname)
			}
			if doui.column(ui, {gap = 4, width = doui.fixed(180)}) {
				doui.label(ui, "Name")
				doui.field(ui, &s.name, {label = "Name", width = doui.grow()})
				doui.label(ui, "Surname")
				doui.field(ui, &s.surname, {label = "Surname", width = doui.grow()})
			}
		}
		if doui.row(ui, {gap = 8}) {
			entered := Person{strings.to_string(s.name), strings.to_string(s.surname)}
			if doui.button(ui, "Create").clicked do append(&s.people, clone_person(entered))
			if doui.button(ui, "Update", {disabled = s.selected < 0}).clicked {
				delete_person(s.people[s.selected])
				s.people[s.selected] = clone_person(entered)
			}
			if doui.button(ui, "Delete", {disabled = s.selected < 0}).clicked {
				delete_person(s.people[s.selected])
				ordered_remove(&s.people, s.selected)
				s.selected = -1
			}
		}
	}
}

clone_person :: proc(p: Person) -> Person {
	return {strings.clone(p.name), strings.clone(p.surname)}
}

delete_person :: proc(p: Person) {
	delete(p.name)
	delete(p.surname)
}
