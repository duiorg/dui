package vopr

import dui "../../dui"
import dt "../../dui/testing"
import "base:intrinsics"
import "core:fmt"
import "core:hash/xxhash"
import "core:slice"
import "core:strings"
import "core:unicode"
import "core:unicode/utf8"

// What a user or a screen reader gets: enough to tell whether two frames are the same, and what
// differs if not.
Shown :: struct {
	paint:    u64,
	a11y:     u64,
	focus:    dui.Id,
	cursor:   dui.Cursor,
	// Only what reaches the window.
	commands: []dui.Command,
	nodes:    []Shown_Node,
}

// The strings of a frame live only until the next, so their hash stands in for them.
Shown_Node :: struct {
	id:     dui.Id,
	role:   dui.Role,
	rect:   dui.Rect,
	states: dui.A11y_States,
	num:    f64,
	max:    f64,
	text:   u64,
}

shown_a11y_hash :: proc(world: ^World) -> u64 {
	out := world.harness.out
	hash: u64
	for node in out.a11y {
		if !node_shown(node) do continue

		text := dui.hash_string(node.label)
		text = dui.mix(text, dui.hash_string(node.value))
		text = dui.mix(text, dui.hash_string(node.marked))
		place := u64(transmute(u32)node.rect.x) | u64(transmute(u32)node.rect.y) << 32
		size := u64(transmute(u32)node.rect.w) | u64(transmute(u32)node.rect.h) << 32
		hash = dui.mix(hash ~ u64(node.id), text)
		hash = dui.mix(hash ~ place, size ~ u64(transmute(u32)node.states))
		hash = dui.mix(hash, transmute(u64)node.num ~ transmute(u64)node.max)
	}
	return hash
}

shown_of :: proc(world: ^World) -> Shown {
	ui := &world.harness.ui
	out := world.harness.out
	nodes := make([dynamic]Shown_Node, 0, len(out.a11y), context.temp_allocator)
	hash: u64
	for node in out.a11y {
		// Which nodes out of view are built is culling's business.
		if !node_shown(node) do continue

		text := dui.hash_string(node.label)
		text = dui.mix(text, dui.hash_string(node.value))
		text = dui.mix(text, dui.hash_string(node.marked))
		shown := Shown_Node {
			id     = node.id,
			role   = node.role,
			rect   = node.rect,
			states = node.states,
			num    = node.num,
			max    = node.max,
			text   = text,
		}
		append(&nodes, shown)
		place := u64(transmute(u32)node.rect.x) | u64(transmute(u32)node.rect.y) << 32
		size := u64(transmute(u32)node.rect.w) | u64(transmute(u32)node.rect.h) << 32
		hash = dui.mix(hash ~ u64(node.id), text)
		hash = dui.mix(hash ~ place, size ~ u64(transmute(u32)node.states))
		hash = dui.mix(hash, transmute(u64)node.num ~ transmute(u64)node.max)
	}
	commands := paint_shown(world)
	paint: u64
	for &command in commands {
		// Strings live only until the next frame, so the hash is worked out here.
		paint = command_hash(paint, &command)
	}
	return {paint, hash, ui.focus, out.cursor, commands, nodes[:]}
}

@(private = "file")
command_hash :: proc(start: u64, command: ^dui.Command) -> u64 {
	rect := transmute([2]u64)command.rect
	hash := dui.mix(start ~ u64(command.kind), rect[0])
	hash = dui.mix(hash, rect[1])
	hash = dui.mix(hash ~ u64(transmute(u32)command.color), u64(transmute(u32)command.opacity))
	hash = dui.mix(hash ~ u64(transmute(u32)command.radius), u64(transmute(u32)command.width))
	#partial switch command.kind {
	case .Rect:
		hash = dui.mix(
			hash ~ u64(transmute(u32)command.border),
			u64(transmute(u32)command.border_width),
		)
	case .Text:
		hash = dui.mix(hash ~ u64(transmute(u32)command.size), dui.hash_string(command.text))
	case .Image:
		hash = dui.mix(hash, dui.hash_string(command.image))
	case .Line:
		hash = dui.mix(hash ~ transmute(u64)command.a, transmute(u64)command.b)
	case .Transform_Begin:
		for value in command.mat do hash = dui.mix(hash, u64(transmute(u32)value))
	}
	return hash
}

// Runs a frame nothing asked for; the strings of the one before live until the next.
check_idle :: proc(run: ^Run, world: ^World, name: string) {
	if run.scenario.solo {
		solo_idle(run, world, name)
		return
	}

	before := shown_of(world)
	world_frame(run, world)
	if !run.failed do check_same_shown(run, world, before, name)
}

check_same_shown :: proc(run: ^Run, world: ^World, before: Shown, name: string) {
	measures := run.scenario.measures
	// A memoized part replays on whole pixels until something builds it again.
	replays := run.scenario.slack > 0
	after := shown_of(world)
	what := ""
	switch {
	case after.focus != before.focus:
		what = fmt.tprintf("focus went from %x to %x", u64(before.focus), u64(after.focus))
	case after.a11y != before.a11y || after.paint != before.paint:
		what = nodes_difference(before.nodes, after.nodes, measures, replays)
		if what == "" && after.paint != before.paint {
			what = paint_difference(before.commands, after.commands, measures, replays)
		}
	case after.cursor != before.cursor:
		what = fmt.tprintf("the cursor went from %v to %v", before.cursor, after.cursor)
	}
	when DUMP {
		if what != "" {
			dump_shown("before", before)
			dump_shown("after", after)
		}
	}
	which := "fast"
	if world.slow do which = "slow"
	check(run, what == "", name, "%s (%s copy)", what, which)
}

@(private = "file")
THUMB_WIDTH :: 12

@(private = "file")
is_thumb :: proc(command: dui.Command) -> bool {
	return command.kind == .Rect && min(command.rect.w, command.rect.h) <= THUMB_WIDTH
}

// -define:DUMP=true prints both frames when a check finds them different.
DUMP :: #config(DUMP, false)

dump_step :: proc(run: ^Run, action: Action) {
	fmt.eprintln("down", run.down, "time", fast(run).harness.time)
	fmt.eprintfln("%d %s", run.step, action_string(action))
	for &world in run.worlds {
		focus, _ := node_focused(&world)
		fmt.eprintf(
			"  slow=%v frame=%d focus=%v %q ",
			world.slow,
			world.harness.ui.frame,
			focus.role,
			focus.label,
		)
		for _, entry in world.harness.ui.states {
			if entry.type != dui.Scroll_State do continue

			area := (^dui.Scroll_State)(entry.data)
			fmt.eprintf(
				"[%.2f of %.2f in %.2f at %.3f] ",
				area.offset,
				area.content,
				area.view,
				area.last_active,
			)
		}
		for node in world.harness.out.a11y {
			if !node_shown(node) || node.label == "" do continue
			if node.role == .Group || node.role == .Button do fmt.eprintf("| %s %.0f+%.0f ", node.label, node.rect.y, node.rect.h)
		}
		fmt.eprintln()
	}
}

