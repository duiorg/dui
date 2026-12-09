package fo_077_removal

import "core:fmt"
import "core:strings"
import "libs:dui"

FIELD_NAMES := [3]string{"Field A", "Field B", "Field C"}

State :: struct {
	alpha, beta, gamma: bool,
	gamma_removed:      int,
	inner_hidden:       bool,
	locked:             bool,
	lock_presses:       int,
	gen:                int,
	note:               strings.Builder,
	fields:             [3]strings.Builder,
	order:              [3]int,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .R) {
		state.order = {state.order[1], state.order[2], state.order[0]}
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .G) {
		state.gen += 1
	}

	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if state.alpha && dui.button(ui, "Alpha").clicked {
				state.alpha = false
			}
			if state.beta && dui.button(ui, "Beta").clicked {
				state.beta = false
			}
			if state.gamma && dui.button(ui, "Gamma").clicked {
				state.gamma = false
				state.gamma_removed += 1
			}
			dui.button(ui, "Outside")
		}
		dui.text(ui, fmt.tprintf("Gamma removed: %d", state.gamma_removed))

		if dui.column(ui, {gap = 8}) {
			wrapper_height := dui.fixed(30)
			if state.inner_hidden {
				wrapper_height = dui.fixed(0)
			}
			wrapper := dui.Box {
				width  = dui.grow(),
				height = wrapper_height,
				dir    = .Row,
				clip   = true,
			}
			if dui.box(ui, wrapper) {
				if dui.button(ui, "Inner").clicked {
					state.inner_hidden = true
				}
			}
			dui.button(ui, "Second")
		}

		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Lock", {disabled = state.locked}).clicked {
				state.locked = true
				state.lock_presses += 1
			}
			dui.button(ui, "Next")
		}
		dui.text(ui, fmt.tprintf("Lock presses: %d", state.lock_presses))

		if dui.column(ui, {gap = 6}) {
			dui.scope(ui, state.gen)
			dui.field(ui, &state.note, {label = "Note", width = dui.fixed(240)})
		}

		if dui.column(ui, {gap = 6}) {
			for i in state.order {
				dui.scope(ui, i)
				dui.field(ui, &state.fields[i], {label = FIELD_NAMES[i], width = dui.fixed(240)})
			}
		}
	}
}

main :: proc() {
	state: State
	state.alpha = true
	state.beta = true
	state.gamma = true
	state.order = {0, 1, 2}
	dui.run({title = "fo-077-removal", size = {900, 800}}, app, &state)
}
