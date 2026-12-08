// A real dui app, operated by a script that sends it the same input a person would.
package promo

import "core:math"
import "core:strings"
import "libs:dui"

APP_SIZE :: [2]f32{1280, 800}
APP_DENSITY :: 2

Spot :: enum {
	Rest,
	Name,
	Text_Start,
	Text_End,
	Task_Top,
	Task_Menu,
	Task_Low,
	Share,
	Menu,
}

Task :: struct {
	title, tag: string,
	done:       bool,
}

App :: struct {
	ui:      ^dui.UI,
	tex:     Tex,
	tasks:   [dynamic]Task,
	title:   strings.Builder,
	name:    strings.Builder,
	view:    int,
	notify:  bool,
	power:   f32,
	sharing: bool,
	spots:   [Spot]dui.Rect,
	cursor:  [2]f32,
	next:    int,
	menu_at: bool,
}

Act :: enum {
	None,
	Down,
	Up,
	Right_Down,
	Right_Up,
	Tab,
	Compose,
	Commit,
	Escape,
}

Step :: struct {
	at:   f64, // seconds into the app shot
	spot: Spot, // where the pointer is by then
	act:  Act,
	text: string,
}

SCRIPT := []Step {
	{at = 0.00, spot = .Rest},
	{at = 0.35, spot = .Rest, act = .Tab},
	{at = 0.45, spot = .Rest, act = .Tab},
	{at = 0.55, spot = .Rest, act = .Tab},
	{at = 0.65, spot = .Rest, act = .Tab},
	{at = 0.75, spot = .Rest, act = .Tab},
	{at = 0.85, spot = .Rest, act = .Tab},
	{at = 0.95, spot = .Rest, act = .Tab},
	{at = 1.05, spot = .Rest, act = .Tab},
	{at = 1.15, spot = .Rest, act = .Tab},
	{at = 1.25, spot = .Rest, act = .Tab},
	{at = 1.55, spot = .Name, act = .Down},
	{at = 1.60, spot = .Name, act = .Up},
	{at = 1.72, spot = .Name, act = .Compose, text = "に"},
	{at = 1.84, spot = .Name, act = .Compose, text = "にほ"},
	{at = 1.96, spot = .Name, act = .Compose, text = "にほん"},
	{at = 2.08, spot = .Name, act = .Compose, text = "にほんご"},
	{at = 2.28, spot = .Name, act = .Compose, text = "日本語"},
	{at = 2.44, spot = .Name, act = .Commit, text = "日本語"},
	{at = 2.80, spot = .Text_Start, act = .Down},
	{at = 3.35, spot = .Text_End},
	{at = 3.45, spot = .Text_End, act = .Up},
	{at = 3.75, spot = .Task_Low, act = .Down},
	{at = 4.45, spot = .Task_Top},
	{at = 4.55, spot = .Task_Top, act = .Up},
	{at = 4.95, spot = .Share, act = .Down},
	{at = 5.00, spot = .Share, act = .Up},
	{at = 5.75, spot = .Share, act = .Escape},
	{at = 6.05, spot = .Task_Menu, act = .Right_Down},
	{at = 6.10, spot = .Task_Menu, act = .Right_Up},
	{at = 6.40, spot = .Task_Menu},
	{at = 6.75, spot = .Menu},
}

app: App

app_init :: proc() {
	app.ui = studio_ui()
	app.tasks = make([dynamic]Task)
	append(
		&app.tasks,
		Task{"Draw the whole thing yourself", "core", true},
		Task{"Right-to-left text everywhere", "text", true},
		Task{"VoiceOver through AccessKit", "a11y", false},
		Task{"A million rows without a hitch", "perf", false},
		Task{"Ship it", "now", false},
	)
	strings.write_string(&app.title, "Launch day")
	app.notify = true
	app.power = 68
}

nav_item :: proc(ui: ^dui.UI, label: string, selected: bool, key: u64) {
	_ = dui.button(ui, label, {variant = .Ghost, selected = selected, key = key})
}

