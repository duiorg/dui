package gallery

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:unicode/utf8"
import "libs:dui"

Todo :: struct {
	text: string,
	done: bool,
}

Fruit :: struct {
	name: string,
	key:  u64,
}

State :: struct {
	page:         int,
	seen:         int,
	back:         [dynamic]int,
	forward:      [dynamic]int,
	dark:         Maybe(bool),
	styled:       Maybe(bool),
	clicks:       int,
	name:         strings.Builder,
	email:        strings.Builder,
	password:     strings.Builder,
	bio:          strings.Builder,
	note:         strings.Builder,
	scratch:      strings.Builder,
	rtl:          strings.Builder,
	initials:     strings.Builder,
	canvas_notes: strings.Builder,
	lock:         bool,
	search:       strings.Builder,
	searched:     string,
	agree:        bool,
	notify:       bool,
	plan:         int,
	volume:       f32,
	fruit:        int,
	city:         int,
	city_q:       strings.Builder,
	pop_open:     bool,
	dlg_open:     bool,
	confirm:      bool,
	last:         string,
	grid:         bool,
	tab:          int,
	tabs:         [dynamic]string,
	tab_pos:      [4]int,
	checkout:     dui.Accordion_Set,
	fullname:     strings.Builder,
	card_no:      strings.Builder,
	fruits:       [dynamic]Fruit,
	picked:       dui.Selection,
	adv:          bool,
	todos:        [dynamic]Todo,
	new_todo:     strings.Builder,
	filter:       int,
	status:       string,
	save_failed:  bool,
	unfolded:     bool,
	motion:       Motion_Demo,
	tables:       Tables_Demo,
	quantity:     f64,
	stroke:       f64,
	locked:       f64,
	amount:       f64,
	meeting:      dui.Time_Of_Day,
	place:        int,
	format:       Format,
	font_px:      strings.Builder,
	tool:         int,
	split:        Split_Demo,
	view:         int,
	chart:        int,
	span:         int,
	filters:      [2]bool,
	crumb:        int,
	price:        [2]f32,
	pickers:      Pickers,
}

Tables_Demo :: struct {
	files: dui.Tree_State,
	tree:  dui.Table_State,
	users: dui.Table_State,
	grid:  dui.Table_State,
	plain: dui.Table_State,
	named: dui.Table_State,
}

CRUMBS := [?]string{"Home", "Projects", "Settings"}

Split_Demo :: struct {
	sidebar:   f32,
	shut:      bool,
	inspector: f32,
	ratio:     f32,
}

Format :: struct {
	bold:      bool,
	italic:    bool,
	strike:    bool,
	underline: bool,
	links:     int,
}

Motion_Demo :: struct {
	plan:  int,
	saved: bool,
	wide:  bool,
	order: [5]int,
	moved: bool,
	slow:  bool,
	open:  bool,
	tips:  Ticker,
}

// Content that changes by itself, with the pause control auto-updating content needs.
Ticker :: struct {
	paused: bool,
	index:  int,
	next:   f64,
}

TIPS := [?]string {
	"Tip: transitions ease between values you pass each frame.",
	"Tip: presence keeps content drawn while it fades out.",
	"Tip: layout animation moves boxes to their new places.",
	"Tip: Reduce Motion in System Settings turns these off.",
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

// Sorted with the locale's collation: Swedish puts Å, Ä and Ö after Z.
PLACES := [?]string{"Zebra", "Örebro", "Oslo", "Ängelholm", "Åre", "Apple", "Malmö", "Umeå"}

section :: proc(ui: ^dui.UI, title, subtitle: string) {
	dui.heading(ui, title, 22, 1)
	dui.muted(ui, subtitle)
}

page_buttons :: proc(ui: ^dui.UI, state: ^State) {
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
			if ui.host.platform == .Mac do shortcut_hint = "⌘K"

			dui.kbd(ui, shortcut_hint)
			dui.link(ui, "A link")
		}

		progress := f32(state.clicks % 11) / 10
		dui.progress(ui, progress, "Progress")
		dui.progress(ui, -1, "Loading")
		dui.meter(ui, 72, 0, 100, "Disk usage")
	}

	section(ui, "Numbers", "Number fields with steppers, units and a range.")
	if dui.card(ui, {width = dui.grow()}) {
		if dui.row(
			ui,
			{gap = 16, wrap = true, row_gap = 12, align = .Center, width = dui.grow()},
		) {
			dui.field(
				ui,
				&state.name,
				{label = "Name", placeholder = "Item name", width = dui.fixed(160)},
			)
			dui.spin_button(
				ui,
				&state.quantity,
				{label = "Quantity", min = 0, max = 100, step = 1},
			)
			dui.spin_button(
				ui,
				&state.stroke,
				{label = "Width", unit = "px", min = 0, max = 1000, step = 1},
			)
			dui.spin_button(
				ui,
				&state.locked,
				{label = "Locked", min = 0, max = 100, step = 1, read_only = true},
			)
			dui.spin_button(
				ui,
				&state.amount,
				{label = "Amount", min = 0, max = 1e6, step = 0.5, width = dui.fixed(170)},
			)
		}

		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.text(ui, "Price")
			dui.range_slider(
				ui,
				&state.price[0],
				&state.price[1],
				{label = "Price", min = 0, max = 100, step = 1, width = dui.fixed(240)},
			)
			dui.text(
				ui,
				fmt.tprintf("%.0f to %.0f €", state.price[0], state.price[1]),
				{color = C.muted_fg},
			)
		}

		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.text(ui, "Meeting")
			dui.time_field(ui, &state.meeting, {label = "Meeting"})
			dui.text(ui, "Distance")
			dui.text(ui, dui.format_distance(ui, 12.5), {color = C.muted_fg})
			dui.text(ui, "Total")
			dui.text(ui, dui.format_currency(ui, state.amount, "€"), {color = C.muted_fg})
		}
	}
}

