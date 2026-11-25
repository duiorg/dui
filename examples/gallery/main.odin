package gallery

import "core:fmt"
import "core:os"
import "core:strings"
import "libs:doui"

Todo :: struct {
	text: string,
	done: bool,
}

State :: struct {
	page:     int,
	dark:     bool,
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

section :: proc(ui: ^doui.Context, title, subtitle: string) {
	doui.heading(ui, title, 22)
	doui.muted(ui, subtitle)
}

page_buttons :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Buttons", "Variants, sizes, icons and states.")
	if doui.card(ui, {width = doui.grow()}) {
		if doui.row(ui, {gap = 8, wrap = true, width = doui.grow()}) {
			if doui.button(ui, "Primary", {variant = .Primary}).clicked {
				state.clicks += 1
			}
			if doui.button(ui, "Secondary", {variant = .Secondary}).clicked {
				state.clicks += 1
			}
			if doui.button(ui, "Outline", {variant = .Outline}).clicked {
				state.clicks += 1
			}
			if doui.button(ui, "Ghost", {variant = .Ghost}).clicked {
				state.clicks += 1
			}
			if doui.button(ui, "Delete", {variant = .Danger, icon = .Close}).clicked {
				state.clicks += 1
			}
			doui.button(ui, "Disabled", {disabled = true})
		}

		if doui.row(ui, {gap = 8, align = .Center}) {
			doui.button(ui, "Small", {size = .Small})
			doui.button(ui, "Medium")
			doui.button(ui, "Large", {size = .Large, variant = .Primary})
			doui.icon_button(ui, .Plus, "Add")
			doui.tooltip(ui, "Add an item")
			doui.icon_button(ui, .More, "More")
			doui.tooltip(ui, "More actions")
		}

		if doui.row(ui, {gap = 8, align = .Center}) {
			doui.text(ui, fmt.tprintf("Clicked %d times", state.clicks))
			doui.badge(ui, "New")
			doui.badge(ui, "Primary", .Primary)
			doui.badge(ui, "Danger", .Danger)

			shortcut_hint := "Ctrl+K"
			if ui.host.platform == .Mac {
				shortcut_hint = "⌘K"
			}
			doui.kbd(ui, shortcut_hint)
			doui.link(ui, "A link")
		}

		progress := f32(state.clicks % 11) / 10
		doui.progress(ui, progress, "Progress")
	}
}

page_forms :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Forms", "Text fields, choices and ranges.")
	if doui.card(ui, {width = doui.fixed(520)}) {
		doui.label(ui, "Name")
		doui.field(ui, &state.name, {label = "Name", placeholder = "Ada Lovelace", width = doui.grow()})
		doui.label(ui, "Email")
		doui.field(ui, &state.email, {label = "Email", placeholder = "ada@example.com", width = doui.grow()})
		doui.label(ui, "Password")
		doui.field(
			ui,
			&state.password,
			{label = "Password", placeholder = "At least 8 characters", password = true, width = doui.grow()},
		)
		doui.label(ui, "Bio")
		doui.text_area(ui, &state.bio, {label = "Bio", placeholder = "Tell us about yourself", rows = 4})
		doui.checkbox(ui, "I agree to the terms", &state.agree)
		doui.toggle_switch(ui, "Email notifications", &state.notify)
		doui.label(ui, "Plan")
		doui.radio_group(ui, &state.plan, {"Free", "Pro", "Team"}, {horizontal = true, label = "Plan"})

		if doui.row(ui, {gap = 12, align = .Center, width = doui.grow()}) {
			doui.text(ui, "Volume")
			doui.slider(ui, &state.volume, {min = 0, max = 100, step = 1, label = "Volume"})
			doui.text(ui, fmt.tprintf("%.0f", state.volume), {width = doui.fixed(30)})
		}

		if doui.row(ui, {gap = 12, align = .Center}) {
			doui.select(ui, &state.fruit, FRUITS[:], {label = "Fruit", placeholder = "Pick a fruit"})
			doui.combobox(
				ui,
				&state.city_q,
				&state.city,
				CITIES[:],
				{label = "City", placeholder = "Search cities", width = doui.fixed(220)},
			)
		}

		if doui.row(ui, {gap = 8}) {
			if doui.button(ui, "Submit", {variant = .Primary, disabled = !state.agree}).clicked {
				state.status = fmt.aprintf("Submitted %s", strings.to_string(state.name))
				doui.announce(ui, state.status)
			}
			if len(state.status) > 0 {
				doui.text(ui, state.status, {color = ui.theme.muted_fg})
			}
		}
	}
}

