package co171_list

import "core:fmt"
import "core:slice"
import "libs:dui"

FRUITS := [?]string{"Apple", "Banana", "Cherry", "Date", "Elder"}
PICKS := [?]string{"Open", "Copy", "Paste"}

Item :: struct {
	name: string,
	key:  u64,
}

State :: struct {
	fruits:     dui.Selection,
	near:       int,
	picker_sel: int,
	wide_sel:   int,
	keyed:      [dynamic]Item,
	keyed_sel:  int,
	plain:      [dynamic]string,
	plain_sel:  int,
	long_sel:   int,
	gen:        int,
	empty_sel:  int,
	picked:     string,
	buf:        [96]u8,
	chat:       [dynamic]string,
	next_key:   u64,
}

set_status :: proc(state: ^State, format: string, args: ..any) {
	state.picked = fmt.bprintf(state.buf[:], format, ..args)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(20), gap = 12, width = dui.grow()}) {
			if dui.key_pressed(ui, .Equals) {
				state.next_key += 1
				name := fmt.aprintf("New %d", state.next_key)
				inject_at(&state.keyed, 0, Item{name = name, key = state.next_key + 100})
				inject_at(&state.plain, 0, name)
			}
			dui.heading(ui, "Lists")

			status_text := state.picked
			if state.picked == "" do status_text = "Select a row."

			dui.muted(ui, status_text)

			if dui.row(ui, {gap = 8}) {
				if dui.button(ui, "Insert top").clicked {
					state.next_key += 1
					name := fmt.aprintf("New %d", state.next_key)
					inject_at(&state.keyed, 0, Item{name = name, key = state.next_key + 100})
					inject_at(&state.plain, 0, name)
				}
				if dui.button(ui, "Remove selected").clicked &&
				   state.keyed_sel >= 0 &&
				   state.keyed_sel < len(state.keyed) {
					ordered_remove(&state.keyed, state.keyed_sel)
				}

				if dui.button(ui, "Sort").clicked do slice.reverse(state.keyed[:])
				if dui.button(ui, "Pick third").clicked do state.keyed_sel = 2
				if dui.button(ui, "Reset").clicked do state.gen += 1
			}

			if dui.row(ui, {gap = 16, wrap = true, row_gap = 16, width = dui.grow()}) {
				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Fruit")
					if dui.listbox_multi(
						ui,
						&state.fruits,
						{label = "Fruits", height = dui.fixed(200), width = dui.grow()},
					) {
						for fruit, i in FRUITS {
							dui.option(ui, fruit, {disabled = i == 1 || i == 3})
						}
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Keyed")
					if dui.listbox(
						ui,
						&state.keyed_sel,
						{label = "Keyed", height = dui.fixed(200), width = dui.grow()},
					) {
						for item in state.keyed {
							dui.option(ui, item.name, {key = item.key})
						}
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Plain")
					if dui.listbox(
						ui,
						&state.plain_sel,
						{label = "Plain", height = dui.fixed(200), width = dui.grow()},
					) {
						for name in state.plain {
							dui.option(ui, name)
						}
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(240)}) {
					dui.label(ui, "Long")
					dui.button(ui, "Before")
					if dui.listbox(
						ui,
						&state.long_sel,
						{
							label = "Long",
							height = dui.fixed(200),
							width = dui.grow(),
							key = u64(state.gen),
							virtual = true,
						},
					) {
						for i in 0 ..< 500 {
							if i % 100 == 0 {
								dui.list_section(ui, fmt.tprintf("Section %d", i / 100 + 1))
							}
							dui.option(ui, fmt.tprintf("Row %03d", i + 1))
						}
					}
					if dui.scroll_near_end(ui, ui.last_id) {
						state.near += 1
					}
					dui.text(ui, fmt.tprintf("Near end: %d", state.near))
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Wide")
					if dui.listbox(
						ui,
						&state.wide_sel,
						{label = "Wide", height = dui.fixed(200), width = dui.grow()},
					) {
						for option_number in 1 ..= 5 {
							dui.option(
								ui,
								fmt.tprintf(
									"Wide option %d with a label much longer than the list is wide",
									option_number,
								),
							)
						}
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Empty")
					if dui.listbox(
						ui,
						&state.empty_sel,
						{label = "Empty", height = dui.fixed(80), width = dui.grow()},
					) {
						dui.muted(ui, "No items")
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(200)}) {
					dui.label(ui, "Picker")
					if dui.listbox(
						ui,
						&state.picker_sel,
						{
							label = "Picker",
							height = dui.fixed(120),
							width = dui.grow(),
							none = true,
						},
					) {
						for pick in PICKS {
							if dui.option(ui, pick).clicked {
								set_status(state, "Clicked: %s", pick)
							}
						}
					}
				}

				if dui.column(ui, {gap = 6, width = dui.fixed(240)}) {
					dui.label(ui, "Chat")
					if dui.scroll(
						ui,
						{
							height = dui.fixed(160),
							width = dui.grow(),
							role = .Scroll_Area,
							label = "Chat",
						},
						follow = true,
					) {
						if dui.column(ui, {gap = 4, width = dui.grow()}) {
							for message in state.chat {
								dui.text(ui, message)
							}
						}
					}
					if dui.button(ui, "Send").clicked {
						append(&state.chat, fmt.aprintf("Message %d", len(state.chat) + 1))
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	for item_number in 1 ..= 5 {
		name := fmt.aprintf("K%d", item_number)
		append(&state.keyed, Item{name = name, key = u64(item_number)})
		append(&state.plain, fmt.aprintf("P%d", item_number))
	}
	state.next_key = 5
	for message_number in 1 ..= 40 {
		append(&state.chat, fmt.aprintf("Message %d", message_number))
	}
	dui.run({title = "Lists", size = {900, 1000}}, app, &state)
}
