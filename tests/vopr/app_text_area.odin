package vopr

import dui "../../dui"
import "core:strings"
import "core:unicode"
import "core:unicode/utf8"

// A text area against a plain string with a caret. Where layout decides (up, down, clicks, words)
// the model takes the caret the field reports, and checks only that it can be there.
TEXT_AREA := Scenario {
	name = "text_area",
	size = {360, 300},
	weights = #partial{
		.Wait = 2,
		.Move = 1,
		.Press = 2,
		.Click = 3,
		.Key = 12,
		.Type = 12,
		.Compose = 3,
		.Wheel = 1,
		.Resize = 1,
		.Blur = 1,
		.App = 1,
	},
	app = text_app,
	create = proc(config: Config) -> rawptr {
		return new(Text_State)
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Text_Model)
		model.known = true
		append(&model.history, "")
		return model
	},
	generate = text_generate,
	predict = text_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		state := (^Text_State)(world.state)
		strings.builder_reset(&state.text)
		strings.write_string(&state.text, TEXT_SET[action.value % len(TEXT_SET)])
	},
	check = text_check,
	minimums = {
		{"typed", 150},
		{"deleted", 42},
		{"moved", 11},
		{"selected", 48},
		{"undone", 16},
		{"redone", 1},
		{"pasted", 2},
		{"composed", 8},
	},
}

TEXT_SET := []string {
	"",
	"one\ntwo\n\nfour",
	"a long line that has to wrap a few times to fit in the field",
	"é👨‍👩‍👧x",
}

// Grapheme clusters of several runes, and pieces that join what is already there.
TEXT_TYPED := []string {
	"a",
	"b",
	" ",
	"Word",
	"two words",
	"́",
	"é",
	"日本",
	"👨‍👩‍👧",
	"👍",
	"שלום",
	"🏽",
	"🇪🇸",
	"🇪",
	"x\ny",
}

Text_State :: struct {
	text: strings.Builder,
	// How TEXT_FILE's area looks, which the app changes.
	look: int,
}

Text_Expect :: enum {
	// Text and selection are the model's.
	Same,
	// The text is the model's, and the field says where the caret went.
	Caret,
	// What was copied went back in: nothing may be lost, though its parts may come together.
	Repaste,
	// What an edit does is the field's to say: what is selected on a line of two directions is up to
	// the layout, and a text that comes twice from an input method goes in once.
	Adopt,
	Undo,
	Redo,
	// The field may have committed or dropped what an input method held.
	Commit,
}

Text_Model :: struct {
	text:         string,
	anchor:       int,
	head:         int,
	// Whether which end of the selection is the head is known.
	known:        bool,
	focused:      bool,
	marked:       string,
	// What was just committed by leaving it.
	committed:    string,
	// The last text typed was that again, which the field ignores.
	ignored:      bool,
	clip:         string,
	// It holds what was highlighted, which only the layout can tell.
	clip_bidi:    bool,
	// The last key copied this selection, so pasting it changes nothing.
	copied:       bool,
	expect:       Text_Expect,
	// What the app last wrote, until an edit comes.
	written:      bool,
	written_text: string,
	// Every text there has been; undo goes back in it and redo forward.
	history:      [dynamic]string,
	at:           int,
	// The app edits what is there, as TEXT_FILE's does.
	file:         bool,
	// The area is right-to-left, so any text in it has two directions.
	rtl:          bool,
}

text_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Text_State)(data)
	if dui.column(ui, {padding = dui.all(12), gap = 8, width = dui.grow(), height = dui.grow()}) {
		dui.text_area(
			ui,
			&state.text,
			{
				label = "Notes",
				rows = 4,
				max_rows = 8,
				width = dui.grow(),
				autofocus = true,
				no_drag = true,
				substitutions = .Off,
			},
		)
		dui.button(ui, "Done")
	}
}