page_overlays :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Overlays", "Popover, dialog and tooltip, with focus handling.")
	if doui.card(ui, {width = doui.grow()}) {
		if doui.row(ui, {gap = 8}) {
			if doui.button(ui, "Open popover").clicked {
				state.pop_open = !state.pop_open
			}
			if doui.popover(ui, &state.pop_open, {label = "Dimensions", width = doui.fixed(260)}) {
				doui.text(ui, "Dimensions", {weight = .Bold})
				doui.muted(ui, "Set the dimensions for the layer.")
				doui.field(ui, &state.name, {label = "Width", placeholder = "100%", width = doui.grow()})
				if doui.button(ui, "Apply", {variant = .Primary}).clicked {
					state.pop_open = false
				}
			}

			if doui.button(ui, "Edit profile", {variant = .Primary}).clicked {
				state.dlg_open = true
			}
			doui.tooltip(ui, "Opens a modal dialog")

			if doui.button(ui, "Delete account", {variant = .Danger}).clicked {
				state.confirm = true
			}
		}
		doui.muted(ui, "Hover the buttons for tooltips. Escape closes, focus returns to the trigger.")
	}

	if doui.dialog(ui, &state.dlg_open, {title = "Edit profile", description = "Make changes to your profile here."}) {
		doui.label(ui, "Name")
		doui.field(ui, &state.name, {label = "Name", width = doui.grow()})
		doui.label(ui, "Email")
		doui.field(ui, &state.email, {label = "Email", width = doui.grow()})
		if doui.row(ui, {gap = 8, width = doui.grow(), justify = .End}) {
			if doui.button(ui, "Cancel").clicked {
				state.dlg_open = false
			}
			if doui.button(ui, "Save changes", {variant = .Primary}).clicked {
				state.dlg_open = false
				state.status = "Profile saved"
			}
		}
	}

	if doui.dialog(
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
		if doui.row(ui, {gap = 8, width = doui.grow(), justify = .End}) {
			if doui.button(ui, "Cancel").clicked {
				state.confirm = false
			}
			if doui.button(ui, "Delete", {variant = .Danger}).clicked {
				state.confirm = false
				state.status = "Account deleted"
			}
		}
	}

	if len(state.status) > 0 {
		doui.text(ui, state.status)
	}
}

page_menus :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Menus", "Menubar, dropdown with submenu, and a context menu.")
	if doui.menubar(ui) {
		if doui.menubar_menu(ui, "File") {
			if doui.menu_item(ui, "New file", {shortcut = "⌘N"}) {
				state.last = "New file"
			}
			if doui.menu_item(ui, "Open…", {shortcut = "⌘O"}) {
				state.last = "Open"
			}
			doui.menu_separator(ui)
			if doui.submenu(ui, "Export") {
				if doui.menu_item(ui, "PNG") {
					state.last = "Export PNG"
				}
				if doui.menu_item(ui, "PDF") {
					state.last = "Export PDF"
				}
			}
		}

		if doui.menubar_menu(ui, "Edit") {
			if doui.menu_item(ui, "Undo", {shortcut = "⌘Z"}) {
				state.last = "Undo"
			}
			if doui.menu_item(ui, "Redo", {shortcut = "⇧⌘Z"}) {
				state.last = "Redo"
			}
		}

		if doui.menubar_menu(ui, "View") {
			if doui.menu_check(ui, "Show grid", &state.grid) {
				state.last = "Toggle grid"
			}
		}
	}

	if doui.row(ui, {gap = 8, align = .Center}) {
		actions := doui.menu_button(ui, "Actions")
		if doui.menu(ui, actions) {
			doui.menu_label(ui, "My account")
			if doui.menu_item(ui, "Profile", {icon = .Dot}) {
				state.last = "Profile"
			}
			if doui.menu_item(ui, "Settings", {shortcut = "⌘,"}) {
				state.last = "Settings"
			}
			if doui.menu_item(ui, "Billing", {disabled = true}) {
				state.last = "Billing"
			}
			doui.menu_separator(ui)

			if doui.submenu(ui, "Invite users") {
				if doui.menu_item(ui, "Email") {
					state.last = "Invite by email"
				}
				if doui.menu_item(ui, "Message") {
					state.last = "Invite by message"
				}
				if doui.submenu(ui, "More") {
					if doui.menu_item(ui, "Link") {
						state.last = "Invite by link"
					}
				}
			}
			doui.menu_separator(ui)

			if doui.menu_item(ui, "Log out", {danger = true, shortcut = "⇧⌘Q"}) {
				state.last = "Log out"
			}
		}

		last_action := "No action yet"
		if len(state.last) > 0 {
			last_action = fmt.tprintf("Last action: %s", state.last)
		}
		doui.text(ui, last_action, {color = ui.theme.muted_fg})
	}

	if doui.box(
		ui,
		{
			width = doui.fixed(420),
			height = doui.fixed(160),
			border = ui.theme.input,
			border_width = 1,
			radius = 8,
			align = .Center,
			justify = .Center,
			role = .Group,
			label = "Right click area",
			text = {color = ui.theme.muted_fg},
		},
	) {
		doui.text(ui, "Right click here")
	}

	if doui.context_menu(ui) {
		if doui.menu_item(ui, "Back", {shortcut = "⌘["}) {
			state.last = "Back"
		}
		if doui.menu_item(ui, "Reload", {shortcut = "⌘R"}) {
			state.last = "Reload"
		}
		doui.menu_separator(ui)
		if doui.menu_check(ui, "Show grid", &state.grid) {
			state.last = "Toggle grid"
		}
	}
}

