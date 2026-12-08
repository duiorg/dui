package fo001

import "core:fmt"
import "core:strings"
import "libs:dui"

Page :: enum u8 {
	Tab,
	Visual,
	Claim,
	Tree,
	Overlay,
	Groups,
	Toolbar,
	Lone,
	Focus,
	Autofocus,
	Scroll,
	Edge,
	Nested,
	Zero,
	Sticky,
	Clicks,
}

Text :: enum u8 {
	Alpha,
	Omega,
	Start,
	Cell,
	Next,
	Before,
	Inserted,
	Middle,
	After,
	Reason,
	Other,
	Late,
	First,
	Second,
	Name,
	New,
	Watched,
	Above,
	Nested,
	Notes,
	Sticky,
	Zero_Before,
	Zero_After,
	Group_Before,
	Group_After,
}

State :: struct {
	page:           Page,
	text:           [Text]strings.Builder,
	plan:           int,
	scroll_plan:    int,
	mode:           int,
	solo:           int,
	tab:            int,
	options_open:   bool,
	nested_open:    bool,
	dialog_open:    bool,
	inserted:       bool,
	removed:        bool,
	show_new:       bool,
	always_focus:   bool,
	claims:         int,
	watched_events: int,
	watched_prev:   bool,
	opt_id:         dui.Id,
	plain_id:       dui.Id,
	locked_id:      dui.Id,
	delta_id:       dui.Id,
	gamma_id:       dui.Id,
	watched_id:     dui.Id,
	name_id:        dui.Id,
	target_id:      dui.Id,
	far_id:         dui.Id,
	italic:         bool,
	underline:      bool,
	no_underline:   bool,
	zoom:           f32,
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}

track_focus :: proc(prev: ^bool, count: ^int, focused: bool) {
	if focused && !prev^ {
		count^ += 1
	}

	prev^ = focused
}

picker :: proc(ui: ^dui.UI, state: ^State) {
	labels := [Page]string {
		.Tab       = "Show tab order",
		.Visual    = "Show visual order",
		.Claim     = "Show claim",
		.Tree      = "Show tree",
		.Overlay   = "Show overlays",
		.Groups    = "Show groups",
		.Toolbar   = "Show toolbar",
		.Lone      = "Show lone group",
		.Focus     = "Show focus",
		.Autofocus = "Show autofocus",
		.Scroll    = "Show scroll",
		.Edge      = "Show edge",
		.Nested    = "Show nested",
		.Zero      = "Show zero size",
		.Sticky    = "Show sticky",
		.Clicks    = "Show clicks",
	}

	if dui.row(ui, {gap = 6, wrap = true, row_gap = 6}) {
		for page in Page {
			if dui.button(ui, labels[page], {focusable = false}).clicked {
				state.page = page
			}
		}
	}
}

tab_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Tab order")
	if dui.row(ui, {gap = 8, wrap = true, row_gap = 8, align = .Center}) {
		dui.field(
			ui,
			&state.text[.Alpha],
			{label = "Alpha", placeholder = "Alpha", width = dui.fixed(140)},
		)
		dui.button(ui, "Beta")
		state.delta_id = dui.button(ui, "Delta", {focusable = false}).id
		if dui.button(ui, "Focus delta").clicked {
			dui.focus(ui, state.delta_id)
		}
		dui.text(ui, "Static label")
		if dui.button(ui, "Focus gamma").clicked {
			dui.focus(ui, state.gamma_id)
		}
		if dui.button(ui, "Blur", {focusable = false}).clicked {
			dui.blur(ui)
		}
	}
	if dui.row(ui, {gap = 8, wrap = true, row_gap = 8, align = .Center}) {
		state.gamma_id = dui.button(ui, "Gamma", {disabled = true}).id
		dui.text(ui, "Copy me", {selectable = true})
		dui.field(
			ui,
			&state.text[.Omega],
			{label = "Omega", placeholder = "Omega", width = dui.fixed(140)},
		)
	}
	box := dui.Box {
		width        = dui.grow(),
		height       = dui.fixed(90),
		padding      = dui.all(6),
		gap          = 4,
		role         = .Scroll_Area,
		label        = "Long list",
		border       = BORDER,
		border_width = 1,
	}

	if dui.scroll(ui, box, keys = .Page) {
		for i in 0 ..< 20 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Row %d", i + 1))
		}
		dui.button(ui, "Far button")
	}
}

zero_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Zero size")
	dui.field(
		ui,
		&state.text[.Zero_Before],
		{label = "Before zero", placeholder = "Before zero", width = dui.fixed(160)},
	)
	if dui.column(
		ui,
		{focusable = true, label = "Zero box", width = dui.fixed(0), height = dui.fixed(0)},
	) {
	}
	dui.field(
		ui,
		&state.text[.Zero_After],
		{label = "After zero", placeholder = "After zero", width = dui.fixed(160)},
	)
}