text_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Text_Model)(run.model)
	rng := &run.rng
	if run.down || run.blurred do return {}, false

	primary := dui.Mod.Ctrl
	if run.config.platform == .Mac do primary = .Cmd
	if !model.focused {
		if rng_chance(rng, 60) {
			if node, ok := node_find(fast(run), .Text_Area, "Notes"); ok do return aimed_at(run, .Click, node), true
		}
		return {}, false
	}
	// An input method keeps the keys to itself while it composes.
	if model.marked != "" {
		switch rng_below(rng, 4) {
		case 0:
			return {kind = .Compose}, true
		case 1:
			return {
					kind = .Compose,
					text = rng_pick(rng, []string{"n", "に", "にほ", "日本"}),
				},
				true
		case 2:
			return {kind = .Type, text = rng_pick(rng, TEXT_TYPED)}, true
		}
		return {}, false
	}

	burst := rng_chance(rng, run.swarm.burst)
	switch rng_below(rng, 20) {
	case 0 ..< 6:
		return {kind = .Type, text = rng_pick(rng, TEXT_TYPED), burst = burst}, true
	case 6, 7:
		return {kind = .Key, key = rng_pick(rng, []dui.Key{.Backspace, .Delete}), burst = burst},
			true
	case 8:
		return {kind = .Key, key = .Z, mods = {primary}, burst = burst}, true
	case 9:
		return {kind = .Key, key = .Z, mods = {primary, .Shift}, burst = burst}, true
	case 10 ..< 14:
		key := rng_pick(
			rng,
			[]dui.Key{.Left, .Right, .Left, .Right, .Up, .Down, .Home, .End, .Page_Up, .Page_Down},
		)
		mods: dui.Mods
		if rng_chance(rng, 40) do mods += {.Shift}
		if rng_chance(rng, 20) do mods += {.Alt}
		return {kind = .Key, key = key, mods = mods, burst = burst}, true
	case 14, 15:
		key := rng_pick(rng, []dui.Key{.A, .C, .X, .V, .V})
		return {kind = .Key, key = key, mods = {primary}, burst = burst}, true
	case 16:
		return {kind = .Key, key = .Enter, burst = burst}, true
	}
	return {}, false
}

text_bidi :: proc(model: ^Text_Model) -> bool {
	if model.rtl do return true
	for char in model.text {
		if char >= 0x590 && char < 0x600 do return true
	}
	return false
}

text_lo_hi :: proc(model: ^Text_Model) -> (int, int) {
	return min(model.anchor, model.head), max(model.anchor, model.head)
}

text_replace :: proc(run: ^Run, model: ^Text_Model, lo, hi: int, insert: string) {
	if lo == hi && insert == "" do return
	if lo != hi && text_bidi(model) {
		model.expect = .Adopt
		return
	}

	model.text = strings.concatenate({model.text[:lo], insert, model.text[hi:]})
	model.anchor = lo + len(insert)
	model.head = model.anchor
	model.known = true
	text_remember(model)
}

// What the app writes is not the user's to undo. The field finds out at the next edit or undo, so
// a text written and then put back as it was goes unnoticed.
text_written :: proc(model: ^Text_Model) {
	if !model.written do return

	model.written = false
	if model.written_text == model.history[model.at] do return

	clear(&model.history)
	append(&model.history, model.written_text)
	model.at = 0
}

// An edit after an undo forgets what was undone.
text_remember :: proc(model: ^Text_Model) {
	text_written(model)
	resize(&model.history, model.at + 1)
	append(&model.history, model.text)
	model.at += 1
}

text_edges :: proc(text: string) -> map[int]bool {
	edges := make(map[int]bool, context.temp_allocator)
	edges[0] = true
	for at := 0; at < len(text); at = text_ahead(text, at) do edges[at] = true
	return edges
}

text_next :: proc(text: string, from, step: int) -> int {
	edges := text_edges(text)
	for at := from + step; at > 0 && at < len(text); at += step {
		if at in edges do return at
	}
	return clamp(from + step * len(text), 0, len(text))
}

text_ahead :: proc(text: string, from: int) -> int {
	if from >= len(text) || text[from] == '\n' do return min(from + 1, len(text))

	line_end := strings.index_byte(text[from:], '\n')
	if line_end < 0 do line_end = len(text) - from
	iterator := utf8.decode_grapheme_iterator_make(text[from:from + line_end])
	cluster, _, _ := utf8.decode_grapheme_iterate(&iterator)
	return from + len(cluster)
}

// A combining mark goes alone, as on macOS, unless it is part of an emoji.
text_back :: proc(text: string, from: int) -> int {
	start := text_next(text, from, -1)
	cluster := text[start:from]
	last, size := utf8.decode_last_rune_in_string(cluster)
	emoji := strings.contains_rune(cluster, 0x200d)
	if size < len(cluster) && unicode.is_nonspacing_mark(last) && !emoji do return from - size
	return start
}