page_forms :: proc(ui: ^dui.UI, state: ^State) {
	section(ui, "Forms", "Text fields, choices and ranges.")
	if dui.row(ui, {gap = 16, align = .Start}) {
		forms_card(ui, state)
		if dui.column(ui, {gap = 16}) {
			page_pickers(ui, &state.pickers)
			segments_card(ui, state)
		}
	}
}

segments_card :: proc(ui: ^dui.UI, state: ^State) {
	if dui.card(ui, {width = dui.fixed(320)}) {
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.label(ui, "View")
			dui.segmented(
				ui,
				&state.view,
				{"Day", "Week", "Month"},
				{label = "View", segment_width = 72},
			)
		}
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.label(ui, "Chart")
			dui.segmented(ui, &state.chart, {"Line", "Bar", "Pie"}, {label = "Chart", off = {1}})
		}
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.label(ui, "Range")
			dui.segmented(
				ui,
				&state.span,
				{"Day", "Week", "Quarterly review"},
				{label = "Range", segment_width = 72},
			)
		}
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.label(ui, "Filters")
			dui.segmented_multi(ui, state.filters[:], {"Photos", "Videos"}, {label = "Filters"})
		}
	}
}

forms_card :: proc(ui: ^dui.UI, state: ^State) {
	if dui.card(ui, {width = dui.fixed(480)}) {
		name_help := "As it appears on your ID."
		name_caption := dui.label(ui, "Name")
		dui.field(
			ui,
			&state.name,
			{
				label = "Name",
				placeholder = "Ada Lovelace",
				width = dui.grow(),
				labelled_by = name_caption.id,
				description = name_help,
			},
		)
		dui.muted(ui, name_help)
		email_caption := dui.label(ui, "Email")
		dui.field(
			ui,
			&state.email,
			{
				label = "Email",
				placeholder = "ada@example.com",
				width = dui.grow(),
				labelled_by = email_caption.id,
			},
		)
		if !strings.contains(strings.to_string(state.email), "@") {
			if dui.box(ui, {role = .Alert, label = "Email is invalid"}) {
				dui.text(ui, "Email is invalid: it needs an @.", {color = C.error, size = 12})
			}
		}
		password_caption := dui.label(ui, "Password")
		dui.field(
			ui,
			&state.password,
			{
				label = "Password",
				placeholder = "At least 8 characters",
				password = true,
				width = dui.grow(),
				labelled_by = password_caption.id,
			},
		)
		bio_caption := dui.label(ui, "Bio")
		dui.text_area(
			ui,
			&state.bio,
			{
				label = "Bio",
				placeholder = "Tell us about yourself",
				rows = 4,
				labelled_by = bio_caption.id,
			},
		)
		dui.checkbox(ui, "I agree to the terms", &state.agree)
		dui.toggle_switch(ui, "Email notifications", &state.notify)
		dui.label(ui, "Plan")
		dui.radio_group(
			ui,
			&state.plan,
			{"Free", "Pro", "Team"},
			{horizontal = true, label = "Plan"},
		)

		if dui.row(ui, {gap = 12, align = .Center, width = dui.grow()}) {
			dui.text(ui, "Volume")
			volume_text := fmt.tprintf("%.0f percent", state.volume)
			dui.slider(
				ui,
				&state.volume,
				{min = 0, max = 100, step = 1, label = "Volume", value_text = volume_text},
			)
			dui.text(ui, fmt.tprintf("%.0f", state.volume), {width = dui.fixed(30)})
		}

		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.select(
				ui,
				&state.fruit,
				FRUITS[:],
				{label = "Fruit", placeholder = "Pick a fruit"},
			)
			dui.combobox(
				ui,
				&state.city_q,
				&state.city,
				CITIES[:],
				{label = "City", placeholder = "Search cities", width = dui.fixed(220)},
			)
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Submit", {variant = .Primary, default = true, disabled = !state.agree}).clicked {
				state.status = fmt.aprintf("Submitted %s", strings.to_string(state.name))
				dui.announce(ui, state.status)
			}
			if len(state.status) > 0 {
				dui.text(ui, state.status, {color = C.muted_fg})
			}
		}

		canvas_notes(ui, &state.canvas_notes)

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Save draft", {variant = .Ghost, size = .Small}).clicked {
				state.save_failed = true
			}
			if dui.box(ui, {role = .Status, label = "Saving", dir = .Row, gap = 8}) {
				if state.save_failed {
					if dui.box(ui, {role = .Alert, label = "Save failed"}) {
						dui.text(ui, "Save failed", {color = C.error})
					}
				} else {
					dui.a11y_info(ui).states += {.Busy}
					dui.text(ui, "Saving draft…", {color = C.muted_fg})
				}
			}
		}
	}
}

