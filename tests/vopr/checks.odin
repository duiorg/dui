package vopr

import dui "../../dui"
import "core:fmt"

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
	before := shown_of(world)
	// Known gap: a list keeps the focused row built by its index, so with rows added or taken out
	// above it, focus out of view is lost, and comes back if the row does within a few frames.
	returning := run.scenario.measures && world.harness.ui.focus_dropped != 0
	world_frame(run, world)
	if !run.failed && !returning do check_same_shown(run, world, before, name)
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
	check_ids(run, world)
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
	if run.failed do return

	if run.step % run.swarm.idle_every == 0 {
		// The slow copy too, or the two would differ by a frame.
		for &idle in run.worlds {
			check_idle(run, &idle, "an idle frame changes nothing")
		}
	}
	run.trace = dui.mix(run.trace ~ ui.last_hash, shown_of(world).a11y)
}

@(private = "file")
check_ids :: proc(run: ^Run, world: ^World) {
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
	}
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
		lagging_bar := run.scenario.measures && fast_node.role == .Scroll_Bar
		same_kind := fast_node.role == slow_node.role && fast_node.label == slow_node.label
		check(
			run,
			same_kind,
			RULE,
			"%v %q in the fast copy, %v %q in the slow one",
			fast_node.role,
			fast_node.label,
			slow_node.role,
			slow_node.label,
		)
		same_state :=
			fast_node.value == slow_node.value &&
			fast_node.states == slow_node.states &&
			fast_node.sel_start == slow_node.sel_start &&
			fast_node.sel_end == slow_node.sel_end
		check(
			run,
			same_state,
			RULE,
			"%v %q is %q %v in the fast copy, %q %v in the slow one",
			fast_node.role,
			fast_node.label,
			fast_node.value,
			fast_node.states,
			slow_node.value,
			slow_node.states,
		)
		check(
			run,
			rects_near(fast_node.rect, slow_node.rect, max(slack, 0.6)) || lagging_bar,
			RULE,
			"%v %q is at %v in the fast copy, %v in the slow one",
			fast_node.role,
			fast_node.label,
			fast_node.rect,
			slow_node.rect,
		)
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
		fast_node, _ := node_by_id(slow_world, fast_focus)
		slow_node, _ := node_by_id(slow_world, slow_focus)
		check(
			run,
			false,
			"fast and slow focus the same",
			"%v %q in the fast copy, %v %q at %v in the slow one",
			fast_node.role,
			fast_node.label,
			slow_node.role,
			slow_node.label,
			slow_node.rect,
		)
	}

	same_cursor := fast_world.harness.out.cursor == slow_world.harness.out.cursor
	// A pixel apart, the pointer can be over a control's edge in one and not in the other.
	_, _, clear_of_edges := hit_at(slow_world, run.pointer)
	if run.scenario.slack > 0 && !clear_of_edges do return
	check(run, same_cursor, RULE, "the cursor differs")
	check_twin_paint(run, fast_world, slow_world)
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
		same :=
			fast_command.kind == slow_command.kind &&
			fast_command.color == slow_command.color &&
			rects_near(fast_command.rect, slow_command.rect, max(slack, 0.6)) &&
			near(fast_command.opacity, slow_command.opacity, 0.01)
		if same && fast_command.kind == .Text do same = fast_command.text == slow_command.text
		if !same && sliver(fast_seen[fast_idx], edge) {
			fast_idx += 1
			continue
		}
		if !same && sliver(slow_seen[slow_idx], edge) {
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
			"command %d is %v %v %v in the fast copy, %v %v %v in the slow one",
			fast_idx,
			fast_command.kind,
			fast_command.rect,
			fast_command.color,
			slow_command.kind,
			slow_command.rect,
			slow_command.color,
		)
		if run.failed do return
		fast_idx += 1
		slow_idx += 1
	}
	for fast_idx < len(fast_commands) && sliver(fast_seen[fast_idx], edge) do fast_idx += 1
	for slow_idx < len(slow_commands) && sliver(slow_seen[slow_idx], edge) do slow_idx += 1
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
		case .Group_Begin, .Group_End, .Line:
		case:
			seen = dui.rect_intersect(command.rect, clip)
			if transforms == 0 && (seen.w <= 0 || seen.h <= 0) do continue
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
	before := shown_of(world)
	world_frame(run, world)
	if unseen {
		count(run, "moves skipped")
		check_same_shown(run, world, before, "a skipped pointer move changes nothing")
	}
}

// Known gap: when the focused control goes away, dui looks for the nearest stop among the ones
// built, so culling and memo can change which neighbour gets focus. The slow copy follows the
// fast one there, and they go on from the same place.
focus_follow :: proc(run: ^Run, focus_before: dui.Id) {
	if run.failed do return

	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	still := focus_before == 0
	if !still do _, still = node_by_id(slow(run), focus_before)
	dropped := fast_ui.focus_dropped != 0 || slow_ui.focus_dropped != 0
	if still && !dropped do return
	if fast_ui.focus != slow_ui.focus {
		count(run, "focus neighbours differ")
		dui.set_focus(slow_ui, fast_ui.focus, fast_ui.focus_visible)
		slow_ui.focus_by_key = false
		slow_ui.focus_dropped = 0
		world_frame(run, slow(run))
	}
	scroll_follow(run)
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

// Known gap: a part that changes out of view keeps the size it had until it comes back, so the fast
// copy builds everything once where that shows.
sizes_follow :: proc(run: ^Run) {
	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	for id, entry in fast_ui.states {
		if entry.type != dui.Scroll_State do continue

		from := (^dui.Scroll_State)(entry.data)
		to := dui.peek_state(slow_ui, id, dui.Scroll_State)
		if to == nil || near(from.content.y, to.content.y, 0.1) do continue

		count(run, "sizes caught up")
		fast_ui.full_next = true
		world_frame(run, fast(run))
		scroll_follow(run)
		return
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
