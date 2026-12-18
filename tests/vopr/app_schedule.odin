package vopr

import dui "../../dui"
import "core:strconv"
import "core:strings"

// A trip planner in tabs that close, come back and move by drag: a date field with a calendar
// button and another that opens one on click, a date picker, a date range picker, a time field and
// a number field with steppers. A server moves dates, closes and reopens tabs. The selected tab
// shows its own panel, and each field shows the app's value; a day picked in a calendar is the
// date its picker then shows. Weekends can't be picked for the first date.
SCHEDULE := Scenario {
	name = "schedule",
	size = {600, 520},
	steps = 120,
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 2,
		.Click = 10,
		.Key = 8,
		.Type = 2,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 3,
		.App = 2,
	},
	keys = {
		.Tab,
		.Enter,
		.Space,
		.Escape,
		.Left,
		.Right,
		.Up,
		.Down,
		.Home,
		.End,
		.Page_Up,
		.Page_Down,
	},
	app = schedule_app,
	create = proc(config: Config) -> rawptr {
		state := new(Schedule_State)
		schedule_reopen(state)
		state.date = {2026, 3, 18}
		state.start = {2026, 3, 4}
		state.due = {2026, 11, 27}
		state.trip = {{2026, 3, 2}, {2026, 3, 6}}
		state.wake = {7, 15}
		state.snooze = 9
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Schedule_Model)
	},
	generate = schedule_generate,
	predict = schedule_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		schedule_change((^Schedule_State)(world.state), action.value)
	},
	check = schedule_check,
	minimums = {
		{"tabs picked", 30},
		{"tabs closed", 33},
		{"days picked", 6},
		{"tabs dragged", 69},
	},
}

SCHEDULE_TABS := []string{"Day", "Trip", "Alarm", "Notes"}
SCHEDULE_MONTHS := []string {
	"January",
	"February",
	"March",
	"April",
	"May",
	"June",
	"July",
	"August",
	"September",
	"October",
	"November",
	"December",
}

Schedule_State :: struct {
	tabs:   [dynamic]string,
	order:  [4]int,
	tab:    int,
	date:   dui.Date,
	start:  dui.Date,
	due:    dui.Date,
	trip:   dui.Date_Range,
	wake:   dui.Time_Of_Day,
	snooze: f64,
}

Schedule_Model :: struct {
	tab:    string,
	closed: string,
	// A day picked in a calendar: the field it belongs to and the date it should show.
	field:  string,
	day:    dui.Date,
	// The tabs as shown before a drag that moved one.
	order:  [dynamic]string,
}

schedule_reopen :: proc(state: ^Schedule_State) {
	clear(&state.tabs)
	append(&state.tabs, ..SCHEDULE_TABS)
	state.order = {0, 1, 2, 3}
	state.tab = 0
}

schedule_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Schedule_State)(data)
	if dui.column(ui, {padding = dui.all(12), gap = 10, width = dui.grow(), height = dui.grow()}) {
		closed := -1
		tabs := dui.Tabs {
			label  = "Planner",
			closed = &closed,
			order  = state.order[:len(state.tabs)],
		}
		if dui.tabs(ui, &state.tab, state.tabs[:], tabs) {
			name := ""
			if state.tab >= 0 && state.tab < len(state.tabs) do name = state.tabs[state.tab]

			switch name {
			case "Day":
				dui.label(ui, "Date")
				date := dui.Date_Field {
					label        = "Date",
					picker_label = "Pick a date",
					unavailable  = schedule_weekend,
				}
				dui.date_field(ui, &state.date, date)
				dui.label(ui, "Due")
				dui.date_field(ui, &state.due, {label = "Due", open_on_click = true})
				dui.date_picker(ui, &state.start, {label = "Start", width = dui.fixed(200)})
			case "Trip":
				dui.date_range_picker(ui, &state.trip, {label = "Trip", width = dui.fixed(260)})
			case "Alarm":
				dui.time_field(ui, &state.wake, {label = "Wake"})
				dui.spin_button(
					ui,
					&state.snooze,
					{label = "Snooze", unit = "min", min = 1, max = 30, step = 1},
				)
			case "Notes":
				dui.text(ui, "Pack light.")
			case:
				if dui.button(ui, "Reopen tabs").clicked do schedule_reopen(state)
			}
		}
		if closed >= 0 do schedule_close(state, closed)
	}
}