visual_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Visual order")
	dui.field(
		ui,
		&state.text[.Start],
		{label = "Start", placeholder = "Start", width = dui.fixed(140)},
	)
	if dui.row(ui, {height = dui.fixed(60), width = dui.grow()}) {
		if dui.column(ui, {position = .Absolute, offset = {600, 0}}) {
			dui.button(ui, "First")
		}
		if dui.column(ui, {position = .Absolute, offset = {300, 0}}) {
			dui.button(ui, "Second")
		}
		if dui.column(ui, {position = .Absolute, offset = {0, 0}}) {
			dui.button(ui, "Third")
		}
	}
}

claim_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Claimed Tab")
	if dui.row(ui, {gap = 8, align = .Center}) {
		result := dui.field(
			ui,
			&state.text[.Cell],
			{label = "Cell", placeholder = "Cell", width = dui.fixed(160)},
		)
		if result.focused && dui.key_pressed(ui, .Tab) {
			state.claims += 1
		}
		dui.field(
			ui,
			&state.text[.Next],
			{label = "Next", placeholder = "Next", width = dui.fixed(160)},
		)
	}
	dui.text(ui, fmt.tprintf("Tab claimed: %d", state.claims))
}

tree_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Tree changes")
	if dui.row(ui, {gap = 8, align = .Center}) {
		if dui.button(ui, "Insert", {focusable = false}).clicked {
			state.inserted = true
		}
		if dui.button(ui, "Remove middle", {focusable = false}).clicked {
			state.removed = true
		}
	}
	dui.field(
		ui,
		&state.text[.Before],
		{label = "Before", placeholder = "Before", width = dui.fixed(160)},
	)
	if state.inserted {
		dui.field(
			ui,
			&state.text[.Inserted],
			{label = "Inserted", placeholder = "Inserted", width = dui.fixed(160)},
		)
	}
	if !state.removed {
		dui.field(
			ui,
			&state.text[.Middle],
			{label = "Middle", placeholder = "Middle", width = dui.fixed(160)},
		)
	}
	dui.field(
		ui,
		&state.text[.After],
		{label = "After", placeholder = "After", width = dui.fixed(160)},
	)
}

overlay_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Overlays")
	if dui.row(ui, {gap = 8, align = .Center}) {
		dui.field(
			ui,
			&state.text[.Before],
			{label = "Before", placeholder = "Before", width = dui.fixed(140)},
		)
		if dui.button(ui, "Options").clicked {
			state.options_open = !state.options_open
		}
		if dui.popover(ui, &state.options_open, {label = "Options menu", width = dui.fixed(200)}) {
			if dui.button(ui, "Inside").clicked {
				state.nested_open = !state.nested_open
			}
			if dui.popover(
				ui,
				&state.nested_open,
				{label = "Nested menu", width = dui.fixed(200)},
			) {
				dui.button(ui, "Deep")
			}
		}
		dui.field(
			ui,
			&state.text[.After],
			{label = "After", placeholder = "After", width = dui.fixed(140)},
		)
		if dui.button(ui, "Open dialog").clicked {
			state.dialog_open = true
		}
	}
	if dui.dialog(ui, &state.dialog_open, {title = "Confirm", no_close = true}) {
		dui.field(
			ui,
			&state.text[.Reason],
			{label = "Reason", placeholder = "Reason", width = dui.grow()},
		)
		if dui.row(ui, {gap = 8, justify = .End}) {
			dui.button(ui, "Cancel")
			dui.button(ui, "OK")
		}
	}
}

groups_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Groups")
	dui.field(
		ui,
		&state.text[.Group_Before],
		{label = "Before group", placeholder = "Before group", width = dui.fixed(160)},
	)
	dui.radio_group(ui, &state.plan, {"Free", "Pro", "Team"}, {horizontal = true, label = "Plan"})
	if dui.tabs(ui, &state.tab, {"Account", "Password", "Team"}, {label = "Settings"}) {
		dui.text(ui, "Panel body")
	}
	dui.radio_group(ui, &state.mode, {"Off", "On", "Auto"}, {label = "Mode"})
	dui.field(
		ui,
		&state.text[.Group_After],
		{label = "After group", placeholder = "After group", width = dui.fixed(160)},
	)
}

