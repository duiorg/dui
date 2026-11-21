package gallery

import doui "../../doui"
import host "../../hosts/sdl3"
import "core:fmt"
import "core:os"
import "core:strings"

Todo :: struct {
	text: string,
	done: bool,
}

Todo_Drag :: struct {
	from: int,
}

State :: struct {
	page:      int,
	dark:      bool,
	clicks:    int,
	name:      strings.Builder,
	email:     strings.Builder,
	password:  strings.Builder,
	bio:       strings.Builder,
	note:      strings.Builder,
	scratch:   strings.Builder,
	agree:     bool,
	notify:    bool,
	plan:      int,
	volume:    f32,
	fruit:     int,
	city:      int,
	city_q:    strings.Builder,
	pop_open:  bool,
	dlg_open:  bool,
	confirm:   bool,
	last:      string,
	grid:      bool,
	tab:       int,
	list:      int,
	adv:       bool,
	todos:     [dynamic]Todo,
	new_todo:  strings.Builder,
	filter:    int,
	status:    string,
}

PAGES := [?]string{"Buttons", "Forms", "Overlays", "Menus", "Lists", "Text", "Layout", "Todo"}
FRUITS := [?]string{"Apple", "Banana", "Blueberry", "Cherry", "Grape", "Lemon", "Mango", "Orange", "Peach", "Pear", "Plum", "Strawberry"}
CITIES := [?]string{"Amsterdam", "Barcelona", "Berlin", "Lisbon", "London", "Madrid", "Paris", "Prague", "Rome", "Tokyo", "Toronto", "Vienna"}

section :: proc(ui: ^doui.Context, title, sub: string) {
	doui.heading(ui, title, 22)
	doui.muted(ui, sub)
}

page_buttons :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Buttons", "Variants, sizes, icons and states.")
	if doui.card(ui, {width = doui.grow()}) {
		if doui.row(ui, {gap = 8, wrap = true, width = doui.grow()}) {
			if doui.button(ui, "Primary", {variant = .Primary}).clicked do s.clicks += 1
			if doui.button(ui, "Secondary", {variant = .Secondary}).clicked do s.clicks += 1
			if doui.button(ui, "Outline", {variant = .Outline}).clicked do s.clicks += 1
			if doui.button(ui, "Ghost", {variant = .Ghost}).clicked do s.clicks += 1
			if doui.button(ui, "Delete", {variant = .Danger, icon = .Close}).clicked do s.clicks += 1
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
			doui.text(ui, fmt.tprintf("Clicked %d times", s.clicks))
			doui.badge(ui, "New")
			doui.badge(ui, "Primary", .Primary)
			doui.badge(ui, "Danger", .Danger)
			doui.kbd(ui, ui.host.platform == .Mac ? "⌘K" : "Ctrl+K")
			doui.link(ui, "A link")
		}
		doui.progress(ui, f32(s.clicks % 11) / 10, "Progress")
	}
}

page_forms :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Forms", "Text fields, choices and ranges.")
	if doui.card(ui, {width = doui.fixed(520)}) {
		doui.label(ui, "Name")
		doui.field(ui, &s.name, {label = "Name", placeholder = "Ada Lovelace", width = doui.grow()})
		doui.label(ui, "Email")
		doui.field(ui, &s.email, {label = "Email", placeholder = "ada@example.com", width = doui.grow()})
		doui.label(ui, "Password")
		doui.field(ui, &s.password, {label = "Password", placeholder = "At least 8 characters", password = true, width = doui.grow()})
		doui.label(ui, "Bio")
		doui.text_area(ui, &s.bio, {label = "Bio", placeholder = "Tell us about yourself", rows = 4})
		doui.checkbox(ui, "I agree to the terms", &s.agree)
		doui.toggle_switch(ui, "Email notifications", &s.notify)
		doui.label(ui, "Plan")
		doui.radio_group(ui, &s.plan, {"Free", "Pro", "Team"}, {horizontal = true, label = "Plan"})
		if doui.row(ui, {gap = 12, align = .Center, width = doui.grow()}) {
			doui.text(ui, "Volume")
			doui.slider(ui, &s.volume, {min = 0, max = 100, step = 1, label = "Volume"})
			doui.text(ui, fmt.tprintf("%.0f", s.volume), {width = doui.fixed(30)})
		}
		if doui.row(ui, {gap = 12, align = .Center}) {
			doui.select(ui, &s.fruit, FRUITS[:], {label = "Fruit", placeholder = "Pick a fruit"})
			doui.combobox(ui, &s.city_q, &s.city, CITIES[:], {label = "City", placeholder = "Search cities", width = doui.fixed(220)})
		}
		if doui.row(ui, {gap = 8}) {
			if doui.button(ui, "Submit", {variant = .Primary, disabled = !s.agree}).clicked {
				s.status = fmt.aprintf("Submitted %s", strings.to_string(s.name))
				doui.announce(ui, s.status)
			}
			if len(s.status) > 0 do doui.text(ui, s.status, {color = ui.theme.muted_fg})
		}
	}
}

