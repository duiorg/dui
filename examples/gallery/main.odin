package gallery

import "core:fmt"
import "core:os"
import "core:strings"
import "libs:dui"

Todo :: struct {
	text: string,
	done: bool,
}

State :: struct {
	page:     int,
	dark:     Maybe(bool),
	styled:   Maybe(bool),
	clicks:   int,
	name:     strings.Builder,
	email:    strings.Builder,
	password: strings.Builder,
	bio:      strings.Builder,
	note:     strings.Builder,
	scratch:  strings.Builder,
	rtl:      strings.Builder,
	initials: strings.Builder,
	lock:     bool,
	search:   strings.Builder,
	agree:    bool,
	notify:   bool,
	plan:     int,
	volume:   f32,
	fruit:    int,
	city:     int,
	city_q:   strings.Builder,
	pop_open: bool,
	dlg_open: bool,
	confirm:  bool,
	last:     string,
	grid:     bool,
	tab:      int,
	list:     int,
	adv:      bool,
	todos:    [dynamic]Todo,
	new_todo: strings.Builder,
	filter:   int,
	status:   string,
	motion:   Motion_Demo,
}

Motion_Demo :: struct {
	plan:  int,
	saved: bool,
	wide:  bool,
	order: [5]int,
	moved: bool,
	slow:  bool,
	open:  bool,
}

PAGES := [?]string {
	"Buttons",
	"Forms",
	"Overlays",
	"Menus",
	"Lists",
	"Text",
	"Layout",
	"Todo",
	"Motion",
	"Document",
	"Images",
	"Icons",
}
LANDSCAPE :: "examples/gallery/assets/landscape.png"
PORTRAIT :: "examples/gallery/assets/portrait.png"
MISSING :: "examples/gallery/assets/missing.png"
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

section :: proc(ui: ^dui.Context, title, subtitle: string) {
	dui.heading(ui, title, 22)
	dui.muted(ui, subtitle)
}

page_buttons :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Buttons", "Variants, sizes, icons and states.")
	if dui.card(ui, {width = dui.grow()}) {
		if dui.row(ui, {gap = 8, wrap = true, width = dui.grow()}) {
			if dui.button(ui, "Primary", {variant = .Primary}).clicked {
				state.clicks += 1
			}
			if dui.button(ui, "Secondary", {variant = .Secondary}).clicked {
				state.clicks += 1
			}
			if dui.button(ui, "Outline", {variant = .Outline}).clicked {
				state.clicks += 1
			}
			if dui.button(ui, "Ghost", {variant = .Ghost}).clicked {
				state.clicks += 1
			}
			if dui.button(ui, "Delete", {variant = .Danger, icon = .Close}).clicked {
				state.clicks += 1
			}
			dui.button(ui, "Disabled", {disabled = true})
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.button(ui, "Small", {size = .Small})
			dui.button(ui, "Medium")
			dui.button(ui, "Large", {size = .Large, variant = .Primary})
			dui.icon_button(ui, .Plus, "Add")
			dui.tooltip(ui, "Add an item")
			dui.icon_button(ui, .More, "More")
			dui.tooltip(ui, "More actions")
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.text(ui, fmt.tprintf("Clicked %d times", state.clicks))
			dui.badge(ui, "New")
			dui.badge(ui, "Primary", .Primary)
			dui.badge(ui, "Danger", .Danger)

			shortcut_hint := "Ctrl+K"
			if ui.host.platform == .Mac {
				shortcut_hint = "⌘K"
			}
			dui.kbd(ui, shortcut_hint)
			dui.link(ui, "A link")
		}

		progress := f32(state.clicks % 11) / 10
		dui.progress(ui, progress, "Progress")
	}
}

page_forms :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Forms", "Text fields, choices and ranges.")
	if dui.card(ui, {width = dui.fixed(520)}) {
		dui.label(ui, "Name")
		dui.field(ui, &state.name, {label = "Name", placeholder = "Ada Lovelace", width = dui.grow()})
		dui.label(ui, "Email")
		dui.field(ui, &state.email, {label = "Email", placeholder = "ada@example.com", width = dui.grow()})
		dui.label(ui, "Password")
		dui.field(
			ui,
			&state.password,
			{label = "Password", placeholder = "At least 8 characters", password = true, width = dui.grow()},
		)
		dui.label(ui, "Bio")
		dui.text_area(ui, &state.bio, {label = "Bio", placeholder = "Tell us about yourself", rows = 4})
		dui.checkbox(ui, "I agree to the terms", &state.agree)
		dui.toggle_switch(ui, "Email notifications", &state.notify)
		dui.label(ui, "Plan")
		dui.radio_group(ui, &state.plan, {"Free", "Pro", "Team"}, {horizontal = true, label = "Plan"})

		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Volume")
			dui.slider(ui, &state.volume, {min = 0, max = 100, step = 1, label = "Volume"})
			dui.text(ui, fmt.tprintf("%.0f", state.volume), {width = dui.fixed(30)})
		}

		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.select(ui, &state.fruit, FRUITS[:], {label = "Fruit", placeholder = "Pick a fruit"})
			dui.combobox(
				ui,
				&state.city_q,
				&state.city,
				CITIES[:],
				{label = "City", placeholder = "Search cities", width = dui.fixed(220)},
			)
		}

		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Submit", {variant = .Primary, disabled = !state.agree}).clicked {
				state.status = fmt.aprintf("Submitted %s", strings.to_string(state.name))
				dui.announce(ui, state.status)
			}
			if len(state.status) > 0 {
				dui.text(ui, state.status, {color = C.muted_fg})
			}
		}
	}
}