page_lists :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Lists and tabs", "Listbox with typeahead, tabs, disclosure.")
	if doui.row(ui, {gap = 16, width = doui.grow()}) {
		if doui.card(ui, {width = doui.fixed(260)}) {
			doui.label(ui, "Fruit")
			if doui.listbox(ui, &state.list, {label = "Fruits", height = doui.fixed(220)}) {
				for fruit in FRUITS {
					doui.option(ui, fruit)
				}
			}
			doui.muted(ui, fmt.tprintf("Selected: %s", FRUITS[state.list]))
		}

		if doui.card(ui, {width = doui.grow()}) {
			if doui.tabs(ui, &state.tab, {"Account", "Password", "Team"}, {label = "Settings"}) {
				switch state.tab {
				case 0:
					doui.text(ui, "Make changes to your account here.")
					doui.field(ui, &state.name, {label = "Account name", width = doui.grow()})
				case 1:
					doui.text(ui, "Change your password here.")
					doui.field(ui, &state.email, {label = "Password", width = doui.grow()})
				case 2:
					doui.text(ui, "Invite your team.")
				}
			}

			if doui.disclosure(ui, "Advanced settings", &state.adv) {
				doui.checkbox(ui, "Enable experimental features", &state.grid)
				doui.muted(ui, "These may change without notice.")
			}
		}
	}
}

LOREM :: "Immediate mode UIs rebuild the tree every frame from your data. doui keeps the state that belongs to the UI, like focus, carets, scroll offsets and open menus, so the app keeps only its own data. Select this text with the mouse, double click a word, or triple click a paragraph, then copy it."

page_text :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Text", "Wrapping, selection, mixed scripts.")
	if doui.card(ui, {width = doui.fixed(560)}) {
		doui.text(ui, LOREM, {selectable = true})
		doui.divider(ui)
		doui.text(
			ui,
			"Unicode: café, naïve, 日本語のテキスト, Ελληνικά, symbols ✓ → ★.",
			{selectable = true},
		)
		doui.text(ui, "Monospace: let x = compute(42) // fixed width", {mono = true, selectable = true})
		doui.text(
			ui,
			"Right to left: Arabic مرحبا بالعالم 2024 and Hebrew שלום עולם 42 sit in English text.",
			{selectable = true},
		)
		doui.text(
			ui,
			"العربية تُكتب من اليمين إلى اليسار، والأرقام مثل 123 تُقرأ من اليسار إلى اليمين.",
			{selectable = true},
		)
		doui.field(
			ui,
			&state.note,
			{
				label = "Notes",
				placeholder = "Right-click for Cut, Copy and Paste",
				width = doui.grow(),
				read_only = state.lock,
			},
		)
		doui.checkbox(ui, "Lock notes", &state.lock)
		doui.field(
			ui,
			&state.rtl,
			{label = "Right to left", placeholder = "اكتب هنا", dir = .RTL, width = doui.grow()},
		)
		doui.field(
			ui,
			&state.initials,
			{label = "Initials", placeholder = "Initials, up to 3 characters", max_len = 3},
		)
		doui.field(
			ui,
			&state.scratch,
			{label = "Scratch", placeholder = "No context menu", no_context_menu = true, width = doui.grow()},
		)
		doui.text(
			ui,
			"A long line that gets cut off with an ellipsis because it does not fit",
			{ellipsis = true, width = doui.fixed(300)},
		)
	}
}