@(private = "file")
dump_shown :: proc(title: string, shown: Shown) {
	fmt.eprintfln("== %s", title)
	for node in shown.nodes {
		fmt.eprintfln("%v %v %v", node.role, node.rect, node.states)
	}
	for &command in shown.commands {
		fmt.eprintfln("  %v %v %v", command.kind, command.rect, command.color)
	}
}

@(private = "file")
nodes_difference :: proc(before, after: []Shown_Node, measures, replays: bool) -> string {
	if len(before) != len(after) {
		return fmt.tprintf("the screen went from %d to %d nodes", len(before), len(after))
	}
	for node, i in after {
		old := before[i]
		if node.id != old.id do return fmt.tprintf("another %v came at place %d", node.role, i)
		// How far a list has scrolled may lag by less than a pixel, as it measures the rows it comes
		// by; by more, the bar's rect or the paint gives it away.
		scrolls := node.role == .Scroll_Bar || node.role == .Scroll_Area || replays
		if measures && node.role == .Scroll_Bar do continue
		slack: f32 = 0.6
		if replays do slack = PIXEL
		if scrolls && rects_near(node.rect, old.rect, slack) && node.states == old.states do continue
		if node.rect != old.rect {
			return fmt.tprintf("%v moved from %v to %v", node.role, old.rect, node.rect)
		}
		if node.states != old.states {
			return fmt.tprintf("%v went from %v to %v", node.role, old.states, node.states)
		}
		if node.num != old.num || node.max != old.max {
			return fmt.tprintf(
				"%v went from %v/%v to %v/%v",
				node.role,
				old.num,
				old.max,
				node.num,
				node.max,
			)
		}
	}
	for node, i in after {
		if node.text != before[i].text do return fmt.tprintf("the text of a %v changed", node.role)
	}
	return ""
}

@(private = "file")
paint_difference :: proc(before, after: []dui.Command, measures, replays: bool) -> string {
	lags := false
	for command, i in after {
		if i >= len(before) do break

		old := before[i]
		if is_thumb(command) &&
		   command.rect != old.rect &&
		   (measures || rects_near(command.rect, old.rect, PIXEL)) {
			lags = true
			continue
		}
		same_look := command.kind == old.kind && command.color == old.color
		if replays &&
		   same_look &&
		   command.rect != old.rect &&
		   rects_near(command.rect, old.rect, PIXEL) {
			lags = true
			continue
		}
		if command.kind != old.kind || command.rect != old.rect || command.color != old.color {
			return fmt.tprintf(
				"command %d went from %v %v %v to %v %v %v",
				i,
				old.kind,
				old.rect,
				old.color,
				command.kind,
				command.rect,
				command.color,
			)
		}
	}
	if len(before) != len(after) {
		return fmt.tprintf("the paint went from %d to %d commands", len(before), len(after))
	}
	if lags do return ""
	for &command, i in after {
		old := before[i]
		same :=
			command.radius == old.radius &&
			command.width == old.width &&
			command.opacity == old.opacity
		#partial switch command.kind {
		case .Rect:
			same &&= command.border == old.border && command.border_width == old.border_width
		case .Line:
			lines_near := near(command.a.x, old.a.x, PIXEL) && near(command.a.y, old.a.y, PIXEL)
			if replays && lines_near do return ""
			same &&= command.a == old.a && command.b == old.b
		case .Text:
			same &&= command.size == old.size && len(command.text) == len(old.text)
		}
		if !same do return fmt.tprintf("command %d, a %v at %v, changed", i, command.kind, command.rect)
	}
	return "a detail of the paint changed"
}

// After every build, whatever the app.
check_output :: proc(run: ^Run, world: ^World) {
	out := world.harness.out
	for &command in out.commands {
		ok := finite(command.rect) && command.opacity >= 0 && command.opacity <= 1
		check(run, ok, "draw commands are sound", "%v %v", command.kind, command.rect)
		if run.failed do return
	}

	// The host sends the tree to the screen reader only when dui says it changed.
	sent := a11y_full_hash(out.a11y)
	if !out.a11y_changed {
		check(run, sent == world.a11y_sent, "a changed accessibility tree is sent", "build %d, %d nodes", run.builds, len(out.a11y))
		if run.failed do return
	}
	world.a11y_sent = sent

	focused := 0
	for node, node_idx in out.a11y {
		ok := finite(node.rect) && node.rect.w >= 0 && node.rect.h >= 0
		check(
			run,
			ok,
			"accessibility rects are sound",
			"%v %q %v",
			node.role,
			node.label,
			node.rect,
		)
		check(run, int(node.parent) < node_idx, "a parent comes before its children")
		if .Focused in node.states do focused += 1
		if run.failed do return
	}
	check(run, focused <= 1, "one node has focus", "%d nodes do", focused)
}

check_step :: proc(run: ^Run) {
	if run.failed do return

	world := fast(run)
	ui := &world.harness.ui
	check_nodes(run, world)
	if ui.focus != 0 {
		node, ok := node_by_id(world, ui.focus)
		// Text clicked to select in it has focus without being in the accessibility tree.
		built, has_built := dui.prev_get(ui, ui.focus)
		selects := has_built && .Selectable in built.flags
		check(run, ok || selects, "focus is on a node that exists", "%x is gone", u64(ui.focus))
		check(run, .Disabled not_in node.states, "focus is on an enabled node", "%q", node.label)
	}
	// What was pressed may be gone, and a control that takes its place later is another one.
	if run.down {
		pressed, pressed_ok := node_by_id(world, run.press)
		if pressed_ok && .Disabled in pressed.states do run.press = 0
	}
	if run.scenario.check != nil {
		for &world_checked in run.worlds {
			if !run.failed do run.scenario.check(run, &world_checked)
		}
	}
	check_twins(run)
	check_announced(run)
	check_selection_shown(run, world)
	check_char_boxes(run, world)
	if run.failed do return
	check_text_read(run, world)

	step := run.step
	if run.last.step > 0 do step = run.last.step - 1
	if step % run.swarm.idle_every == 0 {
		// The slow copy too, or the two would differ by a frame.
		for &idle in run.worlds {
			check_idle(run, &idle, "an idle frame changes nothing")
		}
	}
	run.trace = dui.mix(run.trace ~ ui.last_hash, shown_a11y_hash(world))
}