page_overlays :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Overlays", "Popover, dialog and tooltip, with focus handling.")
	if dui.card(ui, {width = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Open popover").clicked {
				state.pop_open = !state.pop_open
			}
			if dui.popover(ui, &state.pop_open, {label = "Dimensions", width = dui.fixed(260)}) {
				dui.text(ui, "Dimensions", {weight = .Bold})
				dui.muted(ui, "Set the dimensions for the layer.")
				dui.field(ui, &state.name, {label = "Width", placeholder = "100%", width = dui.grow()})
				if dui.button(ui, "Apply", {variant = .Primary}).clicked {
					state.pop_open = false
				}
			}

			if dui.button(ui, "Edit profile", {variant = .Primary}).clicked {
				state.dlg_open = true
			}
			dui.tooltip(ui, "Opens a modal dialog")

			if dui.button(ui, "Delete account", {variant = .Danger}).clicked {
				state.confirm = true
			}
		}
		dui.muted(ui, "Hover the buttons for tooltips. Escape closes, focus returns to the trigger.")
	}

	if dui.dialog(ui, &state.dlg_open, {title = "Edit profile", description = "Make changes to your profile here."}) {
		dui.label(ui, "Name")
		dui.field(ui, &state.name, {label = "Name", width = dui.grow()})
		dui.label(ui, "Email")
		dui.field(ui, &state.email, {label = "Email", width = dui.grow()})
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Cancel").clicked {
				state.dlg_open = false
			}
			if dui.button(ui, "Save changes", {variant = .Primary}).clicked {
				state.dlg_open = false
				state.status = "Profile saved"
			}
		}
	}

	if dui.dialog(
		ui,
		&state.confirm,
		{
			title = "Are you absolutely sure?",
			description = "This action cannot be undone.",
			alert = true,
			no_close = true,
			width = 400,
		},
	) {
		if dui.row(ui, {gap = 8, width = dui.grow(), justify = .End}) {
			if dui.button(ui, "Cancel").clicked {
				state.confirm = false
			}
			if dui.button(ui, "Delete", {variant = .Danger}).clicked {
				state.confirm = false
				state.status = "Account deleted"
			}
		}
	}

	if len(state.status) > 0 {
		dui.text(ui, state.status)
	}
}

page_menus :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Menus", "Menubar, dropdown with submenu, and a context menu.")
	if dui.menubar(ui) {
		if dui.menubar_menu(ui, "File") {
			if dui.menu_item(ui, "New file", {shortcut = "⌘N"}) {
				state.last = "New file"
			}
			if dui.menu_item(ui, "Open…", {shortcut = "⌘O"}) {
				state.last = "Open"
			}
			dui.menu_separator(ui)
			if dui.submenu(ui, "Export") {
				if dui.menu_item(ui, "PNG") {
					state.last = "Export PNG"
				}
				if dui.menu_item(ui, "PDF") {
					state.last = "Export PDF"
				}
			}
		}

		if dui.menubar_menu(ui, "Edit") {
			if dui.menu_item(ui, "Undo", {shortcut = "⌘Z"}) {
				state.last = "Undo"
			}
			if dui.menu_item(ui, "Redo", {shortcut = "⇧⌘Z"}) {
				state.last = "Redo"
			}
		}

		if dui.menubar_menu(ui, "View") {
			if dui.menu_check(ui, "Show grid", &state.grid) {
				state.last = "Toggle grid"
			}
		}
	}

	if dui.row(ui, {gap = 8, align = .Center}) {
		actions := dui.menu_button(ui, "Actions")
		if dui.menu(ui, actions) {
			dui.menu_label(ui, "My account")
			if dui.menu_item(ui, "Profile", {icon = .Dot}) {
				state.last = "Profile"
			}
			if dui.menu_item(ui, "Settings", {shortcut = "⌘,"}) {
				state.last = "Settings"
			}
			if dui.menu_item(ui, "Billing", {disabled = true}) {
				state.last = "Billing"
			}
			dui.menu_separator(ui)

			if dui.submenu(ui, "Invite users") {
				if dui.menu_item(ui, "Email") {
					state.last = "Invite by email"
				}
				if dui.menu_item(ui, "Message") {
					state.last = "Invite by message"
				}
				if dui.submenu(ui, "More") {
					if dui.menu_item(ui, "Link") {
						state.last = "Invite by link"
					}
				}
			}
			dui.menu_separator(ui)

			if dui.menu_item(ui, "Log out", {danger = true, shortcut = "⇧⌘Q"}) {
				state.last = "Log out"
			}
		}

		last_action := "No action yet"
		if len(state.last) > 0 {
			last_action = fmt.tprintf("Last action: %s", state.last)
		}
		dui.text(ui, last_action, {color = C.muted_fg})
	}

	if dui.box(
		ui,
		{
			width = dui.fixed(420),
			height = dui.fixed(160),
			border = C.input,
			border_width = 1,
			radius = 8,
			align = .Center,
			justify = .Center,
			role = .Group,
			label = "Right click area",
			text = {color = C.muted_fg},
		},
	) {
		dui.text(ui, "Right click here")
	}

	if dui.context_menu(ui) {
		if dui.menu_item(ui, "Back", {shortcut = "⌘["}) {
			state.last = "Back"
		}
		if dui.menu_item(ui, "Reload", {shortcut = "⌘R"}) {
			state.last = "Reload"
		}
		dui.menu_separator(ui)
		if dui.menu_check(ui, "Show grid", &state.grid) {
			state.last = "Toggle grid"
		}
	}
}

