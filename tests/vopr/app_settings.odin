package vopr

import dui "../../dui"
import "core:math"
import "core:slice"
import "core:strings"

// A settings form: switches, a radio group, a slider with a meter, a number field with steppers,
// a select, a combobox, segmented choices, a colour well, a time field and a list of tags. A server
// changes settings at random, and adds, takes out and moves tags. Each control shows what the
// app holds, and a click on one changes it as it says.
SETTINGS := Scenario {
	name = "settings",
	size = {660, 560},
	steps = 100,
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 1,
		.Click = 10,
		.Key = 6,
		.Type = 1,
		.Wheel = 1,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 3,
		.A11y_Set = 3,
		.App = 3,
	},
	keys = {.Tab, .Enter, .Space, .Escape, .Left, .Right, .Up, .Down, .Home, .End, .Page_Up},
	app = settings_app,
	create = proc(config: Config) -> rawptr {
		state := new(Settings_State)
		settings_reset(state)
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Settings_Model)
	},
	generate = settings_generate,
	predict = settings_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		settings_change((^Settings_State)(world.state), action.value)
	},
	check = settings_check,
	minimums = {
		{"switches flipped", 14},
		{"radios picked", 24},
		{"checkboxes flipped", 25},
		{"volumes set", 34},
		{"resets", 6},
		{"server changes", 77},
	},
}

SETTINGS_PLANS := []string{"Free", "Pro", "Team"}
SETTINGS_VIEWS := []string{"Day", "Week", "Month"}
SETTINGS_FILTERS := []string{"Photos", "Videos", "Docs"}
SETTINGS_FRUITS := []string{"Apple", "Banana", "Cherry", "Grape", "Mango"}
SETTINGS_CITIES := []string{"Berlin", "Bern", "Lisbon", "London", "Madrid", "Paris"}
SETTINGS_TAGS := []string{"work", "home", "urgent", "later", "ideas", "family", "travel", "music"}
SETTINGS_SWATCHES := []dui.Swatch {
	{"Red", {220, 38, 38, 255}},
	{"Green", {22, 163, 74, 255}},
	{"Blue", {37, 99, 235, 255}},
	{"Clear", {0, 0, 0, 0}},
}

Settings_Tag :: struct {
	key:  u64,
	name: string,
}

Settings_State :: struct {
	notify:     bool,
	autosave:   bool,
	plan:       int,
	volume:     f32,
	quantity:   f64,
	fruit:      int,
	city_query: strings.Builder,
	city:       int,
	view:       int,
	filters:    [3]bool,
	accent:     dui.Color,
	alarm:      dui.Time_Of_Day,
	tags:       [dynamic]Settings_Tag,
	picked:     dui.Selection,
	next_key:   u64,
}

// What one step should leave on screen, as far as the step says.
Settings_Model :: struct {
	flips:  [dynamic]Settings_Flip,
	volume: Maybe(f32),
	reset:  bool,
}

Settings_Flip :: struct {
	role:  dui.Role,
	label: string,
	on:    bool,
	// A radio picked: the others in its group are off.
	group: string,
}

settings_reset :: proc(state: ^Settings_State) {
	state.notify = true
	state.autosave = false
	state.plan = 0
	state.volume = 40
	state.quantity = 2
	state.fruit = -1
	state.city = -1
	strings.builder_reset(&state.city_query)
	state.view = 0
	state.filters = {true, false, false}
	state.accent = {37, 99, 235, 255}
	state.alarm = {7, 30}
	clear(&state.tags)
	clear(&state.picked.keys)
	for name in SETTINGS_TAGS[:4] {
		state.next_key += 1
		append(&state.tags, Settings_Tag{state.next_key, name})
	}
}

