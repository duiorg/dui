package vopr

import dui "../../dui"
import "core:strings"
import "core:unicode/utf8"

// A paragraph of rich text in mixed styles and scripts, Hebrew and Arabic among English, which
// wraps as the window narrows, in a box whose text can be selected, beside a colour editor for its
// highlight. Buttons and a server add, take out, restyle and reverse its spans and turn the
// paragraph right to left. What it reads out is the app's text, and every line of it stays in its
// box.
RICH := Scenario {
	name = "rich",
	size = {560, 460},
	steps = 110,
	weights = #partial{
		.Wait = 2,
		.Move = 3,
		.Press = 3,
		.Release = 2,
		.Click = 8,
		.Key = 4,
		.Resize = 4,
		.Blur = 1,
		.A11y_Press = 3,
		.A11y_Set = 2,
		.App = 4,
	},
	keys = {.Tab, .Enter, .Space, .Left, .Right, .Up, .Down, .Home, .End},
	app = rich_app,
	create = proc(config: Config) -> rawptr {
		state := new(Rich_State)
		for word in RICH_WORDS[:5] do append(&state.spans, Rich_Span{word, .Plain})
		state.highlight = RICH_SWATCHES[0].color
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Rich_Model)
	},
	generate = rich_generate,
	predict = rich_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		rich_change((^Rich_State)(world.state), action.value)
	},
	check = rich_check,
	minimums = {
		{"spans added", 51},
		{"paragraphs checked", 435},
		{"swatches picked", 30},
	},
}

RICH_MAX :: 14
RICH_WORDS := []string {
	"The ",
	"quick ",
	"brown fox ",
	"jumps over ",
	"the lazy dog. ",
	"שלום עולם ",
	"مرحبا بالعالم ",
	"2024 ",
	"naïve café ",
	"日本語 ",
	"x = f(42) ",
}
RICH_SWATCHES := []dui.Swatch {
	{"Yellow", {254, 240, 138, 255}},
	{"Mint", {187, 247, 208, 255}},
	{"Sky", {186, 230, 253, 255}},
}

Rich_Kind :: enum u8 {
	Plain,
	Bold,
	Italic,
	Mono,
	Marked,
	Linked,
}

Rich_Span :: struct {
	text: string,
	kind: Rich_Kind,
}

Rich_State :: struct {
	spans:     [dynamic]Rich_Span,
	rtl:       bool,
	highlight: dui.Color,
	added:     int,
}

Rich_Model :: struct {
	// The text the step should leave, when a button said.
	text:   string,
	has:    bool,
	swatch: string,
}

rich_text :: proc(state: ^Rich_State) -> string {
	out := strings.builder_make(context.temp_allocator)
	for span in state.spans do strings.write_string(&out, span.text)
	return strings.to_string(out)
}

rich_add :: proc(state: ^Rich_State, word: string, kind: Rich_Kind, at: int) {
	if len(state.spans) >= RICH_MAX do return
	inject_at(&state.spans, clamp(at, 0, len(state.spans)), Rich_Span{word, kind})
}

rich_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rich_State)(data)
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 6, wrap = true, row_gap = 6, width = dui.grow(), align = .Center}) {
			if dui.button(ui, "Add Hebrew", {size = .Small}).clicked do rich_add(state, RICH_WORDS[5], .Bold, len(state.spans))
			if dui.button(ui, "Add Arabic", {size = .Small}).clicked do rich_add(state, RICH_WORDS[6], .Marked, 0)
			if dui.button(ui, "Add code", {size = .Small}).clicked do rich_add(state, RICH_WORDS[10], .Mono, len(state.spans) / 2)
			if dui.button(ui, "Remove last", {size = .Small}).clicked && len(state.spans) > 0 {
				pop(&state.spans)
			}
			if dui.button(ui, "Reverse", {size = .Small}).clicked {
				count := len(state.spans)
				for i in 0 ..< count / 2 {
					state.spans[i], state.spans[count - 1 - i] =
						state.spans[count - 1 - i], state.spans[i]
				}
			}
			dui.checkbox(ui, "Right to left", &state.rtl)
		}

		if dui.row(ui, {gap = 10, width = dui.grow(), height = dui.grow()}) {
			story := dui.Box {
				width        = dui.grow(),
				height       = dui.grow(),
				padding      = dui.all(10),
				border       = {212, 212, 216, 255},
				border_width = 1,
				radius       = 8,
				select_text  = true,
				clip         = true,
				role         = .Article,
				label        = "Story",
			}
			if dui.box(ui, story) {
				spans := make([]dui.Span, len(state.spans), context.temp_allocator)
				for span, i in state.spans {
					spans[i] = rich_span(state, span)
				}
				dir := dui.Text_Dir.LTR
				if state.rtl do dir = .RTL
				dui.rich_text(ui, spans, {dir = dir, width = dui.grow()})
			}
			if dui.column(ui, {gap = 6, width = dui.fixed(180)}) {
				dui.label(ui, "Highlight")
				dui.color_editor(
					ui,
					&state.highlight,
					{swatches = RICH_SWATCHES, width = 170, height = 90, no_alpha = true},
				)
			}
		}
	}
}

rich_span :: proc(state: ^Rich_State, span: Rich_Span) -> dui.Span {
	out := dui.Span {
		text = span.text,
	}
	switch span.kind {
	case .Plain:
	case .Bold:
		out.style.weight = .Bold
	case .Italic:
		out.style.italic = true
	case .Mono:
		out.style.mono = true
		out.fill = {244, 244, 245, 255}
	case .Marked:
		out.fill = state.highlight
	case .Linked:
		out.underline = {37, 99, 235, 255}
		out.style.color = {37, 99, 235, 255}
	}
	return out
}

