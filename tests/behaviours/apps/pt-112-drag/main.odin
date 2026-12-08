package pt_112_drag

import "core:fmt"
import "core:strings"
import "libs:dui"

Item_Drag :: struct {
	name: string,
}

Card_Drag :: struct {
	name: string,
}

Pick_Drag :: struct {
	name: string,
}

Text_Drag :: struct {
	name: string,
}

Color_Drag :: struct {
	name: string,
}

State :: struct {
	clicks_a: int,
	clicks_b: int,
	locked:   int,
	fav:      int,
	title:    strings.Builder,
	dropped:  string,
	inner:    string,
	outer:    string,
	multi:    string,
	over:     bool,
	order:    [dynamic]string,
	reorder:  dui.Reorder,
	moves:    int,
	tab:      int,
	page:     int,
	picks:    dui.Selection,
	knob:     f32,
	undo:     [dynamic][2]int,
}

PICKS :: [?]string{"Pick 1", "Pick 2", "Pick 3"}

app :: proc(ui: ^dui.UI, state: ^State) {
	copy_mod :: proc(ui: ^dui.UI) -> bool {
		is_copy := .Ctrl in ui.mods
		if ui.host.platform == .Mac {
			is_copy = .Alt in ui.mods
		}
		return is_copy
	}

	if dui.row(ui, {padding = dui.all(24), gap = 32, width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {gap = 10, width = dui.fixed(300)}) {
			dui.heading(ui, "Drag and drop")
			dui.text(ui, fmt.tprintf("Clicked A: %d", state.clicks_a))
			dui.text(ui, fmt.tprintf("Clicked B: %d", state.clicks_b))
			dui.text(ui, fmt.tprintf("Clicked locked: %d", state.locked))
			dui.text(ui, fmt.tprintf("Fav clicks: %d", state.fav))

			if dui.button(ui, "Item A", {width = dui.fixed(160)}).clicked {
				state.clicks_a += 1
			}
			dui.drag_source(ui, Item_Drag{"Item A"})
			if dui.button(ui, "Item B", {width = dui.fixed(160)}).clicked {
				state.clicks_b += 1
			}
			dui.drag_source(ui, Item_Drag{"Item B"})

			if dui.button(ui, "Locked item", {width = dui.fixed(160)}).clicked {
				state.locked += 1
			}

			if dui.button(ui, "Note", {width = dui.fixed(160)}).clicked {}
			dui.drag_source(ui, Text_Drag{"Note"})
			if dui.button(ui, "Chip", {width = dui.fixed(160)}).clicked {}
			dui.drag_source(ui, Color_Drag{"Chip"})

			if dui.row(ui, {gap = 8, align = .Center, label = "Card", role = .Group}) {
				if dui.button(ui, "Fav").clicked {
					state.fav += 1
				}
				dui.field(ui, &state.title, {label = "Title", width = dui.fixed(120)})
			}
			dui.drag_source(ui, Card_Drag{"Card"})

			if dui.listbox_multi(ui, &state.picks, {label = "Picks", width = dui.fixed(160)}) {
				for pick, i in PICKS {
					dui.option(ui, pick, {key = u64(i + 1)})
					dui.drag_source(ui, Pick_Drag{pick})
				}
			}

			pager := dui.Box {
				width     = dui.fixed(160),
				height    = dui.fixed(60),
				padding   = dui.all(4),
				fill      = dui.rgb(0xe5e7eb),
				role      = .Group,
				label     = "Pager",
				clickable = true,
			}
			if dui.box(ui, pager) {
				if dui.box(
					ui,
					{
						width = dui.fixed(32),
						height = dui.grow(),
						fill = dui.rgb(0x2563eb),
						radius = 4,
						translate = {state.knob, 0},
					},
				) {}
			}

			snaps := [?]f32{0, 60, 120}
			if !dui.throwable(ui, ui.last_id, &state.knob, {snaps = snaps[:], paging = true}) {
				for snap, snap_idx in snaps {
					if state.knob == snap {
						state.page = snap_idx
					}
				}
			}
			dui.text(ui, fmt.tprintf("Page %d", state.page + 1))
		}

		if dui.column(ui, {gap = 10, width = dui.fixed(300)}) {
			if dui.box(
				ui,
				{
					width = dui.fixed(280),
					height = dui.fixed(70),
					role = .Group,
					label = "Drop zone",
					padding = dui.all(8),
				},
			) {
				dui.text(ui, "Drop zone")
			}
			drop_zone_id := ui.last_id
			state.over = dui.drag_over(ui, drop_zone_id, Item_Drag)
			if payload, ok := dui.drop_target(ui, Item_Drag); ok {
				operation := "move"
				if copy_mod(ui) {
					operation = "copy"
				}
				state.dropped = fmt.aprintf("Dropped %s: %s", payload.name, operation)
			}
			if payload, ok := dui.drop_target(ui, Card_Drag); ok {
				operation := "move"
				if copy_mod(ui) {
					operation = "copy"
				}
				state.dropped = fmt.aprintf("Dropped %s: %s", payload.name, operation)
			}
			if payload, ok := dui.drop_target(ui, Pick_Drag); ok {
				picked := false
				for pick, i in PICKS {
					picked ||= pick == payload.name && dui.selection_has(&state.picks, u64(i + 1))
				}

				if picked && len(state.picks.keys) > 1 {
					state.dropped = fmt.aprintf("Dropped %d items", len(state.picks.keys))
				} else {
					operation := "move"
					if copy_mod(ui) {
						operation = "copy"
					}
					state.dropped = fmt.aprintf("Dropped %s: %s", payload.name, operation)
				}
			}

			dropped_text := state.dropped
			if state.dropped == "" {
				dropped_text = "Dropped: nothing yet"
			}
			dui.text(ui, dropped_text)

			over_text := "Over: no"
			if state.over {
				over_text = "Over: yes"
			}
			dui.text(ui, over_text)

			operation := "move"
			if copy_mod(ui) {
				operation = "copy"
			}
			dui.text(ui, fmt.tprintf("Operation: %s", operation))

			if dui.column(
				ui,
				{
					padding = dui.all(8),
					width = dui.fixed(280),
					label = "Outer zone",
					role = .Group,
				},
			) {
				dui.text(ui, "Outer zone")
				if dui.box(
					ui,
					{
						width = dui.fixed(200),
						height = dui.fixed(60),
						role = .Group,
						label = "Inner zone",
					},
				) {
					dui.text(ui, "Inner zone")
				}
				if payload, ok := dui.drop_target(ui, Item_Drag); ok {
					state.inner = fmt.aprintf("Inner got %s", payload.name)
				}
			}
			if payload, ok := dui.drop_target(ui, Text_Drag); ok {
				state.outer = fmt.aprintf("Outer got %s", payload.name)
			}
			dui.text(ui, state.inner)
			dui.text(ui, state.outer)

			if dui.box(
				ui,
				{
					width = dui.fixed(280),
					height = dui.fixed(50),
					role = .Group,
					label = "Multi zone",
				},
			) {
				dui.text(ui, "Multi zone")
			}
			if payload, ok := dui.drop_target(ui, Item_Drag); ok {
				state.multi = fmt.aprintf("Multi got %s", payload.name)
			}
			if payload, ok := dui.drop_target(ui, Color_Drag); ok {
				state.multi = fmt.aprintf("Multi got %s", payload.name)
			}
			dui.text(ui, state.multi)

			if dui.tabs(ui, &state.tab, {"First", "Second", "Third"}, {label = "Pages"}) {
			}
		}

		if dui.column(ui, {gap = 6, width = dui.fixed(240)}) {
			order_text := strings.join(state.order[:], " ", context.temp_allocator)
			dui.text(ui, fmt.tprintf("Order: %s", order_text))
			dui.text(ui, fmt.tprintf("Moves: %d", state.moves))
			if dui.reorder(
				ui,
				&state.reorder,
				{gap = 4, width = dui.grow(), role = .Group, label = "Reorder list"},
			) {
				for name, i in state.order {
					dui.scope(ui, name)
					if dui.reorder_item(
						ui,
						i,
						{width = dui.grow(), height = dui.fixed(32), role = .Group, label = name},
					) {
						dui.text(ui, name)
					}
				}
			}
			if payload, ok := dui.drop_target(ui, Color_Drag); ok {
				state.multi = fmt.aprintf("Reorder got %s", payload.name)
			}
			if state.reorder.moved {
				moved := state.order[state.reorder.from]
				ordered_remove(&state.order, state.reorder.from)
				inject_at(&state.order, state.reorder.to, moved)
				append(&state.undo, [2]int{state.reorder.from, state.reorder.to})
				state.moves += 1
			}
			if len(state.undo) > 0 && dui.shortcut(ui, {dui.primary_mod(ui)}, .Z) {
				step := pop(&state.undo)
				moved_from := step[1]
				moved := state.order[moved_from]
				ordered_remove(&state.order, moved_from)
				inject_at(&state.order, step[0], moved)
			}
		}
	}
}

main :: proc() {
	state: State
	append(&state.order, "Alpha", "Beta", "Gamma")
	dui.run({title = "Drag lab", size = {1000, 700}}, app, &state)
}
