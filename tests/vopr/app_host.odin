package vopr

import dui "../../dui"
import "core:strings"

// What the host's own menu bar, toolbar and screen reader hand the app, as the app changes under
// them. A pick of something the app no longer shows is dropped, never kept for later.
HOST := Scenario {
	name = "host",
	size = {360, 200},
	weights = #partial{.Wait = 2, .Click = 2, .Key = 2, .App = 12},
	keys = {.Tab, .Enter, .Space},
	app = host_app,
	create = proc(config: Config) -> rawptr {
		state := new(Host_State)
		state.help = true
		state.toolbar = true
		state.soon = true
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Host_Model)
		model.help = true
		model.toolbar = true
		model.soon = true
		return model
	},
	predict = host_predict,
	apply = host_apply,
	check = host_check,
	minimums = {
		{"help picks", 40},
		{"help picks dropped", 20},
		{"toolbar picks", 40},
		{"toolbar picks dropped", 20},
		{"focused as it went", 20},
	},
}

HOST_TOOLBAR := []string{"Bold", "Italic", "Under"}

Host_State :: struct {
	help:    bool,
	toolbar: bool,
	extra:   bool,
	soon:    bool,
	about:   int,
	picks:   [3]int,
}

Host_Model :: struct {
	help:    bool,
	toolbar: bool,
	extra:   bool,
	soon:    bool,
	about:   int,
	picks:   [3]int,
}

Host_Change :: enum {
	Help_Pick,
	Toolbar_Pick,
	Toggle,
	Focus_Gone,
}

host_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Host_State)(data)
	ui.app_menu.native_toolbar = true

	if state.help && dui.help_item(ui, "About") do state.about += 1
	if state.toolbar {
		if dui.toolbar(ui, {label = "Format", window = true}) {
			for label, i in HOST_TOOLBAR {
				if i == 2 && !state.extra do continue

				if dui.toolbar_button(ui, label, {key = u64(i + 1)}) do state.picks[i] += 1
			}
		}
	}
	if state.soon do _ = dui.button(ui, "Soon gone")
}

// Which change an App action is, what it toggles and which toolbar item it picks.
host_decode :: proc(value: int) -> (change: Host_Change, flip: int, item: int) {
	change = Host_Change(value % 4)
	flip = (value / 4) % 4
	item = (value / 16) % 3
	return change, flip, item
}

host_flip :: proc(help, toolbar, extra, soon: ^bool, flip: int) {
	switch flip {
	case 0:
		help^ = !help^
	case 1:
		toolbar^ = !toolbar^
	case 2:
		extra^ = !extra^
	case 3:
		soon^ = !soon^
	}
}

// The host acts on what it was shown, and the app changes in the same frame.
host_apply :: proc(run: ^Run, world: ^World, action: Action) {
	state := (^Host_State)(world.state)
	ui := &world.harness.ui
	change, flip, item := host_decode(action.value)
	switch change {
	case .Help_Pick:
		if state.help {
			delete(ui.app_menu.help_picked, ui.allocator)
			ui.app_menu.help_picked = strings.clone("About", ui.allocator)
		}
		host_flip(&state.help, &state.toolbar, &state.extra, &state.soon, flip)
	case .Toolbar_Pick:
		if state.toolbar && (item < 2 || state.extra) do ui.app_menu.toolbar_picked = item + 1
		host_flip(&state.help, &state.toolbar, &state.extra, &state.soon, flip)
	case .Toggle:
		host_flip(&state.help, &state.toolbar, &state.extra, &state.soon, flip)
	case .Focus_Gone:
		if button, ok := node_find(world, .Button, "Soon gone"); ok {
			dui.input_a11y(ui, button.id, .Focus)
		}
		state.soon = !state.soon
	}
	ui.dirty = true
}

host_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Host_Model)(run.model)
	if action.kind != .App do return

	change, flip, item := host_decode(action.value)
	shown_before := model.help
	toolbar_before := model.toolbar && (item < 2 || model.extra)
	switch change {
	case .Help_Pick, .Toolbar_Pick, .Toggle:
		host_flip(&model.help, &model.toolbar, &model.extra, &model.soon, flip)
	case .Focus_Gone:
		if model.soon do count(run, "focused as it went")
		model.soon = !model.soon
	}

	#partial switch change {
	case .Help_Pick:
		if !shown_before do return

		if model.help {
			model.about += 1
			count(run, "help picks")
		} else {
			count(run, "help picks dropped")
		}
	case .Toolbar_Pick:
		if !toolbar_before do return

		if model.toolbar && (item < 2 || model.extra) {
			model.picks[item] += 1
			count(run, "toolbar picks")
		} else {
			count(run, "toolbar picks dropped")
		}
	}
}

host_check :: proc(run: ^Run, world: ^World) {
	model := (^Host_Model)(run.model)
	state := (^Host_State)(world.state)
	RULE :: "a host pick runs once, in the frame it comes"
	check(run, state.about == model.about, RULE, "About ran %d times, not %d", state.about, model.about)
	for label, i in HOST_TOOLBAR {
		check(
			run,
			state.picks[i] == model.picks[i],
			RULE,
			"%q ran %d times, not %d",
			label,
			state.picks[i],
			model.picks[i],
		)
	}
}