page_lists :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Lists and tabs", "Listbox with typeahead, tabs, disclosure.")
	if dui.row(ui, {gap = 16, width = dui.grow()}) {
		if dui.card(ui, {width = dui.fixed(260)}) {
			dui.label(ui, "Fruit")
			if dui.listbox(ui, &state.list, {label = "Fruits", height = dui.fixed(220)}) {
				for fruit in FRUITS {
					dui.option(ui, fruit)
				}
			}
			dui.muted(ui, fmt.tprintf("Selected: %s", FRUITS[state.list]))
		}

		if dui.card(ui, {width = dui.grow()}) {
			if dui.tabs(ui, &state.tab, {"Account", "Password", "Team"}, {label = "Settings"}) {
				switch state.tab {
				case 0:
					dui.text(ui, "Make changes to your account here.")
					dui.field(ui, &state.name, {label = "Account name", width = dui.grow()})
				case 1:
					dui.text(ui, "Change your password here.")
					dui.field(ui, &state.email, {label = "Password", width = dui.grow()})
				case 2:
					dui.text(ui, "Invite your team.")
				}
			}

			if dui.disclosure(ui, "Advanced settings", &state.adv) {
				dui.checkbox(ui, "Enable experimental features", &state.grid)
				dui.muted(ui, "These may change without notice.")
			}
		}
	}
}

LOREM :: "Immediate mode UIs rebuild the tree every frame from your data. dui keeps the state that belongs to the UI, like focus, carets, scroll offsets and open menus, so the app keeps only its own data. Select this text with the mouse, double click a word, or triple click a paragraph, then copy it."

page_text :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Text", "Wrapping, selection, mixed scripts.")
	if dui.card(ui, {width = dui.fixed(560)}) {
		dui.text(ui, LOREM, {selectable = true})
		dui.divider(ui)
		dui.text(
			ui,
			"Unicode: café, naïve, 日本語のテキスト, Ελληνικά, symbols ✓ → ★.",
			{selectable = true},
		)
		dui.text(ui, "Monospace: let x = compute(42) // fixed width", {mono = true, selectable = true})
		dui.text(
			ui,
			"Right to left: Arabic مرحبا بالعالم 2024 and Hebrew שלום עולם 42 sit in English text.",
			{selectable = true},
		)
		dui.text(
			ui,
			"العربية تُكتب من اليمين إلى اليسار، والأرقام مثل 123 تُقرأ من اليسار إلى اليمين.",
			{selectable = true},
		)
		dui.field(
			ui,
			&state.note,
			{
				label = "Notes",
				placeholder = "Right-click for Cut, Copy and Paste",
				width = dui.grow(),
				read_only = state.lock,
			},
		)
		dui.checkbox(ui, "Lock notes", &state.lock)
		dui.field(
			ui,
			&state.rtl,
			{label = "Right to left", placeholder = "اكتب هنا", dir = .RTL, width = dui.grow()},
		)
		dui.field(
			ui,
			&state.initials,
			{label = "Initials", placeholder = "Initials, up to 3 characters", max_len = 3},
		)
		dui.field(
			ui,
			&state.scratch,
			{label = "Scratch", placeholder = "No context menu", no_context_menu = true, width = dui.grow()},
		)
		dui.text(
			ui,
			"A long line that gets cut off with an ellipsis because it does not fit",
			{ellipsis = true, width = dui.fixed(300)},
		)
	}
}

DOC_ROWS := [?][2]string{{"Author", "Ada Lovelace"}, {"Year", "1843"}, {"Topic", "Analytical Engine"}}