page_overlays :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Overlays", "Popover, dialog and tooltip, with focus handling.")
	if doui.card(ui, {width = doui.grow()}) {
		if doui.row(ui, {gap = 8}) {
			if doui.button(ui, "Open popover").clicked do s.pop_open = !s.pop_open
			if doui.popover(ui, &s.pop_open, {label = "Dimensions", width = doui.fixed(260)}) {
				doui.text(ui, "Dimensions", {weight = .Bold})
				doui.muted(ui, "Set the dimensions for the layer.")
				doui.field(ui, &s.name, {label = "Width", placeholder = "100%", width = doui.grow()})
				if doui.button(ui, "Apply", {variant = .Primary}).clicked do s.pop_open = false
			}
			if doui.button(ui, "Edit profile", {variant = .Primary}).clicked do s.dlg_open = true
			doui.tooltip(ui, "Opens a modal dialog")
			if doui.button(ui, "Delete account", {variant = .Danger}).clicked do s.confirm = true
		}
		doui.muted(ui, "Hover the buttons for tooltips. Escape closes, focus returns to the trigger.")
	}
	if doui.dialog(ui, &s.dlg_open, {title = "Edit profile", description = "Make changes to your profile here."}) {
		doui.label(ui, "Name")
		doui.field(ui, &s.name, {label = "Name", width = doui.grow()})
		doui.label(ui, "Email")
		doui.field(ui, &s.email, {label = "Email", width = doui.grow()})
		if doui.row(ui, {gap = 8, width = doui.grow(), justify = .End}) {
			if doui.button(ui, "Cancel").clicked do s.dlg_open = false
			if doui.button(ui, "Save changes", {variant = .Primary}).clicked {
				s.dlg_open = false
				s.status = "Profile saved"
			}
		}
	}
	if doui.dialog(ui, &s.confirm, {title = "Are you absolutely sure?", description = "This action cannot be undone.", alert = true, no_close = true, width = 400}) {
		if doui.row(ui, {gap = 8, width = doui.grow(), justify = .End}) {
			if doui.button(ui, "Cancel").clicked do s.confirm = false
			if doui.button(ui, "Delete", {variant = .Danger}).clicked {
				s.confirm = false
				s.status = "Account deleted"
			}
		}
	}
	if len(s.status) > 0 do doui.text(ui, s.status)
}

page_menus :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Menus", "Menubar, dropdown with submenu, and a context menu.")
	if doui.menubar(ui) {
		if doui.menubar_menu(ui, "File") {
			if doui.menu_item(ui, "New file", {shortcut = "⌘N"}) do s.last = "New file"
			if doui.menu_item(ui, "Open…", {shortcut = "⌘O"}) do s.last = "Open"
			doui.menu_separator(ui)
			if doui.submenu(ui, "Export") {
				if doui.menu_item(ui, "PNG") do s.last = "Export PNG"
				if doui.menu_item(ui, "PDF") do s.last = "Export PDF"
			}
		}
		if doui.menubar_menu(ui, "Edit") {
			if doui.menu_item(ui, "Undo", {shortcut = "⌘Z"}) do s.last = "Undo"
			if doui.menu_item(ui, "Redo", {shortcut = "⇧⌘Z"}) do s.last = "Redo"
		}
		if doui.menubar_menu(ui, "View") {
			if doui.menu_check(ui, "Show grid", &s.grid) do s.last = "Toggle grid"
		}
	}
	if doui.row(ui, {gap = 8, align = .Center}) {
		r := doui.menu_button(ui, "Actions")
		if doui.menu(ui, r) {
			doui.menu_label(ui, "My account")
			if doui.menu_item(ui, "Profile", {icon = .Dot}) do s.last = "Profile"
			if doui.menu_item(ui, "Settings", {shortcut = "⌘,"}) do s.last = "Settings"
			if doui.menu_item(ui, "Billing", {disabled = true}) do s.last = "Billing"
			doui.menu_separator(ui)
			if doui.submenu(ui, "Invite users") {
				if doui.menu_item(ui, "Email") do s.last = "Invite by email"
				if doui.menu_item(ui, "Message") do s.last = "Invite by message"
				if doui.submenu(ui, "More") {
					if doui.menu_item(ui, "Link") do s.last = "Invite by link"
				}
			}
			doui.menu_separator(ui)
			if doui.menu_item(ui, "Log out", {danger = true, shortcut = "⇧⌘Q"}) do s.last = "Log out"
		}
		doui.text(ui, len(s.last) > 0 ? fmt.tprintf("Last action: %s", s.last) : "No action yet", {color = ui.theme.muted_fg})
	}
	if doui.box(ui, {width = doui.fixed(420), height = doui.fixed(160), border = ui.theme.input, border_width = 1, radius = 8, align = .Center, justify = .Center, role = .Group, label = "Right click area", text = {color = ui.theme.muted_fg}}) {
		doui.text(ui, "Right click here")
	}
	if doui.context_menu(ui) {
		if doui.menu_item(ui, "Back", {shortcut = "⌘["}) do s.last = "Back"
		if doui.menu_item(ui, "Reload", {shortcut = "⌘R"}) do s.last = "Reload"
		doui.menu_separator(ui)
		if doui.menu_check(ui, "Show grid", &s.grid) do s.last = "Toggle grid"
	}
}