DOC_ROWS := [?][2]string{{"Author", "Ada Lovelace"}, {"Year", "1843"}, {"Topic", "Analytical Engine"}}

page_document :: proc(ui: ^doui.Context, state: ^State) {
	section(
		ui,
		"Document",
		"One selection across paragraphs. Shift+arrows extend it; arrows, Space and Page keys scroll.",
	)
	doui.field(ui, &state.search, {label = "Search notes", placeholder = "Search notes", width = doui.fixed(300)})

	if doui.column(
		ui,
		{
			width = doui.fixed(560),
			padding = doui.all(12),
			border = ui.theme.border,
			border_width = 1,
			radius = 8,
			select_text = true,
			role = .Group,
			label = "Aside",
		},
	) {
		doui.text(ui, "Aside text in a second selectable box.")
	}

	if doui.column(ui, {width = doui.fixed(560), gap = 16, select_text = true, role = .Group, label = "Article"}) {
		doui.heading(ui, "Field notes")
		doui.text(ui, "Selection starts here. Drag across paragraphs to select more.")
		if doui.column(ui, {gap = 4}) {
			for row, row_idx in DOC_ROWS {
				if doui.row(ui, {gap = 24, key = u64(row_idx)}) {
					doui.text(ui, row[0], {width = doui.fixed(80), key = u64(row_idx)})
					doui.text(ui, row[1], {key = u64(row_idx)})
				}
			}
		}
		doui.text(ui, "Line one of a paragraph\nLine two of the same paragraph")
		if doui.box(ui, {width = doui.fixed(220)}) {
			doui.text(
				ui,
				"日本語の文章は、句読点で行を始めません。長い文章でも、読点や句点が行頭に来ないように折り返します。",
			)
		}
		if doui.box(ui, {width = doui.fixed(300)}) {
			doui.text(ui, "See https://example.com/docs/guides/text-selection/keyboard-shortcuts for details.")
		}
		spans := []doui.Span {
			{text = "Rich text with "},
			{text = "mixed styles", style = {weight = .Bold}},
			{text = " stays selectable too."},
		}
		doui.rich_text(ui, spans)
		for note_idx in 0 ..< 40 {
			doui.text(
				ui,
				fmt.tprintf("Note %d: a line that makes the page long enough to scroll.", note_idx + 1),
				{key = u64(note_idx)},
			)
		}
	}
}

page_images :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Images", "Fits, corner radius, backgrounds and a missing file.")

	if doui.row(ui, {gap = 16, wrap = true}) {
		for fit in doui.Fit {
			doui.scope(ui, int(fit))
			if doui.column(ui, {gap = 6}) {
				doui.image(
					ui,
					PORTRAIT,
					doui.Image_Options {
						width = doui.fixed(200),
						height = doui.fixed(140),
						fit = fit,
						radius = 12,
						alt = fmt.tprintf("Portrait, %v", fit),
					},
				)
				doui.muted(ui, fmt.tprintf("%v", fit))
			}
		}
	}

	if doui.box(
		ui,
		{
			image = LANDSCAPE,
			fit = .Cover,
			width = doui.grow(),
			height = doui.fixed(180),
			radius = 12,
			padding = doui.all(20),
			dir = .Column,
			justify = .End,
		},
	) {
		doui.text(ui, "Text over an image", {size = 24, weight = .Bold, color = {255, 255, 255, 255}})
		doui.text(ui, "The box draws the image as its background.", {color = {255, 255, 255, 230}})
	}

	if doui.row(ui, {gap = 16, align = .Center}) {
		if doui.image_info(ui, MISSING).state == .Failed {
			if doui.box(
				ui,
				{
					width = doui.fixed(200),
					height = doui.fixed(140),
					radius = 12,
					fill = ui.theme.muted,
					border = ui.theme.border,
					border_width = 1,
					align = .Center,
					justify = .Center,
				},
			) {
				doui.muted(ui, "Image not found")
			}
		} else {
			doui.image(ui, MISSING, {width = doui.fixed(200), height = doui.fixed(140), radius = 12})
		}
		doui.muted(ui, "A missing file falls back to a placeholder.")
	}

	doui.text(ui, "Intrinsic size", {weight = .Bold})
	doui.image(ui, PORTRAIT, {alt = "Portrait at its intrinsic size"})
}