page_document :: proc(ui: ^dui.Context, state: ^State) {
	section(
		ui,
		"Document",
		"One selection across paragraphs. Shift+arrows extend it; arrows, Space and Page keys scroll.",
	)
	dui.field(ui, &state.search, {label = "Search notes", placeholder = "Search notes", width = dui.fixed(300)})

	if dui.column(
		ui,
		{
			width = dui.fixed(560),
			padding = dui.all(12),
			border = C.border,
			border_width = 1,
			radius = 8,
			select_text = true,
			role = .Group,
			label = "Aside",
		},
	) {
		dui.text(ui, "Aside text in a second selectable box.")
	}

	if dui.column(ui, {width = dui.fixed(560), gap = 16, select_text = true, role = .Group, label = "Article"}) {
		dui.heading(ui, "Field notes")
		dui.text(ui, "Selection starts here. Drag across paragraphs to select more.")
		if dui.column(ui, {gap = 4}) {
			for row, row_idx in DOC_ROWS {
				if dui.row(ui, {gap = 24, key = u64(row_idx)}) {
					dui.text(ui, row[0], {width = dui.fixed(80), key = u64(row_idx)})
					dui.text(ui, row[1], {key = u64(row_idx)})
				}
			}
		}
		dui.text(ui, "Line one of a paragraph\nLine two of the same paragraph")
		if dui.box(ui, {width = dui.fixed(220)}) {
			dui.text(
				ui,
				"日本語の文章は、句読点で行を始めません。長い文章でも、読点や句点が行頭に来ないように折り返します。",
			)
		}
		if dui.box(ui, {width = dui.fixed(300)}) {
			dui.text(ui, "See https://example.com/docs/guides/text-selection/keyboard-shortcuts for details.")
		}
		spans := []dui.Span {
			{text = "Rich text with "},
			{text = "mixed styles", style = {weight = .Bold}},
			{text = " stays selectable too."},
		}
		dui.rich_text(ui, spans)
		for note_idx in 0 ..< 40 {
			dui.text(
				ui,
				fmt.tprintf("Note %d: a line that makes the page long enough to scroll.", note_idx + 1),
				{key = u64(note_idx)},
			)
		}
	}
}

page_images :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Images", "Fits, corner radius, backgrounds and a missing file.")

	if dui.row(ui, {gap = 16, wrap = true}) {
		for fit in dui.Fit {
			dui.scope(ui, int(fit))
			if dui.column(ui, {gap = 6}) {
				dui.image(
					ui,
					PORTRAIT,
					dui.Image_Options {
						width = dui.fixed(200),
						height = dui.fixed(140),
						fit = fit,
						radius = 12,
						alt = fmt.tprintf("Portrait, %v", fit),
					},
				)
				dui.muted(ui, fmt.tprintf("%v", fit))
			}
		}
	}

	if dui.box(
		ui,
		{
			image = LANDSCAPE,
			fit = .Cover,
			width = dui.grow(),
			height = dui.fixed(180),
			radius = 12,
			padding = dui.all(20),
			dir = .Column,
			justify = .End,
		},
	) {
		dui.text(ui, "Text over an image", {size = 24, weight = .Bold, color = {255, 255, 255, 255}})
		dui.text(ui, "The box draws the image as its background.", {color = {255, 255, 255, 230}})
	}

	if dui.row(ui, {gap = 16, align = .Center}) {
		if dui.image_info(ui, MISSING).state == .Failed {
			if dui.box(
				ui,
				{
					width = dui.fixed(200),
					height = dui.fixed(140),
					radius = 12,
					fill = C.muted,
					border = C.border,
					border_width = 1,
					align = .Center,
					justify = .Center,
				},
			) {
				dui.muted(ui, "Image not found")
			}
		} else {
			dui.image(ui, MISSING, {width = dui.fixed(200), height = dui.fixed(140), radius = 12})
		}
		dui.muted(ui, "A missing file falls back to a placeholder.")
	}

	dui.text(ui, "Intrinsic size", {weight = .Bold})
	dui.image(ui, PORTRAIT, {alt = "Portrait at its intrinsic size"})
}

LUCIDE_SEARCH :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21 21-4.34-4.34"/><circle cx="11" cy="11" r="8"/></svg>`
LUCIDE_STAR :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 .294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 2.122 0 0 0-1.973 0L6.396 21.01a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z"/></svg>`
LUCIDE_FOLDER :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/></svg>`
LUCIDE_TRASH :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/></svg>`
LUCIDE_COPY :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/></svg>`
LUCIDE_IMAGE :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="18" x="3" y="3" rx="2" ry="2"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/></svg>`
SUNSET_SVG :: `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="64" viewBox="0 0 96 64"><defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b2a8f"/><stop offset="0.6" stop-color="#e2557a"/><stop offset="1" stop-color="#f7b267"/></linearGradient><radialGradient id="sun" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#fff6c2"/><stop offset="1" stop-color="#ffb627"/></radialGradient><clipPath id="card"><rect width="96" height="64" rx="10"/></clipPath></defs><g clip-path="url(#card)"><rect width="96" height="64" fill="url(#sky)"/><circle cx="48" cy="44" r="16" fill="url(#sun)"/><path d="M0 46 Q24 36 48 48 T96 44 V64 H0 Z" fill="#1d3557" opacity="0.9"/><path d="M0 54 Q30 46 60 56 T96 52 V64 H0 Z" fill="#0b1d33"/></g></svg>`
LUCIDE_ICONS := [?]string{LUCIDE_SEARCH, LUCIDE_STAR, LUCIDE_FOLDER, LUCIDE_TRASH, LUCIDE_COPY, LUCIDE_IMAGE}

