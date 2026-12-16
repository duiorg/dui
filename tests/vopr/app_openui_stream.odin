package vopr

import dui "../../dui"
import "core:fmt"
import "core:strconv"
import "core:strings"

// A UI that a model writes while the user is already in it, cut anywhere as it streams in. Parts
// work as soon as they are whole and keep what was put in them, and the next reply's parts never
// take a press or a text meant for this one's.
OPENUI_STREAM := Scenario {
	name = "openui_stream",
	size = {400, 340},
	slack = PIXEL,
	weights = #partial{
		.Wait = 1,
		.Move = 2,
		.Press = 5,
		.Click = 8,
		.Key = 3,
		.Type = 5,
		.Compose = 1,
		.Wheel = 2,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 3,
		.App = 16,
	},
	app = stream_app,
	create = proc(config: Config) -> rawptr {
		state := new(Stream_State)
		state.text = stream_make(0).text
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Stream_Model)
		model.reply = stream_make(0)
		return model
	},
	generate = stream_generate,
	predict = stream_predict,
	apply = stream_apply,
	sync = sizes_follow,
	check = stream_check,
	minimums = {
		{"replies", 59},
		{"pressed", 18},
		{"checked", 5},
		{"typed", 6},
		{"used while it streams", 21},
		{"grew with focus in it", 59},
		{"replaced with focus in it", 7},
		{"replaced during a press", 1},
		{"text half written", 40},
	},
}

STREAM_MAX_PARTS :: 24
STREAM_WORDS := []string {
	"Pick a size",
	"日本 tea",
	"for 👨‍👩‍👧",
	"café",
	"שלום",
	"and then some more of it",
}

Part_Kind :: enum u8 {
	Card,
	Text,
	Field,
	Check,
	Button,
	End,
}

PART_NAMES := [Part_Kind]string {
	.Card   = "card",
	.Text   = "text",
	.Field  = "field",
	.Check  = "check",
	.Button = "button",
	.End    = "end",
}

Part :: struct {
	kind:  Part_Kind,
	label: string,
	// Where its line starts in the reply, and where the next one does.
	start: int,
	end:   int,
}

Reply :: struct {
	text:  string,
	parts: []Part,
}

Stream_Press :: struct {
	reply: int,
	part:  int,
}

Stream_State :: struct {
	reply:    int,
	text:     string,
	received: int,
	checked:  [STREAM_MAX_PARTS]bool,
	presses:  [dynamic]Stream_Press,
}

Stream_Model :: struct {
	reply_idx: int,
	reply:     Reply,
	received:  int,
	checked:   [STREAM_MAX_PARTS]bool,
	presses:   [dynamic]Stream_Press,
	texts:     [STREAM_MAX_PARTS]string,
	// The field whose text this step may change; typing is the text_area scenario's to check.
	typing:    int,
	// The part that had focus when more came in.
	focused:   string,
}

// One reply, the same wherever it is asked for. Labels end in the reply and the part they are of.
stream_make :: proc(reply: int) -> Reply {
	rng := Rng{u64(reply) * 7919 + 11}
	parts := make([dynamic]Part)
	out := strings.builder_make()
	open := false
	wanted := rng_range(&rng, 4, STREAM_MAX_PARTS - 2)
	for part_idx in 0 ..= wanted {
		kind := Part_Kind(rng_weighted(&rng, []int{2, 3, 2, 2, 4, 2}))
		if kind == .End && !open do kind = .Button
		if kind == .Card && open do kind = .End
		if part_idx == wanted {
			if !open do break
			kind = .End
		}
		if kind == .Card do open = true
		if kind == .End do open = false

		start := strings.builder_len(out)
		label := fmt.aprintf("%s %d-%d", rng_pick(&rng, STREAM_WORDS), reply, part_idx)
		if kind == .End do label = ""
		strings.write_string(&out, PART_NAMES[kind])
		if label != "" {
			strings.write_byte(&out, ' ')
			strings.write_string(&out, label)
		}
		strings.write_byte(&out, '\n')
		append(&parts, Part{kind, label, start, strings.builder_len(out)})
	}
	return {strings.to_string(out), parts[:]}
}

stream_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Stream_State)(data)
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Ask again").clicked do stream_next(state)
			if state.received < len(state.text) do dui.text(ui, "Writing")
		}
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
			reply := dui.Box {
				key   = u64(state.reply) + 1,
				width = dui.grow(),
				gap   = 6,
			}
			if dui.column(ui, reply) do stream_parts(ui, state)
		}
	}
}

stream_next :: proc(state: ^Stream_State) {
	state.reply += 1
	state.text = stream_make(state.reply).text
	state.received = 0
	state.checked = {}
}