@(private = "file")
check_nodes :: proc(run: ^Run, world: ^World) {
	nodes := world.harness.out.a11y
	seen := make(map[dui.Id]bool, len(nodes) * 2, context.temp_allocator)
	for node in nodes {
		check(
			run,
			node.id not_in seen,
			"ids are unique",
			"%v %q repeats one",
			node.role,
			node.label,
		)
		if run.failed do return
		seen[node.id] = true

		// The roles whose popup assistive technology can open.
		POPUP_ROLES :: bit_set[dui.Role]{.Button, .Text_Field, .Tab, .Menu_Item, .Combobox}
		popup_legal := .Has_Popup not_in node.states || node.role in POPUP_ROLES
		check(
			run,
			popup_legal,
			"only a role that can have a popup says so",
			"%v %q",
			node.role,
			node.label,
		)
		if run.failed do return
	}
}

// In high contrast the focused field's selected text is marked in the system's highlight colour,
// whatever colours the app gave the field. A field out of focus shows no selection, as in browsers.
@(private = "file")
check_selection_shown :: proc(run: ^Run, world: ^World) {
	if !world.harness.ui.system.forced_colors do return

	size := world.harness.size
	for node in world.harness.out.a11y {
		if node.role != .Text_Field && node.role != .Text_Area do continue
		if .Focused not_in node.states do continue
		// Text being composed takes the selection's place, shown as such.
		if len(node.marked) > 0 do continue

		start := int(min(node.sel_start, node.sel_end))
		end := int(max(node.sel_start, node.sel_end))
		if start == end || end > len(node.value) do continue

		right := node.rect.x + node.rect.w
		bottom := node.rect.y + node.rect.h
		in_window := node.rect.x >= 0 && node.rect.y >= 0 && right <= size.x && bottom <= size.y
		if !in_window || !node_shown(node) do continue

		// The selected characters wholly in view: a long text scrolls, or runs out of the window.
		boxes := selection_boxes(node, start, end)
		if len(boxes) == 0 do continue

		shown := false
		for command in world.harness.out.commands {
			if command.kind != .Rect || command.color != dui.FORCED_HIGHLIGHT do continue

			for box in boxes {
				shown ||= rects_overlap(command.rect, box)
			}
		}
		check(run, shown, "a selection shows in high contrast", "%q in %v", node.label, node.role)
		if run.failed do return
	}
}

// Marks of no width, as a lone accent, leave nothing to see; nor do spaces. A line that turns
// direction is left out: there a selection shows what lies between its two ends as drawn.
@(private = "file")
selection_boxes :: proc(node: dui.A11y_Node, start, end: int) -> [dynamic]dui.Rect {
	boxes := make([dynamic]dui.Rect, context.temp_allocator)
	for line in node.lines {
		if line_turns(line) do continue

		at := int(line.start)
		for char in line.chars {
			char_start := at
			at += int(char.len)
			if char_start < start || at > end || at > len(node.value) do continue
			if !text_printable(node.value[char_start:at]) do continue

			box := dui.Rect{line.rect.x + char.x, line.rect.y, char.w, line.rect.h}
			inside := box.x >= node.rect.x && box.y >= node.rect.y
			inside &&= box.x + box.w <= node.rect.x + node.rect.w
			inside &&= box.y + box.h <= node.rect.y + node.rect.h
			if inside do append(&boxes, box)
		}
	}
	return boxes
}

@(private = "file")
line_turns :: proc(line: dui.A11y_Line) -> bool {
	last_x: f32 = -1
	for char in line.chars {
		if char.w <= 0 do continue
		if char.x < last_x do return true
		last_x = char.x
	}
	return false
}

@(private = "file")
text_printable :: proc(text: string) -> bool {
	for byte in transmute([]u8)text {
		if byte > ' ' && byte < 0x7f do return true
	}
	return false
}

// A screen reader finds each character of a field by its box: one that shows takes room, and
// no two share any.
@(private = "file")
check_char_boxes :: proc(run: ^Run, world: ^World) {
	for node in world.harness.out.a11y {
		if node.role != .Text_Field && node.role != .Text_Area do continue

		for line in node.lines {
			spans := make([dynamic][2]f32, context.temp_allocator)
			at := int(line.start)
			for char in line.chars {
				char_start := at
				at += int(char.len)
				if at > len(node.value) || !text_printable(node.value[char_start:at]) do continue

				check(run, char.w > 0, "a character's box takes room", "%q in %q", node.value[char_start:at], node.label)
				if run.failed do return
				append(&spans, [2]f32{char.x, char.x + char.w})
			}
			slice.sort_by(spans[:], proc(a, b: [2]f32) -> bool { return a[0] < b[0] })
			for i in 1 ..< len(spans) {
				apart := spans[i][0] >= spans[i - 1][1] - 0.01
				check(run, apart, "no two characters share a box", "%v and %v in %q", spans[i - 1], spans[i], node.label)
				if run.failed do return
			}
		}
	}
}

@(private = "file")
rects_overlap :: proc(a, b: dui.Rect) -> bool {
	return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
}

// Leaving out what is off screen changes nothing a screen reader reads out.
@(private = "file")
check_announced :: proc(run: ^Run) {
	fast_said := fast(run).announced[:]
	slow_said := slow(run).announced[:]
	same := len(fast_said) == len(slow_said)
	for message, i in fast_said {
		if !same do break
		same = message == slow_said[i]
	}
	check(run, same, "fast and slow announce the same", "fast %q, slow %q", fast_said, slow_said)
	clear(&fast(run).announced)
	clear(&slow(run).announced)
}