page_icons :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Icons", "SVG icons from Lucide take the text color. A multi-color SVG keeps its own.")

	for size, size_idx in ([?]f32{16, 24, 48}) {
		dui.scope(ui, size_idx)
		if dui.row(ui, {gap = 16, align = .Center}) {
			for icon, icon_idx in LUCIDE_ICONS {
				dui.scope(ui, icon_idx)
				dui.svg(ui, icon, {width = dui.fixed(size), height = dui.fixed(size)})
			}
			dui.muted(ui, fmt.tprintf("%vpx", size))
		}
	}

	if dui.row(ui, {gap = 16, align = .Center}) {
		dui.svg(ui, LUCIDE_STAR, {width = dui.fixed(24), color = {234, 179, 8, 255}, alt = "Star"})
		dui.svg(ui, LUCIDE_TRASH, {width = dui.fixed(24), color = C.danger, alt = "Trash"})
		dui.svg(ui, LUCIDE_FOLDER, {width = dui.fixed(24), color = C.primary, alt = "Folder"})
		dui.muted(ui, "Own colors")
	}

	if dui.row(ui, {gap = 16, align = .Center}) {
		if dui.box(
			ui,
			{
				dir = .Row,
				gap = 8,
				align = .Center,
				padding = {14, 8, 14, 8},
				radius = RADIUS,
				border = C.border,
				border_width = 1,
				text = {color = C.muted_fg},
				hover = {text = {225, 29, 72, 255}, fill = {225, 29, 72, 24}},
				transition = {duration = 0.4},
				clickable = true,
				focusable = true,
				role = .Button,
				label = "Like",
				cursor = .Pointer,
			},
		) {
			dui.svg(ui, LUCIDE_STAR, {width = dui.fixed(18)})
			dui.text(ui, "Like")
		}
		dui.muted(ui, "Hover: the icon fades with the text color.")
	}

	if dui.row(ui, {gap = 16, align = .End}) {
		dui.svg(ui, SUNSET_SVG, {alt = "Sunset"})
		dui.svg(ui, SUNSET_SVG, {width = dui.fixed(240), alt = "Sunset, large"})
		dui.muted(ui, "Gradients at 96px and 240px")
	}
}

page_layout :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Layout", "Flex rows and columns, grid with auto-fill columns, scrolling.")
	if dui.grid(ui, {width = dui.grow(), gap = 12, row_gap = 12, fill_min = 180}) {
		for card_idx in 0 ..< 7 {
			dui.scope(ui, card_idx)

			span := 1
			description := "Auto-fill grid cell."
			if card_idx == 0 {
				span = 2
				description = "This card spans two columns."
			}

			if dui.card(ui, {span = span, gap = 6, padding = dui.all(14)}) {
				dui.text(ui, fmt.tprintf("Card %d", card_idx + 1), {weight = .Bold})
				dui.muted(ui, description)
			}
		}
	}

	if dui.scroll(
		ui,
		{
			width = dui.fixed(360),
			height = dui.fixed(200),
			border = C.border,
			border_width = 1,
			radius = 8,
			padding = dui.all(8),
			gap = 4,
			role = .Scroll_Area,
			label = "Log",
		},
	) {
		for line_idx in 0 ..< 40 {
			dui.scope(ui, line_idx)
			dui.text(ui, fmt.tprintf("Log line %d: something happened", line_idx + 1), {mono = true, size = 12})
		}
	}

	page_boxes(ui)
}

