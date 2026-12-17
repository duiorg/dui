package vopr

import dui "../../dui"
import "core:strings"

// Window shortcuts next to a field and a button: each key goes to one of them, never to two and
// never to none.
ACTIONS := Scenario {
	name = "actions",
	size = {360, 200},
	weights = #partial{
		.Wait = 1,
		.Move = 1,
		.Press = 1,
		.Click = 4,
		.Key = 16,
		.Type = 3,
		.Blur = 1,
		.A11y_Press = 2,
	},
	app = actions_app,
	create = proc(config: Config) -> rawptr {
		return new(Actions_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Actions_Model)
	},
	generate = actions_generate,
	predict = actions_predict,
	check = actions_check,
	minimums = {
		{"keys to the app", 160},
		{"keys to the field", 70},
		{"keys to a button", 23},
		{"clicks", 54},
	},
}

Shortcut :: struct {
	key:     dui.Key,
	primary: bool,
	shift:   bool,
	// What a text field and a focused button do with it themselves.
	field:   bool,
	button:  bool,
}

SHORTCUTS := []Shortcut {
	{key = .N, primary = true},
	{key = .S, primary = true, shift = true},
	{key = .A, primary = true, field = true},
	{key = .Z, primary = true, field = true},
	{key = .B, primary = true},
	{key = .J, field = true},
	{key = .Left, primary = true, field = true},
	{key = .Backspace, field = true},
	{key = .Enter, field = true, button = true},
	{key = .Space, field = true, button = true},
	{key = .Escape},
	{key = .F10, shift = true},
	{key = .Slash, field = true},
}

Actions_State :: struct {
	fired:     [16]int,
	clicks:    int,
	submitted: int,
	text:      strings.Builder,
}

Actions_Model :: struct {
	fired:     [16]int,
	clicks:    int,
	submitted: int,
}

actions_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Actions_State)(data)
	for shortcut, i in SHORTCUTS {
		if dui.shortcut(ui, shortcut_mods(shortcut, dui.primary_mod(ui)), shortcut.key) {
			state.fired[i] += 1
		}
	}
	if dui.column(ui, {padding = dui.all(12), gap = 8, width = dui.grow(), height = dui.grow()}) {
		// Its own colours, as an app's theme gives a field.
		field_style := ui.styles.field
		field_style.selection = {200, 240, 200, 255}
		field_options := dui.Field {
			label   = "Name",
			width   = dui.grow(),
			no_drag = true,
			style   = &field_style,
		}
		field := dui.field(ui, &state.text, field_options)
		if field.submitted do state.submitted += 1
		if dui.button(ui, "Go").clicked do state.clicks += 1
	}
}

shortcut_mods :: proc(shortcut: Shortcut, primary: dui.Mod) -> dui.Mods {
	mods: dui.Mods
	if shortcut.primary do mods += {primary}
	if shortcut.shift do mods += {.Shift}
	return mods
}

run_primary :: proc(run: ^Run) -> dui.Mod {
	if run.config.platform == .Mac do return .Cmd
	return .Ctrl
}

actions_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down || run.blurred || !rng_chance(&run.rng, 50) do return {}, false

	shortcut := rng_pick(&run.rng, SHORTCUTS)
	action := Action {
		kind  = .Key,
		key   = shortcut.key,
		mods  = shortcut_mods(shortcut, run_primary(run)),
		burst = rng_chance(&run.rng, run.swarm.burst),
	}
	return action, true
}

actions_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Actions_Model)(run.model)
	if effect.has_click && effect.clicks.label == "Go" {
		model.clicks += 1
		count(run, "clicks")
		if action.kind == .Key do count(run, "keys to a button")
	}
	if action.kind != .Key do return

	node, focused := node_focused(fast(run))
	in_field := focused && node.role == .Text_Field
	on_button := focused && node.role == .Button
	if in_field && action.key == .Enter && action.mods == {} do model.submitted += 1

	for shortcut, i in SHORTCUTS {
		if shortcut.key != action.key do continue
		if shortcut_mods(shortcut, run_primary(run)) != action.mods do continue

		if (in_field && shortcut.field) || (on_button && shortcut.button) {
			if in_field do count(run, "keys to the field")
			continue
		}
		model.fired[i] += 1
		count(run, "keys to the app")
	}
}

actions_check :: proc(run: ^Run, world: ^World) {
	model := (^Actions_Model)(run.model)
	state := (^Actions_State)(world.state)
	RULE :: "each key goes to one place"
	for shortcut, i in SHORTCUTS {
		check(
			run,
			state.fired[i] == model.fired[i],
			RULE,
			"%v fired %d times, not %d",
			shortcut.key,
			state.fired[i],
			model.fired[i],
		)
	}
	check(run, state.clicks == model.clicks, RULE, "%d clicks, not %d", state.clicks, model.clicks)
	check(
		run,
		state.submitted == model.submitted,
		RULE,
		"%d submits, not %d",
		state.submitted,
		model.submitted,
	)
}
