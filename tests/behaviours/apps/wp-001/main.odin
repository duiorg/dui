package wp_001

import "core:fmt"
import "libs:dui"

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
ALIGNS := [3]string{"left", "center", "right"}
ALIGN_LABELS := [3]string{"Left", "Center", "Right"}
SIZES := [3]string{"Small", "Medium", "Large"}

State :: struct {
	hold_clicks:     int,
	long_presses:    int,
	vanish_clicks:   int,
	vanish_disabled: bool,
	vanish_hidden:   bool,
	unavailable:     int,
	save_clicks:     int,
	search_clicks:   int,
	bold:            bool,
	italic:          bool,
	underline:       bool,
	align:           int,
	inside_clicks:   int,
	inner_clicks:    int,
	row_clicks:      int,
	docs_opens:      int,
	notify:          bool,
	notify_changes:  int,
	archived:        bool,
	sync:            bool,
	stage:           int,
	channel:         int,
	size:            int,
	size_changes:    int,
	tier:            int,
	deploys:         int,
	deploy_locked:   bool,
	deploy_off:      bool,
	deploy_target:   string,
	locked_tier:     int,
	locked_switch:   bool,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {gap = 10, padding = dui.all(16), width = dui.grow()}) {
		dui.heading(ui, "Fixtures", 18)

		if dui.row(ui, {gap = 8, align = .Center, wrap = true, row_gap = 8, width = dui.grow()}) {
			hold := dui.button(ui, "Hold", {long_press = true})
			if hold.clicked {
				state.hold_clicks += 1
			}
			if hold.long_pressed {
				state.long_presses += 1
			}
			if !state.vanish_hidden {
				if dui.button(ui, "Vanish", {disabled = state.vanish_disabled}).clicked {
					state.vanish_clicks += 1
				}
			}
			if dui.button(ui, "Toggle disabled").clicked {
				state.vanish_disabled = !state.vanish_disabled
			}
			if dui.button(ui, "Toggle hidden").clicked {
				state.vanish_hidden = !state.vanish_hidden
			}
			if dui.button(ui, "Unavailable", {disabled = true, focusable = true}).clicked {
				state.unavailable += 1
			}
			dui.tooltip(ui, "Needs a login")
			if dui.button(ui, "Save", {busy = state.save_clicks > 0}).clicked {
				state.save_clicks += 1
			}
			if dui.icon_button(ui, .Search, "Search").clicked {
				state.search_clicks += 1
			}
			dui.tooltip(ui, "Search")
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			action, more := dui.split_button(
				ui,
				"Deploy",
				{action_disabled = state.deploy_locked, disabled = state.deploy_off},
			)
			if action.clicked {
				state.deploys += 1
			}
			if dui.menu(ui, more) {
				for target in ([?]string{"Preview", "Staging", "Production"}) {
					if dui.menu_item(ui, target, {key = u64(len(target))}) {
						state.deploy_target = target
					}
				}
			}
			if dui.button(ui, "Lock deploy action", {variant = .Outline, selected = state.deploy_locked}).clicked {
				state.deploy_locked = !state.deploy_locked
			}
			if dui.button(ui, "Disable deploy", {variant = .Outline, selected = state.deploy_off}).clicked {
				state.deploy_off = !state.deploy_off
			}
			dui.text(ui, fmt.tprintf("Deployed %d times", state.deploys))
			if state.deploy_target != "" {
				dui.text(ui, fmt.tprintf("Target %s", state.deploy_target))
			}
		}

		if dui.row(ui, {gap = 16, align = .Center}) {
			dui.text(ui, fmt.tprintf("Vanish clicks %d", state.vanish_clicks))
			dui.text(ui, fmt.tprintf("Hold clicks %d", state.hold_clicks))
			if state.long_presses > 0 {
				dui.text(ui, "Long press fired")
			}
			dui.text(ui, fmt.tprintf("Unavailable clicks %d", state.unavailable))
			dui.text(ui, fmt.tprintf("Save clicks %d", state.save_clicks))
			dui.text(ui, fmt.tprintf("Search clicks %d", state.search_clicks))
		}

		if dui.box(
			ui,
			dui.Box {
				dir = .Row,
				gap = 4,
				padding = dui.all(4),
				role = .Toolbar,
				label = "Formatting",
				border = BORDER,
				border_width = 1,
				radius = 8,
			},
		) {
			toolbar_id := dui.current_id(ui)
			dui.roving_begin(ui, toolbar_id, every = true)
			if dui.icon_button(ui, .Plus, "Bold", {variant = .Ghost, pressed = state.bold}).clicked {
				state.bold = !state.bold
			}
			if dui.icon_button(ui, .Plus, "Italic", {variant = .Ghost, pressed = state.italic}).clicked {
				state.italic = !state.italic
			}
			if dui.icon_button(ui, .Plus, "Underline", {variant = .Ghost, pressed = state.underline, disabled = true}).clicked {
				state.underline = !state.underline
			}
			for name, i in ALIGN_LABELS {
				dui.scope(ui, i)
				if dui.icon_button(ui, .Plus, name, {variant = .Ghost, selected = state.align == i}).clicked {
					state.align = i
				}
			}
			dui.roving_end(ui, toolbar_id, {horizontal = true, home_end = true})
		}
		dui.text(
			ui,
			fmt.tprintf(
				"Bold %v, italic %v, underline %v, align %s",
				state.bold,
				state.italic,
				state.underline,
				ALIGNS[state.align],
			),
		)

		if dui.row(ui, {gap = 12, align = .Center}) {
			if dui.link(ui, "Docs", url = "https://example.com/docs").clicked {
				state.docs_opens += 1
			}
			dui.link(ui, "Archive", disabled = true)
			dui.text(ui, fmt.tprintf("Docs opened %d times", state.docs_opens))
		}

		if dui.box(
			ui,
			dui.Box {
				dir = .Row,
				gap = 8,
				align = .Center,
				padding = dui.all(6),
				radius = 6,
				border = BORDER,
				border_width = 1,
				clickable = true,
				focusable = true,
				role = .Button,
				label = "Row A",
				cursor = .Pointer,
			},
		) {
			if dui.button(ui, "Inner").clicked {
				state.inner_clicks += 1
			}
			dui.text(ui, "Row content")
		}
		if dui.interact(ui, ui.last_id).clicked {
			state.row_clicks += 1
		}
		dui.text(
			ui,
			fmt.tprintf("Inner clicks %d, row clicks %d", state.inner_clicks, state.row_clicks),
		)

		if dui.scroll(
			ui,
			dui.Box {
				width = dui.fixed(260),
				height = dui.fixed(120),
				padding = dui.all(8),
				gap = 4,
				role = .Scroll_Area,
				label = "Scroller",
				border = BORDER,
				border_width = 1,
			},
		) {
			if dui.button(ui, "Inside").clicked {
				state.inside_clicks += 1
			}
			for i in 0 ..< 20 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Line %d", i))
			}
		}
		dui.text(ui, fmt.tprintf("Inside clicks %d", state.inside_clicks))

		if dui.row(ui, {gap = 16, align = .Center}) {
			if dui.checkbox(ui, "Notify", &state.notify).changed {
				state.notify_changes += 1
			}
			if dui.button(ui, "Reset notify").clicked {
				state.notify = false
			}
			dui.text(ui, fmt.tprintf("Notify %v, changes %d", state.notify, state.notify_changes))
		}

		dui.checkbox(ui, "Archived", &state.archived, {read_only = true})
		dui.toggle_switch(ui, "Sync", &state.sync, {disabled = true})
		dui.toggle_switch(ui, "Locked", &state.locked_switch, {read_only = true})

		dui.radio_group(
			ui,
			&state.stage,
			{"Alpha", "Beta", "Gamma"},
			{horizontal = true, label = "Stage", disabled_items = {1}},
		)
		if dui.radio_group(ui, &state.size, {"Small", "Medium", "Large"}, {horizontal = true, label = "Size"}).changed {
			state.size_changes += 1
		}
		dui.text(ui, fmt.tprintf("Size %s, changes %d", SIZES[state.size], state.size_changes))
		dui.radio_group(
			ui,
			&state.tier,
			{"Gold", "Silver"},
			{horizontal = true, disabled = true, label = "Tier"},
		)
		dui.radio_group(
			ui,
			&state.locked_tier,
			{"Locked A", "Locked B"},
			{horizontal = true, read_only = true, label = "Locked tier"},
		)
		dui.radio_group(
			ui,
			&state.channel,
			{"Red", "Green", "Blue"},
			{horizontal = true, label = "Channel"},
		)
	}
}

main :: proc() {
	state := State {
		stage     = -1,
		channel   = -1,
		tier      = -1,
		size      = 1,
		underline = true,
		sync      = true,
	}
	dui.run({title = "WP-001 fixtures", size = {900, 1000}}, app, &state)
}