page_boxes :: proc(ui: ^dui.Context) {
	tile := dui.Box {
		width   = dui.fixed(150),
		height  = dui.fixed(96),
		padding = dui.all(12),
		radius  = 12,
		align   = .Center,
		justify = .Center,
	}

	dui.text(ui, "Box fills and borders", {weight = .Bold})
	if dui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = dui.grow()}) {
		gradient := tile
		gradient.gradient = dui.linear_gradient(135, dui.rgb(0x6366f1), dui.rgb(0xec4899))
		gradient.hover = {
			gradient = dui.linear_gradient(135, dui.rgb(0x8b5cf6), dui.rgb(0xf97316)),
		}
		gradient.text = {
			color = dui.rgb(0xffffff),
		}
		if dui.box(ui, gradient) {
			dui.text(ui, "Gradient", {weight = .Bold})
		}

		stops := tile
		stops.gradient = dui.gradient_stops(
			90,
			{0, dui.rgb(0x22c55e)},
			{0.3, dui.rgb(0x06b6d4)},
			{1, dui.with_alpha(dui.rgb(0x06b6d4), 0)},
		)
		stops.border = C.border
		stops.border_width = 1
		if dui.box(ui, stops) {
			dui.text(ui, "Stops, fade out")
		}

		dashed := tile
		dashed.border = C.muted_fg
		dashed.border_width = 2
		dashed.border_style = .Dashed
		if dui.box(ui, dashed) {
			dui.text(ui, "Dashed")
		}

		dotted := tile
		dotted.border = C.muted_fg
		dotted.border_width = 3
		dotted.border_style = .Dotted
		if dui.box(ui, dotted) {
			dui.text(ui, "Dotted")
		}

		underline := tile
		underline.radius = 0
		underline.fill = C.muted
		underline.border = C.primary
		underline.border_sides = {
			bottom = 3,
		}
		if dui.box(ui, underline) {
			dui.text(ui, "Bottom only")
		}

		sides := tile
		sides.border = dui.rgb(0xf59e0b)
		sides.border_sides = {
			left   = 6,
			top    = 1,
			right  = 1,
			bottom = 1,
		}
		if dui.box(ui, sides) {
			dui.text(ui, "Per side")
		}

		above := tile
		above.padding = {}
		above.clip = true
		above.border = dui.with_alpha(C.fg, 60)
		above.border_width = 4
		above.border_above = true
		if dui.box(ui, above) {
			cover := dui.Box {
				width = dui.grow(),
				height = dui.grow(),
				radius = 12,
				gradient = dui.linear_gradient(180, dui.rgb(0x0ea5e9), dui.rgb(0x1e3a8a)),
				align = .Center,
				justify = .Center,
				text = {color = dui.rgb(0xffffff)},
			}
			if dui.box(ui, cover) {
				dui.text(ui, "Border above")
			}
		}
	}
}

page_todo :: proc(ui: ^dui.Context, state: ^State) {
	section(ui, "Todo", "Add, check, filter, drag to reorder.")
	if dui.card(ui, {width = dui.fixed(480)}) {
		if dui.row(ui, {gap = 8, width = dui.grow()}) {
			new_todo_field := dui.field(
				ui,
				&state.new_todo,
				{label = "New todo", placeholder = "What needs doing?", width = dui.grow()},
			)
			add_clicked := dui.button(ui, "Add", {variant = .Primary}).clicked

			wants_add := new_todo_field.submitted || add_clicked
			if wants_add && strings.builder_len(state.new_todo) > 0 {
				new_text := strings.clone(strings.to_string(state.new_todo))
				append(&state.todos, Todo{text = new_text})
				strings.builder_reset(&state.new_todo)
			}
		}

		dui.radio_group(ui, &state.filter, {"All", "Active", "Done"}, {horizontal = true, label = "Filter"})

		order: dui.Reorder
		if dui.reorder(ui, &order, {gap = 4, width = dui.grow()}) {
			for &todo, todo_idx in state.todos {
				if state.filter == 1 && todo.done do continue
				if state.filter == 2 && !todo.done do continue

				dui.scope(ui, todo.text)
				if dui.reorder_item(
					ui,
					todo_idx,
					{
						dir = .Row,
						gap = 8,
						align = .Center,
						width = dui.grow(),
						padding = {6, 4, 6, 4},
						radius = 6,
						role = .Group,
						label = todo.text,
					},
				) {
					dui.icon(ui, .Grip, 14, C.muted_fg)
					dui.checkbox(ui, todo.text, &todo.done)
					dui.spacer(ui)

					remove_label := fmt.tprintf("Remove %s", todo.text)
					if dui.icon_button(ui, .Close, remove_label, {size = .Icon}).clicked {
						delete(todo.text)
						ordered_remove(&state.todos, todo_idx)
						break
					}
				}
			}
		}
		if order.moved {
			moved := state.todos[order.from]
			ordered_remove(&state.todos, order.from)
			inject_at(&state.todos, order.to, moved)
		}
		if dui.drag_preview(
			ui,
			{
				dir = .Row,
				gap = 8,
				align = .Center,
				padding = {6, 4, 6, 4},
				radius = 6,
				fill = C.bg,
				border = C.border,
				border_width = 1,
			},
		) {
			if drag, ok := dui.dragging(ui, dui.Reorder_Drag); ok && drag.index < len(state.todos) {
				dui.icon(ui, .Grip, 14, C.muted_fg)
				dui.text(ui, state.todos[drag.index].text)
			}
		}

		left := 0
		for todo in state.todos {
			if !todo.done {
				left += 1
			}
		}
		dui.muted(ui, fmt.tprintf("%d of %d left", left, len(state.todos)))
	}
}