text_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Text_Model)(run.model)
	model.expect = .Same
	model.ignored = false
	node, focused := node_focused(fast(run))
	model.focused = focused && node.role == .Text_Area
	if !model.focused && action.kind != .App {
		model.expect = .Caret
		return
	}

	if action.kind != .Key do model.copied = false
	lo, hi := text_lo_hi(model)
	#partial switch action.kind {
	case .Type:
		if action.text == model.committed {
			model.committed = ""
			model.ignored = true
			model.expect = .Adopt
			break
		}
		text_replace(run, model, lo, hi, action.text)
		model.marked = ""
		count(run, "typed")
	case .Compose:
		model.marked = action.text
		model.committed = ""
		count(run, "composed")
	case .Key:
		text_key(run, model, action)
	case .App:
		model.expect = .Caret
		text := TEXT_SET[action.value % len(TEXT_SET)]
		if model.file {
			text = strings.clone(text_file_write(model.text, action.value), run.allocator)
			if text_file_looks(action.value) do model.rtl = text_file_rtl(action.value)
		}
		if text == model.text do break

		model.text = text
		model.written = true
		model.written_text = text
	case .Press, .Move, .Release, .Click, .Cancel, .Activate, .Blur:
		model.expect = .Caret
		if model.marked != "" do model.expect = .Commit
	case .Wheel, .Resize, .Wait:
		// A drag goes on as what is under the pointer moves.
		if run.down do model.expect = .Caret
	}
	if run.down && model.expect == .Same {
		// The selection follows the pointer until the very moment of the edit.
		model.expect = .Caret
		if action.kind == .Type || action.kind == .Key do model.expect = .Adopt
	}
}

text_key :: proc(run: ^Run, model: ^Text_Model, action: Action) {
	if model.marked != "" {
		model.expect = .Commit
		return
	}

	primary := dui.Mod.Ctrl
	if run.config.platform == .Mac do primary = .Cmd
	lo, hi := text_lo_hi(model)
	if action.key != .V && action.key != .C do model.copied = false
	shift := .Shift in action.mods
	plain := action.mods - {.Shift} == {}
	#partial switch action.key {
	case .Backspace:
		if lo == hi do lo = text_back(model.text, lo)
		text_replace(run, model, lo, hi, "")
		count(run, "deleted")
	case .Delete:
		if lo == hi do hi = text_ahead(model.text, hi)
		text_replace(run, model, lo, hi, "")
		count(run, "deleted")
	case .Enter:
		if plain do text_replace(run, model, lo, hi, "\n")
	case .Left, .Right:
		step := 1
		if action.key == .Left do step = -1
		if !plain || (shift && !model.known) || text_bidi(model) {
			model.expect = .Caret
			break
		}
		// Typing next to half a flag leaves the caret inside a pair.
		if model.head not_in text_edges(model.text) {
			model.expect = .Caret
			break
		}
		count(run, "moved")
		if shift {
			model.head = text_next(model.text, model.head, step)
			count(run, "selected")
			break
		}
		if lo != hi {
			model.head = hi
			if step < 0 do model.head = lo
		} else {
			model.head = text_next(model.text, model.head, step)
		}
		model.anchor = model.head
		model.known = true
	case .Up, .Down, .Home, .End, .Page_Up, .Page_Down, .Tab, .Escape, .Space:
		model.expect = .Caret
	case .A, .C, .X, .V, .Z:
		copied := model.copied
		model.copied = false
		if primary not_in action.mods do break

		#partial switch action.key {
		case .A:
			model.anchor = 0
			model.head = len(model.text)
			model.known = true
			count(run, "selected")
		case .C:
			if lo == hi do break
			model.clip = model.text[lo:hi]
			model.clip_bidi = text_bidi(model)
			model.copied = true
		case .X:
			if lo == hi do break
			model.clip = model.text[lo:hi]
			model.clip_bidi = text_bidi(model)
			text_replace(run, model, lo, hi, "")
		case .V:
			if model.clip == "" do break
			if copied && text_bidi(model) && lo != hi {
				model.expect = .Repaste
				break
			}
			// Pasted text comes in with plain newlines.
			pasted, _ := strings.replace_all(model.clip, "\r\n", "\n", run.allocator)
			pasted, _ = strings.replace_all(pasted, "\r", "\n", run.allocator)
			text_replace(run, model, lo, hi, pasted)
			count(run, "pasted")
		case .Z:
			model.expect = .Undo
			if shift do model.expect = .Redo
		}
	}
}

