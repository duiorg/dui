package vopr

import dui "../../dui"
import dt "../../dui/testing"
import "core:slice"
import "core:strings"

// An app that opens, saves and picks a folder through the system's panel, which closes whenever it
// likes: one panel at a time, and each answer goes once to whoever asked.
FILE_DIALOG := Scenario {
	name = "file_dialog",
	size = {420, 360},
	weights = #partial{
		.Wait = 3,
		.Move = 2,
		.Press = 3,
		.Click = 8,
		.Key = 4,
		.Wheel = 2,
		.Resize = 2,
		.Blur = 2,
		.Cancel = 1,
		.A11y_Press = 3,
		.App = 8,
	},
	app = files_app,
	create = proc(config: Config) -> rawptr {
		return new(Files_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Files_Model)
	},
	predict = files_predict,
	apply = files_apply,
	check = files_check,
	minimums = {
		{"asked", 32},
		{"asked while one is open", 72},
		{"asked again with the answer", 5},
		{"files opened", 5},
		{"saved", 9},
		{"folder chosen", 6},
		{"cancelled", 6},
		{"refused", 2},
		{"answered during a press", 1},
		{"answered in the background", 1},
		{"files closed", 12},
	},
}

PANEL_LABELS := [dui.File_Panel_Kind]string {
	.Open   = "Open files",
	.Save   = "Save as",
	.Folder = "Choose folder",
}

PANEL_ANSWERED := [dui.File_Panel_Kind]string {
	.Open   = "files opened",
	.Save   = "saved",
	.Folder = "folder chosen",
}

PANEL_PATHS := []string {
	"/tmp/notes.txt",
	"/tmp/two words.txt",
	"/tmp/ñandú 漢字.txt",
	"/tmp/שלום.txt",
	"C:\\Users\\me\\a.txt",
	"/tmp/👩‍👩‍👧.txt",
	"/",
	"/tmp/a very long name that does not fit on any line of the window, however wide it gets.txt",
}

PANEL_REFUSED :: "The app may not open files."

Files_State :: struct {
	// What the open panel was shown for.
	asked:     dui.File_Panel_Kind,
	files:     [dynamic]string,
	saved:     string,
	folder:    string,
	error:     string,
	answers:   int,
	cancelled: int,
	refused:   int,
}

Files_Model :: struct {
	using state: Files_State,
	open:        bool,
	shown:       int,
}

files_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Files_State)(data)
	if paths, closed := dui.file_panel_result(ui); closed {
		files_answer(state, paths, dui.file_panel_error(ui))
	}

	column := dui.Box {
		padding = dui.all(10),
		gap     = 8,
		width   = dui.grow(),
		height  = dui.grow(),
	}
	if dui.column(ui, column) {
		if dui.row(ui, {gap = 8}) {
			for label, kind in PANEL_LABELS {
				if !dui.button(ui, label).clicked do continue

				panel := dui.File_Panel {
					kind     = kind,
					multiple = kind == .Open,
				}
				if dui.show_file_panel(ui, panel) do state.asked = kind
			}
		}
		if state.error != "" do dui.text(ui, state.error)
		if state.saved != "" do dui.text(ui, state.saved)
		if state.folder != "" do dui.text(ui, state.folder)
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow(), gap = 4}) {
			closed_idx := -1
			for file, i in state.files {
				if dui.button(ui, file, {key = u64(i) + 1}).clicked do closed_idx = i
			}
			if closed_idx >= 0 do ordered_remove(&state.files, closed_idx)
		}
	}
}

files_answer :: proc(state: ^Files_State, paths: []string, error: string) {
	state.answers += 1
	state.error = strings.clone(error)
	if error != "" {
		state.refused += 1
		return
	}
	if len(paths) == 0 {
		state.cancelled += 1
		return
	}
	switch state.asked {
	case .Open:
		for path in paths do append(&state.files, strings.clone(path))
	case .Save:
		state.saved = strings.clone(paths[0])
	case .Folder:
		state.folder = strings.clone(paths[0])
	}
}

// What the user does in the panel: the paths, and whether they press the app's button again in the
// same frame as the answer comes in.
files_choice :: proc(
	kind: dui.File_Panel_Kind,
	value: int,
) -> (
	paths: []string,
	error: string,
	again: bool,
) {
	again = value / 8 % 4 == 0
	switch value % 8 {
	case 0, 1:
		return nil, "", again
	case 2:
		return nil, PANEL_REFUSED, again
	}
	start := value / 32 % len(PANEL_PATHS)
	path_count := 1
	if kind == .Open do path_count += value / 256 % (len(PANEL_PATHS) - start)
	return PANEL_PATHS[start:start + path_count], "", again
}