LUCIDE_SEARCH :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21 21-4.34-4.34"/><circle cx="11" cy="11" r="8"/></svg>`
LUCIDE_STAR :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 .294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 2.122 0 0 0-1.973 0L6.396 21.01a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z"/></svg>`
LUCIDE_FOLDER :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/></svg>`
LUCIDE_TRASH :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/></svg>`
LUCIDE_COPY :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/></svg>`
LUCIDE_IMAGE :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="18" x="3" y="3" rx="2" ry="2"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/></svg>`
SUNSET_SVG :: `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="64" viewBox="0 0 96 64"><defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b2a8f"/><stop offset="0.6" stop-color="#e2557a"/><stop offset="1" stop-color="#f7b267"/></linearGradient><radialGradient id="sun" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#fff6c2"/><stop offset="1" stop-color="#ffb627"/></radialGradient><clipPath id="card"><rect width="96" height="64" rx="10"/></clipPath></defs><g clip-path="url(#card)"><rect width="96" height="64" fill="url(#sky)"/><circle cx="48" cy="44" r="16" fill="url(#sun)"/><path d="M0 46 Q24 36 48 48 T96 44 V64 H0 Z" fill="#1d3557" opacity="0.9"/><path d="M0 54 Q30 46 60 56 T96 52 V64 H0 Z" fill="#0b1d33"/></g></svg>`
LUCIDE_ICONS := [?]string{LUCIDE_SEARCH, LUCIDE_STAR, LUCIDE_FOLDER, LUCIDE_TRASH, LUCIDE_COPY, LUCIDE_IMAGE}

page_icons :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Icons", "SVG icons from Lucide take the text color. A multi-color SVG keeps its own.")

	for size, size_idx in ([?]f32{16, 24, 48}) {
		doui.scope(ui, size_idx)
		if doui.row(ui, {gap = 16, align = .Center}) {
			for icon, icon_idx in LUCIDE_ICONS {
				doui.scope(ui, icon_idx)
				doui.svg(ui, icon, {width = doui.fixed(size), height = doui.fixed(size)})
			}
			doui.muted(ui, fmt.tprintf("%vpx", size))
		}
	}

	if doui.row(ui, {gap = 16, align = .Center}) {
		doui.svg(ui, LUCIDE_STAR, {width = doui.fixed(24), color = {234, 179, 8, 255}, alt = "Star"})
		doui.svg(ui, LUCIDE_TRASH, {width = doui.fixed(24), color = ui.theme.danger, alt = "Trash"})
		doui.svg(ui, LUCIDE_FOLDER, {width = doui.fixed(24), color = ui.theme.primary, alt = "Folder"})
		doui.muted(ui, "Own colors")
	}

	if doui.row(ui, {gap = 16, align = .Center}) {
		if doui.box(
			ui,
			{
				dir = .Row,
				gap = 8,
				align = .Center,
				padding = {14, 8, 14, 8},
				radius = ui.theme.radius,
				border = ui.theme.border,
				border_width = 1,
				text = {color = ui.theme.muted_fg},
				hover = {text = {225, 29, 72, 255}, fill = {225, 29, 72, 24}},
				transition = {duration = 0.4},
				clickable = true,
				focusable = true,
				role = .Button,
				label = "Like",
				cursor = .Pointer,
			},
		) {
			doui.svg(ui, LUCIDE_STAR, {width = doui.fixed(18)})
			doui.text(ui, "Like")
		}
		doui.muted(ui, "Hover: the icon fades with the text color.")
	}

	if doui.row(ui, {gap = 16, align = .End}) {
		doui.svg(ui, SUNSET_SVG, {alt = "Sunset"})
		doui.svg(ui, SUNSET_SVG, {width = doui.fixed(240), alt = "Sunset, large"})
		doui.muted(ui, "Gradients at 96px and 240px")
	}
}

page_layout :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Layout", "Flex rows and columns, grid with auto-fill columns, scrolling.")
	if doui.grid(ui, {width = doui.grow(), gap = 12, row_gap = 12, fill_min = 180}) {
		for card_idx in 0 ..< 7 {
			doui.scope(ui, card_idx)

			span := 1
			description := "Auto-fill grid cell."
			if card_idx == 0 {
				span = 2
				description = "This card spans two columns."
			}

			if doui.card(ui, {span = span, gap = 6, padding = doui.all(14)}) {
				doui.text(ui, fmt.tprintf("Card %d", card_idx + 1), {weight = .Bold})
				doui.muted(ui, description)
			}
		}
	}

	if doui.scroll(
		ui,
		{
			width = doui.fixed(360),
			height = doui.fixed(200),
			border = ui.theme.border,
			border_width = 1,
			radius = 8,
			padding = doui.all(8),
			gap = 4,
			role = .Scroll_Area,
			label = "Log",
		},
	) {
		for line_idx in 0 ..< 40 {
			doui.scope(ui, line_idx)
			doui.text(ui, fmt.tprintf("Log line %d: something happened", line_idx + 1), {mono = true, size = 12})
		}
	}

	page_boxes(ui)
}

