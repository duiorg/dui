package tk_081

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	log:          string,
	tokens:       [dynamic]string,
	line:         strings.Builder,
	body:         strings.Builder,
	capped:       strings.Builder,
	capped_body:  strings.Builder,
	utf16:        strings.Builder,
	disabled:     strings.Builder,
	password:     strings.Builder,
	secret:       strings.Builder,
	rtl:          strings.Builder,
	hooked:       strings.Builder,
	paste_hooked: strings.Builder,
	shout:        strings.Builder,
	token_draft:  strings.Builder,
	locked:       strings.Builder,
}

hooked_key :: proc(data: rawptr, key: dui.Key, mods: dui.Mods) -> bool {
	return key == .Enter || key == .Tab
}

take_paste :: proc(data: rawptr, text: string) -> (string, bool) {
	return "", true
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {padding = dui.all(16), gap = 24, width = dui.grow()}) {
		if dui.column(ui, {gap = 8, width = dui.fixed(300)}) {
			dui.text(ui, fmt.tprintf("Log: %s", state.log))
			if dui.field(ui, &state.line, {label = "Line", width = dui.grow()}).submitted {
				state.log = "submitted"
			}
			dui.text_area(ui, &state.body, {label = "Body", rows = 4, width = dui.grow()})
			dui.field(ui, &state.capped, {label = "Capped", max_len = 5, width = dui.grow()})
			dui.text_area(
				ui,
				&state.capped_body,
				{label = "Capped body", max_len = 4, rows = 3, width = dui.grow()},
			)
			dui.field(ui, &state.utf16, {label = "Utf16", max_len = 3, width = dui.grow()})
			dui.field(
				ui,
				&state.disabled,
				{label = "Disabled", disabled = true, width = dui.grow()},
			)
			dui.field(
				ui,
				&state.password,
				{label = "Password", password = true, width = dui.grow()},
			)
		}

		if dui.column(ui, {gap = 8, width = dui.fixed(300)}) {
			dui.text_area(
				ui,
				&state.secret,
				{label = "Secret body", password = true, rows = 3, width = dui.grow()},
			)
			dui.field(ui, &state.rtl, {label = "Rtl", dir = .RTL, width = dui.grow()})
			dui.text_area(
				ui,
				&state.hooked,
				{label = "Hooked", rows = 3, width = dui.grow(), key_hook = hooked_key},
			)
			dui.field(
				ui,
				&state.paste_hooked,
				{label = "Paste hooked", width = dui.grow(), paste_hook = take_paste},
			)
			if dui.field(ui, &state.shout, {label = "Shout", width = dui.grow()}).changed {
				upper := strings.to_upper(strings.to_string(state.shout), context.temp_allocator)
				strings.builder_reset(&state.shout)
				strings.write_string(&state.shout, upper)
			}
			token_submitted :=
				dui.field(ui, &state.token_draft, {label = "Token input", width = dui.grow()}).submitted
			token_has_text := strings.builder_len(state.token_draft) > 0
			if token_submitted && token_has_text {
				token_text := strings.to_string(state.token_draft)
				append(&state.tokens, strings.clone(token_text))
				strings.builder_reset(&state.token_draft)
			}

			token_draft_empty := strings.builder_len(state.token_draft) == 0
			if token_draft_empty && len(state.tokens) > 0 && dui.key_pressed(ui, .Backspace) {
				delete(pop(&state.tokens))
			}

			tokens_text := strings.join(state.tokens[:], ", ", context.temp_allocator)
			dui.text(ui, fmt.tprintf("Tokens: %s", tokens_text))
			if dui.button(ui, "Load long").clicked {
				strings.builder_reset(&state.capped)
				strings.write_string(&state.capped, "abcdefgh")
			}
		}

		if dui.column(ui, {gap = 8, width = dui.fixed(300)}) {
			if dui.scroll(
				ui,
				{
					width = dui.fixed(300),
					height = dui.fixed(420),
					padding = dui.all(8),
					gap = 6,
					role = .Scroll_Area,
					label = "Long",
				},
			) {
				dui.field(
					ui,
					&state.locked,
					{label = "Locked", read_only = true, width = dui.grow()},
				)
				for i in 0 ..< 30 {
					dui.text(ui, fmt.tprintf("Row %d", i), {key = u64(i)})
				}
				dui.text(ui, "Last row")
			}
		}
	}

	if dui.shortcut(ui, {dui.primary_mod(ui)}, .A) {
		state.log = "cmd+a"
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .F) {
		state.log = "cmd+f"
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .Enter) {
		state.log = "send"
	}
	if dui.shortcut(ui, {}, .F10) {
		state.log = "f10"
	}
}

main :: proc() {
	state: State
	strings.write_string(&state.disabled, "fixed")
	strings.write_string(&state.locked, "locked text")
	dui.run({title = "tk-081", size = {980, 700}}, app, &state)
}
