package sy_214_doc

import "core:os"
import "core:strings"
import "libs:dui"

State :: struct {
	notes:     strings.Builder,
	saved:     string,
	path:      string,
	asking:    bool,
	outside:   bool,
	started:   bool,
	clipboard: string,
}

open_doc :: proc(state: ^State, path: string) {
	data, _ := os.read_entire_file(path, context.allocator)

	old_path := state.path
	state.path = strings.clone(path)
	delete(old_path)

	strings.builder_reset(&state.notes)
	strings.write_string(&state.notes, string(data))

	delete(state.saved)
	state.saved = string(data)
	state.outside = false
}

save :: proc(ui: ^dui.Context, state: ^State) {
	text := strings.to_string(state.notes)
	if state.path != "" && !dui.document_save(ui, transmute([]u8)text) {
		return
	}

	delete(state.saved)
	state.saved = strings.clone(text)
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if !state.started {
		dui.keep_text(ui, "notes", &state.notes)
		state.started = true
	}

	if text, changed := dui.clipboard_changed(ui); changed {
		delete(state.clipboard)
		state.clipboard = strings.clone(text)
	}

	for path in dui.opened_files(ui) {
		open_doc(state, path)
	}

	edited := strings.to_string(state.notes) != state.saved
	switch dui.document(ui, state.path, edited, autosave = true) {
	case .None:
	case .Moved:
		delete(state.path)
		state.path = strings.clone(dui.document_path(ui))
	case .Modified, .Deleted:
		state.outside = true
	case .Autosave:
		save(ui, state)
	}

	if dui.close_requested(ui) {
		state.asking = true
	}
	if dui.app_command(ui, .Save) {
		save(ui, state)
	}

	edited = strings.to_string(state.notes) != state.saved
	if edited {
		dui.keep_text(ui, "notes", &state.notes)
	} else {
		dui.forget_text(ui, "notes")
	}

	name := "Untitled"
	if state.path != "" {
		_, name = os.split_path(state.path)
	}

	if dui.column(ui, {padding = dui.all(12), gap = 10, width = dui.grow(), height = dui.grow()}) {
		document_label := strings.concatenate({"Document: ", name}, context.temp_allocator)
		dui.text(ui, document_label)
		edited_label := "Edited: no"
		if edited {
			edited_label = "Edited: yes"
		}
		dui.text(ui, edited_label)
		if state.outside {
			if dui.row(ui, {gap = 8}) {
				dui.text(ui, "The file changed on disk.")
				if dui.button(ui, "Reload").clicked {
					open_doc(state, state.path)
				}
			}
		}
		dui.field(ui, &state.notes, {label = "Notes", width = dui.grow()})
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Save").clicked {
				save(ui, state)
			}
			if dui.button(ui, "Revert").clicked {
				text := strings.clone(state.saved, context.temp_allocator)
				strings.builder_reset(&state.notes)
				strings.write_string(&state.notes, text)
			}
		}
	}

	if dui.dialog(
		ui,
		&state.asking,
		{title = "Save changes?", description = "Your changes are lost if you don't save them."},
	) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Don't Save").clicked {
				state.asking = false
				dui.forget_text(ui, "notes")
				dui.close_window(ui)
			}
			if dui.button(ui, "Cancel").clicked {
				state.asking = false
			}
			if dui.button(ui, "Save").clicked {
				state.asking = false
				save(ui, state)
				dui.close_window(ui)
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "sy-214-doc", size = {520, 380}, restore = true}, app, &state)
}