page_lists :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Lists and tabs", "Listbox with typeahead, tabs, disclosure.")
	if doui.row(ui, {gap = 16, width = doui.grow()}) {
		if doui.card(ui, {width = doui.fixed(260)}) {
			doui.label(ui, "Fruit")
			if doui.listbox(ui, &s.list, {label = "Fruits", height = doui.fixed(220)}) {
				for f in FRUITS do doui.option(ui, f)
			}
			doui.muted(ui, fmt.tprintf("Selected: %s", FRUITS[s.list]))
		}
		if doui.card(ui, {width = doui.grow()}) {
			if doui.tabs(ui, &s.tab, {"Account", "Password", "Team"}, {label = "Settings"}) {
				switch s.tab {
				case 0:
					doui.text(ui, "Make changes to your account here.")
					doui.field(ui, &s.name, {label = "Account name", width = doui.grow()})
				case 1:
					doui.text(ui, "Change your password here.")
					doui.field(ui, &s.email, {label = "Password", width = doui.grow()})
				case 2:
					doui.text(ui, "Invite your team.")
				}
			}
			if doui.disclosure(ui, "Advanced settings", &s.adv) {
				doui.checkbox(ui, "Enable experimental features", &s.grid)
				doui.muted(ui, "These may change without notice.")
			}
		}
	}
}

LOREM :: "Immediate mode UIs rebuild the tree every frame from your data. doui keeps the state that belongs to the UI, like focus, carets, scroll offsets and open menus, so the app keeps only its own data. Select this text with the mouse, double click a word, or triple click a paragraph, then copy it."

page_text :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Text", "Wrapping, selection, mixed scripts.")
	if doui.card(ui, {width = doui.fixed(560)}) {
		doui.text(ui, LOREM, {selectable = true})
		doui.divider(ui)
		doui.text(ui, "Unicode: café, naïve, 日本語のテキスト, Ελληνικά, symbols ✓ → ★.", {selectable = true})
		doui.text(ui, "Monospace: let x = compute(42) // fixed width", {mono = true, selectable = true})
		doui.field(ui, &s.note, {label = "Notes", placeholder = "Right-click for Cut, Copy and Paste", width = doui.grow()})
		doui.field(ui, &s.scratch, {label = "Scratch", placeholder = "No context menu", no_context_menu = true, width = doui.grow()})
		doui.text(ui, "A long line that gets cut off with an ellipsis because it does not fit", {ellipsis = true, width = doui.fixed(300)})
	}
}

page_layout :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Layout", "Flex rows and columns, grid with auto-fill columns, scrolling.")
	if doui.grid(ui, {width = doui.grow(), gap = 12, row_gap = 12, fill_min = 180}) {
		for k in 0 ..< 7 {
			doui.scope(ui, k)
			if doui.card(ui, {span = k == 0 ? 2 : 1, gap = 6, padding = doui.all(14)}) {
				doui.text(ui, fmt.tprintf("Card %d", k + 1), {weight = .Bold})
				doui.muted(ui, k == 0 ? "This card spans two columns." : "Auto-fill grid cell.")
			}
		}
	}
	if doui.scroll(ui, {width = doui.fixed(360), height = doui.fixed(200), border = ui.theme.border, border_width = 1, radius = 8, padding = doui.all(8), gap = 4, role = .Scroll_Area, label = "Log"}) {
		for k in 0 ..< 40 {
			doui.scope(ui, k)
			doui.text(ui, fmt.tprintf("Log line %d: something happened", k + 1), {mono = true, size = 12})
		}
	}
}