files_apply :: proc(run: ^Run, world: ^World, action: Action) {
	if !world.harness.panel_open do return

	paths, error, again := files_choice(world.harness.panel.kind, action.value)
	dt.file_panel_close(&world.harness, paths, error)
	if !again do return

	if node, ok := node_find(world, .Button, PANEL_LABELS[.Save]); ok {
		dui.input_a11y(&world.harness.ui, node.id, .Press)
	}
}

files_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Files_Model)(run.model)
	if action.kind == .App && model.open {
		paths, error, again := files_choice(model.asked, action.value)
		files_answer(model, paths, error)
		model.open = false
		switch {
		case error != "":
			count(run, "refused")
		case len(paths) == 0:
			count(run, "cancelled")
		case:
			count(run, PANEL_ANSWERED[model.asked])
		}
		if run.down do count(run, "answered during a press")
		if run.blurred do count(run, "answered in the background")

		_, can_press := node_find(fast(run), .Button, PANEL_LABELS[.Save])
		if again && can_press {
			files_ask(run, model, .Save)
			count(run, "asked again with the answer")
		}
	}
	if !effect.has_click do return

	for label, kind in PANEL_LABELS {
		if effect.clicks.label == label {
			files_ask(run, model, kind)
			return
		}
	}
	if is_file(effect.clicks) {
		ordered_remove(&model.files, files_place(run, effect.clicks))
		count(run, "files closed")
	}
}

// A file's button, not one of the app's or of the scroll bar.
is_file :: proc(node: dui.A11y_Node) -> bool {
	return node.role == .Button && slice.contains(PANEL_PATHS, node.label)
}

// The slow copy builds them all.
files_place :: proc(run: ^Run, wanted: dui.A11y_Node) -> int {
	place := 0
	for node in slow(run).harness.out.a11y {
		if node.id == wanted.id do break
		if is_file(node) do place += 1
	}
	return place
}

files_ask :: proc(run: ^Run, model: ^Files_Model, kind: dui.File_Panel_Kind) {
	if model.open {
		count(run, "asked while one is open")
		return
	}
	model.open = true
	model.asked = kind
	model.shown += 1
	count(run, "asked")
}

files_check :: proc(run: ^Run, world: ^World) {
	model := (^Files_Model)(run.model)
	state := (^Files_State)(world.state)
	harness := &world.harness
	check(
		run,
		harness.panels_shown == model.shown,
		"one panel at a time",
		"%d shown, not %d",
		harness.panels_shown,
		model.shown,
	)
	check(
		run,
		harness.panel_open == model.open,
		"one panel at a time",
		"open %v, not %v",
		harness.panel_open,
		model.open,
	)
	if model.open {
		check(
			run,
			harness.panel.kind == model.asked,
			"the panel is the one asked for",
			"%v, not %v",
			harness.panel.kind,
			model.asked,
		)
	}

	RULE :: "an answer goes once to whoever asked"
	check(
		run,
		state.answers == model.answers,
		RULE,
		"%d answers, not %d",
		state.answers,
		model.answers,
	)
	check(
		run,
		state.cancelled == model.cancelled,
		RULE,
		"%d cancelled, not %d",
		state.cancelled,
		model.cancelled,
	)
	check(
		run,
		state.refused == model.refused,
		RULE,
		"%d refused, not %d",
		state.refused,
		model.refused,
	)
	check(
		run,
		state.error == model.error,
		RULE,
		"the error is %q, not %q",
		state.error,
		model.error,
	)
	check(run, state.saved == model.saved, RULE, "saved to %q, not %q", state.saved, model.saved)
	check(
		run,
		state.folder == model.folder,
		RULE,
		"the folder is %q, not %q",
		state.folder,
		model.folder,
	)
	same_files := slice.equal(state.files[:], model.files[:])
	check(run, same_files, RULE, "the files are %v, not %v", state.files, model.files)
	if !world.slow || run.failed do return

	place := 0
	for node in harness.out.a11y {
		if !is_file(node) do continue

		same := place < len(model.files) && node.label == model.files[place]
		check(run, same, "every file is listed", "%q at place %d", node.label, place)
		place += 1
	}
	check(
		run,
		place == len(model.files),
		"every file is listed",
		"%d of %d",
		place,
		len(model.files),
	)
}