// A text input drawn by the app, not a dui field: it takes typing itself and tells AT its value.
canvas_notes :: proc(ui: ^dui.UI, notes: ^strings.Builder) {
	@(static) last_id: dui.Id
	focused := last_id != 0 && ui.focus == last_id
	text := strings.to_string(notes^)

	border := C.input
	if focused do border = C.ring

	box := dui.Box {
		width        = dui.grow(),
		height       = dui.fixed(32),
		padding      = {10, 6, 10, 6},
		align        = .Center,
		fill         = C.muted,
		border       = border,
		border_width = 1,
		radius       = RADIUS,
		clickable    = true,
		focusable    = true,
		cursor       = .Text,
		role         = .Text_Field,
		role_name    = "custom text input",
		label        = "Canvas notes",
	}
	if dui.box(ui, box) {
		dui.a11y_info(ui).value = text

		shown := "Canvas notes, drawn by the app"
		shown_color := C.muted_fg
		if len(text) > 0 {
			shown = text
			shown_color = C.fg
		}
		dui.text(ui, shown, {color = shown_color})
	}

	id := ui.last_id
	last_id = id
	if dui.interact(ui, id).pressed do dui.focus(ui, id)

	if value, ok := dui.a11y_value_set(ui, id); ok {
		strings.builder_reset(notes)
		strings.write_string(notes, value)
	}

	if ui.focus != id do return

	for &event in ui.events {
		if event.handled do continue

		switch {
		case event.kind == .Text:
			strings.write_string(notes, event.text)
			event.handled = true
			ui.dirty = true
		case event.kind == .Key && event.key == .Backspace && strings.builder_len(notes^) > 0:
			_, last_rune_size := utf8.decode_last_rune_in_string(strings.to_string(notes^))
			resize(&notes.buf, strings.builder_len(notes^) - last_rune_size)
			event.handled = true
			ui.dirty = true
		}
	}
}

page_overlays :: proc(ui: ^dui.UI, state: ^State) {
	section(ui, "Overlays", "Popover, dialog and tooltip, with focus handling.")
	if dui.card(ui, {width = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Open popover").clicked {
				state.pop_open = !state.pop_open
			}
			if dui.popover(ui, &state.pop_open, {label = "Dimensions", width = dui.fixed(260)}) {
				dui.text(ui, "Dimensions", {weight = .Bold})
				dui.muted(ui, "Set the dimensions for the layer.")
				dui.field(
					ui,
					&state.name,
					{label = "Width", placeholder = "100%", width = dui.grow()},
				)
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

		dui.muted(
			ui,
			"Hover the buttons for tooltips. Escape closes, focus returns to the trigger.",
		)
	}

	if dui.dialog(
		ui,
		&state.dlg_open,
		{title = "Edit profile", description = "Make changes to your profile here."},
	) {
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
			if dui.button(ui, "Delete", {variant = .Danger, default = true}).clicked {
				state.confirm = false
				state.status = "Account deleted"
			}
		}
	}

	if len(state.status) > 0 do dui.text(ui, state.status)
}