page_boxes :: proc(ui: ^doui.Context) {
	theme := ui.theme
	tile := doui.Box {
		width   = doui.fixed(150),
		height  = doui.fixed(96),
		padding = doui.all(12),
		radius  = 12,
		align   = .Center,
		justify = .Center,
	}

	doui.text(ui, "Box fills and borders", {weight = .Bold})
	if doui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = doui.grow()}) {
		gradient := tile
		gradient.gradient = doui.linear_gradient(135, doui.rgb(0x6366f1), doui.rgb(0xec4899))
		gradient.hover = {
			gradient = doui.linear_gradient(135, doui.rgb(0x8b5cf6), doui.rgb(0xf97316)),
		}
		gradient.text = {
			color = doui.rgb(0xffffff),
		}
		if doui.box(ui, gradient) {
			doui.text(ui, "Gradient", {weight = .Bold})
		}

		stops := tile
		stops.gradient = doui.gradient_stops(
			90,
			{0, doui.rgb(0x22c55e)},
			{0.3, doui.rgb(0x06b6d4)},
			{1, doui.with_alpha(doui.rgb(0x06b6d4), 0)},
		)
		stops.border = theme.border
		stops.border_width = 1
		if doui.box(ui, stops) {
			doui.text(ui, "Stops, fade out")
		}

		dashed := tile
		dashed.border = theme.muted_fg
		dashed.border_width = 2
		dashed.border_style = .Dashed
		if doui.box(ui, dashed) {
			doui.text(ui, "Dashed")
		}

		dotted := tile
		dotted.border = theme.muted_fg
		dotted.border_width = 3
		dotted.border_style = .Dotted
		if doui.box(ui, dotted) {
			doui.text(ui, "Dotted")
		}

		underline := tile
		underline.radius = 0
		underline.fill = theme.muted
		underline.border = theme.primary
		underline.border_sides = {
			bottom = 3,
		}
		if doui.box(ui, underline) {
			doui.text(ui, "Bottom only")
		}

		sides := tile
		sides.border = doui.rgb(0xf59e0b)
		sides.border_sides = {
			left   = 6,
			top    = 1,
			right  = 1,
			bottom = 1,
		}
		if doui.box(ui, sides) {
			doui.text(ui, "Per side")
		}

		above := tile
		above.padding = {}
		above.clip = true
		above.border = doui.with_alpha(theme.fg, 60)
		above.border_width = 4
		above.border_above = true
		if doui.box(ui, above) {
			cover := doui.Box {
				width = doui.grow(),
				height = doui.grow(),
				radius = 12,
				gradient = doui.linear_gradient(180, doui.rgb(0x0ea5e9), doui.rgb(0x1e3a8a)),
				align = .Center,
				justify = .Center,
				text = {color = doui.rgb(0xffffff)},
			}
			if doui.box(ui, cover) {
				doui.text(ui, "Border above")
			}
		}
	}
}