task_row :: proc(ui: ^dui.UI, task: ^Task, key: u64) {
	row := dui.Box {
		width        = dui.grow(),
		height       = dui.fixed(58),
		padding      = {14, 0, 14, 0},
		gap          = 12,
		align        = .Center,
		fill         = dui.rgb(0xffffff),
		border       = dui.rgb(0xe4e4e7),
		border_width = 1,
		radius       = 10,
		key          = key,
	}
	if dui.row(ui, row) {
		dui.text(ui, "⠿", {size = 18, color = dui.rgb(0xa1a1aa)})
		_ = dui.checkbox(ui, "", &task.done, {key = key})
		dui.text(ui, task.title, {size = 16, weight = .Medium, key = key})
		dui.spacer(ui)
		dui.badge(ui, task.tag)
	}
}

app_build :: proc(ui: ^dui.UI, data: rawptr) {
	root := dui.Box {
		width  = dui.grow(),
		height = dui.grow(),
		fill   = dui.rgb(0xffffff),
		radius = 18,
		clip   = true,
	}
	if dui.row(ui, root) {
		side := dui.Box {
			width   = dui.fixed(220),
			height  = dui.grow(),
			padding = dui.all(20),
			gap     = 6,
			fill    = dui.rgb(0xf6f6f7),
		}
		if dui.column(ui, side) {
			if dui.row(ui, {gap = 8, padding = {0, 4, 0, 18}}) {
				dui.text(ui, "●", {size = 18, color = dui.rgb(0xff5f57)})
				dui.text(ui, "●", {size = 18, color = dui.rgb(0xfebc2e)})
				dui.text(ui, "●", {size = 18, color = dui.rgb(0x28c840)})
			}
			nav_item(ui, "Inbox", false, 1)
			nav_item(ui, "Today", false, 2)
			nav_item(ui, "Launch", true, 3)
			nav_item(ui, "Archive", false, 4)
			dui.spacer(ui)
			dui.muted(ui, "⌘K to search")
		}

		if dui.column(
			ui,
			{width = dui.grow(), height = dui.grow(), padding = dui.all(32), gap = 24},
		) {
			if dui.row(ui, {width = dui.grow(), gap = 14, align = .Center}) {
				dui.text(ui, "Launch checklist", {size = 30, weight = .Bold})
				dui.spacer(ui)
				_ = dui.segmented(ui, &app.view, {"List", "Board", "Timeline"})
				share := dui.button(ui, "Share", {variant = .Primary, size = .Large})
				app.spots[.Share] = share.rect
				if share.clicked do app.sharing = true
			}

			if dui.row(ui, {width = dui.grow(), height = dui.grow(), gap = 24}) {
				order: dui.Reorder
				if dui.reorder(ui, &order, {width = dui.grow(), gap = 10, dir = .Column}) {
					for &task, task_idx in app.tasks {
						key := u64(len(task.title)) + 100
						if dui.reorder_item(ui, task_idx, {width = dui.grow(), key = key}) {
							task_row(ui, &task, key)
						}
						item := dui.rect_of(ui, ui.last_id)
						if task_idx == 0 do app.spots[.Task_Top] = item
						if task_idx == 2 do app.spots[.Task_Menu] = item
						if task_idx == 3 do app.spots[.Task_Low] = item
					}
				}
				dui.reorder_apply(&app.tasks, order)

				if dui.card(ui, {width = dui.fixed(440), height = dui.grow()}) {
					dui.label(ui, "Title")
					_ = dui.field(ui, &app.title, {label = "Title", width = dui.grow()})
					dui.label(ui, "Name it in any language")
					name := dui.field(
						ui,
						&app.name,
						{label = "Name", placeholder = "Type here", width = dui.grow()},
					)
					app.spots[.Name] = name.rect

					if dui.column(ui, {width = dui.grow(), gap = 4, select_text = true}) {
						story := dui.text(
							ui,
							"Select me. Copy me. This text behaves the way it does in a browser, in an app with no browser in it.",
							{size = 17, line_height = 26, width = dui.grow()},
						)
						app.spots[.Text_Start] = story.rect
						app.spots[.Text_End] = story.rect
						dui.text(
							ui,
							"שלום עולם · مرحبا بالعالم · 🚀",
							{size = 18},
						)
					}
					_ = dui.toggle_switch(ui, "Notify the team", &app.notify)
					_ = dui.slider(
						ui,
						&app.power,
						{min = 0, max = 100, step = 1, width = dui.grow(), label = "Power"},
					)
					dui.progress(ui, app.power / 100)
				}
			}
		}
	}

	if dui.dialog(
		ui,
		&app.sharing,
		{title = "Share the launch", description = "Anyone with the link can watch.", width = 460},
	) {
		_ = dui.field(ui, &app.title, {label = "Link name", width = dui.grow()})
		if dui.row(ui, {gap = 10, justify = .End, width = dui.grow()}) {
			_ = dui.button(ui, "Cancel")
			_ = dui.button(ui, "Copy link", {variant = .Primary})
		}
	}

	menu := dui.id(ui, "task menu")
	if app.menu_at {
		app.menu_at = false
		dui.open_menu_at(ui, menu, app.cursor)
	}
	if dui.menu(ui, {}, {id = menu, width = 240}) {
		dui.menu_item(ui, "Open", {shortcut = "↩"})
		dui.menu_item(ui, "Rename", {shortcut = "F2"})
		dui.menu_item(ui, "Duplicate", {shortcut = "⌘D"})
		dui.menu_separator(ui)
		dui.menu_item(ui, "Move to Today", {shortcut = "⌘T"})
		dui.menu_item(ui, "Delete", {shortcut = "⌘⌫"})
	}
}