// The fast copy skips what is off screen and replays what it kept; the slow one builds it all.
// What is on screen must be the same.
@(private = "file")
check_twins :: proc(run: ^Run) {
	RULE :: "fast and slow show the same"
	fast_world := &run.worlds[0]
	slow_world := &run.worlds[1]
	fast_nodes := fast_world.harness.out.a11y
	slow_nodes := slow_world.harness.out.a11y

	slack := run.scenario.slack
	bars_apart := bars_active_apart(run)
	fast_idx, slow_idx := 0, 0
	for {
		for fast_idx < len(fast_nodes) && !node_shown(fast_nodes[fast_idx]) do fast_idx += 1
		for slow_idx < len(slow_nodes) && !node_shown(slow_nodes[slow_idx]) do slow_idx += 1
		if fast_idx == len(fast_nodes) || slow_idx == len(slow_nodes) do break

		fast_node := fast_nodes[fast_idx]
		slow_node := slow_nodes[slow_idx]
		if fast_node.id != slow_node.id {
			// With slack, one copy may show a thin slice of what is just past the edge in the other.
			if sliver(fast_node.rect, slack) {
				fast_idx += 1
				continue
			}
			if sliver(slow_node.rect, slack) {
				slow_idx += 1
				continue
			}
		}
		fast_idx += 1
		slow_idx += 1
		twin_slack = max(slack, 0.6)
		twin_moves = run.scenario.measures && fast_node.role == .Scroll_Bar
		twin_bar = fast_node.role == .Scroll_Bar
		twin_bar_apart = bars_apart && fast_node.role == .Scroll_Bar
		guesses := run.scenario.measures || run.scenario.sync != nil
		twin_scrolled = guesses && fast_node.role == .Scroll_Area
		differs := plan_compare(plan_of(dui.A11y_Node), &fast_node, &slow_node, "", node_slack)
		if differs != "" {
			holder: dui.A11y_Node
			if fast_node.parent >= 0 do holder = fast_nodes[fast_node.parent]
			check(
				run,
				false,
				RULE,
				"%v %q in %v %q: %s in the fast copy and the slow one",
				fast_node.role,
				fast_node.label,
				holder.role,
				holder.label,
				differs,
			)
		}
		if run.failed do return
	}
	for node in fast_nodes[fast_idx:] {
		if !node_shown(node) || sliver(node.rect, slack) do continue
		check(run, false, RULE, "only the fast copy has %v %q", node.role, node.label)
		return
	}
	for node in slow_nodes[slow_idx:] {
		if !node_shown(node) || sliver(node.rect, slack) do continue
		check(run, false, RULE, "only the slow copy has %v %q", node.role, node.label)
		return
	}

	fast_focus := fast_world.harness.ui.focus
	slow_focus := slow_world.harness.ui.focus
	if fast_focus != slow_focus {
		fast_node, _ := node_by_id(fast_world, fast_focus)
		slow_node, _ := node_by_id(slow_world, slow_focus)
		check(
			run,
			false,
			"fast and slow focus the same",
			"%v %q (%x) in the fast copy, %v %q (%x) at %v in the slow one",
			fast_node.role,
			fast_node.label,
			u64(fast_focus),
			slow_node.role,
			slow_node.label,
			u64(slow_focus),
			slow_node.rect,
		)
	}

	fast_ui := &fast_world.harness.ui
	slow_ui := &slow_world.harness.ui
	if fast_focus == slow_focus {
		check(
			run,
			fast_ui.focus_visible == slow_ui.focus_visible,
			"fast and slow focus the same",
			"its ring shows in one copy only (fast %v)",
			fast_ui.focus_visible,
		)
	}
	fast_out := fast_world.harness.out
	slow_out := slow_world.harness.out
	// The slow copy builds what moves out of view too, so it may ask for more frames, never fewer,
	// and it draws more frames, so a timer may start up to a frame later in it.
	slow_wakes := slow_out.next_frame || slow_out.wake_at > 0 && slow_out.wake_at <= fast_out.wake_at + TICK
	// The bar of a list that measures its rows is pressed and paged by each copy's own guess too.
	if bars_apart || run.scenario.measures do slow_wakes = true
	// Nothing is out of view and not built in the slow copy.
	when REMEASURES do slow_wakes ||= dui.wakes_to_remeasure(fast_ui)
	check(
		run,
		slow_out.next_frame || !fast_out.next_frame,
		"fast and slow wake the same",
		"only the fast copy asks for the next frame",
	)
	check(
		run,
		slow_wakes || fast_out.wake_at == 0,
		"fast and slow wake the same",
		"the fast copy wakes at %.4f, the slow one at %.4f",
		fast_out.wake_at,
		slow_out.wake_at,
	)

	same_cursor := fast_world.harness.out.cursor == slow_world.harness.out.cursor
	// A pixel apart, the pointer can be over a control's edge in one and not in the other.
	_, _, clear_of_edges := hit_at(slow_world, run.pointer)
	if run.scenario.slack > 0 && !clear_of_edges do return
	check(run, same_cursor, RULE, "the cursor differs")
	check_twin_paint(run, fast_world, slow_world)
}

@(private = "file")
twin_slack: f32

// A list that measures its rows lags by a little in its bar.
@(private = "file")
twin_moves: bool

@(private = "file")
twin_bar: bool

// And was last active at another time than its twin, so it hides, and stops taking a press, then.
@(private = "file")
twin_bar_apart: bool

// And is scrolled by its own guess at the sizes of what is out of view, as a list that measures
// its rows is, or one whose copies are brought together: where its content is shows how far.
@(private = "file")
twin_scrolled: bool

// The node's place in the tree, which counts what culling left out, may differ; where it is on
// screen only by the slack.
@(private = "file")
node_slack :: proc(path: string) -> f32 {
	if path == "parent" do return -1
	if twin_moves && strings.has_prefix(path, "rect.") do return -1
	// Known gap: a bar's value and its end are worked out from the frames before, which the slow
	// copy has more of.
	if twin_bar && (path == "num" || path == "max") do return -1
	if twin_bar_apart && path == "clickable" do return -1
	if twin_scrolled && path == "num" do return -1
	return float_slack(path)
}

// Known gap: in a list that measures its rows, each copy puts the thumb by its own guess at their
// sizes, so a press on the track can take the thumb in one copy and page in the other, and each
// bar is last active at its own time.
@(private = "file")
bars_active_apart :: proc(run: ^Run) -> bool {
	if !run.scenario.measures do return false

	slow_ui := &slow(run).harness.ui
	for id, entry in fast(run).harness.ui.states {
		if entry.type != dui.Scroll_State do continue

		fast_state := (^dui.Scroll_State)(entry.data)
		slow_state := dui.peek_state(slow_ui, id, dui.Scroll_State)
		if slow_state != nil && slow_state.last_active != fast_state.last_active do return true
	}
	return false
}

@(private = "file")
twin_gliding: bool

@(private = "file")
command_slack :: proc(path: string) -> f32 {
	if path == "opacity" do return 0.01
	if twin_gliding {
		looks := path == "kind" || path == "text" || strings.has_prefix(path, "color[")
		if !looks && !strings.has_prefix(path, "rect.") do return -1
	}
	return float_slack(path)
}