page_menus :: proc(ui: ^dui.UI, state: ^State) {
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
			if dui.menu_item(ui, "Profile", {icon = .Dot, tip = "Profile tip"}) {
				state.last = "Profile"
			}
			if dui.menu_item(ui, "Settings", {shortcut = "⌘,", tip = "Settings tip"}) {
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

page_lists :: proc(ui: ^dui.UI, state: ^State) {
	section(ui, "Lists and tabs", "Listbox with typeahead, tabs, disclosure.")
	if dui.row(ui, {gap = 16, row_gap = 16, wrap = true, width = dui.grow()}) {
		if dui.card(ui, {width = dui.fixed(260)}) {
			dui.label(ui, "Fruit")
			picked := &state.picked
			if dui.listbox_multi(
				ui,
				picked,
				{label = "Fruits", height = dui.fixed(220), renamable = true},
			) {
				for fruit in state.fruits {
					dui.option(ui, fruit.name, {key = fruit.key})
				}
			}
			if picked.renamed {
				for &fruit in state.fruits {
					if fruit.key == picked.rename_key {
						delete(fruit.name)
						fruit.name = strings.clone(picked.rename_text)
					}
				}
				slice.sort_by(state.fruits[:], proc(a, b: Fruit) -> bool {return a.name < b.name})
			}

			dui.muted(ui, fmt.tprintf("Selected: %d", len(picked.keys)))
		}

		if dui.card(ui, {width = dui.grow()}) {
			closed := -1
			tab_off: [4]bool
			for name, tab_idx in state.tabs {
				tab_off[tab_idx] = name == "Billing"
			}

			tabs := dui.Tabs {
				label    = "Settings",
				closed   = &closed,
				disabled = tab_off[:len(state.tabs)],
				order    = state.tab_pos[:len(state.tabs)],
			}
			if dui.tabs(ui, &state.tab, state.tabs[:], tabs) {
				name := ""
				if state.tab >= 0 && state.tab < len(state.tabs) {
					name = state.tabs[state.tab]
				}

				switch name {
				case "Account":
					dui.text(ui, "Make changes to your account here.")
					dui.field(ui, &state.name, {label = "Account name", width = dui.grow()})
				case "Password":
					dui.text(ui, "Change your password here.")
					dui.field(ui, &state.email, {label = "Password", width = dui.grow()})
				case "Billing":
					dui.text(ui, "Billing needs an admin.")
				case "Team":
					dui.text(ui, "Invite your team.")
				case:
					if dui.button(ui, "Reopen tabs", {variant = .Outline}).clicked {
						reset_tabs(state)
					}
				}
			}
			if closed >= 0 {
				ordered_remove(&state.tabs, closed)

				slot_idx := 0
				for tab_idx in state.tab_pos[:len(state.tabs) + 1] {
					if tab_idx == closed do continue

					shifted := tab_idx
					if tab_idx > closed do shifted = tab_idx - 1

					state.tab_pos[slot_idx] = shifted
					slot_idx += 1
				}
			}

			if dui.disclosure(ui, "Advanced settings", &state.adv) {
				dui.checkbox(ui, "Enable experimental features", &state.grid)
				dui.muted(ui, "These may change without notice.")
			}
		}

		if dui.card(ui, {width = dui.fixed(200)}) {
			dui.label(ui, "Places")
			places := PLACES
			dui.collate_sort(ui.locale, places[:])
			if dui.listbox(ui, &state.place, {label = "Places", height = dui.fixed(220)}) {
				for place in places do dui.option(ui, place)
			}
		}

		if dui.card(ui, {width = dui.fixed(280)}) {
			dui.label(ui, "Checkout")
			if dui.accordion(ui, &state.checkout, {label = "Checkout"}) {
				if dui.accordion_item(ui, "Personal details") {
					dui.field(
						ui,
						&state.fullname,
						{label = "Full name", placeholder = "Ada Lovelace", width = dui.grow()},
					)
				}
				if dui.accordion_item(ui, "Payment") {
					dui.field(
						ui,
						&state.card_no,
						{
							label = "Card number",
							placeholder = "4242 4242 4242 4242",
							width = dui.grow(),
						},
					)
				}
				if dui.accordion_item(ui, "Billing", {disabled = true}) {
					dui.muted(ui, "Same as the delivery address.")
				}
				if dui.accordion_item(ui, "Review") {
					dui.muted(ui, "Check your order before you pay.")
				}
			}
		}
	}

	page_tables(ui, &state.tables)
}

USER_COLUMNS := [?]dui.Column {
	{label = "Name", width = 90},
	{label = "Notes", width = 110},
	{label = "Total", width = 70},
}
GRID_COLUMNS := [?]dui.Column {
	{label = "Name", width = 90},
	{label = "Mentor", width = 90},
	{label = "Team", width = 90},
}
FILE_COLUMNS := [?]dui.Column{{label = "File", width = 140}, {label = "Size", width = 70}}
PAIR_COLUMNS := [?]dui.Column{{label = "Key", width = 80}, {label = "Value", width = 80}}
TABLE_KEYS := [?]u64{1, 2, 3, 4}
CLOSED_KEYS := [?]u64{1, 4}

page_tables :: proc(ui: ^dui.UI, state: ^Tables_Demo) {
	section(
		ui,
		"Trees and tables",
		"Tree, table, grid and tree grid with headers, spans and sorting.",
	)
	if dui.row(ui, {gap = 16, wrap = true, width = dui.grow()}) {
		if dui.card(ui, {width = dui.fixed(220)}) {
			if dui.tree(ui, &state.files, {label = "Files", height = dui.fixed(160)}) {
				if dui.tree_item(ui, "src", {branch = true}) {
					dui.tree_item(ui, "app.odin")
					dui.tree_item(ui, "util.odin")
				}
				dui.tree_item(ui, "main.odin")
				dui.tree_item(ui, "README.md")
			}
		}

		if dui.card(ui, {width = dui.fixed(290)}) {
			files := [?]struct {
				name:   string,
				size:   string,
				level:  i32,
				branch: bool,
			} {
				{"src", "", 1, true},
				{"app.odin", "4 KB", 2, false},
				{"util.odin", "2 KB", 2, false},
				{"main.odin", "1 KB", 1, false},
			}
			keys := TABLE_KEYS[:]
			if !dui.table_expanded(&state.tree, 1) do keys = CLOSED_KEYS[:]

			options := dui.Table {
				label     = "Files",
				width     = dui.fixed(250),
				height    = dui.fixed(130),
				keys      = keys,
				tree      = true,
				no_header = true,
			}
			if dui.table(ui, &state.tree, FILE_COLUMNS[:], options) {
				for row in dui.table_rows(ui) {
					file_idx := keys[row] - 1
					file := files[file_idx]
					if dui.table_row(
						ui,
						row,
						{label = file.name, level = file.level, branch = file.branch},
					) {
						for column in dui.table_columns(ui) {
							cell_text := file.size
							if column == 0 do cell_text = file.name

							if dui.table_cell(ui, column, cell_text) {}
						}
					}
				}
			}
		}

		if dui.card(ui, {width = dui.fixed(330)}) {
			if dui.table(
				ui,
				&state.grid,
				GRID_COLUMNS[:],
				{
					label = "Users",
					width = dui.fixed(290),
					height = dui.fixed(110),
					keys = TABLE_KEYS[:2],
					mode = .Cells,
				},
			) {
				pairs := [2][3]string{{"Ada", "Grace", "Engines"}, {"Linus", "Ken", "Kernel"}}
				for row in dui.table_rows(ui) {
					if dui.table_row(ui, row, {label = pairs[row][0]}) {
						for column in dui.table_columns(ui) {
							if dui.table_cell(ui, column, pairs[row][column]) {}
						}
					}
				}
			}
		}

		if dui.card(ui, {width = dui.fixed(330)}) {
			options := dui.Table {
				label       = "Users",
				width       = dui.fixed(290),
				height      = dui.fixed(140),
				keys        = TABLE_KEYS[:3],
				row_headers = true,
			}
			if dui.table(ui, &state.users, USER_COLUMNS[:], options) {
				names := [3]string{"Ada", "Grace", "Linus"}
				totals := [3]string{"Total", "8", "5"}
				for row in dui.table_rows(ui) {
					if dui.table_row(ui, row, {label = names[row]}) {
						for column in dui.table_columns(ui) {
							switch column {
							case 0:
								if dui.table_cell(ui, column, names[row]) {}
							case 1:
								if row == 0 {
									if dui.table_cell(ui, column, "Notes", {row_span = 2}) {}
								} else if row == 2 {
									if dui.table_cell(ui, column, "Kernel") {}
								}
							case 2:
								if dui.table_cell(ui, column, totals[row]) {}
							}
						}
					}
				}
			}
		}

		if dui.card(ui, {width = dui.fixed(220)}) {
			for label in ([?]string{"Plain", "Named"}) {
				plain := label == "Plain"

				table_state := &state.named
				table_height: f32 = 90
				table_key: u64 = 2
				if plain {
					table_state = &state.plain
					table_height = 60
					table_key = 1
				}

				options := dui.Table {
					label     = label,
					width     = dui.fixed(180),
					height    = dui.fixed(table_height),
					keys      = TABLE_KEYS[:2],
					no_header = plain,
					key       = table_key,
				}
				if dui.table(ui, table_state, PAIR_COLUMNS[:], options) {
					for row in dui.table_rows(ui) {
						if dui.table_row(ui, row, {label = fmt.tprintf("%s %d", label, row + 1)}) {
							for column in dui.table_columns(ui) {
								if dui.table_cell(
									ui,
									column,
									fmt.tprintf("%c%d", 'a' + column, row + 1),
								) {}
							}
						}
					}
				}
			}
		}
	}
}

reset_tabs :: proc(state: ^State) {
	clear(&state.tabs)
	append(&state.tabs, "Account", "Password", "Billing", "Team")
	state.tab_pos = {0, 1, 2, 3}
	state.tab = 0
}

LOREM :: "Immediate mode UIs rebuild the tree every frame from your data. dui keeps the state that belongs to the UI, like focus, carets, scroll offsets and open menus, so the app keeps only its own data. Select this text with the mouse, double click a word, or triple click a paragraph, then copy it."

page_text :: proc(ui: ^dui.UI, state: ^State) {
	section(ui, "Text", "Wrapping, selection, mixed scripts.")
	if dui.row(ui, {gap = 12, align = .Start, width = dui.grow()}) {
		if dui.toolbar(ui, {label = "Formatting"}) {
			dui.toolbar_toggle(ui, "Bold", &state.format.bold)
			dui.toolbar_toggle(ui, "Italic", &state.format.italic)
			dui.toolbar_toggle(ui, "Strike", &state.format.strike, {disabled = true})
			dui.toolbar_toggle(ui, "Underline", &state.format.underline)
			dui.toolbar_separator(ui)
			if dui.toolbar_button(ui, "Link") {
				state.format.links += 1
			}
			dui.field(
				ui,
				&state.font_px,
				{label = "Size", placeholder = "Size", width = dui.fixed(72)},
			)
		}
		if dui.toolbar(ui, {label = "Tools", vertical = true}) {
			if dui.toolbar_button(ui, "Pen") {
				state.tool = 0
			}
			if dui.toolbar_button(ui, "Eraser") {
				state.tool = 1
			}
		}
	}
	if dui.card(ui, {width = dui.fixed(560)}) {
		dui.text(ui, LOREM, {selectable = true})
		dui.divider(ui)
		dui.text(
			ui,
			"Unicode: café, naïve, 日本語のテキスト, Ελληνικά, symbols ✓ → ★.",
			{selectable = true},
		)
		dui.text(
			ui,
			"Monospace: let x = compute(42) // fixed width",
			{mono = true, selectable = true},
		)
		if dui.row(ui, {gap = 8, align = .Center}) {
			dui.text(ui, "Price:")
			if dui.box(ui, {role = .Deletion}) {
				dui.muted(ui, "59 euros")
			}
			if dui.box(ui, {role = .Insertion}) {
				dui.text(ui, "49 euros")
			}
		}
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
			{
				label = "Right to left",
				placeholder = "اكتب هنا",
				dir = .RTL,
				width = dui.grow(),
			},
		)
		dui.field(
			ui,
			&state.initials,
			{label = "Initials", placeholder = "Initials, up to 3 characters", max_len = 3},
		)
		dui.field(
			ui,
			&state.scratch,
			{
				label = "Scratch",
				placeholder = "No context menu",
				no_context_menu = true,
				width = dui.grow(),
			},
		)
		dui.text(
			ui,
			"A long line that gets cut off with an ellipsis because it does not fit",
			{ellipsis = true, width = dui.fixed(300)},
		)
	}
}

DOC_ROWS := [?][2]string {
	{"Author", "Ada Lovelace"},
	{"Year", "1843"},
	{"Topic", "Analytical Engine"},
}

page_document :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Document",
		"One selection across paragraphs. Shift+arrows extend it; arrows, Space and Page keys scroll.",
	)
	if dui.box(ui, {role = .Search, label = "Search notes"}) {
		if dui.row(ui, {gap = 12, align = .Center}) {
			search := dui.search_field(
				ui,
				&state.search,
				{label = "Search notes", placeholder = "Search notes", width = dui.fixed(300)},
			)
			if search.submitted {
				delete(state.searched)
				state.searched = strings.clone(strings.to_string(state.search))
			}

			if state.searched != "" {
				dui.text(ui, fmt.tprintf("Results for %s", state.searched))
			}
		}
	}

	if dui.column(
		ui,
		{
			width = dui.fixed(560),
			padding = dui.all(12),
			border = C.border,
			border_width = 1,
			radius = 8,
			select_text = true,
			role = .Region,
			label = "Aside",
		},
	) {
		dui.text(ui, "Aside text in a second selectable box.")
	}

	if dui.column(
		ui,
		{width = dui.fixed(560), gap = 16, select_text = true, role = .Article, label = "Article"},
	) {
		dui.heading(ui, "Field notes", level = 2)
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
			dui.text(
				ui,
				"See https://example.com/docs/guides/text-selection/keyboard-shortcuts for details.",
			)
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
				fmt.tprintf(
					"Note %d: a line that makes the page long enough to scroll.",
					note_idx + 1,
				),
				{key = u64(note_idx)},
			)
		}

		if dui.column(ui, {gap = 2, role = .Group, label = "Changes"}) {
			dui.text(ui, "- size = 12", {color = C.error})
			dui.text(ui, "+ size = 14")
			if state.unfolded {
				for line_idx in 0 ..< 40 {
					dui.text(
						ui,
						fmt.tprintf("  unchanged line %d", line_idx + 2),
						{color = C.muted_fg, key = u64(line_idx)},
					)
				}
			} else {
				fold := dui.button(
					ui,
					"Show 40 unchanged lines",
					{variant = .Ghost, size = .Small, width = dui.grow()},
				)
				dui.a11y_info(ui, fold.id).states += {.Collapsed}
				if fold.clicked do state.unfolded = true
			}
		}
	}
}