spot_point :: proc(spot: Spot) -> [2]f32 {
	r := app.spots[spot]
	#partial switch spot {
	case .Rest:
		return {900, 700}
	case .Name:
		return {r.x + 60, r.y + r.h / 2}
	case .Text_Start:
		return {r.x + 2, r.y + 12}
	case .Text_End:
		return {r.x + r.w * 0.82, r.y + r.h - 12}
	case .Share:
		return {r.x + r.w / 2, r.y + r.h / 2}
	case .Menu:
		at := spot_point(.Task_Menu)
		return at + {80, 128}
	}
	return {r.x + r.w * 0.42, r.y + r.h / 2}
}

// Sends the input due by u seconds into the shot, then draws the app. Frames come in order.
app_frame :: proc(u, at: f64) -> ^dui.Output {
	previous, following := SCRIPT[0], SCRIPT[0]
	for step in SCRIPT {
		following = step
		if step.at > u do break
		previous = step
	}
	k: f32
	if following.at > previous.at {
		k = f32(clamp((u - previous.at) / (following.at - previous.at), 0, 1))
		k = k * k * (3 - 2 * k)
	}
	app.cursor = math.lerp(spot_point(previous.spot), spot_point(following.spot), k)
	dui.input_pointer_move(app.ui, app.cursor)

	for app.next < len(SCRIPT) && SCRIPT[app.next].at <= u {
		step := SCRIPT[app.next]
		app.next += 1
		switch step.act {
		case .None:
		case .Down:
			dui.input_pointer_button(app.ui, .Left, true, app.cursor)
		case .Up:
			dui.input_pointer_button(app.ui, .Left, false, app.cursor)
		case .Right_Down:
			dui.input_pointer_button(app.ui, .Right, true, app.cursor)
		case .Right_Up:
			dui.input_pointer_button(app.ui, .Right, false, app.cursor)
			app.menu_at = true
		case .Tab:
			dui.input_key(app.ui, .Tab, {})
			dui.input_key(app.ui, .Tab, {}, down = false)
		case .Compose:
			dui.input_compose(app.ui, step.text, len(step.text))
		case .Commit:
			dui.input_compose(app.ui, "", 0)
			dui.input_text(app.ui, step.text)
		case .Escape:
			dui.input_key(app.ui, .Escape, {})
			dui.input_key(app.ui, .Escape, {}, down = false)
		}
	}

	return run_ui(app.ui, APP_SIZE, APP_DENSITY, at, app_build, nil)
}

app_update :: proc(u, at: f64) {
	out := app_frame(u, at)
	w, h := int(APP_SIZE.x * APP_DENSITY), int(APP_SIZE.y * APP_DENSITY)
	upload(&app.tex, paint(out.commands, w, h), w, 0, 0, w, h, APP_DENSITY)
}