// Where something is on screen, which may be off by the slack.
@(private = "file")
float_slack :: proc(path: string) -> f32 {
	last_dot := strings.last_index_byte(path, '.')
	switch path[last_dot + 1:] {
	case "x", "y", "w", "h":
	case:
		return 0
	}
	holder := path[:max(last_dot, 0)]
	last_holder_dot := strings.last_index_byte(holder, '.')
	switch holder[last_holder_dot + 1:] {
	case "rect", "a", "b":
		return twin_slack
	}
	// A character's box in a line.
	if strings.has_suffix(holder, "]") && strings.contains(holder, "chars[") do return twin_slack
	return 0
}

// Whether a frame is to come by itself, as one does while something glides.
moving :: proc(world: ^World) -> bool {
	out := world.harness.out
	return out.next_frame || out.wake_at > world.harness.time
}

sliver :: proc(rect: dui.Rect, slack: f32) -> bool {
	return slack > 0 && min(rect.w, rect.h) <= slack * 2
}

@(private = "file")
check_twin_paint :: proc(run: ^Run, fast_world, slow_world: ^World) {
	RULE :: "fast and slow paint the same"
	slack := run.scenario.slack
	// Each copy's list is at its own fraction of a pixel, and a box rounds at both ends.
	if run.scenario.measures do slack *= 2
	// A line of text with no more than its empty top or bottom in view is not drawn at all.
	edge := slack * 2
	fast_seen, slow_seen: [dynamic]dui.Rect
	fast_seen.allocator = context.temp_allocator
	slow_seen.allocator = context.temp_allocator
	fast_commands := paint_shown(fast_world, &fast_seen)
	slow_commands := paint_shown(slow_world, &slow_seen)
	fast_idx, slow_idx := 0, 0
	for fast_idx < len(fast_commands) && slow_idx < len(slow_commands) {
		fast_command := fast_commands[fast_idx]
		slow_command := slow_commands[slow_idx]
		twin_slack = max(slack, 0.6)
		twin_gliding = run.scenario.glides && moving(slow_world)
		differs := plan_compare(plan_of(dui.Command), &fast_command, &slow_command, "", command_slack)
		same := differs == ""
		if !same && sliver(fast_seen[fast_idx], paint_edge(fast_command, edge)) {
			fast_idx += 1
			continue
		}
		if !same && sliver(slow_seen[slow_idx], paint_edge(slow_command, edge)) {
			slow_idx += 1
			continue
		}
		if !same && run.scenario.measures && is_thumb(fast_command) && is_thumb(slow_command) {
			same = true
		}
		check(
			run,
			same,
			RULE,
			"command %d, %v at %v in the fast copy and %v at %v in the slow one: %s",
			fast_idx,
			fast_command.kind,
			fast_command.rect,
			slow_command.kind,
			slow_command.rect,
			differs,
		)
		if run.failed do return
		fast_idx += 1
		slow_idx += 1
	}
	for fast_idx < len(fast_commands) {
		if !sliver(fast_seen[fast_idx], paint_edge(fast_commands[fast_idx], edge)) do break
		fast_idx += 1
	}
	for slow_idx < len(slow_commands) {
		if !sliver(slow_seen[slow_idx], paint_edge(slow_commands[slow_idx], edge)) do break
		slow_idx += 1
	}
	check(
		run,
		fast_idx == len(fast_commands) && slow_idx == len(slow_commands),
		RULE,
		"%d commands in the fast copy, %d in the slow one",
		len(fast_commands),
		len(slow_commands),
	)
	when DUMP {
		if run.failed {
			for command in slow_commands[slow_idx:] do fmt.println("slow only", command.kind, command.rect)
			for command in fast_commands[fast_idx:] do fmt.println("fast only", command.kind, command.rect)
		}
	}
}

// A line of text starts at its glyphs and is as tall as the line, so there is nothing in its last
// rows of pixels.
@(private = "file")
paint_edge :: proc(command: dui.Command, edge: f32) -> f32 {
	if command.kind != .Text do return edge
	return max(edge, (command.rect.h - command.size) / 4)
}

// A command's rect, worked out for rich text, which is drawn without saying how large it is.
@(private = "file")
text_bounds :: proc(command: dui.Command) -> dui.Rect {
	if command.kind != .Text || command.rect.w > 0 do return command.rect

	width := command.size * dt.FAKE_GLYPH_WIDTH * f32(utf8.rune_count(command.text))
	height := command.size * (dt.FAKE_ASCENT + dt.FAKE_DESCENT)
	return {command.rect.x, command.rect.y, width, height}
}

// The commands that reach the window, past the clips around them. A transform may bring anything
// into view, so what is inside one always counts.
@(private = "file")
paint_shown :: proc(world: ^World, seen_rects: ^[dynamic]dui.Rect = nil) -> []dui.Command {
	window := dui.Rect{0, 0, world.harness.size.x, world.harness.size.y}
	clip := window
	transforms := 0
	shown := make([dynamic]dui.Command, 0, len(world.harness.out.commands), context.temp_allocator)
	for command in world.harness.out.commands {
		seen := command.rect
		#partial switch command.kind {
		case .Clip:
			clip = window
			if command.rect.w >= 0 do clip = dui.rect_intersect(window, command.rect)
			continue
		case .Transform_Begin:
			transforms += 1
		case .Transform_End:
			transforms -= 1
		case .Group_Begin, .Group_End:
		case .Line:
			// A line has no rect, only its ends.
			corner := dui.Vec2{min(command.a.x, command.b.x), min(command.a.y, command.b.y)}
			size := dui.Vec2{abs(command.a.x - command.b.x), abs(command.a.y - command.b.y)}
			reach := command.width / 2 + 1
			bounds := dui.Rect{corner.x - reach, corner.y - reach, size.x + reach * 2, size.y + reach * 2}
			if transforms == 0 && dui.rect_intersect(bounds, clip).w <= 0 do continue
			if transforms == 0 && dui.rect_intersect(bounds, clip).h <= 0 do continue
		case:
			seen = dui.rect_intersect(text_bounds(command), clip)
			if transforms == 0 && (seen.w <= 0 || seen.h <= 0) do continue
		}
		// An opacity group with nothing left in it shows nothing, as one culled whole.
		last := len(shown) - 1
		if command.kind == .Group_End && last >= 0 && shown[last].kind == .Group_Begin {
			pop(&shown)
			if seen_rects != nil do pop(seen_rects)
			continue
		}
		append(&shown, command)
		if seen_rects != nil do append(seen_rects, seen)
	}
	return shown[:]
}

// A pixel of difference, or less than one that whole pixels made into one.
PIXEL :: 1.1

rects_near :: proc(a, b: dui.Rect, slack: f32 = 0.6) -> bool {
	return(
		near(a.x, b.x, slack) &&
		near(a.y, b.y, slack) &&
		near(a.w, b.w, slack) &&
		near(a.h, b.h, slack) \
	)
}