rich_change :: proc(state: ^Rich_State, value: int) {
	pick := value / 8
	switch value % 8 {
	case 0, 1:
		rich_add(
			state,
			RICH_WORDS[pick % len(RICH_WORDS)],
			Rich_Kind(pick / 11 % len(Rich_Kind)),
			pick / 3 % (len(state.spans) + 1),
		)
		state.added += 1
	case 2:
		if len(state.spans) > 0 do ordered_remove(&state.spans, pick % len(state.spans))
	case 3, 4:
		if len(state.spans) > 0 do state.spans[pick % len(state.spans)].kind = Rich_Kind(pick / 7 % len(Rich_Kind))
	case 5:
		state.rtl = !state.rtl
	case 6:
		if len(state.spans) < 2 do break
		from := pick % len(state.spans)
		span := state.spans[from]
		ordered_remove(&state.spans, from)
		inject_at(&state.spans, pick / 5 % (len(state.spans) + 1), span)
	case 7:
		state.highlight = RICH_SWATCHES[pick % len(RICH_SWATCHES)].color
	}
}

rich_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	if rng_chance(rng, 8) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if rng_chance(rng, 15) {
		role := rng_pick(rng, []dui.Role{.Button, .Button, .Option, .Checkbox})
		node, ok := target_pick(run, role)
		if ok do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

rich_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Rich_Model)(run.model)
	model^ = {}
	world := fast(run)
	if !effect.has_click || popup_open(world) do return

	state := (^Rich_State)(world.state)
	text := rich_text(state)
	clicked := effect.clicks
	#partial switch clicked.role {
	case .Option:
		// A drag in the editor goes on setting the colour it holds.
		if run.down do return
		model.swatch = strings.clone(clicked.label)
		count(run, "swatches picked")
	case .Button:
		full := len(state.spans) >= RICH_MAX
		switch clicked.label {
		case "Add Hebrew":
			model.text = text
			if !full do model.text = strings.concatenate({text, RICH_WORDS[5]})
		case "Add Arabic":
			model.text = text
			if !full do model.text = strings.concatenate({RICH_WORDS[6], text})
		case "Remove last":
			model.text = text
			if len(state.spans) > 0 do model.text = text[:len(text) - len(state.spans[len(state.spans) - 1].text)]
		case:
			return
		}
		model.text = strings.clone(model.text)
		model.has = true
		count(run, "spans added")
	}
}

// The runes of a text that show, leaving out spaces.
rich_runes :: proc(text: string) -> int {
	runes := 0
	for r in text {
		if r != ' ' && r != '\n' do runes += 1
	}
	return runes
}

rich_check :: proc(run: ^Run, world: ^World) {
	state := (^Rich_State)(world.state)
	model := (^Rich_Model)(run.model)
	text := rich_text(state)

	if model.has {
		check(
			run,
			text == model.text,
			"a click does what it says",
			"the text is %q, not %q",
			text,
			model.text,
		)
	}
	if model.swatch != "" {
		for swatch in RICH_SWATCHES {
			if swatch.name == model.swatch {
				check(
					run,
					state.highlight == swatch.color,
					"a click does what it says",
					"the highlight is %v, not %s",
					state.highlight,
					swatch.name,
				)
			}
		}
	}
	if run.failed do return

	SHOWN :: "the story shows the app's text"
	for swatch in nodes_inside(world, .Listbox, "Swatches", .Option) {
		wanted := false
		for known in RICH_SWATCHES {
			if known.name == swatch.label do wanted = known.color == state.highlight
		}
		check(
			run,
			(.Selected in swatch.states) == wanted,
			SHOWN,
			"swatch %q is %v",
			swatch.label,
			swatch.states,
		)
	}

	story, story_ok := node_find(world, .Article, "Story")
	if !story_ok || len(state.spans) == 0 do return

	nodes := world.harness.out.a11y
	story_idx := node_index(world, .Article, "Story")
	read := ""
	for node, node_idx in nodes {
		if node.role == .Static_Text && node_inside(nodes, i32(node_idx), story_idx) do read = node.label
	}
	check(run, read == text, SHOWN, "it reads %q, not %q", read, text)
	if run.failed do return

	// Every piece of it drawn lies in the box, and together they hold its letters.
	inner := rect_grown(story.rect, -9)
	drawn := 0
	for command in world.harness.out.commands {
		if command.kind != .Text do continue

		centre := dui.Vec2 {
			command.rect.x + command.rect.w / 2,
			command.rect.y + command.rect.h / 2,
		}
		if !rect_has(story.rect, centre) do continue
		// Spaces at the end of a line hang past it, as in CSS.
		if strings.trim_space(command.text) == "" do continue
		inside :=
			command.rect.x >= inner.x - 1 &&
			command.rect.x + command.rect.w <= inner.x + inner.w + 1
		check(
			run,
			inside,
			SHOWN,
			"%q at %v runs out of the story at %v",
			command.text,
			command.rect,
			story.rect,
		)
		if run.failed do return
		drawn += rich_runes(command.text)
	}
	// A story taller than its box is cut off at the bottom.
	fits := story.rect.h > 0 && utf8.rune_count(text) < int(story.rect.w * story.rect.h / 400)
	if fits {
		check(
			run,
			drawn == rich_runes(text),
			SHOWN,
			"%d letters drawn of %d",
			drawn,
			rich_runes(text),
		)
		if !world.slow do count(run, "paragraphs checked")
	}
}