stream_parts :: proc(ui: ^dui.UI, state: ^Stream_State) {
	rest := state.text[:state.received]
	part_idx := 0
	for len(rest) > 0 {
		card := strings.has_prefix(rest, "card ")
		size := stream_block(rest)
		block := rest[:size]
		rest = rest[size:]
		if !card {
			stream_line(ui, state, block, part_idx)
			part_idx += 1
			continue
		}

		box := dui.Box {
			key     = u64(part_idx) + 1,
			width   = dui.grow(),
			gap     = 6,
			padding = dui.all(8),
			fill    = {240, 240, 245, 255},
		}
		inputs := strings.contains(block, "\nfield ") || strings.contains(block, "\ncheck ")
		hash := dui.hash_string(block)
		// What the user puts in is not in the hash.
		if inputs do hash = dui.mix(hash, u64(ui.frame))
		if dui.memo(ui, hash, box) do stream_card(ui, state, block, part_idx)
		part_idx += strings.count(block, "\n")
	}
}

// How long the line at the start is, or the card with all that is in it so far.
stream_block :: proc(text: string) -> int {
	ending := "\n"
	if strings.has_prefix(text, "card ") do ending = "\nend\n"
	end := strings.index(text, ending)
	if end < 0 do return len(text)
	return end + len(ending)
}

stream_card :: proc(ui: ^dui.UI, state: ^Stream_State, block: string, first: int) {
	rest := block
	part_idx := first
	for len(rest) > 0 {
		size := strings.index_byte(rest, '\n') + 1
		if size == 0 do size = len(rest)
		stream_line(ui, state, rest[:size], part_idx)
		rest = rest[size:]
		part_idx += 1
	}
}

stream_line :: proc(ui: ^dui.UI, state: ^Stream_State, line: string, part_idx: int) {
	whole := strings.has_suffix(line, "\n")
	name, _, label := strings.partition(strings.trim_suffix(line, "\n"), " ")
	// Text shows as it is written; anything else has to be whole to be of use.
	if !whole && name != "text" do return

	key := u64(part_idx) + 1
	switch name {
	case "card":
		dui.text(ui, label, {key = key, nowrap = true, weight = .Bold})
	case "text":
		dui.text(ui, label, {key = key, nowrap = true})
	case "field":
		if dui.box(ui, {key = key, width = dui.grow()}) {
			text := dui.state(ui, strings.Builder)
			dui.field(ui, text, {label = label, width = dui.grow(), no_drag = true})
		}
	case "check":
		dui.checkbox(ui, label, &state.checked[part_idx], {key = key})
	case "button":
		if dui.button(ui, label, {key = key}).clicked {
			append(&state.presses, Stream_Press{state.reply, part_idx})
		}
	}
}

stream_generate :: proc(run: ^Run) -> (Action, bool) {
	rng := &run.rng
	if rng_chance(rng, 35) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if run.down || run.blurred || !rng_chance(rng, 25) do return {}, false

	// Asking again would otherwise be most of what happens.
	node, focused := node_focused(fast(run))
	if focused && node.role == .Text_Field && rng_chance(rng, 70) {
		return {kind = .Type, text = rng_pick(rng, TEXTS)}, true
	}
	role := rng_pick(rng, []dui.Role{.Text_Field, .Checkbox, .Button})
	target, ok := target_pick(run, role)
	if !ok do return {}, false
	return aimed_at(run, .Click, target), true
}

// How much more of the reply an App action brings; -1 when another reply takes its place.
stream_more :: proc(received, size, value: int) -> int {
	if value % 32 == 0 || (received == size && value % 4 == 0) do return -1
	if value % 16 == 1 do return size - received
	return min(1 + value / 16 % 40, size - received)
}

stream_apply :: proc(run: ^Run, world: ^World, action: Action) {
	state := (^Stream_State)(world.state)
	more := stream_more(state.received, len(state.text), action.value)
	if more < 0 {
		stream_next(state)
	} else {
		state.received += more
	}
}

stream_model_next :: proc(run: ^Run, model: ^Stream_Model) {
	model.reply_idx += 1
	model.reply = stream_make(model.reply_idx)
	model.received = 0
	model.checked = {}
	model.texts = {}
	model.typing = -1
	count(run, "replies")
}