// dui can say a pointer move needs no frame, and a host then skips it. Running it anyway must
// show the same as before.
check_unseen_move :: proc(run: ^Run, world: ^World) {
	harness := &world.harness
	// Wakes come a little after the moment they are for.
	due := harness.out.wake_at > 0 && harness.time + WAKE_SLACK >= harness.out.wake_at
	due ||= harness.out.next_frame
	unseen := !due && dui.pointer_move_unseen(&harness.ui)
	if unseen && run.scenario.solo {
		solo_idle(run, world, "a skipped pointer move changes nothing")
		return
	}

	before := shown_of(world)
	world_frame(run, world)
	if unseen {
		count(run, "moves skipped")
		check_same_shown(run, world, before, "a skipped pointer move changes nothing")
	}
}

// Focus that moved on from a control that is gone may scroll to where it went by another way in each
// copy, so they go on from the same place.
focus_follow :: proc(run: ^Run, focus_before: dui.Id) {
	if run.failed do return

	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	still := focus_before == 0
	if !still do _, still = node_by_id(slow(run), focus_before)
	dropped := fast_ui.focus_dropped != 0 || slow_ui.focus_dropped != 0
	if still && !dropped do return
	if fast_ui.focus == slow_ui.focus do scroll_follow(run)
}

// Focus goes back to a control that is gone for no more than a few frames, so the copies must
// agree on how many it has been.
focus_age_follow :: proc(run: ^Run) {
	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	if fast_ui.focus_dropped == 0 && slow_ui.focus_dropped == 0 do return

	age := fast_ui.frame - fast_ui.focus_dropped_frame
	slow_ui.focus_dropped = fast_ui.focus_dropped
	slow_ui.focus_fallback = fast_ui.focus_fallback
	slow_ui.focus_dropped_frame = slow_ui.frame - min(age, slow_ui.frame)
}

// tests/same.nu builds these tests against an older dui too.
REMEASURES :: intrinsics.type_has_field(dui.UI, "remeasure")

// A part that changes out of view keeps the size it had until everything is built once, soon after
// the UI comes to rest. Until then the fast copy does it at once where that shows.
sizes_follow :: proc(run: ^Run) {
	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	for id, entry in fast_ui.states {
		if entry.type != dui.Scroll_State do continue

		from := (^dui.Scroll_State)(entry.data)
		to := dui.peek_state(slow_ui, id, dui.Scroll_State)
		if to == nil || near(from.content.y, to.content.y, 0.1) do continue

		count(run, "sizes caught up")
		sizes_check_due(run)
		fast_ui.full_next = true
		world_frame(run, fast(run))
		scroll_follow(run)
		return
	}
}

sizes_check_due :: proc(run: ^Run) {
	when REMEASURES {
		due := fast(run).harness.ui.remeasure.at > 0
		check(run, due, "what is out of view is measured again", "a size is off with no build due")
	}
}

// Puts the slow copy's scroll areas where the fast one's are. A list that measures its rows goes
// by row instead: the same offset is another row in each copy.
scroll_follow :: proc(run: ^Run) {
	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	moved := fast_ui.focus != slow_ui.focus || fast_ui.focus_visible != slow_ui.focus_visible
	for id, entry in fast_ui.states {
		if entry.type != dui.Scroll_State || run.scenario.measures do continue

		from := (^dui.Scroll_State)(entry.data)
		to := dui.peek_state(slow_ui, id, dui.Scroll_State)
		if to == nil do continue
		same_place := to.offset == from.offset && to.pending == from.pending
		if same_place && to.last_active == from.last_active do continue

		moved = true
		to.offset = from.offset
		to.pending = from.pending
		to.vel = from.vel
		to.step_t = from.step_t
		to.last_active = from.last_active
		to.bar_since = from.bar_since
		// tests/same.nu builds these tests against an older dui too.
		when intrinsics.type_has_field(dui.Scroll_State, "bar_hidden") {
			to.bar_hidden = from.bar_hidden
		}
	}
	if moved do world_frame(run, slow(run))
}

// Everything let go and time passed: nothing may still be going on.
check_rest :: proc(run: ^Run, world: ^World) {
	ui := &world.harness.ui
	RULE :: "everything comes to rest"
	check(run, ui.active == 0, RULE, "a press is stuck")
	check(run, !ui.drag.active, RULE, "a drag is stuck")
	check(run, len(ui.pending) == 0, RULE, "%d events are stuck", len(ui.pending))
	for id, entry in ui.states {
		_ = id
		check(run, entry.frame + 4 >= ui.frame || len(ui.cull_items) > 0, RULE, "state leaks")
		if run.failed do return
	}
}

// tests/same.nu builds these tests against an older dui too.
CLICKS_TOLD :: intrinsics.type_has_field(dui.UI, "click_told")

// Works out before a step whether a control must be told it was clicked. Holds in any app, as dui
// says what it put on screen and what it told.
click_expect :: proc(run: ^Run, action: Action, effect: Effect) {
	run.click = {}
	when CLICKS_TOLD {
		for &world in worlds_live(run) do world.harness.ui.click_told = 0

		if !effect.has_click || action.value == RIGHT_BUTTON do return
		if run.extreme || run.unheard do return

		clicked := effect.clicks
		#partial switch clicked.role {
		case .Button, .Link, .Checkbox, .Switch, .Radio, .Tab:
		case:
			return
		}
		// They step while held down, from the press on.
		if clicked.label == "Increase" || clicked.label == "Decrease" do return

		// Letting go of what is dragged drops it, and what opens or closes meanwhile can end a press.
		ui := &fast(run).harness.ui
		press_over := ui.drag.active || ui.pointer.long_fired || ui.active != clicked.id
		if action.kind == .Release && press_over do return

		by_pointer := action.kind == .Click || action.kind == .Release
		// A menu opens on the press, and may then lie under the release.
		if by_pointer && .Has_Popup in clicked.states do return
		if by_pointer && click_covered(fast(run), clicked.id, effect.pos) do return

		run.click = {clicked.id, clicked.role, strings.clone(clicked.label, run.allocator)}
	}
}

// A click on a control that takes one reaches the app, whichever way it comes.
click_check :: proc(run: ^Run) {
	when CLICKS_TOLD {
		if run.failed || run.click.id == 0 do return

		count(run, "clicks told")
		for &world in worlds_live(run) {
			if world.harness.ui.click_told == run.click.id do continue

			// The app may take a control away in the frame of the click.
			_, still_there := node_by_id(&world, run.click.id)
			check(run, !still_there, "a click reaches its control", "%v %q", run.click.role, run.click.label)
		}
	}
}