PLANS := [?][2]string{{"Hobby", "$0 / month"}, {"Pro", "$12 / month"}, {"Team", "$40 / month"}}
CURVES := [?]string{"EASE_OUT", "EASE_IN_OUT", "Overshoot Bézier", "Spring", "Custom proc"}
CHIP_COLORS := [?]u32{0xef4444, 0xf59e0b, 0x10b981, 0x3b82f6, 0x8b5cf6}

bounce_out :: proc(progress: f32) -> f32 {
	strength: f32 = 7.5625
	width: f32 = 2.75
	t := progress
	if t < 1 / width {
		return strength * t * t
	}
	if t < 2 / width {
		t -= 1.5 / width
		return strength * t * t + 0.75
	}
	if t < 2.5 / width {
		t -= 2.25 / width
		return strength * t * t + 0.9375
	}
	t -= 2.625 / width
	return strength * t * t + 0.984375
}

curve_ease :: proc(curve_idx: int) -> dui.Ease {
	switch curve_idx {
	case 0:
		return dui.EASE_OUT
	case 1:
		return dui.EASE_IN_OUT
	case 2:
		return dui.Cubic_Bezier{0.34, 1.56, 0.64, 1}
	case 3:
		return dui.Spring{stiffness = 120, damping = 12}
	}
	return bounce_out
}

page_motion :: proc(ui: ^dui.Context, state: ^State) {
	demo := &state.motion
	section(ui, "Motion", "Transitions, enter and exit, layout animation and easing curves.")

	if dui.toggle_switch(ui, "Slow motion (5×)", &demo.slow).changed {
		ui.styles.motion = 1
		if demo.slow {
			ui.styles.motion = 5
		}
	}

	dui.heading(ui, "Transitions", 16)
	dui.muted(ui, "Pass different values and the box eases to them. Hover, press and select a plan.")
	if dui.row(ui, {gap = 12, wrap = true, width = dui.grow()}) {
		for plan, plan_idx in PLANS {
			selected := demo.plan == plan_idx

			fill := C.bg
			border := C.border
			border_width: f32 = 1
			if selected {
				fill = C.muted
				border = C.primary
				border_width = 2
			}

			if dui.box(
				ui,
				{
					key = u64(plan_idx),
					width = dui.fixed(180),
					padding = dui.all(16),
					gap = 4,
					radius = RADIUS_LG,
					fill = fill,
					border = border,
					border_width = border_width,
					clickable = true,
					cursor = .Pointer,
					role = .Radio,
					label = plan[0],
					hover = {translate = {0, -3}, shadow = {color = C.shadow, offset = {0, 8}, blur = 18}},
					pressed = {translate = {0, -1}, shadow = {color = C.shadow, offset = {0, 2}, blur = 4}},
					transition = {
						duration = 0.18,
						properties = {.Colors, .Shadow, .Shape, .Translate},
						translate = {ease = dui.Spring{stiffness = 400, damping = 22}},
						shadow = {duration = 0.25},
					},
				},
			) {
				dui.text(ui, plan[0], {weight = .Bold})
				dui.muted(ui, plan[1])
			}
			if dui.interact(ui, ui.last_id).clicked {
				demo.plan = plan_idx
			}
		}
	}

	dui.heading(ui, "Enter and exit", 16)
	dui.muted(ui, "presence keeps the content drawn while it fades out.")
	if dui.row(ui, {gap = 12, align = .Center, height = dui.fixed(40)}) {
		label := "Save"
		if demo.saved {
			label = "Undo"
		}
		if dui.button(ui, label, {variant = .Primary}).clicked {
			demo.saved = !demo.saved
		}
		if dui.presence(
			ui,
			demo.saved,
			{
				from = {translate = {-12, 0}},
				timing = {duration = 0.25},
				dir = .Row,
				gap = 6,
				align = .Center,
				padding = {10, 6, 10, 6},
				radius = RADIUS,
				fill = C.muted,
			},
		) {
			dui.icon(ui, .Check, 14)
			dui.text(ui, "Saved")
		}
	}

	dui.heading(ui, "Layout", 16)
	dui.muted(ui, "Size and position glide to where layout puts them.")
	if dui.row(ui, {gap = 8}) {
		if dui.button(ui, "Resize").clicked {
			demo.wide = !demo.wide
		}
		if dui.button(ui, "Shuffle").clicked {
			first := demo.order[0]
			for slot in 0 ..< len(demo.order) - 1 {
				demo.order[slot] = demo.order[slot + 1]
			}
			demo.order[len(demo.order) - 1] = first
		}
	}

	panel_width: f32 = 160
	if demo.wide {
		panel_width = 420
	}
	if dui.box(
		ui,
		{
			width = dui.fixed(panel_width),
			padding = dui.all(12),
			radius = RADIUS,
			fill = C.muted,
			clip = true,
			transition = {properties = {.Size}, size = {duration = 0.35, ease = dui.EASE_IN_OUT}},
		},
	) {
		dui.text(ui, "This panel animates its width.", {nowrap = true})
	}

	if dui.row(ui, {gap = 8}) {
		for chip_idx in demo.order {
			if dui.box(
				ui,
				{
					key = u64(chip_idx),
					width = dui.fixed(48),
					height = dui.fixed(48),
					radius = RADIUS,
					fill = dui.rgb(CHIP_COLORS[chip_idx]),
					align = .Center,
					justify = .Center,
					text = {color = {255, 255, 255, 255}, weight = .Bold},
					transition = {
						properties = {.Position},
						position = {ease = dui.Spring{stiffness = 260, damping = 24}},
					},
				},
			) {
				dui.text(ui, fmt.tprintf("%d", chip_idx + 1))
			}
		}
	}

	if dui.disclosure(ui, "Disclosure", &demo.open) {
		dui.text(ui, "The body grows, fades in, and shrinks again when closed.")
		dui.muted(ui, "Its content keeps being drawn until it has fully closed.")
	}

	dui.heading(ui, "Easing curves", 16)
	dui.muted(ui, "The same move with each kind of Ease: Bézier constants, a custom Bézier, a spring and a proc.")
	if dui.button(ui, "Play").clicked {
		demo.moved = !demo.moved
	}
	for curve, curve_idx in CURVES {
		dui.scope(ui, curve_idx)
		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.text(ui, curve, {width = dui.fixed(140), size = SMALL})
			if dui.box(ui, {width = dui.fixed(320), height = dui.fixed(24), radius = 12, fill = C.muted}) {
				distance: f32 = 0
				if demo.moved {
					distance = 296
				}
				_ = dui.leaf(
					ui,
					{
						width = dui.fixed(24),
						height = dui.fixed(24),
						radius = 12,
						fill = C.primary,
						translate = {distance, 0},
						transition = {
							properties = {.Translate},
							translate = {duration = 0.8, ease = curve_ease(curve_idx)},
						},
					},
				)
			}
		}
	}
}