page_todo :: proc(ui: ^doui.Context, state: ^State) {
	section(ui, "Todo", "Add, check, filter, drag to reorder.")
	if doui.card(ui, {width = doui.fixed(480)}) {
		if doui.row(ui, {gap = 8, width = doui.grow()}) {
			new_todo_field := doui.field(
				ui,
				&state.new_todo,
				{label = "New todo", placeholder = "What needs doing?", width = doui.grow()},
			)
			add_clicked := doui.button(ui, "Add", {variant = .Primary}).clicked

			wants_add := new_todo_field.submitted || add_clicked
			if wants_add && strings.builder_len(state.new_todo) > 0 {
				new_text := strings.clone(strings.to_string(state.new_todo))
				append(&state.todos, Todo{text = new_text})
				strings.builder_reset(&state.new_todo)
			}
		}

		doui.radio_group(ui, &state.filter, {"All", "Active", "Done"}, {horizontal = true, label = "Filter"})

		order: doui.Reorder
		if doui.reorder(ui, &order, {gap = 4, width = doui.grow()}) {
			for &todo, todo_idx in state.todos {
				if state.filter == 1 && todo.done {
					continue
				}
				if state.filter == 2 && !todo.done {
					continue
				}

				doui.scope(ui, todo.text)
				if doui.reorder_item(
					ui,
					todo_idx,
					{
						dir = .Row,
						gap = 8,
						align = .Center,
						width = doui.grow(),
						padding = {6, 4, 6, 4},
						radius = 6,
						role = .Group,
						label = todo.text,
					},
				) {
					doui.icon(ui, .Grip, 14, ui.theme.muted_fg)
					doui.checkbox(ui, todo.text, &todo.done)
					doui.spacer(ui)

					remove_label := fmt.tprintf("Remove %s", todo.text)
					if doui.icon_button(ui, .Close, remove_label, {size = .Icon}).clicked {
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
		if doui.drag_preview(
			ui,
			{
				dir = .Row,
				gap = 8,
				align = .Center,
				padding = {6, 4, 6, 4},
				radius = 6,
				fill = ui.theme.bg,
				border = ui.theme.border,
				border_width = 1,
			},
		) {
			if drag, ok := doui.dragging(ui, doui.Reorder_Drag); ok && drag.index < len(state.todos) {
				doui.icon(ui, .Grip, 14, ui.theme.muted_fg)
				doui.text(ui, state.todos[drag.index].text)
			}
		}

		left := 0
		for todo in state.todos {
			if !todo.done {
				left += 1
			}
		}
		doui.muted(ui, fmt.tprintf("%d of %d left", left, len(state.todos)))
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

curve_ease :: proc(curve_idx: int) -> doui.Ease {
	switch curve_idx {
	case 0:
		return doui.EASE_OUT
	case 1:
		return doui.EASE_IN_OUT
	case 2:
		return doui.Cubic_Bezier{0.34, 1.56, 0.64, 1}
	case 3:
		return doui.Spring{stiffness = 120, damping = 12}
	}
	return bounce_out
}

page_motion :: proc(ui: ^doui.Context, state: ^State) {
	theme := &ui.theme
	demo := &state.motion
	section(ui, "Motion", "Transitions, enter and exit, layout animation and easing curves.")

	if doui.toggle_switch(ui, "Slow motion (5×)", &demo.slow).changed {
		theme.motion = 1
		if demo.slow {
			theme.motion = 5
		}
	}

	doui.heading(ui, "Transitions", 16)
	doui.muted(ui, "Pass different values and the box eases to them. Hover, press and select a plan.")
	if doui.row(ui, {gap = 12, wrap = true, width = doui.grow()}) {
		for plan, plan_idx in PLANS {
			selected := demo.plan == plan_idx

			fill := theme.bg
			border := theme.border
			border_width: f32 = 1
			if selected {
				fill = theme.muted
				border = theme.primary
				border_width = 2
			}

			if doui.box(
				ui,
				{
					key = u64(plan_idx),
					width = doui.fixed(180),
					padding = doui.all(16),
					gap = 4,
					radius = theme.radius_lg,
					fill = fill,
					border = border,
					border_width = border_width,
					clickable = true,
					cursor = .Pointer,
					role = .Radio,
					label = plan[0],
					hover = {translate = {0, -3}, shadow = {color = theme.shadow, offset = {0, 8}, blur = 18}},
					pressed = {translate = {0, -1}, shadow = {color = theme.shadow, offset = {0, 2}, blur = 4}},
					transition = {
						duration = 0.18,
						properties = {.Colors, .Shadow, .Shape, .Translate},
						translate = {ease = doui.Spring{stiffness = 400, damping = 22}},
						shadow = {duration = 0.25},
					},
				},
			) {
				doui.text(ui, plan[0], {weight = .Bold})
				doui.muted(ui, plan[1])
			}
			if doui.interact(ui, ui.last_id).clicked {
				demo.plan = plan_idx
			}
		}
	}

	doui.heading(ui, "Enter and exit", 16)
	doui.muted(ui, "presence keeps the content drawn while it fades out.")
	if doui.row(ui, {gap = 12, align = .Center, height = doui.fixed(40)}) {
		label := "Save"
		if demo.saved {
			label = "Undo"
		}
		if doui.button(ui, label, {variant = .Primary}).clicked {
			demo.saved = !demo.saved
		}
		if doui.presence(
			ui,
			demo.saved,
			{
				from = {translate = {-12, 0}},
				timing = {duration = 0.25},
				dir = .Row,
				gap = 6,
				align = .Center,
				padding = {10, 6, 10, 6},
				radius = theme.radius,
				fill = theme.muted,
			},
		) {
			doui.icon(ui, .Check, 14)
			doui.text(ui, "Saved")
		}
	}

	doui.heading(ui, "Layout", 16)
	doui.muted(ui, "Size and position glide to where layout puts them.")
	if doui.row(ui, {gap = 8}) {
		if doui.button(ui, "Resize").clicked {
			demo.wide = !demo.wide
		}
		if doui.button(ui, "Shuffle").clicked {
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
	if doui.box(
		ui,
		{
			width = doui.fixed(panel_width),
			padding = doui.all(12),
			radius = theme.radius,
			fill = theme.muted,
			clip = true,
			transition = {properties = {.Size}, size = {duration = 0.35, ease = doui.EASE_IN_OUT}},
		},
	) {
		doui.text(ui, "This panel animates its width.", {nowrap = true})
	}

	if doui.row(ui, {gap = 8}) {
		for chip_idx in demo.order {
			if doui.box(
				ui,
				{
					key = u64(chip_idx),
					width = doui.fixed(48),
					height = doui.fixed(48),
					radius = theme.radius,
					fill = doui.rgb(CHIP_COLORS[chip_idx]),
					align = .Center,
					justify = .Center,
					text = {color = {255, 255, 255, 255}, weight = .Bold},
					transition = {
						properties = {.Position},
						position = {ease = doui.Spring{stiffness = 260, damping = 24}},
					},
				},
			) {
				doui.text(ui, fmt.tprintf("%d", chip_idx + 1))
			}
		}
	}

	if doui.disclosure(ui, "Disclosure", &demo.open) {
		doui.text(ui, "The body grows, fades in, and shrinks again when closed.")
		doui.muted(ui, "Its content keeps being drawn until it has fully closed.")
	}

	doui.heading(ui, "Easing curves", 16)
	doui.muted(ui, "The same move with each kind of Ease: Bézier constants, a custom Bézier, a spring and a proc.")
	if doui.button(ui, "Play").clicked {
		demo.moved = !demo.moved
	}
	for curve, curve_idx in CURVES {
		doui.scope(ui, curve_idx)
		if doui.row(ui, {gap = 12, align = .Center}) {
			doui.text(ui, curve, {width = doui.fixed(140), size = theme.small_size})
			if doui.box(ui, {width = doui.fixed(320), height = doui.fixed(24), radius = 12, fill = theme.muted}) {
				distance: f32 = 0
				if demo.moved {
					distance = 296
				}
				_ = doui.leaf(
					ui,
					{
						width = doui.fixed(24),
						height = doui.fixed(24),
						radius = 12,
						fill = theme.primary,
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

app :: proc(ui: ^doui.Context, state: ^State) {
	if doui.shortcut(ui, {doui.primary_mod(ui)}, .K) {
		state.page = (state.page + 1) % len(PAGES)
	}

	if doui.row(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(
			ui,
			{width = doui.fixed(220), height = doui.grow(), padding = doui.all(12), gap = 12, fill = ui.theme.muted},
		) {
			if doui.row(ui, {gap = 8, align = .Center, width = doui.grow(), padding = {4, 4, 0, 4}}) {
				doui.text(ui, "doui", {size = 18, weight = .Bold})
				doui.spacer(ui)

				theme_icon := doui.Icon.Moon
				if state.dark {
					theme_icon = .Sun
				}
				if doui.icon_button(ui, theme_icon, "Toggle theme").clicked {
					state.dark = !state.dark

					theme := doui.theme_light()
					if state.dark {
						theme = doui.theme_dark()
					}
					doui.set_theme(ui, theme)
				}
			}

			if doui.listbox(ui, &state.page, {label = "Pages", height = doui.grow()}) {
				for page in PAGES {
					doui.option(ui, page)
				}
			}

			page_hint := "Ctrl+K next page"
			if ui.host.platform == .Mac {
				page_hint = "⌘K next page"
			}
			doui.muted(ui, page_hint)
		}

		if doui.scroll(
			ui,
			{
				width = doui.grow(),
				height = doui.grow(),
				padding = doui.all(28),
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

	config := doui.Config {
		title       = "doui gallery",
		size        = {1100, 760},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
		theme       = doui.theme_light(),
	}

	exit_code := doui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