toolbar_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Toolbar")
	dui.field(
		ui,
		&state.text[.Group_Before],
		{label = "Before group", placeholder = "Before group", width = dui.fixed(160)},
	)
	// Room to spare, so no font pushes a button into the overflow menu.
	if dui.toolbar(ui, {label = "Formatting", width = dui.fixed(640)}) {
		dui.toolbar_button(ui, "Bold", {disabled = true})
		dui.toolbar_toggle(ui, "Italic", &state.italic)
		if dui.toolbar(ui, {label = "View"}) {
			dui.slider(
				ui,
				&state.zoom,
				{min = 0, max = 100, step = 1, label = "Zoom", width = dui.fixed(120)},
			)
		}
		if !state.no_underline {
			dui.toolbar_toggle(ui, "Underline", &state.underline)
		}
	}
	dui.field(
		ui,
		&state.text[.Group_After],
		{label = "After group", placeholder = "After group", width = dui.fixed(160)},
	)
	if dui.button(ui, "Remove underline", {focusable = false}).clicked {
		state.no_underline = true
	}
}

lone_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "One group")
	dui.radio_group(ui, &state.solo, {"Yes", "No"}, {horizontal = true, label = "Solo"})
}

focus_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Programmatic focus")
	new_id := dui.id(ui, "New field")
	if dui.row(ui, {gap = 8, wrap = true, row_gap = 8, align = .Center}) {
		if dui.button(ui, "Focus opt out").clicked {
			dui.focus(ui, state.opt_id)
		}
		state.opt_id = dui.button(ui, "Opt out", {focusable = false}).id
		if dui.button(ui, "Focus plain").clicked {
			dui.focus(ui, state.plain_id)
		}
		state.plain_id = dui.button(ui, "Plain").id
		if dui.button(ui, "Focus locked").clicked {
			dui.focus(ui, state.locked_id)
		}
		state.locked_id = dui.button(ui, "Locked", {disabled = true}).id
		if dui.button(ui, "Focus watched").clicked {
			dui.focus(ui, state.watched_id)
		}
		if dui.button(ui, "Focus name").clicked {
			dui.focus(ui, state.name_id)
		}
		if dui.button(ui, "Show and focus new").clicked {
			state.show_new = true
			dui.focus(ui, new_id)
		}
	}
	if dui.row(ui, {gap = 8, align = .Center}) {
		name_field := dui.field(
			ui,
			&state.text[.Name],
			{label = "Name", placeholder = "Name", width = dui.fixed(160)},
		)
		state.name_id = name_field.id
		if state.show_new {
			dui.field(
				ui,
				&state.text[.New],
				{
					id = new_id,
					label = "New field",
					placeholder = "New field",
					width = dui.fixed(160),
				},
			)
		}
	}
	watched := dui.field(
		ui,
		&state.text[.Watched],
		{label = "Watched", placeholder = "Watched", width = dui.fixed(160)},
	)
	state.watched_id = watched.id
	track_focus(&state.watched_prev, &state.watched_events, watched.focused)
	dui.text(ui, fmt.tprintf("Watched events: %d", state.watched_events))
}

autofocus_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Autofocus")
	dui.field(
		ui,
		&state.text[.First],
		{label = "First", placeholder = "First", width = dui.fixed(160), autofocus = true},
	)
	dui.field(
		ui,
		&state.text[.Second],
		{label = "Second", placeholder = "Second", width = dui.fixed(160), autofocus = true},
	)
	dui.field(
		ui,
		&state.text[.Other],
		{label = "Other", placeholder = "Other", width = dui.fixed(160)},
	)
	dui.button(ui, "Rebuild", {focusable = false})
	other_text := strings.to_string(state.text[.Other])
	if strings.contains(other_text, "late") {
		dui.field(
			ui,
			&state.text[.Late],
			{label = "Late", placeholder = "Late", width = dui.fixed(160), autofocus = true},
		)
	}
}

scroll_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Scrolling")
	dui.field(
		ui,
		&state.text[.Above],
		{label = "Above", placeholder = "Above", width = dui.fixed(160)},
	)
	if dui.row(ui, {gap = 8, align = .Center}) {
		if dui.button(ui, "Keep focus").clicked {
			state.always_focus = true
		}
		if dui.button(ui, "Focus far").clicked {
			dui.focus(ui, state.far_id)
		}
	}
	if state.always_focus {
		dui.focus(ui, state.target_id)
	}
	box := dui.Box {
		width        = dui.grow(),
		height       = dui.fixed(150),
		padding      = dui.all(8),
		gap          = 6,
		role         = .Scroll_Area,
		label        = "Items",
		border       = BORDER,
		border_width = 1,
	}

	if dui.scroll(ui, box, keys = .Page) {
		state.target_id = dui.button(ui, "Target").id
		if dui.tabs(
			ui,
			&state.scroll_plan,
			{"Free", "Pro", "Team"},
			{label = "Scroll group", width = dui.fit()},
		) {}
		for i in 0 ..< 20 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Row %d", i + 1))
		}
		state.far_id = dui.button(ui, "Far button").id
	}
}

