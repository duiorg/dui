package tp

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	name:      strings.Builder,
	email:     strings.Builder,
	disabled:  strings.Builder,
	readonly:  strings.Builder,
	right:     strings.Builder,
	rtl:       strings.Builder,
	short:     strings.Builder,
	secret:    strings.Builder,
	narrow:    strings.Builder,
	mono:      strings.Builder,
	notes:     strings.Builder,
	brief:     strings.Builder,
	mixed:     strings.Builder,
	hook:      strings.Builder,
	no_drag:   strings.Builder,
	hide_mono: bool,
	hits:      [5]int,
}

replace_paste :: proc(data: rawptr, text: string) -> (string, bool) {
	return "HOOKED", true
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {padding = dui.all(24), gap = 40, width = dui.grow(), align = .Start}) {
		if dui.column(ui, {gap = 10}) {
			if dui.row(ui, {gap = 12, align = .Center}) {
				if dui.button(ui, "Hide mono").clicked {
					state.hide_mono = true
				}
				if dui.button(ui, "Clear mono").clicked {
					strings.builder_reset(&state.mono)
				}
			}
			dui.text(
				ui,
				fmt.tprintf(
					"Shortcut hits: c%d v%d x%d a%d z%d",
					state.hits[0],
					state.hits[1],
					state.hits[2],
					state.hits[3],
					state.hits[4],
				),
			)
			dui.field(ui, &state.name, {label = "Name", width = dui.fixed(300)})
			dui.field(ui, &state.email, {label = "Email", width = dui.fixed(300)})
			dui.field(
				ui,
				&state.disabled,
				{label = "Disabled", disabled = true, width = dui.fixed(300)},
			)
			dui.field(
				ui,
				&state.readonly,
				{label = "Read only", read_only = true, width = dui.fixed(300)},
			)
			dui.field(ui, &state.right, {label = "Right", align = .End, width = dui.fixed(300)})
			dui.field(ui, &state.rtl, {label = "Arabic", dir = .RTL, width = dui.fixed(300)})
			dui.field(ui, &state.short, {label = "Short", max_len = 5, width = dui.fixed(300)})
			dui.field(
				ui,
				&state.secret,
				{label = "Secret", password = true, width = dui.fixed(300)},
			)
			dui.field(ui, &state.narrow, {label = "Narrow", mono = true, width = dui.fixed(120)})
			if !state.hide_mono {
				dui.field(ui, &state.mono, {label = "Mono", mono = true, width = dui.fixed(300)})
			}
			dui.field(ui, &state.mixed, {label = "Mixed", width = dui.fixed(300)})
			dui.field(
				ui,
				&state.hook,
				{label = "Hook", width = dui.fixed(300), paste_hook = replace_paste},
			)
			dui.field(
				ui,
				&state.no_drag,
				{label = "No drag", mono = true, no_drag = true, width = dui.fixed(300)},
			)
		}
		if dui.column(ui, {gap = 10}) {
			dui.text_area(
				ui,
				&state.notes,
				{label = "Notes", rows = 2, max_rows = 2, width = dui.fixed(300)},
			)
			dui.text_area(
				ui,
				&state.brief,
				{label = "Brief", rows = 4, max_rows = 4, width = dui.fixed(300)},
			)
			if dui.scroll(ui, {width = dui.fixed(420), height = dui.fixed(100)}) {
				if dui.column(ui, {gap = 2, width = dui.grow(), select_text = true}) {
					for i in 1 ..= 8 {
						dui.text(ui, fmt.tprintf("Log line %d: some selectable text here", i))
					}
				}
			}
			if dui.column(ui, {gap = 10, select_text = true}) {
				dui.text(ui, "Block one is selectable.")
				dui.text(ui, "Block two is selectable too.")
			}
		}
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .C) {
		state.hits[0] += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .V) {
		state.hits[1] += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .X) {
		state.hits[2] += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .A) {
		state.hits[3] += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .Z) {
		state.hits[4] += 1
	}
}

main :: proc() {
	state: State
	strings.write_string(&state.disabled, "Locked")
	strings.write_string(&state.readonly, "Fixed text")
	strings.write_string(&state.right, "Right aligned")
	strings.write_string(&state.rtl, "مرحبا بالعالم")
	strings.write_string(&state.secret, "hunter2")
	strings.write_string(&state.narrow, "The quick brown fox jumps over the lazy dog")
	strings.write_string(&state.mono, "abcdefghijklmnop")
	strings.write_string(&state.no_drag, "abcdefghijklmnop")
	strings.write_string(
		&state.notes,
		"alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron pi rho sigma tau\nsecond paragraph here\nthird line",
	)
	strings.write_string(&state.brief, "abcdefghij\nab")
	strings.write_string(&state.mixed, "abc مرحبا def")
	dui.run({title = "Text fields", size = {1000, 700}}, app, &state)
}
