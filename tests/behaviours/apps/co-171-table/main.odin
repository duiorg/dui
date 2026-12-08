package co_171_table

import "core:fmt"
import "core:strings"
import "libs:dui"

Person :: struct {
	key:   u64,
	name:  string,
	size:  int,
	kind:  string,
	owner: string,
}

State :: struct {
	people: [dynamic]Person,
	files:  dui.Table_State,
	filter: strings.Builder,
	saves:  int,
}

NAMES := [?]string {
	"Linus",
	"Grace",
	"Ken",
	"Margaret Hamilton",
	"Ada",
	"Dennis",
	"Barbara",
	"Alan",
	"Edsger",
	"Donald",
	"John",
	"Frances",
	"Radia",
	"Bjarne",
	"Guido",
	"Niklaus",
	"Leslie",
	"Tony",
	"Butler",
	"Ivan",
	"Adele",
	"Jean",
	"Hedy",
	"Katherine",
	"Mary",
	"Evelyn",
	"Sophie",
	"Lynn",
	"Anita",
	"Shafi",
	"Zoe",
	"Carol",
	"Dorothy",
	"Edith",
	"Fran",
	"Gwen",
	"Hilda",
	"Irene",
	"Joan",
	"Kay",
	"Lois",
}

COLUMNS := [?]dui.Column {
	{label = "Fixed", width = 60, fixed = true},
	{label = "Pinned", width = 70, pinned = true},
	{label = "Name", width = 100, min_width = 40, sortable = true},
	{label = "Size", width = 90, sortable = true},
	{label = "Kind", width = 110},
	{label = "Owner", width = 120},
	{label = "Path", width = 200},
	{label = "Notes", width = 200},
}

less :: proc(sort: []dui.Table_Sort, left, right: Person) -> bool {
	for each in sort {
		order: int
		switch each.column {
		case 2:
			order = strings.compare(left.name, right.name)
		case 3:
			order = 0
			if left.size < right.size {
				order = -1
			} else if left.size > right.size {
				order = 1
			}
		}

		if each.descending {
			order = -order
		}

		if order != 0 {
			return order < 0
		}
	}
	return left.key < right.key
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 8, width = dui.grow(), height = dui.grow()}) {
		dui.field(
			ui,
			&state.filter,
			{label = "Filter", placeholder = "Filter", width = dui.fixed(240)},
		)

		query := strings.to_lower(strings.to_string(state.filter), context.temp_allocator)
		rows := make([dynamic]Person, 0, len(state.people), context.temp_allocator)
		for person in state.people {
			if strings.contains(strings.to_lower(person.name, context.temp_allocator), query) {
				append(&rows, person)
			}
		}

		sort := state.files.sort[:]
		sort_rows(rows[:], sort)

		keys := make([]u64, len(rows), context.temp_allocator)
		for person, row_idx in rows {
			keys[row_idx] = person.key
		}

		options := dui.Table {
			label  = "Files",
			width  = dui.fixed(640),
			height = dui.fixed(320),
			keys   = keys,
			multi  = true,
			checks = true,
		}
		if dui.table(ui, &state.files, COLUMNS[:], options) {
			for row in dui.table_rows(ui) {
				person := rows[row]
				if dui.table_row(ui, row, {label = person.name}) {
					for column in dui.table_columns(ui) {
						text: string
						switch column {
						case 0:
							text = fmt.tprint(person.key)
						case 1:
							text = person.name[:1]
						case 2:
							text = person.name
						case 3:
							text = fmt.tprintf("%d KB", person.size)
						case 4:
							text = person.kind
						case 5:
							text = person.owner
						case 6:
							text = fmt.tprintf("/home/%s", person.owner)
						case 7:
							text = "—"
						}
						if dui.table_cell(ui, column, text) {}
					}
				}
			}
		}

		if state.files.layout_changed {
			state.saves += 1
		}
		dui.text(ui, fmt.tprintf("Selected: %d", len(state.files.selected)))
		dui.text(ui, fmt.tprintf("Layout saves: %d", state.saves))
	}
}

sort_rows :: proc(rows: []Person, sort: []dui.Table_Sort) {
	for i in 1 ..< len(rows) {
		j := i
		for j > 0 && less(sort, rows[j], rows[j - 1]) {
			rows[j], rows[j - 1] = rows[j - 1], rows[j]
			j -= 1
		}
	}
}

main :: proc() {
	state: State
	for name, name_idx in NAMES {
		kind := "Image"
		if name_idx % 3 == 0 {
			kind = "Folder"
		} else if name_idx % 3 == 1 {
			kind = "Document"
		}
		size := (name_idx * 37) % 500 + 4
		append(&state.people, Person{u64(name_idx + 1), name, size, kind, "staff"})
	}

	dui.run({title = "Table", size = {760, 480}}, app, &state)
}