page_todo :: proc(ui: ^doui.Context, s: ^State) {
	section(ui, "Todo", "Add, check, filter, drag to reorder.")
	if doui.card(ui, {width = doui.fixed(480)}) {
		if doui.row(ui, {gap = 8, width = doui.grow()}) {
			r := doui.field(ui, &s.new_todo, {label = "New todo", placeholder = "What needs doing?", width = doui.grow()})
			add := doui.button(ui, "Add", {variant = .Primary}).clicked
			if (r.submitted || add) && strings.builder_len(s.new_todo) > 0 {
				append(&s.todos, Todo{text = strings.clone(strings.to_string(s.new_todo))})
				strings.builder_reset(&s.new_todo)
			}
		}
		doui.radio_group(ui, &s.filter, {"All", "Active", "Done"}, {horizontal = true, label = "Filter"})
		if doui.column(ui, {gap = 4, width = doui.grow()}) {
			for &td, k in s.todos {
				if s.filter == 1 && td.done do continue
				if s.filter == 2 && !td.done do continue
				doui.scope(ui, td.text)
				over := doui.drag_over(ui, doui.id(ui, "item"), Todo_Drag)
				if doui.row(ui, {key = 1, gap = 8, align = .Center, width = doui.grow(), padding = {6, 4, 6, 4}, radius = 6, fill = over ? ui.theme.hover : {}, border = over ? ui.theme.ring : {}, border_width = over ? 1 : 0, role = .Group, label = td.text}) {
					doui.icon(ui, .Grip, 14, ui.theme.muted_fg)
					doui.checkbox(ui, td.text, &td.done)
					doui.spacer(ui)
					if doui.icon_button(ui, .Close, fmt.tprintf("Remove %s", td.text), {size = .Icon}).clicked {
						delete(td.text)
						ordered_remove(&s.todos, k)
						break
					}
				}
				doui.drag_source(ui, Todo_Drag{k})
				if v, ok := doui.drop_target(ui, Todo_Drag); ok && v.from != k {
					moved := s.todos[v.from]
					ordered_remove(&s.todos, v.from)
					inject_at(&s.todos, k, moved)
					break
				}
			}
		}
		left := 0
		for td in s.todos do if !td.done do left += 1
		doui.muted(ui, fmt.tprintf("%d of %d left", left, len(s.todos)))
	}
}

app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^State)(data)
	if doui.shortcut(ui, {doui.primary_mod(ui)}, .K) do s.page = (s.page + 1) % len(PAGES)
	if doui.row(ui, {width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {width = doui.fixed(220), height = doui.grow(), padding = doui.all(12), gap = 12, fill = ui.theme.muted}) {
			if doui.row(ui, {gap = 8, align = .Center, width = doui.grow(), padding = {4, 4, 0, 4}}) {
				doui.text(ui, "doui", {size = 18, weight = .Bold})
				doui.spacer(ui)
				if doui.icon_button(ui, s.dark ? .Sun : .Moon, "Toggle theme").clicked {
					s.dark = !s.dark
					doui.set_theme(ui, s.dark ? doui.theme_dark() : doui.theme_light())
				}
			}
			if doui.listbox(ui, &s.page, {label = "Pages", height = doui.grow()}) {
				for p in PAGES do doui.option(ui, p)
			}
			doui.muted(ui, ui.host.platform == .Mac ? "⌘K next page" : "Ctrl+K next page")
		}
		if doui.scroll(ui, {width = doui.grow(), height = doui.grow(), padding = doui.all(28), gap = 16, role = .Scroll_Area, label = "Content"}) {
			switch s.page {
			case 0:
				page_buttons(ui, s)
			case 1:
				page_forms(ui, s)
			case 2:
				page_overlays(ui, s)
			case 3:
				page_menus(ui, s)
			case 4:
				page_lists(ui, s)
			case 5:
				page_text(ui, s)
			case 6:
				page_layout(ui, s)
			case 7:
				page_todo(ui, s)
			}
		}
	}
}

main :: proc() {
	s: State
	s.fruit = -1
	s.city = -1
	s.volume = 40
	for t in ([?]string{"Write the spec", "Build the core", "Test with VoiceOver", "Ship it"}) {
		append(&s.todos, Todo{text = strings.clone(t)})
	}
	s.todos[1].done = true
	cfg := host.Config {
		title       = "doui gallery",
		size        = {1100, 760},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}
	code := host.run(cfg, app, &s)
	if code != 0 do os.exit(code)
}