schedule_weekend :: proc(date: dui.Date) -> bool {
	weekday := dui.weekday(date)
	return weekday == 0 || weekday == 6
}

// Takes a tab out, and its place out of the display order. Tabs keeps the selection right
// for a tab the user closed; one the server closes is the app's to fix.
schedule_close :: proc(state: ^Schedule_State, closed: int, by_server := false) {
	if closed < 0 || closed >= len(state.tabs) do return

	count := len(state.tabs)
	ordered_remove(&state.tabs, closed)
	slot := 0
	for tab_idx in state.order[:count] {
		if tab_idx == closed do continue

		shifted := tab_idx
		if tab_idx > closed do shifted -= 1
		state.order[slot] = shifted
		slot += 1
	}
	if !by_server do return
	if state.tab == closed {
		state.tab = min(closed, len(state.tabs) - 1)
	} else if state.tab > closed {
		state.tab -= 1
	}
}

schedule_change :: proc(state: ^Schedule_State, value: int) {
	pick := value / 8
	switch value % 8 {
	case 0:
		state.date = {2020 + pick % 10, 1 + pick / 10 % 12, 1 + pick / 120 % 28}
	case 1:
		state.start = {2026, 1 + pick % 12, 1 + pick / 12 % 28}
	case 2:
		first := dui.Date{2026, 1 + pick % 12, 1 + pick / 12 % 20}
		state.trip = {first, dui.date_add_days(first, pick % 9)}
	case 3:
		state.wake = {pick % 24, pick / 24 % 60}
	case 4:
		if len(state.tabs) > 1 do schedule_close(state, pick % len(state.tabs), true)
	case 5:
		schedule_reopen(state)
	case 6:
		if len(state.tabs) > 0 do state.tab = pick % len(state.tabs)
	case 7:
		count := len(state.tabs)
		if count < 2 do break
		from := pick % count
		to := pick / 5 % count
		state.order[from], state.order[to] = state.order[to], state.order[from]
	}
}

schedule_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	// A drag along the tabs.
	if run.down {
		if rng_chance(rng, 50) {
			node, ok := target_pick(run, .Tab)
			if ok do return aimed_at(run, .Move, node), true
		}
		return {}, false
	}
	if rng_chance(rng, 6) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if rng_chance(rng, 20) {
		role := rng_pick(
			rng,
			[]dui.Role{.Tab, .Tab, .Grid_Cell, .Grid_Cell, .Button, .Spin_Button},
		)
		node, ok := target_pick(run, role)
		if ok {
			kind := Action_Kind.Click
			if role == .Tab && rng_chance(rng, 30) do kind = .Press
			return aimed_at(run, kind, node), true
		}
	}
	return {}, false
}

// The date of a calendar day: its grid says the month and year, the cell the day.
schedule_cell_date :: proc(world: ^World, cell: dui.A11y_Node) -> (dui.Date, bool) {
	nodes := world.harness.out.a11y
	for node, node_idx in nodes {
		if node.id != cell.id do continue

		for at := node.parent; at >= 0; at = nodes[at].parent {
			if nodes[at].role != .Grid do continue

			words := strings.fields(nodes[at].label, context.temp_allocator)
			if len(words) != 2 do return {}, false
			month := 0
			for name, i in SCHEDULE_MONTHS {
				if name == words[0] do month = i + 1
			}
			year, year_ok := strconv.parse_int(words[1])
			day, day_ok := strconv.parse_int(cell.label)
			if month == 0 || !year_ok || !day_ok do return {}, false
			return {year, month, day}, true
		}
		_ = node_idx
	}
	return {}, false
}

schedule_tabs_shown :: proc(world: ^World) -> [dynamic]dui.A11y_Node {
	return nodes_inside(world, .Tab_List, "Planner", .Tab)
}