page_images :: proc(ui: ^dui.UI, state: ^State) {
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
						description = fmt.tprintf(
							"A head and shoulders photo, drawn with the %v fit.",
							fit,
						),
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
		if dui.box(ui, {fill = {0, 0, 0, 150}, radius = 8, padding = {12, 8, 12, 8}, gap = 2}) {
			dui.text(
				ui,
				"Text over an image",
				{size = 24, weight = .Bold, color = {255, 255, 255, 255}},
			)
			dui.text(
				ui,
				"The box draws the image as its background.",
				{color = {255, 255, 255, 230}},
			)
		}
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
LUCIDE_ICONS := [?]string {
	LUCIDE_SEARCH,
	LUCIDE_STAR,
	LUCIDE_FOLDER,
	LUCIDE_TRASH,
	LUCIDE_COPY,
	LUCIDE_IMAGE,
}

page_icons :: proc(ui: ^dui.UI, state: ^State) {
	section(
		ui,
		"Icons",
		"SVG icons from Lucide take the text color. A multi-color SVG keeps its own.",
	)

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

page_layout :: proc(ui: ^dui.UI, state: ^State) {
	section(ui, "Layout", "Flex rows and columns, grid with auto-fill columns, scrolling.")
	split_demo(ui, &state.split)

	if used := dui.breadcrumb(ui, CRUMBS[:state.crumb + 1]); used >= 0 {
		state.crumb = used
	}

	dui.heading(ui, CRUMBS[state.crumb], 16, 2)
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
		if dui.column(ui, {gap = 4, width = dui.grow(), role = .Log, label = "Log"}) {
			for line_idx in 0 ..< 40 {
				dui.scope(ui, line_idx)
				dui.text(
					ui,
					fmt.tprintf("Log line %d: something happened", line_idx + 1),
					{mono = true, size = 12},
				)
			}
		}
	}

	page_boxes(ui)
	layout_inspector(ui)
}

split_demo :: proc(ui: ^dui.UI, split: ^Split_Demo) {
	pane := dui.Box {
		height  = dui.grow(),
		padding = dui.all(12),
		gap     = 6,
		fill    = C.muted,
		role    = .Group,
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .Slash) {
		split.shut = !split.shut
	}
	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(180),
			border = C.border,
			border_width = 1,
			radius = 8,
			clip = true,
		},
	) {
		if !split.shut {
			sidebar := pane
			sidebar.width = dui.fixed(split.sidebar)
			sidebar.label = "Sidebar"
			if dui.box(ui, sidebar) {
				dui.text(ui, "Sidebar", {weight = .Bold})
				dui.muted(ui, "Drag the divider, or focus it and use the arrows.")
			}
		}

		dui.splitter(
			ui,
			&split.sidebar,
			{
				label = "Resize sidebar",
				min = 120,
				max = 400,
				default = 200,
				collapsed = &split.shut,
			},
		)
		if dui.scroll(
			ui,
			{
				width = dui.grow(),
				height = dui.grow(),
				padding = dui.all(12),
				role = .Scroll_Area,
				label = "Editor",
			},
		) {
			dui.text(ui, "The editor takes the space the fixed panes leave.")
		}

		dui.splitter(
			ui,
			&split.inspector,
			{label = "Resize inspector", min = 120, max = 400, default = 200, secondary = true},
		)

		inspector := pane
		inspector.width = dui.fixed(split.inspector)
		inspector.label = "Inspector"
		if dui.box(ui, inspector) {
			dui.text(ui, "Inspector", {weight = .Bold})
		}
	}

	if dui.row(
		ui,
		{
			width = dui.grow(),
			height = dui.fixed(60),
			border = C.border,
			border_width = 1,
			radius = 8,
			clip = true,
		},
	) {
		left := pane
		left.width = dui.percent(split.ratio)
		left.label = "Left"
		if dui.box(ui, left) {
			dui.text(ui, fmt.tprintf("%.0f%%", split.ratio))
		}

		dui.splitter(ui, &split.ratio, {label = "Resize percent", percent = true, default = 30})
		if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(12)}) {
			dui.muted(ui, "Stays at its share when the window resizes.")
		}
	}
}