settings_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Settings_State)(data)
	page := dui.Box {
		dir     = .Row,
		gap     = 16,
		padding = dui.all(12),
		width   = dui.grow(),
		wrap    = true,
		row_gap = 12,
	}
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.box(ui, page) {
			if dui.column(ui, {gap = 10, width = dui.fixed(300)}) {
				dui.toggle_switch(ui, "Notifications", &state.notify)
				dui.toggle_switch(ui, "Autosave", &state.autosave, {read_only = !state.notify})
				dui.radio_group(
					ui,
					&state.plan,
					SETTINGS_PLANS,
					{horizontal = true, label = "Plan", disabled_items = {2}},
				)
				if dui.row(ui, {gap = 8, align = .Center, width = dui.grow()}) {
					dui.slider(
						ui,
						&state.volume,
						{min = 0, max = 100, step = 5, label = "Volume", value_tip = true},
					)
					dui.meter(ui, state.volume, 0, 100, "Loudness")
				}
				dui.spin_button(
					ui,
					&state.quantity,
					{label = "Quantity", min = 0, max = 20, step = 1},
				)
				dui.select(
					ui,
					&state.fruit,
					SETTINGS_FRUITS,
					{label = "Fruit", placeholder = "Pick one"},
				)
				dui.combobox(
					ui,
					&state.city_query,
					&state.city,
					SETTINGS_CITIES,
					{label = "City", placeholder = "Search", width = dui.fixed(200)},
				)
			}
			if dui.column(ui, {gap = 10, width = dui.fixed(280)}) {
				dui.segmented(ui, &state.view, SETTINGS_VIEWS, {label = "View", off = {2}})
				dui.segmented_multi(ui, state.filters[:], SETTINGS_FILTERS, {label = "Filters"})
				if dui.row(ui, {gap = 8, align = .Center}) {
					dui.color_well(
						ui,
						&state.accent,
						{label = "Accent", swatches = SETTINGS_SWATCHES},
					)
					dui.time_field(ui, &state.alarm, {label = "Alarm"})
					if dui.icon_button(ui, .Close, "Reset").clicked do settings_reset(state)
					dui.tooltip(ui, "Back to the defaults")
				}
				tags := dui.Listbox {
					label     = "Tags",
					height    = dui.fixed(120),
					width     = dui.grow(),
					deletable = true,
				}
				if dui.listbox_multi(ui, &state.picked, tags) {
					for tag in state.tags do dui.option(ui, tag.name, {key = tag.key})
				}
				if state.picked.delete {
					for i := len(state.tags) - 1; i >= 0; i -= 1 {
						if dui.selection_has(&state.picked, state.tags[i].key) do ordered_remove(&state.tags, i)
					}
					clear(&state.picked.keys)
				}
			}
		}
	}
}

// What the server sends: a new value for one setting, or a change to the tags.
settings_change :: proc(state: ^Settings_State, value: int) {
	pick := value / 16
	switch value % 16 {
	case 0, 1:
		state.volume = f32(pick % 21 * 5)
	case 2:
		state.plan = pick % 2
	case 3:
		state.notify = !state.notify
	case 4:
		state.view = pick % 2
	case 5:
		state.filters[pick % 3] = !state.filters[pick % 3]
	case 6:
		state.accent = SETTINGS_SWATCHES[pick % 3].color
	case 7:
		state.alarm = {pick % 24, pick / 24 % 60}
	case 8:
		state.quantity = f64(pick % 21)
	case 9:
		state.fruit = pick % (len(SETTINGS_FRUITS) + 1) - 1
	case 10, 11:
		if len(state.tags) >= len(SETTINGS_TAGS) do break
		// Names stay unique, so the screen says which tag is which.
		name := ""
		for step in 0 ..< len(SETTINGS_TAGS) {
			candidate := SETTINGS_TAGS[(pick + step) % len(SETTINGS_TAGS)]
			taken := false
			for tag in state.tags do taken ||= tag.name == candidate
			if !taken {
				name = candidate
				break
			}
		}
		state.next_key += 1
		inject_at(&state.tags, pick % (len(state.tags) + 1), Settings_Tag{state.next_key, name})
	case 12, 13:
		if len(state.tags) == 0 do break
		ordered_remove(&state.tags, pick % len(state.tags))
	case 14, 15:
		if len(state.tags) < 2 do break
		from := pick % len(state.tags)
		to := pick / 7 % len(state.tags)
		tag := state.tags[from]
		ordered_remove(&state.tags, from)
		inject_at(&state.tags, to, tag)
	}
}

settings_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	if rng_chance(rng, 10) {
		return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	}
	if rng_chance(rng, 15) {
		role := rng_pick(rng, []dui.Role{.Switch, .Radio, .Checkbox, .Option, .Combobox, .Button})
		node, ok := target_pick(run, role)
		if ok do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

settings_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Settings_Model)(run.model)
	clear(&model.flips)
	model.volume = nil
	model.reset = false
	world := fast(run)
	if popup_open(world) || composing(world) do return

	if action.kind == .App {
		count(run, "server changes")
		return
	}
	// A drag goes on setting the thumb it holds.
	setting := action.kind == .A11y_Set && !run.down
	if setting && effect.target.role == .Slider && effect.target.label == "Volume" {
		wanted := clamp(f32(action.value), 0, 100)
		model.volume = math.round(wanted / 5) * 5
		count(run, "volumes set")
		return
	}
	if !effect.has_click do return

	clicked := effect.clicks
	label := strings.clone(clicked.label)
	#partial switch clicked.role {
	case .Switch:
		// A press that moved drags the knob, which lands on the nearer side.
		if .Read_Only in clicked.states || action.kind == .Release do return
		append(
			&model.flips,
			Settings_Flip{role = .Switch, label = label, on = .Checked not_in clicked.states},
		)
		count(run, "switches flipped")
	case .Checkbox:
		append(
			&model.flips,
			Settings_Flip{role = .Checkbox, label = label, on = .Checked not_in clicked.states},
		)
		count(run, "checkboxes flipped")
	case .Radio:
		group := ""
		if slice.contains(SETTINGS_PLANS, label) do group = "Plan"
		if slice.contains(SETTINGS_VIEWS, label) do group = "View"
		append(&model.flips, Settings_Flip{role = .Radio, label = label, on = true, group = group})
		count(run, "radios picked")
	case .Button:
		// A drag on the volume goes on setting it.
		if label != "Reset" || run.down do return
		model.reset = true
		count(run, "resets")
	}
}