// Whether something else takes a click there: an open popup, which it closes, or what lies on top.
@(private = "file")
click_covered :: proc(world: ^World, id: dui.Id, pos: dui.Vec2) -> bool {
	ui := &world.harness.ui
	for layer in ui.open_layers {
		if (layer.dismissable || layer.modal) && !built_inside(ui, id, layer.id) do return true
	}

	// A turned box leaves corners of its bounds empty.
	if !rect_has(dui.rect_of(ui, id), dui.local_point(ui, id, pos)) do return true

	// Nothing at all there is no excuse: what is on screen can be clicked.
	#reverse for hit in ui.prev_hits {
		// In a turned box: what is under the pointer is dui's to say.
		if hit.frame > 0 do return true
		if dui.rect_contains(hit.rect, pos) do return hit.id != id
	}
	return false
}

@(private = "file")
built_inside :: proc(ui: ^dui.UI, id, holder: dui.Id) -> bool {
	at := id
	for at != 0 && at != holder {
		built, _ := dui.prev_get(ui, at)
		at = built.parent
	}
	return at != 0
}

// What is drawn as text can be read out too: it is in the accessibility tree, in the place where it
// shows. And a text that is read out as shown is drawn there. Not for the random app, whose options
// squeeze boxes to nothing and give buttons names that aren't their text.
check_text_read :: proc(run: ^Run, world: ^World) {
	RULE :: "what is drawn is read out"
	ui := &world.harness.ui
	// What is dragged is drawn at the pointer.
	if !a11y_tree_built(ui) || ui.drag.active do return

	nodes := world.harness.out.a11y
	readable := make([]string, len(nodes), context.temp_allocator)
	for node, node_idx in nodes {
		all := []string{node.label, node.value, node.placeholder, node.shortcut, node.description}
		readable[node_idx] = letters_only(strings.join(all, "\n", context.temp_allocator))
	}

	seen_rects := make([dynamic]dui.Rect, context.temp_allocator)
	commands := paint_shown(world, &seen_rects)
	drawn := make([dynamic]Drawn_Text, context.temp_allocator)
	transforms := 0
	for command, command_idx in commands {
		#partial switch command.kind {
		case .Transform_Begin:
			transforms += 1
		case .Transform_End:
			transforms -= 1
		}
		// Where it shows inside a turned box isn't its rect.
		if transforms > 0 do return
		if command.kind != .Text do continue

		seen := seen_rects[command_idx]
		whole := seen.h >= command.rect.h * 0.8 && seen.w >= command.rect.h / 2
		append(&drawn, Drawn_Text{letters_only(command.text), command.text, seen, whole})
	}

	// The controls with text in them, and whether any of it is in their name.
	named := make([]bool, len(nodes), context.temp_allocator)
	unnamed := make([]string, len(nodes), context.temp_allocator)
	for text in drawn {
		centre := dui.Vec2{text.rect.x + text.rect.w / 2, text.rect.y + text.rect.h / 2}
		control := -1
		read := false
		for node, node_idx in nodes {
			place := rect_grown(node.rect, 4)
			// Out of a box too narrow for it, text runs on beside it.
			if node.rect.w > 0 do place.w += TEXT_SPILL
			if !rects_overlap(place, text.rect) do continue
			if node.role in NAMED_BY_CONTENT && rect_has(node.rect, centre) do control = node_idx
			// Text not committed yet is drawn in the middle of the value.
			read ||= node.marked != "" || strings.contains(readable[node_idx], text.letters)
		}
		says, bidi := text_kind(text.letters)
		if !says do continue

		// Lines in two directions are drawn in pieces that aren't in reading order.
		if read || !text.whole || bidi {
			if read do count(run, "texts read")
			if control >= 0 do named[control] = true
			continue
		}
		if text_left_out(ui, text.rect, text.letters) do continue

		if control >= 0 {
			unnamed[control] = text.shown
			continue
		}
		check(run, false, RULE, "%q at %v isn't in the accessibility tree", text.shown, text.rect)
		return
	}
	for text, control in unnamed {
		if text == "" || named[control] do continue
		node := nodes[control]
		check(run, false, RULE, "%v %q shows %q but doesn't say it", node.role, node.label, text)
		return
	}

	for node, node_idx in nodes {
		if node.role != .Static_Text && node.role != .Heading do continue
		wanted := readable[node_idx]
		says, bidi := text_kind(wanted)
		// Of what is cut off, there may be no whole letter in view.
		if !says || bidi || min(node.rect.w, node.rect.h) < TEXT_SEEN do continue

		found := false
		for text in drawn {
			if text.letters == "" || !rects_overlap(rect_grown(node.rect, 4), text.rect) do continue
			found ||= strings.contains(wanted, text.letters)
		}
		count(run, "names drawn")
		check(run, found, RULE, "%v %q at %v isn't drawn", node.role, node.label, node.rect)
		if run.failed do return
	}
}

// How much of a text must be in view for a letter of it to show, in pixels.
@(private = "file")
TEXT_SEEN :: 20

// How far beside its box a text may start, in pixels.
@(private = "file")
TEXT_SPILL :: 16

@(private = "file")
Drawn_Text :: struct {
	letters: string,
	shown:   string,
	// The part of it in view, and whether that is nearly all.
	rect:    dui.Rect,
	whole:   bool,
}

// Roles whose name is what they hold, unless the app gives them one.
@(private = "file")
NAMED_BY_CONTENT :: bit_set[dui.Role] {
	.Button,
	.Link,
	.Checkbox,
	.Switch,
	.Radio,
	.Tab,
	.Option,
	.Menu_Item,
	.Menu_Item_Radio,
	.Tree_Item,
	.Combobox,
}

// Whether the text there is in a part the app hides from assistive technology, or behind a modal layer.
@(private = "file")
text_left_out :: proc(ui: ^dui.UI, at: dui.Rect, letters: string) -> bool {
	// Beside the modal layer only those opened after it are read out, like a toast.
	modal := ui.a11y_modal
	opened: u64
	for layer in ui.layers {
		if layer.node == modal do opened = layer.opened
	}

	hidden := make([]bool, len(ui.nodes), context.temp_allocator)
	behind := make([]bool, len(ui.nodes), context.temp_allocator)
	in_layer := modal <= 0
	if modal > 0 {
		slice.fill(behind, true)
		for layer in ui.layers {
			if layer.node != modal && layer.opened <= opened do continue
			root := ui.nodes[layer.node]
			slice.fill(behind[layer.node:root.end + 1], false)
			in_layer ||= rects_overlap({root.x, root.y, root.w, root.h}, at)
		}
	}
	if !in_layer do return true

	for node, node_idx in ui.nodes {
		hidden[node_idx] = .Hidden_A11y in node.flags
		if node.parent >= 0 do hidden[node_idx] ||= hidden[node.parent]
		if node.text_idx < 0 || !hidden[node_idx] && !behind[node_idx] do continue

		rect := dui.Rect{node.x, node.y, node.w, node.h}
		text := letters_only(ui.node_texts[node.text_idx].text)
		if rects_overlap(rect_grown(rect, 4), at) && strings.contains(text, letters) do return true
	}
	return false
}