stream_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Stream_Model)(run.model)
	model.focused = ""
	model.typing = -1
	node, focused := node_focused(fast(run))
	_, focused_idx, focused_part := stream_part_of(node.label)
	if focused && focused_part && node.role == .Text_Field {
		#partial switch action.kind {
		case .Type, .Compose, .Key:
			model.typing = focused_idx
			count(run, "typed")
		case:
			// Whatever takes focus away also commits what an input method holds.
			if composing(fast(run)) do model.typing = focused_idx
		}
	}

	if action.kind == .App {
		more := stream_more(model.received, len(model.reply.text), action.value)
		if more < 0 {
			pressed, _ := node_by_id(slow(run), run.press)
			if _, _, ok := stream_part_of(pressed.label); ok do count(run, "replaced during a press")
			if focused_part do count(run, "replaced with focus in it")
			stream_model_next(run, model)
		} else {
			model.received += more
			if focused && focused_part && more > 0 {
				model.focused = strings.clone(node.label)
				count(run, "grew with focus in it")
			}
		}
	}
	if !effect.has_click do return

	if effect.clicks.label == "Ask again" {
		stream_model_next(run, model)
		return
	}
	_, part_idx, ok := stream_part_of(effect.clicks.label)
	if !ok do return

	if model.received < len(model.reply.text) do count(run, "used while it streams")
	#partial switch effect.clicks.role {
	case .Button:
		append(&model.presses, Stream_Press{model.reply_idx, part_idx})
		count(run, "pressed")
	case .Checkbox:
		model.checked[part_idx] = !model.checked[part_idx]
		count(run, "checked")
	}
}

// The reply and the part a label ends in.
stream_part_of :: proc(label: string) -> (reply, part: int, ok: bool) {
	tail := label[strings.last_index_byte(label, ' ') + 1:]
	dash := strings.index_byte(tail, '-')
	if dash < 0 do return 0, 0, false

	reply_ok, part_ok: bool
	reply, reply_ok = strconv.parse_int(tail[:dash])
	part, part_ok = strconv.parse_int(tail[dash + 1:])
	return reply, part, reply_ok && part_ok
}

stream_check :: proc(run: ^Run, world: ^World) {
	model := (^Stream_Model)(run.model)
	state := (^Stream_State)(world.state)
	same := state.reply == model.reply_idx && state.received == model.received
	check(
		run,
		same,
		"the reply is the last one asked for",
		"%d at %d, not %d at %d",
		state.reply,
		state.received,
		model.reply_idx,
		model.received,
	)

	RULE :: "a press reaches the part it was for"
	check(
		run,
		len(state.presses) == len(model.presses),
		RULE,
		"%d, not %d",
		len(state.presses),
		len(model.presses),
	)
	if run.failed do return

	if len(state.presses) > 0 {
		last := len(state.presses) - 1
		check(
			run,
			state.presses[last] == model.presses[last],
			RULE,
			"%v, not %v",
			state.presses[last],
			model.presses[last],
		)
	}
	check(
		run,
		state.checked == model.checked,
		RULE,
		"checked %v, not %v",
		state.checked,
		model.checked,
	)
	if model.focused != "" {
		node, _ := node_focused(world)
		check(
			run,
			node.label == model.focused,
			"focus stays as more comes in",
			"%q, not %q",
			node.label,
			model.focused,
		)
	}

	seen := 0
	for node in world.harness.out.a11y {
		#partial switch node.role {
		case .Button, .Checkbox, .Text_Field:
		case:
			continue
		}
		reply, part_idx, ok := stream_part_of(node.label)
		if !ok do continue

		seen += 1
		right := reply == model.reply_idx && part_idx < len(model.reply.parts)
		check(
			run,
			right,
			"only this reply's parts show",
			"%q in reply %d",
			node.label,
			model.reply_idx,
		)
		if run.failed do return

		part := model.reply.parts[part_idx]
		right = part.label == node.label && part.end <= model.received
		check(
			run,
			right,
			"a part shows once it's whole",
			"%q at %d of %v",
			node.label,
			model.received,
			part,
		)
		if node.role != .Text_Field || node.marked != "" do continue

		if part_idx == model.typing {
			model.texts[part_idx] = strings.clone(node.value, run.allocator)
		}
		wanted := model.texts[part_idx]
		check(
			run,
			node.value == wanted,
			"a field keeps its text",
			"%q holds %q, not %q",
			node.label,
			node.value,
			wanted,
		)
	}
	if !world.slow || run.failed do return

	whole := 0
	for part in model.reply.parts {
		#partial switch part.kind {
		case .Field, .Check, .Button:
			if part.end <= model.received do whole += 1
		}
	}
	check(run, seen == whole, "a part shows once it's whole", "%d of %d", seen, whole)
	stream_check_text(run, world, model)
}

// The text being written shows as far as it has come.
stream_check_text :: proc(run: ^Run, world: ^World, model: ^Stream_Model) {
	for part in model.reply.parts {
		written := model.received > part.start + len("text ") && model.received < part.end
		if part.kind != .Text || !written do continue

		wanted := model.reply.text[part.start + len("text "):model.received]
		found := false
		for node in world.harness.out.a11y {
			if node.role == .Static_Text && node.label == wanted do found = true
		}
		check(run, found, "text shows as it is written", "no %q", wanted)
		count(run, "text half written")
	}
}