settings_check :: proc(run: ^Run, world: ^World) {
	state := (^Settings_State)(world.state)
	model := (^Settings_Model)(run.model)
	ui := &world.harness.ui

	CLICKED :: "a control changes as clicked"
	for flip in model.flips {
		expect_state(run, world, flip.role, flip.label, .Checked, flip.on, CLICKED)
		if flip.group == "" do continue

		for radio in nodes_inside(world, .Radio_Group, flip.group, .Radio) {
			on := .Checked in radio.states
			check(
				run,
				on == (radio.label == flip.label),
				CLICKED,
				"%s %q is %v after %q",
				flip.group,
				radio.label,
				on,
				flip.label,
			)
		}
	}
	if volume, ok := model.volume.?; ok {
		check(
			run,
			state.volume == volume,
			"assistive technology sets the volume",
			"%v, not %v",
			state.volume,
			volume,
		)
	}
	if model.reset {
		check(
			run,
			state.plan == 0 && state.volume == 40 && len(state.tags) == 4,
			"reset goes back to the defaults",
		)
	}

	SHOWN :: "each control shows the app's value"
	expect_state(run, world, .Switch, "Notifications", .Checked, state.notify, SHOWN)
	expect_state(run, world, .Switch, "Autosave", .Checked, state.autosave, SHOWN)
	expect_state(run, world, .Switch, "Autosave", .Read_Only, !state.notify, SHOWN)
	for radio in nodes_inside(world, .Radio_Group, "Plan", .Radio) {
		on := radio.label == SETTINGS_PLANS[state.plan]
		check(
			run,
			(.Checked in radio.states) == on,
			SHOWN,
			"plan %q is %v",
			radio.label,
			radio.states,
		)
	}
	for radio in nodes_inside(world, .Radio_Group, "View", .Radio) {
		on := radio.label == SETTINGS_VIEWS[state.view]
		check(
			run,
			(.Checked in radio.states) == on,
			SHOWN,
			"view %q is %v",
			radio.label,
			radio.states,
		)
	}
	for label, i in SETTINGS_FILTERS {
		expect_state(run, world, .Checkbox, label, .Checked, state.filters[i], SHOWN)
	}
	expect_num(run, world, .Slider, "Volume", f64(state.volume), SHOWN)
	expect_num(run, world, .Meter, "Loudness", f64(state.volume), SHOWN)
	// What is typed shows before it is the value.
	quantity, quantity_ok := node_find(world, .Spin_Button, "Quantity")
	if quantity_ok && .Focused not_in quantity.states {
		expect_num(run, world, .Spin_Button, "Quantity", state.quantity, SHOWN)
	}
	fruit := "Pick one"
	if state.fruit >= 0 do fruit = SETTINGS_FRUITS[state.fruit]
	expect_value(run, world, .Combobox, "Fruit", fruit, SHOWN)
	expect_value(run, world, .Button, "Accent", dui.color_hex(state.accent), SHOWN)
	alarm := dui.format_time(state.alarm, ui.system.hour_cycle)
	expect_value(run, world, .Group, "Alarm", alarm, SHOWN)
	if run.failed do return

	// The tags in view are the app's, in its order, selected as it says.
	options := nodes_inside(world, .Listbox, "Tags", .Option)
	next := 0
	for option in options {
		if !node_shown(option) do continue

		found := false
		for next < len(state.tags) && !found {
			found = state.tags[next].name == option.label
			next += 1
		}
		check(run, found, "tags show in the app's order", "%q is out of place", option.label)
		if run.failed do return

		tag := state.tags[next - 1]
		selected := dui.selection_has(&state.picked, tag.key)
		check(
			run,
			(.Selected in option.states) == selected,
			SHOWN,
			"tag %q is %v",
			option.label,
			option.states,
		)
	}
}