text_check :: proc(run: ^Run, world: ^World) {
	model := (^Text_Model)(run.model)
	state := (^Text_State)(world.state)
	text := strings.to_string(state.text)
	node, has_node := node_find(world, .Text_Area, "Notes")

	switch model.expect {
	case .Same, .Caret:
	case .Commit:
		// Either way, what was not held stays.
		lo, hi := text_lo_hi(model)
		committed := strings.concatenate(
			{model.text[:lo], model.marked, model.text[hi:]},
			run.allocator,
		)
		if node.marked == "" {
			parts := lo != hi && text_bidi(model)
			if parts || (text == committed && text != model.text) {
				// Dropped, it changed nothing, so what was undone can still be redone.
				changed := text != model.text
				model.text = strings.clone(text, run.allocator)
				model.committed = model.marked
				if changed do text_remember(model)
			} else if text == committed {
				// What it held put back what it took: committed or dropped, the text is the same,
				// and if committed, the input method's copy of it goes unused.
				model.committed = model.marked
			}
			model.marked = ""
		}
		model.expect = .Caret
	case .Repaste:
		// What went back in has plain newlines.
		plain, _ := strings.replace_all(model.text, "\r\n", "\n", run.allocator)
		kept := len(text) >= len(plain) && len(text) <= len(model.text)
		check(
			run,
			kept,
			"pasting what was just copied loses nothing",
			"%q after %q",
			text,
			model.text,
		)
		model.text = strings.clone(text, run.allocator)
		text_remember(model)
		model.expect = .Caret
	case .Adopt:
		model.text = strings.clone(text, run.allocator)
		text_remember(model)
		model.expect = .Caret
	case .Undo:
		text_written(model)
		model.known = false
		found := model.at == 0 && text == model.text
		for at := model.at - 1; at >= 0 && !found; at -= 1 {
			if model.history[at] != text do continue
			found = true
			model.at = at
			count(run, "undone")
		}
		check(run, found, "undo goes back to a text there was", "%q after %q", text, model.text)
		model.text = strings.clone(text, run.allocator)
		model.expect = .Caret
	case .Redo:
		text_written(model)
		model.known = false
		found := false
		for at := model.at + 1; at < len(model.history) && !found; at += 1 {
			if model.history[at] != text do continue
			found = true
			model.at = at
			count(run, "redone")
		}
		found ||= text == model.text
		check(run, found, "redo goes forward to a text there was", "%q after %q", text, model.text)
		model.text = strings.clone(text, run.allocator)
		model.expect = .Caret
	}
	if run.failed do return

	if model.clip_bidi {
		model.clip = strings.clone(string(world.harness.clip[:]), run.allocator)
		model.clip_bidi = false
	}

	RULE :: "the text matches the model"
	check(run, text == model.text, RULE, "%q, not %q", text, model.text)
	if !has_node || run.failed do return

	start := int(node.sel_start)
	end := int(node.sel_end)
	check(run, node.value == text, "the field shows its text", "%q, not %q", node.value, text)
	check(
		run,
		node.marked == model.marked,
		"the field shows what is composed",
		"%q, not %q",
		node.marked,
		model.marked,
	)

	in_text := 0 <= start && start <= end && end <= len(text)
	check(
		run,
		in_text,
		"the selection is inside the text",
		"%d to %d of %d",
		start,
		end,
		len(text),
	)
	if run.failed do return

	if model.expect == .Caret {
		lo, hi := text_lo_hi(model)
		if start != lo || end != hi {
			model.known = start == end
			model.anchor = start
			model.head = end
		}
		if start == end do model.known = true
		if start != end do count(run, "selected")
		model.expect = .Same
	}
	lo, hi := text_lo_hi(model)
	check(
		run,
		start == lo && end == hi,
		"the caret matches the model",
		"%d to %d, not %d to %d, in %q",
		start,
		end,
		lo,
		hi,
		text,
	)
	on_edges := rune_edge(text, start) && rune_edge(text, end)
	check(run, on_edges, "the caret is between characters", "%d to %d in %q", start, end, text)
	text_check_caret(run, world, node)
}

rune_edge :: proc(text: string, at: int) -> bool {
	return at == len(text) || utf8.rune_start(text[at])
}

// The caret is where the input method's window goes, and typing must keep it in view.
text_check_caret :: proc(run: ^Run, world: ^World, node: dui.A11y_Node) {
	#partial switch run.last.kind {
	case .Type, .Key, .Compose:
	case:
		return
	}
	if run.last.mods - {.Shift} != {} do return

	#partial switch run.last.key {
	case .None, .Left, .Right, .Up, .Down, .Enter, .Backspace, .Delete:
	case:
		// On macOS the likes of Page Up scroll and leave the caret where it is.
		return
	}

	model := (^Text_Model)(run.model)
	if model.ignored do return

	ime := world.harness.out.ime
	if !ime.active || !model.focused || .Focused not_in node.states do return

	// Spaces at the end of a line hang past it, and the caret with them.
	y := ime.rect.y + ime.rect.h / 2
	in_view := y >= node.rect.y - 1 && y <= node.rect.y + node.rect.h + 1
	tall_enough := node.rect.h >= 60
	in_window := node.rect.y + node.rect.h < world.harness.size.y - 1
	check(
		run,
		in_view || !tall_enough || !in_window,
		"typing keeps the caret in view",
		"%v is outside %v",
		ime.rect,
		node.rect,
	)
}