// text without what falls away or is added where a line ends.
@(private = "file")
letters_only :: proc(text: string) -> string {
	out := strings.builder_make(context.temp_allocator)
	for char in text {
		switch char {
		case ' ', '\n', '\t', '\u00a0', '…':
			continue
		}
		strings.write_rune(&out, char)
	}
	return strings.to_string(out)
}

// Whether text has a letter or a digit, and whether any letter is one that may run right to left.
@(private = "file")
text_kind :: proc(text: string) -> (says, bidi: bool) {
	for char in text {
		if !unicode.is_letter(char) && !unicode.is_digit(char) do continue
		says = true
		bidi ||= char >= 0x80
	}
	return says, bidi
}

QUIET_SECONDS :: 3
// How often what may go on forever draws: a caret that blinks, and a spinner that steps.
CARET_RATE :: 2
SPINNER_RATE :: 12

// An app left alone asks for no more frames, or it drains the battery. Only a caret and a spinner
// on screen may go on, at their own pace, and in a window at the back only the spinner.
check_quiet :: proc(run: ^Run) {
	RULE :: "an app left alone goes idle"
	if run.extreme || run.lasts do return

	world := fast(run)
	harness := &world.harness
	for in_front in ([]bool{true, false}) {
		if !in_front {
			dui.input_window_focus(&harness.ui, false)
			world_frame(run, world)
		}

		// What losing the window closes fades out first.
		counts_from := harness.time + 1
		until := counts_from + QUIET_SECONDS
		frames := 0
		for !run.failed {
			next := harness.out.wake_at
			if harness.out.next_frame do next = harness.time + TICK
			if next <= harness.time || next > until do break

			harness.time = next
			world_frame(run, world)
			if next > counts_from do frames += 1
		}
		if run.failed do return

		harness.time = until
		if !harness.out.next_frame && harness.out.wake_at == 0 do continue

		rate := quiet_rate(world, in_front)
		check(run, rate > 0, RULE, "%d frames in %d s, window in front: %v", frames, QUIET_SECONDS, in_front)
		// One more at each end.
		most := rate * QUIET_SECONDS + 2
		check(run, frames <= most, RULE, "%d frames in %d s, and %d are enough", frames, QUIET_SECONDS, most)
		count(run, "kept awake by a caret or a spinner")
	}
}

@(private = "file")
quiet_rate :: proc(world: ^World, in_front: bool) -> int {
	rate := 0
	focused, _ := node_focused(world)
	#partial switch focused.role {
	case .Text_Field, .Text_Area, .Password_Field, .Search_Field, .Combobox, .Spin_Button:
		if in_front && node_shown(focused) do rate += CARET_RATE
	}

	// The accessibility tree leaves out one behind a dialog or in an option, which still shows.
	ui := &world.harness.ui
	for node in ui.nodes {
		if node.a11y_idx < 0 do continue

		info := ui.node_a11ys[node.a11y_idx]
		if info.role != .Progress_Bar || .Busy not_in info.states do continue

		built, _ := dui.prev_get(ui, node.id)
		seen := dui.rect_intersect(built.rect, built.clip)
		if seen.w > 0 && seen.h > 0 do return rate + SPINNER_RATE
	}
	return rate
}

// Every field of every node, following strings and slices, so a field added later counts too.
a11y_full_hash :: proc(nodes: []dui.A11y_Node) -> u64 {
	@(static) buffer: [dynamic]u8
	clear(&buffer)
	nodes := nodes
	plan_hash(plan_of([]dui.A11y_Node), &nodes, &buffer, raw_ids = true)
	return xxhash.XXH3_64_with_seed(buffer[:], 7)
}

// A text area that a wheel is over and that can scroll its way.
Wheel_Text :: struct {
	id:   dui.Id,
	by:   f32,
	// How far down its box the text starts, before the wheel.
	from: f32,
}

// A control that the last step must have clicked.
Click_Due :: struct {
	id:    dui.Id,
	role:  dui.Role,
	label: string,
}

WHEEL_GESTURE :: 0.3

// A text taller than its area is a scroll area too, so a wheel over it scrolls it before what it
// is in, focused or not. Works in any app: which text is under the pointer and how much of it is
// out of view come from what dui put on screen.
wheel_expect :: proc(run: ^Run, action: Action, effect: Effect) {
	run.wheel = {}
	if action.kind != .Wheel do return

	ui := &fast(run).harness.ui
	starts_at := fast(run).harness.time + TICK
	goes_on := starts_at < run.wheel_until
	run.wheel_until = starts_at + WHEEL_GESTURE
	// With the button down, the text goes where the caret does.
	if goes_on || run.down || abs(action.by.y) <= 2 * abs(action.by.x) do return

	top: dui.Hit
	#reverse for hit in ui.prev_hits {
		// In a turned box: what is under the pointer is dui's to say.
		if hit.frame > 0 do return
		if !dui.rect_contains(hit.rect, effect.pos) do continue

		top = hit
		break
	}
	node, found := node_by_id(fast(run), top.id)
	if !found || node.role != .Text_Area || len(node.lines) == 0 do return

	built, _ := dui.prev_get(ui, node.id)
	first := node.lines[0].rect
	last := node.lines[len(node.lines) - 1].rect
	above := built.rect.y - first.y
	below := last.y + last.h - built.rect.y - built.rect.h
	by := f32(action.by.y)
	if (by > 0 && above > 1) || (by < 0 && below > 1) {
		run.wheel = {node.id, by, first.y - built.rect.y}
	}
}

wheel_check :: proc(run: ^Run) {
	if run.failed || run.wheel.id == 0 do return

	node, found := node_by_id(fast(run), run.wheel.id)
	if !found || len(node.lines) == 0 do return

	count(run, "texts scrolled")
	built, _ := dui.prev_get(&fast(run).harness.ui, node.id)
	moved := node.lines[0].rect.y - built.rect.y - run.wheel.from
	check(
		run,
		moved * run.wheel.by > 0,
		"a wheel over a text scrolls it first",
		"%q moved by %v for a wheel of %v",
		node.label,
		moved,
		run.wheel.by,
	)
}