page_boxes :: proc(ui: ^dui.UI) {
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
		gradient.gradient = dui.linear_gradient(135, dui.rgb(0x4f46e5), dui.rgb(0xbe185d))
		gradient.hover = {
			gradient = dui.linear_gradient(135, dui.rgb(0x7c3aed), dui.rgb(0xc2410c)),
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

page_todo :: proc(ui: ^dui.UI, state: ^State) {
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

		dui.radio_group(
			ui,
			&state.filter,
			{"All", "Active", "Done"},
			{horizontal = true, label = "Filter"},
		)

		order: dui.Reorder
		step_from := -1
		step_to := -1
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
					remove := dui.action(ui, "Remove")
					dui.icon(ui, .Grip, 14, C.muted_fg)
					dui.checkbox(ui, todo.text, &todo.done)
					dui.spacer(ui)

					if dui.icon_button(ui, .Chevron_Up, "Move up", {size = .Icon, disabled = todo_idx == 0}).clicked {
						step_from = todo_idx
						step_to = todo_idx - 1
					}

					last := todo_idx == len(state.todos) - 1
					if dui.icon_button(ui, .Chevron_Down, "Move down", {size = .Icon, disabled = last}).clicked {
						step_from = todo_idx
						step_to = todo_idx + 1
					}

					remove_label := fmt.tprintf("Remove %s", todo.text)
					if dui.icon_button(ui, .Close, remove_label, {size = .Icon}).clicked ||
					   remove {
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

		if step_from >= 0 &&
		   step_to >= 0 &&
		   step_from < len(state.todos) &&
		   step_to < len(state.todos) {
			state.todos[step_from], state.todos[step_to] =
				state.todos[step_to], state.todos[step_from]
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
			if drag, ok := dui.dragging(ui, dui.Reorder_Drag);
			   ok && drag.index < len(state.todos) {
				dui.icon(ui, .Grip, 14, C.muted_fg)
				dui.text(ui, state.todos[drag.index].text)
			}
		}

		left := 0
		for todo in state.todos {
			if !todo.done do left += 1
		}

		if dui.box(
			ui,
			{role = .Status, label = fmt.tprintf("%d of %d left", left, len(state.todos))},
		) {
			dui.muted(ui, fmt.tprintf("%d of %d left", left, len(state.todos)))
		}

		if dui.box(
			ui,
			{role = .Timer, label = "Focus timer", dir = .Row, gap = 6, align = .Center},
		) {
			dui.muted(ui, "Focus timer")
			dui.text(ui, "25:00", {mono = true})
		}
	}
}

PLANS := [?][2]string{{"Hobby", "$0 / month"}, {"Pro", "$12 / month"}, {"Team", "$40 / month"}}
CURVES := [?]string{"EASE_OUT", "EASE_IN_OUT", "Overshoot Bézier", "Spring", "Custom proc"}
CHIP_COLORS := [?]u32{0xb91c1c, 0xb45309, 0x047857, 0x1d4ed8, 0x6d28d9}

bounce_out :: proc(progress: f32) -> f32 {
	strength: f32 = 7.5625
	width: f32 = 2.75
	t := progress
	if t < 1 / width do return strength * t * t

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

page_motion :: proc(ui: ^dui.UI, state: ^State) {
	demo := &state.motion
	section(ui, "Motion", "Transitions, enter and exit, layout animation and easing curves.")

	if dui.toggle_switch(ui, "Slow motion (5×)", &demo.slow).changed {
		ui.styles.motion = 1
		if demo.slow do ui.styles.motion = 5
	}

	tips := &demo.tips
	if !tips.paused {
		if tips.next == 0 || ui.time >= tips.next {
			if tips.next != 0 do tips.index = (tips.index + 1) % len(TIPS)
			tips.next = ui.time + 4
		}
		dui.wake(ui, tips.next)
	}

	if dui.row(ui, {gap = 8, align = .Center, width = dui.grow()}) {
		dui.text(ui, TIPS[tips.index], {width = dui.grow()})

		tips_action := "Pause"
		if tips.paused do tips_action = "Play"

		if dui.button(ui, tips_action, {size = .Small, variant = .Outline}).clicked {
			tips.paused = !tips.paused
			tips.next = 0
		}
	}

	dui.heading(ui, "Transitions", 16, 2)
	dui.muted(
		ui,
		"Pass different values and the box eases to them. Hover, press and select a plan.",
	)
	if dui.row(ui, {gap = 12, wrap = true, width = dui.grow()}) {
		for plan, plan_idx in PLANS {
			selected := demo.plan == plan_idx

			fill := C.bg
			border := C.input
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
					hover = {
						translate = {0, -3},
						shadow = {color = C.shadow, offset = {0, 8}, blur = 18},
					},
					pressed = {
						translate = {0, -1},
						shadow = {color = C.shadow, offset = {0, 2}, blur = 4},
					},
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

	dui.heading(ui, "Enter and exit", 16, 2)
	dui.muted(ui, "presence keeps the content drawn while it fades out.")
	if dui.row(ui, {gap = 12, align = .Center, height = dui.fixed(40)}) {
		label := "Save"
		if demo.saved do label = "Undo"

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

	dui.heading(ui, "Layout", 16, 2)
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
	if demo.wide do panel_width = 420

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

	dui.heading(ui, "Easing curves", 16, 2)
	dui.muted(
		ui,
		"The same move with each kind of Ease: Bézier constants, a custom Bézier, a spring and a proc.",
	)
	if dui.button(ui, "Play").clicked {
		demo.moved = !demo.moved
	}

	for curve, curve_idx in CURVES {
		dui.scope(ui, curve_idx)
		if dui.row(ui, {gap = 12, align = .Center}) {
			dui.text(ui, curve, {width = dui.fixed(140), size = SMALL})
			if dui.box(
				ui,
				{width = dui.fixed(320), height = dui.fixed(24), radius = 12, fill = C.muted},
			) {
				distance: f32 = 0
				if demo.moved do distance = 296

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

follow_dark :: proc(ui: ^dui.UI, state: ^State) {
	dark := state.dark.? or_else ui.prefers_dark
	if styled, ok := state.styled.?; ok && styled == dark do return

	state.styled = dark
	if dark {
		C = DARK
	} else {
		C = LIGHT
	}

	motion := ui.styles.motion
	ui.styles = colored_styles(C)
	ui.styles.motion = motion
}

app :: proc(ui: ^dui.UI, state: ^State) {
	follow_dark(ui, state)
	dui.set_title(ui, fmt.tprintf("%s — dui gallery", PAGES[state.page]))

	if dui.shortcut(ui, {dui.primary_mod(ui)}, .K) {
		state.page = (state.page + 1) % len(PAGES)
		dui.announce(ui, PAGES[state.page])
	}

	switch dui.navigated(ui) {
	case -1:
		if len(state.back) > 0 {
			append(&state.forward, state.page)
			state.page = pop(&state.back)
			state.seen = state.page
		}
	case 1:
		if len(state.forward) > 0 {
			append(&state.back, state.page)
			state.page = pop(&state.forward)
			state.seen = state.page
		}
	}

	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(
			ui,
			{
				width = dui.fixed(220),
				height = dui.grow(),
				padding = dui.all(12),
				gap = 12,
				fill = C.muted,
				material = .Sidebar,
			},
		) {
			if dui.row(
				ui,
				{gap = 8, align = .Center, width = dui.grow(), padding = {4, 4, 0, 4}},
			) {
				dui.text(ui, "dui", {size = 18, weight = .Bold})
				dui.spacer(ui)

				dark := state.dark.? or_else ui.prefers_dark

				mode_icon := dui.Icon.Moon
				mode_label := "Dark mode"
				if dark {
					mode_icon = .Sun
					mode_label = "Light mode"
				}

				if dui.icon_button(ui, mode_icon, mode_label).clicked {
					state.dark = !dark
				}
			}

			appearance := 2
			if dark, ok := state.dark.?; ok {
				appearance = 0
				if dark do appearance = 1
			}

			tight := ui.styles.radio
			tight.row_gap = 8
			if dui.radio_group(ui, &appearance, {"Light", "Dark", "System"}, {horizontal = true, label = "Appearance", style = &tight}).changed {
				switch appearance {
				case 0:
					state.dark = false
				case 1:
					state.dark = true
				case:
					state.dark = nil
				}
			}

			if dui.box(
				ui,
				{role = .Navigation, label = "Pages", width = dui.grow(), height = dui.grow()},
			) {
				if dui.listbox(ui, &state.page, {label = "Pages", height = dui.grow()}) {
					for page, page_idx in PAGES {
						current := dui.Current.None
						if state.page == page_idx do current = .Page

						dui.option(ui, page, {current = current})
					}
				}
			}

			if state.page != state.seen {
				append(&state.back, state.seen)
				clear(&state.forward)
				state.seen = state.page
			}

			page_hint := "Ctrl+K next page"
			if ui.host.platform == .Mac do page_hint = "⌘K next page"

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
	for name, i in FRUITS {
		append(&state.fruits, Fruit{name = strings.clone(name), key = u64(i + 1)})
	}

	dui.selection_set(&state.picked, 1)
	state.city = -1
	state.volume = 40
	state.quantity = 5
	state.stroke = 12
	state.locked = 5
	state.amount = 1234.5
	state.meeting = {14, 5}
	state.place = -1
	state.split = {
		sidebar   = 200,
		inspector = 200,
		ratio     = 30,
	}
	state.span = 2
	state.crumb = 2
	state.price = {20, 80}
	reset_tabs(&state)

	for text in ([?]string{"Write the spec", "Build the core", "Test with VoiceOver", "Ship it"}) {
		append(&state.todos, Todo{text = strings.clone(text)})
	}
	state.todos[1].done = true
	state.motion.order = {0, 1, 2, 3, 4}
	append(&state.tables.tree.expanded, 1)

	config := dui.Config {
		title         = "dui gallery",
		size          = {1100, 760},
		font          = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium   = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold     = "examples/gallery/assets/Inter-SemiBold.ttf",
		quit_on_close = true,
		vibrancy      = true,
	}

	exit_code := dui.run(config, app, &state)
	if exit_code != 0 do os.exit(exit_code)
}
