package fields

import "core:fmt"
import "core:strings"
import "libs:doui"

State :: struct {
	search:   strings.Builder,
	price:    strings.Builder,
	width:    strings.Builder,
	site:     strings.Builder,
	title:    strings.Builder,
	email:    strings.Builder,
	password: strings.Builder,
	soft:     strings.Builder,
	notes:    strings.Builder,
	saved:    string,
	log:      [dynamic]string,
	soft_st:  doui.Field_Style,
	styled:   bool,
}

log :: proc(s: ^State, line: string) {
	inject_at(&s.log, 0, strings.clone(line))
	if len(s.log) > 6 {
		delete(pop(&s.log))
	}
}

section :: proc(ui: ^doui.Context, title, note: string) {
	doui.gap(ui, 8)
	doui.text(ui, title, {weight = .Bold, size = 16})
	doui.muted(ui, note)
}

search :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Custom adornments",
		"field_begin, field_text and field_end put any content around the text. Press ⌘K anywhere: doui.focus works on the field's id even before it is drawn.",
	)
	search_id := doui.id(ui, "search")
	if doui.shortcut(ui, {.Cmd}, .K) {
		doui.focus(ui, search_id)
	}
	doui.field_begin(
		ui,
		&s.search,
		{id = search_id, label = "Search", placeholder = "Search files", width = doui.fixed(360)},
	)
	doui.icon(ui, .Search, 14, MUTED_FG)
	doui.field_text(ui)
	if strings.builder_len(s.search) > 0 {
		if doui.icon_button(ui, .Close, "Clear", {size = .Small}).clicked {
			strings.builder_reset(&s.search)
			doui.focus(ui, search_id)
		}
	} else {
		doui.kbd(ui, "⌘K")
	}
	doui.field_end(ui)
}

adornments :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Prefix and suffix",
		"prefix and suffix are plain text drawn in the field's adornment color. align moves the value.",
	)
	if doui.row(ui, {gap = 12, wrap = true, row_gap = 12}) {
		doui.field(
			ui,
			&s.price,
			{label = "Price", prefix = "$", suffix = "USD", align = .End, width = doui.fixed(180)},
		)
		doui.field(ui, &s.width, {label = "Width", suffix = "px", align = .End, width = doui.fixed(120)})
		doui.field(
			ui,
			&s.site,
			{label = "Website", prefix = "https://", placeholder = "example.com", width = doui.fixed(280)},
		)
	}
}

rename :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Commit and cancel",
		"result.committed fires on Enter or when focus leaves after an edit. revert_on_escape restores the text and sets cancelled. select_on_focus and blur_on_enter make it feel like an inline rename.",
	)
	title_id := doui.id(ui, "title")
	if doui.row(ui, {gap = 8, align = .Center}) {
		result := doui.field(
			ui,
			&s.title,
			{
				id = title_id,
				label = "Title",
				select_on_focus = true,
				revert_on_escape = true,
				blur_on_enter = true,
				width = doui.fixed(280),
			},
		)
		if result.committed {
			delete(s.saved)
			s.saved = strings.clone(strings.to_string(s.title))
			log(s, fmt.tprintf("committed \"%s\"", s.saved))
		}
		if result.cancelled {
			log(s, "cancelled, text restored")
		}
		if result.submitted {
			log(s, "submitted with Enter")
		}
		if doui.button(ui, "Rename", {variant = .Secondary}).clicked {
			doui.focus(ui, title_id)
		}
	}
	doui.text(ui, fmt.tprintf("Saved title: %s", s.saved), {color = MUTED_FG})
	if doui.column(ui, {gap = 2}) {
		for line, i in s.log {
			doui.scope(ui, i)
			doui.text(ui, line, {mono = true, size = 12})
		}
	}
}

validation :: proc(ui: ^doui.Context, s: ^State) {
	section(
		ui,
		"Invalid and password",
		"invalid = true switches to the danger border and ring and tells screen readers.",
	)
	email := strings.to_string(s.email)
	bad := len(email) > 0 && !strings.contains(email, "@")
	if doui.row(ui, {gap = 12, align = .Start}) {
		if doui.column(ui, {gap = 4}) {
			doui.field(
				ui,
				&s.email,
				{label = "Email", placeholder = "you@example.com", invalid = bad, width = doui.fixed(260)},
			)
			if bad {
				doui.text(ui, "An email needs an @", {size = 12, color = DANGER})
			}
		}
		doui.field(
			ui,
			&s.password,
			{label = "Password", password = true, placeholder = "Password", width = doui.fixed(200)},
		)
	}
}

styled :: proc(ui: ^doui.Context, s: ^State) {
	if !s.styled {
		s.styled = true
		s.soft_st = ui.styles.field
		s.soft_st.fill = MUTED
		s.soft_st.border = {}
		s.soft_st.hover_fill = SECONDARY_HOVER
		s.soft_st.hover_border = {}
		s.soft_st.focus_fill = BG
		s.soft_st.radius = 999
		s.soft_st.padding = {14, 6, 14, 6}
	}
	section(
		ui,
		"Field_Style",
		"hover_fill, hover_border and focus_fill change the field as the pointer and focus move. This one is filled, borderless and round.",
	)
	doui.field(
		ui,
		&s.soft,
		{label = "Soft", placeholder = "Hover, then click", style = &s.soft_st, width = doui.fixed(320)},
	)
}

area :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Text area", "rows sets the starting height and max_rows where it stops growing and scrolls.")
	doui.text_area(
		ui,
		&s.notes,
		{label = "Notes", placeholder = "Write a few lines…", rows = 3, max_rows = 6, width = doui.fixed(480)},
	)
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.scroll(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {padding = doui.all(24), gap = 10, width = doui.grow()}) {
			doui.heading(ui, "Fields")
			search(ui, s)
			adornments(ui, s)
			rename(ui, s)
			validation(ui, s)
			styled(ui, s)
			area(ui, s)
		}
	}
}

main :: proc() {
	state: State
	strings.write_string(&state.title, "Quarterly report")
	strings.write_string(&state.price, "120")
	strings.write_string(&state.width, "640")
	state.saved = strings.clone("Quarterly report")
	doui.run({title = "Fields", size = {900, 760}}, app, &state)
}

BG :: doui.Color{0xff, 0xff, 0xff, 255}
DANGER :: doui.Color{0xdc, 0x26, 0x26, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
SECONDARY_HOVER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