schedule_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Schedule_Model)(run.model)
	model.tab = ""
	model.closed = ""
	model.field = ""
	clear(&model.order)
	world := fast(run)

	// A drag let go over the tabs may have moved one.
	if action.kind == .Release || action.kind == .Cancel do return
	if !effect.has_click do return

	clicked := effect.clicks
	#partial switch clicked.role {
	case .Grid_Cell:
		// Which picker's calendar is open says which field the day goes to.
		day, ok := schedule_cell_date(world, clicked)
		if !ok || .Disabled in clicked.states do return

		for node in world.harness.out.a11y {
			if .Expanded not_in node.states do continue

			switch node.label {
			case "Start", "Pick a date", "Due":
				model.field = strings.clone(node.label)
				model.day = day
				count(run, "days picked")
			}
		}
	case .Tab:
		if popup_open(world) || action.kind == .Press do return
		model.tab = strings.clone(clicked.label)
		count(run, "tabs picked")
	case .Button:
		if popup_open(world) || !strings.has_prefix(clicked.label, "Close ") do return
		model.closed = strings.clone(clicked.label[len("Close "):])
		count(run, "tabs closed")
	}
}

schedule_check :: proc(run: ^Run, world: ^World) {
	state := (^Schedule_State)(world.state)
	model := (^Schedule_Model)(run.model)
	locale := world.harness.ui.locale
	tabs := schedule_tabs_shown(world)

	CLICKED :: "a click does what it says"
	if model.tab != "" {
		for tab in tabs {
			selected := .Selected in tab.states
			check(
				run,
				selected == (tab.label == model.tab),
				CLICKED,
				"tab %q selected %v after %q",
				tab.label,
				selected,
				model.tab,
			)
		}
	}
	if model.closed != "" {
		for tab in tabs {
			check(run, tab.label != model.closed, CLICKED, "tab %q is still there", tab.label)
		}
	}
	switch model.field {
	case "Start":
		check(
			run,
			state.start == model.day,
			CLICKED,
			"start is %v, not %v",
			state.start,
			model.day,
		)
	case "Pick a date":
		check(run, state.date == model.day, CLICKED, "date is %v, not %v", state.date, model.day)
	case "Due":
		check(run, state.due == model.day, CLICKED, "due is %v, not %v", state.due, model.day)
	}
	if run.failed do return

	// The tabs are the app's, in its order, with its tab selected and its panel under them.
	SHOWN :: "the planner shows the app's state"
	check(run, len(tabs) == len(state.tabs), SHOWN, "%d tabs, not %d", len(tabs), len(state.tabs))
	if run.failed do return
	moved := false
	for tab, i in tabs {
		wanted := state.tabs[state.order[i]]
		check(run, tab.label == wanted, SHOWN, "tab %d is %q, not %q", i, tab.label, wanted)
		selected := state.order[i] == state.tab
		check(
			run,
			(.Selected in tab.states) == selected,
			SHOWN,
			"tab %q selected %v",
			tab.label,
			tab.states,
		)
		moved ||= state.order[i] != i
	}
	if moved && !world.slow do count(run, "tabs dragged")
	if run.failed do return

	name := ""
	if state.tab >= 0 && state.tab < len(state.tabs) do name = state.tabs[state.tab]
	switch name {
	case "Day":
		expect_value(run, world, .Group, "Date", dui.date_iso(state.date), SHOWN)
		expect_value(run, world, .Group, "Due", dui.date_iso(state.due), SHOWN)
		expect_value(run, world, .Button, "Start", dui.format_date(locale, state.start), SHOWN)
	case "Trip":
		range := strings.concatenate(
			{
				dui.format_date(locale, state.trip.start),
				" – ",
				dui.format_date(locale, state.trip.end),
			},
			context.temp_allocator,
		)
		expect_value(run, world, .Button, "Trip", range, SHOWN)
	case "Alarm":
		hour_cycle := world.harness.ui.system.hour_cycle
		expect_value(run, world, .Group, "Wake", dui.format_time(state.wake, hour_cycle), SHOWN)
		snooze, snooze_ok := node_find(world, .Spin_Button, "Snooze")
		if snooze_ok && .Focused not_in snooze.states {
			expect_num(run, world, .Spin_Button, "Snooze", state.snooze, SHOWN)
		}
	}
}
