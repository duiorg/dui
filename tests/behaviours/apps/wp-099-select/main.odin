package wp099_select

import "core:fmt"
import "core:strings"
import "libs:dui"

FRUITS := [?]string {
	"Apple",
	"Banana",
	"Blueberry",
	"Cherry",
	"Grape",
	"Lemon",
	"Mango",
	"Orange",
	"Peach",
	"Pear",
	"Plum",
	"Strawberry",
}

CITIES := [?]string {
	"Amsterdam",
	"Locked",
	"Barcelona",
	"Berlin",
	"Lisbon",
	"London",
	"Madrid",
	"Paris",
	"Prague",
	"Rome",
	"Tokyo",
	"Toronto",
	"Vienna",
}

SIZES := [?]string{"Small", "Medium", "Large", "XL"}

State :: struct {
	name:    strings.Builder,
	fruit:   int,
	locked:  int,
	ro:      int,
	size:    int,
	city_q:  strings.Builder,
	city:    int,
	town_q:  strings.Builder,
	town:    int,
	changes: int,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow()}) {
		dui.field(ui, &state.name, {label = "Name", width = dui.fixed(300)})
		if dui.select(ui, &state.fruit, FRUITS[:], {label = "Fruit", placeholder = "Pick a fruit", width = dui.fixed(220)}).changed {
			state.changes += 1
		}
		dui.select(
			ui,
			&state.locked,
			FRUITS[:],
			{
				label = "Locked fruit",
				placeholder = "Pick a fruit",
				width = dui.fixed(220),
				disabled = true,
			},
		)
		dui.select(
			ui,
			&state.ro,
			FRUITS[:],
			{
				label = "Read only fruit",
				placeholder = "Pick a fruit",
				width = dui.fixed(220),
				read_only = true,
			},
		)
		dui.select(
			ui,
			&state.size,
			SIZES[:],
			{
				label = "Size",
				placeholder = "Pick a size",
				width = dui.fixed(220),
				disabled_items = {2},
			},
		)
		city_options := dui.Combobox {
			label          = "City",
			placeholder    = "Search cities",
			width          = dui.fixed(220),
			disabled_items = {1},
			strict         = true,
			clearable      = true,
		}

		if dui.combobox(ui, &state.city_q, &state.city, CITIES[:], city_options).changed {
			state.changes += 1
		}
		dui.combobox(
			ui,
			&state.town_q,
			&state.town,
			CITIES[:],
			{
				label = "Town",
				placeholder = "Search towns",
				width = dui.fixed(220),
				disabled_items = {1},
				autocomplete = true,
			},
		)
		dui.text(ui, fmt.tprintf("Changes: %d", state.changes))
	}
}

main :: proc() {
	state := State {
		fruit  = -1,
		locked = -1,
		ro     = -1,
		size   = -1,
		city   = -1,
		town   = -1,
	}
	dui.run({title = "Selects", size = {500, 640}}, app, &state)
}