edge_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Edge")
	box := dui.Box {
		width        = dui.fixed(240),
		height       = dui.fixed(100),
		padding      = dui.all(8),
		gap          = 6,
		role         = .Scroll_Area,
		label        = "Edge list",
		border       = BORDER,
		border_width = 1,
	}

	if dui.scroll(ui, box, keys = .Click) {
		for i in 1 ..= 6 {
			dui.scope(ui, i)
			dui.button(ui, fmt.tprintf("Edge %d", i))
		}
	}
	dui.text_area(
		ui,
		&state.text[.Notes],
		{label = "Notes", placeholder = "Notes", width = dui.fixed(240), rows = 2, max_rows = 3},
	)
}

nested_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Nested scrollers")
	dui.field(
		ui,
		&state.text[.Nested],
		{label = "Before nested", placeholder = "Before nested", width = dui.fixed(160)},
	)
	outer := dui.Box {
		width        = dui.fixed(300),
		height       = dui.fixed(150),
		padding      = dui.all(8),
		gap          = 6,
		role         = .Scroll_Area,
		label        = "Outer",
		border       = BORDER,
		border_width = 1,
	}

	if dui.scroll(ui, outer, keys = .Page) {
		for i in 1 ..= 6 {
			dui.scope(ui, i)
			dui.text(ui, fmt.tprintf("Outer %d", i))
		}
		inner := dui.Box {
			width        = dui.grow(),
			height       = dui.fixed(60),
			padding      = dui.all(4),
			gap          = 4,
			role         = .Scroll_Area,
			label        = "Inner",
			border       = BORDER,
			border_width = 1,
		}

		if dui.scroll(ui, inner, keys = .Page) {
			for i in 1 ..= 3 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Inner %d", i))
			}
			dui.button(ui, "Deep button")
		}
	}
}

sticky_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Sticky footer")
	dui.field(
		ui,
		&state.text[.Sticky],
		{label = "Sticky lead", placeholder = "Sticky lead", width = dui.fixed(160)},
	)
	if dui.column(ui, {width = dui.fixed(300), height = dui.fixed(200)}) {
		box := dui.Box {
			width        = dui.grow(),
			height       = dui.fixed(200),
			padding      = dui.all(8),
			gap          = 6,
			role         = .Scroll_Area,
			label        = "Sticky list",
			border       = BORDER,
			border_width = 1,
		}

		if dui.scroll(ui, box, keys = .Page) {
			for i in 1 ..= 12 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Line %d", i))
			}
			dui.button(ui, "Sticky target")
			for i in 13 ..= 16 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Line %d", i))
			}
		}
		if dui.column(
			ui,
			{
				position = .Absolute,
				offset = {0, 160},
				width = dui.grow(),
				height = dui.fixed(40),
				fill = BORDER,
				padding = dui.all(10),
			},
		) {
			dui.text(ui, "Sticky footer")
		}
	}
}

clicks_page :: proc(ui: ^dui.UI, state: ^State) {
	dui.heading(ui, "Clicks")
	if dui.column(
		ui,
		{
			focusable = true,
			role = .Group,
			label = "Card",
			padding = dui.all(12),
			gap = 4,
			border = BORDER,
			border_width = 1,
			radius = 8,
			width = dui.fixed(260),
		},
	) {
		dui.text(ui, "Card title")
		dui.text(ui, "Card body")
	}
	watched := dui.field(
		ui,
		&state.text[.Watched],
		{label = "Watched", placeholder = "Watched", width = dui.fixed(160)},
	)
	track_focus(&state.watched_prev, &state.watched_events, watched.focused)
	dui.text(ui, fmt.tprintf("Watched events: %d", state.watched_events))
	if dui.row(ui, {gap = 8, align = .Center}) {
		dui.field(
			ui,
			&state.text[.Notes],
			{label = "Notes", placeholder = "Notes", width = dui.fixed(240)},
		)
		dui.button(ui, "Bold", {focusable = false})
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(16), gap = 10, width = dui.grow(), height = dui.grow()}) {
		picker(ui, state)
		switch state.page {
		case .Tab:
			tab_page(ui, state)
		case .Visual:
			visual_page(ui, state)
		case .Claim:
			claim_page(ui, state)
		case .Tree:
			tree_page(ui, state)
		case .Overlay:
			overlay_page(ui, state)
		case .Groups:
			groups_page(ui, state)
		case .Toolbar:
			toolbar_page(ui, state)
		case .Lone:
			lone_page(ui, state)
		case .Focus:
			focus_page(ui, state)
		case .Autofocus:
			autofocus_page(ui, state)
		case .Scroll:
			scroll_page(ui, state)
		case .Edge:
			edge_page(ui, state)
		case .Nested:
			nested_page(ui, state)
		case .Sticky:
			sticky_page(ui, state)
		case .Zero:
			zero_page(ui, state)
		case .Clicks:
			clicks_page(ui, state)
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "FO-001", size = {1000, 820}}, app, &state)
}