follow_dark :: proc(ui: ^dui.Context, state: ^State) {
	dark := state.dark.? or_else ui.prefers_dark
	if styled, ok := state.styled.?; ok && styled == dark do return

	state.styled = dark
	C = dark ? DARK : LIGHT
	motion := ui.styles.motion
	ui.styles = colored_styles(C)
	ui.styles.motion = motion
}

app :: proc(ui: ^dui.Context, state: ^State) {
	follow_dark(ui, state)
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .K) {
		state.page = (state.page + 1) % len(PAGES)
	}

	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(
			ui,
			{width = dui.fixed(220), height = dui.grow(), padding = dui.all(12), gap = 12, fill = C.muted},
		) {
			if dui.row(ui, {gap = 8, align = .Center, width = dui.grow(), padding = {4, 4, 0, 4}}) {
				dui.text(ui, "dui", {size = 18, weight = .Bold})
				dui.spacer(ui)

				dark := state.dark.? or_else ui.prefers_dark
				if dui.icon_button(ui, dark ? .Sun : .Moon, dark ? "Light mode" : "Dark mode").clicked {
					state.dark = !dark
				}
			}

			if dui.listbox(ui, &state.page, {label = "Pages", height = dui.grow()}) {
				for page in PAGES {
					dui.option(ui, page)
				}
			}

			page_hint := "Ctrl+K next page"
			if ui.host.platform == .Mac {
				page_hint = "⌘K next page"
			}
			dui.muted(ui, page_hint)
		}

		if dui.scroll(
			ui,
			{
				width = dui.grow(),
				height = dui.grow(),
				padding = dui.all(28),
				gap = 16,
				role = .Scroll_Area,
				label = "Content",
			},
			keys = .Page,
		) {
			switch state.page {
			case 0:
				page_buttons(ui, state)
			case 1:
				page_forms(ui, state)
			case 2:
				page_overlays(ui, state)
			case 3:
				page_menus(ui, state)
			case 4:
				page_lists(ui, state)
			case 5:
				page_text(ui, state)
			case 6:
				page_layout(ui, state)
			case 7:
				page_todo(ui, state)
			case 8:
				page_motion(ui, state)
			case 9:
				page_document(ui, state)
			case 10:
				page_images(ui, state)
			case 11:
				page_icons(ui, state)
			}
		}
	}
}

main :: proc() {
	state: State
	state.fruit = -1
	state.city = -1
	state.volume = 40

	for text in ([?]string{"Write the spec", "Build the core", "Test with VoiceOver", "Ship it"}) {
		append(&state.todos, Todo{text = strings.clone(text)})
	}
	state.todos[1].done = true
	state.motion.order = {0, 1, 2, 3, 4}

	config := dui.Config {
		title       = "dui gallery",
		size        = {1100, 760},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}

	exit_code := dui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
