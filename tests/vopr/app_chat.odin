package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"
import t3 "libs:examples/t3"

// The T3 Code example: several agents answering at once while the user moves between threads.
// Replies stay in their thread, and a draft is only lost by sending it.
CHAT := Scenario {
	name = "chat",
	size = {900, 640},
	weights = #partial{
		.Wait = 5,
		.Move = 2,
		.Press = 1,
		.Click = 6,
		.Key = 2,
		.Type = 2,
		.Wheel = 2,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 2,
	},
	app = chat_app,
	create = chat_create,
	model = chat_model,
	generate = chat_generate,
	allow = chat_allow,
	predict = chat_predict,
	sync = chat_sync,
	check = chat_check,
	minimums = {
		{"messages sent", 18},
		{"replies finished", 21},
		{"replies stopped", 9},
		{"threads opened", 29},
		{"threads made", 10},
		{"switches with a draft", 13},
	},
}

Chat_Turn :: struct {
	text:    string,
	script:  int,
	stopped: bool,
}

Chat_Thread :: struct {
	title: string,
	// Messages it came with.
	old:   int,
	turns: [dynamic]Chat_Turn,
}

Chat_Project :: struct {
	name:     string,
	expanded: bool,
	threads:  [dynamic]^Chat_Thread,
}

Chat_Model :: struct {
	projects:     [dynamic]Chat_Project,
	project:      int,
	selected:     ^Chat_Thread,
	script_next:  int,
	finished:     int,
	draft:        string,
	draft_typed:  bool,
	search:       string,
	search_typed: bool,
	sidebar_open: bool,
	diff_open:    bool,
	narrow:       bool,
	plan:         bool,
	full_access:  bool,
	worktree:     bool,
	agent:        int,
	agent_loose:  bool,
	typed_at:     f64,
	menu_pressed: bool,
	menu_unsure:  bool,
}

CHAT_NARROW :: t3.NARROW_W

@(init)
chat_clock :: proc "contextless" () {
	t3.wall_now = proc() -> f64 {
		return 1_800_000_000
	}
}

chat_app :: proc(ui: ^dui.UI, data: rawptr) {
	t3.app(ui, (^t3.State)(data))
}

chat_create :: proc(config: Config) -> rawptr {
	state := new(t3.State)
	t3.state_init(state)
	return state
}

chat_model :: proc(run: ^Run) -> rawptr {
	model := new(Chat_Model)
	state := (^t3.State)(fast(run).state)
	for project in state.projects {
		append(
			&model.projects,
			Chat_Project{name = strings.clone(project.name), expanded = project.expanded},
		)
		for thread in project.threads {
			copied := new(Chat_Thread)
			copied.title = strings.clone(thread.title)
			copied.old = len(thread.messages)
			if thread.sim.active do append(&copied.turns, Chat_Turn{script = thread.sim.script})
			append(&model.projects[len(model.projects) - 1].threads, copied)
		}
	}
	model.selected = model.projects[0].threads[0]
	model.script_next = 1
	model.sidebar_open = true
	model.full_access = true
	return model
}

chat_selected :: proc(world: ^World) -> ^t3.Thread {
	return (^t3.State)(world.state).selected
}

chat_composer_focused :: proc(world: ^World) -> bool {
	state := (^t3.State)(world.state)
	return state.composer_id != 0 && world.harness.ui.focus == state.composer_id
}

chat_search_focused :: proc(world: ^World) -> bool {
	state := (^t3.State)(world.state)
	return state.search_id != 0 && world.harness.ui.focus == state.search_id
}

chat_generate :: proc(run: ^Run) -> (Action, bool) {
	model := (^Chat_Model)(run.model)
	rng := &run.rng
	world := fast(run)
	if run.down || run.blurred do return {}, false

	running := chat_selected(world).status == .Running
	writing := chat_composer_focused(world)
	if writing && model.draft != "" && !running && rng_chance(rng, 35) {
		return {kind = .Key, key = .Enter}, true
	}
	if writing && rng_chance(rng, 20) {
		return {kind = .Type, text = fmt.tprintf("msg %d ", run.step)}, true
	}
	if running && rng_chance(rng, 8) {
		stop, ok := node_find(world, .Button, "Stop")
		if ok do return aimed_at(run, .Click, stop), true
	}
	if rng_chance(rng, 8) {
		keys := []dui.Key{.N, .B, .B, .D, .K}
		return {kind = .Key, key = rng_pick(rng, keys), mods = {run_primary(run)}}, true
	}
	if rng_chance(rng, 15) {
		rows := chat_rows(world)
		shown := make([dynamic]dui.A11y_Node, context.temp_allocator)
		for row in rows {
			if row.rect.h > 20 do append(&shown, row)
		}
		if len(shown) > 0 do return aimed_at(run, .Click, rng_pick(rng, shown[:])), true
	}
	return {}, false
}

// Whether a node is inside the one with this role and label.
node_within :: proc(world: ^World, node: dui.A11y_Node, role: dui.Role, label: string) -> bool {
	nodes := world.harness.out.a11y
	for parent := node.parent; parent >= 0; parent = nodes[parent].parent {
		if nodes[parent].role == role && nodes[parent].label == label do return true
	}
	return false
}

chat_menu :: proc(world: ^World) -> (dui.A11y_Node, bool) {
	for node in world.harness.out.a11y {
		if node.role == .Menu do return node, true
	}
	return {}, false
}

// The sidebar's project and thread rows, top to bottom.
chat_rows :: proc(world: ^World) -> []dui.A11y_Node {
	rows := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in world.harness.out.a11y {
		if node.role != .Button || strings.has_prefix(node.label, "New thread in ") do continue
		if node.label == "Scroll up" || node.label == "Scroll down" do continue
		if node_within(world, node, .Scroll_Area, "Threads") do append(&rows, node)
	}
	return rows[:]
}

Chat_Row :: struct {
	project: int,
	thread:  ^Chat_Thread,
}

chat_rows_expected :: proc(model: ^Chat_Model) -> []Chat_Row {
	rows := make([dynamic]Chat_Row, context.temp_allocator)
	query := strings.to_lower(strings.trim_space(model.search), context.temp_allocator)
	for project, project_idx in model.projects {
		header := len(rows)
		append(&rows, Chat_Row{project_idx, nil})
		for thread in project.threads {
			title := strings.to_lower(thread.title, context.temp_allocator)
			if query != "" && !strings.contains(title, query) do continue
			if query != "" || project.expanded do append(&rows, Chat_Row{project_idx, thread})
		}
		if query != "" && len(rows) == header + 1 do pop(&rows)
	}
	return rows[:]
}

chat_covered :: proc(run: ^Run, pos: dui.Vec2) -> bool {
	model := (^Chat_Model)(run.model)
	if !model.narrow || !model.sidebar_open do return false

	sidebar, ok := node_find(fast(run), .Group, "Sidebar")
	return !ok || !rect_has(sidebar.rect, pos)
}

chat_allow :: proc(run: ^Run, action: Action, effect: Effect) -> bool {
	world := fast(run)
	thread := chat_selected(world)
	#partial switch action.kind {
	case .Click, .Press, .Release, .Key, .A11y_Press:
		// About to finish, so whether this still finds it running is down to the millisecond.
		sim := thread.sim
		if sim.active && sim.reply != nil {
			script := (^t3.State)(world.state).scripts[sim.script]
			if len(script.reply) - sim.pos < 420 / 4 do return false
		}
	}
	#partial switch action.kind {
	case .Click, .Press, .Release:
		if menu, open := chat_menu(world); open && !rect_has(menu.rect, effect.pos) {
			return action.kind == .Click
		}
		if chat_covered(run, effect.pos) do return action.kind == .Click
		hit, found, _ := hit_at(world, effect.pos)
		if !found do break

		// The sidebar lies over it.
		if hit.label == "Close sidebar" do return false

		// A running reply scrolls what is under the pointer.
		if thread.sim.active && node_within(world, hit, .Scroll_Area, "Conversation") do return false
		// Hovering a project shows a button at its end.
		in_list := node_within(world, hit, .Scroll_Area, "Threads")
		if in_list && effect.pos.x > hit.rect.x + hit.rect.w - 34 && hit.rect.w > 34 do return false
	}
	return true
}

chat_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Chat_Model)(run.model)
	world := fast(run)
	composing_here := chat_composer_focused(world)
	searching := chat_search_focused(world)
	model.draft_typed = false
	model.search_typed = false
	model.agent_loose = false

	#partial switch action.kind {
	case .Resize:
		narrow := action.by.x < CHAT_NARROW
		if narrow != model.narrow {
			model.narrow = narrow
			model.sidebar_open = !narrow
			model.diff_open = false
		}
	case .Type:
		model.typed_at = world.harness.time
		on_screen := !model.narrow || !model.diff_open
		model.draft_typed = composing_here || (world.harness.ui.focus == 0 && on_screen)
		model.search_typed = searching
	case .Click:
		// A click outside an open menu only closes it.
		if menu, open := chat_menu(world); open && !rect_has(menu.rect, effect.pos) do return
		if chat_covered(run, effect.pos) {
			model.sidebar_open = false
			return
		}
	case .Release:
		// Pressed on the menu's button, and let go over an item.
		hit, found, _ := hit_at(world, effect.pos)
		if found && hit.role == .Menu_Item && model.menu_pressed do chat_agent(model, hit.label)
		model.agent_loose = model.menu_unsure
	case .Press:
		hit, found, _ := hit_at(world, effect.pos)
		model.menu_unsure = false
		model.menu_pressed = found && hit.role == .Button && hit.label == t3.MODELS[model.agent]
	case .A11y_Press:
		if run.down do model.menu_unsure = true
	case .Key:
		// The keyboard may take the menu over from the press that opened it.
		if run.down do model.menu_unsure = true
		chat_key(run, model, action, composing_here, searching)
	}
	if effect.has_click do chat_click(run, model, effect.clicks)
}

// Messages that change or wrap anew out of view keep the size they had until the UI is at rest, so
// the fast copy builds them all before the two are compared.
chat_sync :: proc(run: ^Run) {
	areas: [2]dui.Scroll_State
	for &world, i in run.worlds {
		conversation := node_find(&world, .Scroll_Area, "Conversation") or_continue
		areas[i] = dui.scroll_state(&world.harness.ui, conversation.id)^
	}
	same_size := near(areas[0].content.y, areas[1].content.y, 0.1)
	// At its end, the padding below the last line may be in view or not.
	moved := abs(areas[0].offset.y - areas[1].offset.y)
	at_end := chat_selected(fast(run)).stick && moved > 0.1 && moved < 18
	// It jumps to the end once more when it learns the sizes late, and shows its bar for longer.
	bar_behind := areas[0].last_active != areas[1].last_active
	// While it learns them, it may pass for being at its end, which makes the app follow the reply.
	fast_thread := chat_selected(fast(run))
	slow_thread := chat_selected(slow(run))
	same_stick := fast_thread.stick == slow_thread.stick
	if same_size && same_stick && !at_end && !bar_behind do return

	count(run, "sizes caught up")
	if !same_size do sizes_check_due(run)
	fast(run).harness.ui.full_next = true
	world_frame(run, fast(run))
	slow_thread.stick = fast_thread.stick
	scroll_follow(run)
}

chat_key :: proc(run: ^Run, model: ^Chat_Model, action: Action, composing_here, searching: bool) {
	if action.mods == {run_primary(run)} {
		#partial switch action.key {
		case .N:
			chat_thread_new(run, model, model.project)
		case .B:
			model.sidebar_open = !model.sidebar_open
		case .D:
			model.diff_open = !model.diff_open
		case .K:
			model.sidebar_open = true
		}
		return
	}
	if action.mods != {} do return

	#partial switch action.key {
	case .Enter:
		if composing_here do chat_send(run, model)
	case .Escape:
		// With a menu open too, either may take it.
		_, menu_open := chat_menu(fast(run))
		if searching do model.search = ""
		if searching && menu_open do model.search_typed = true
	case .Backspace:
		model.draft_typed = composing_here
		model.search_typed = searching
	}
	node, focused := node_focused(fast(run))
	if focused && node.role == .Menu_Item && (action.key == .Enter || action.key == .Space) {
		// Right after typing to find an item, a space belongs to what is typed.
		finding := fast(run).harness.time - model.typed_at < 2
		if action.key == .Space && finding {
			model.agent_loose = true
		} else {
			chat_agent(model, node.label)
		}
	}
}

chat_agent :: proc(model: ^Chat_Model, label: string) {
	for name, i in t3.MODELS {
		if name == label do model.agent = i
	}
}

chat_thread_new :: proc(run: ^Run, model: ^Chat_Model, project: int) {
	thread := new(Chat_Thread)
	thread.title = "New thread"
	inject_at(&model.projects[project].threads, 0, thread)
	model.projects[project].expanded = true
	chat_select(run, model, project, thread)
	count(run, "threads made")
}

chat_select :: proc(run: ^Run, model: ^Chat_Model, project: int, thread: ^Chat_Thread) {
	if model.selected != thread && model.draft != "" do count(run, "switches with a draft")
	model.selected = thread
	model.project = project
}

chat_send :: proc(run: ^Run, model: ^Chat_Model) {
	text := strings.trim_space(model.draft)
	if text == "" || chat_selected(fast(run)).status == .Running do return

	thread := model.selected
	if thread.old == 0 && len(thread.turns) == 0 do thread.title = t3.title_from(text)
	scripts := (^t3.State)(fast(run).state).scripts
	append(&thread.turns, Chat_Turn{text = text, script = model.script_next % len(scripts)})
	model.script_next += 1
	model.draft = ""
	count(run, "messages sent")
}

chat_click :: proc(run: ^Run, model: ^Chat_Model, node: dui.A11y_Node) {
	rows := chat_rows(slow(run))
	for row, i in rows {
		if row.id != node.id do continue

		expected := chat_rows_expected(model)[i]
		if expected.thread == nil {
			project := &model.projects[expected.project]
			project.expanded = !project.expanded
			return
		}
		chat_select(run, model, expected.project, expected.thread)
		if model.narrow do model.sidebar_open = false
		count(run, "threads opened")
		return
	}
	if node.role == .Menu_Item {
		chat_agent(model, node.label)
		return
	}
	if node.label == "Close sidebar" do model.sidebar_open = false
	if node.role != .Button do return

	IN :: "New thread in "
	if strings.has_prefix(node.label, IN) {
		for project, i in model.projects {
			if project.name == node.label[len(IN):] do chat_thread_new(run, model, i)
		}
		return
	}
	switch node.label {
	case "New thread":
		chat_thread_new(run, model, model.project)
	case "Send":
		chat_send(run, model)
	case "Stop":
		thread := model.selected
		thread.turns[len(thread.turns) - 1].stopped = true
		count(run, "replies stopped")
	case "Hide sidebar":
		model.sidebar_open = false
	case "Show sidebar":
		model.sidebar_open = true
	case "Diff":
		model.diff_open = !model.diff_open
	case "Close changes":
		model.diff_open = false
	case "Clear search":
		model.search = ""
	case "Build", "Plan":
		model.plan = !model.plan
	case "Supervised", "Full access":
		model.full_access = !model.full_access
	case "Local", "Worktree":
		model.worktree = !model.worktree
	}
}

chat_check :: proc(run: ^Run, world: ^World) {
	model := (^Chat_Model)(run.model)
	state := (^t3.State)(world.state)

	DRAFT :: "a draft only changes by typing in it"
	draft := strings.to_string(state.composer)
	if model.draft_typed && world == fast(run) {
		text := run.last.text
		if run.last.kind == .Type {
			check(run, strings.contains(draft, text), DRAFT, "%q is not in %q", text, draft)
		}
		model.draft = strings.clone(draft, run.allocator)
	}
	check(run, draft == model.draft, DRAFT, "the draft is %q, not %q", draft, model.draft)

	search := strings.to_string(state.search)
	if model.search_typed && world == fast(run) do model.search = strings.clone(search, run.allocator)
	check(
		run,
		search == model.search,
		"the search is kept",
		"it is %q, not %q",
		search,
		model.search,
	)

	OPTIONS :: "the buttons do what they say"
	check(
		run,
		state.sidebar_open == model.sidebar_open,
		OPTIONS,
		"the sidebar is %v",
		state.sidebar_open,
	)
	check(run, state.diff_open == model.diff_open, OPTIONS, "the diff is %v", state.diff_open)
	check(run, state.plan == model.plan, OPTIONS, "plan is %v", state.plan)
	check(
		run,
		state.full_access == model.full_access,
		OPTIONS,
		"full access is %v",
		state.full_access,
	)
	check(run, state.worktree == model.worktree, OPTIONS, "worktree is %v", state.worktree)
	if model.agent_loose && world == fast(run) do model.agent = state.model
	check(
		run,
		state.model == model.agent,
		OPTIONS,
		"the model is %d, not %d",
		state.model,
		model.agent,
	)
	if run.failed do return

	REPLIES :: "replies stay in their thread"
	finished := 0
	for project, project_idx in model.projects {
		threads := state.projects[project_idx].threads
		check(
			run,
			len(threads) == len(project.threads),
			REPLIES,
			"%d threads, not %d",
			len(threads),
			len(project.threads),
		)
		if run.failed do return

		for expected, i in project.threads {
			thread := threads[i]
			check(
				run,
				thread.title == expected.title,
				REPLIES,
				"%q is called %q",
				expected.title,
				thread.title,
			)
			wrong := chat_thread_wrong(state, thread, expected)
			check(run, wrong == "", REPLIES, "%q: %s", thread.title, wrong)
			is_selected := state.selected == thread
			check(
				run,
				is_selected == (model.selected == expected),
				"the right thread is open",
				"%q",
				thread.title,
			)
			if !thread.sim.active do finished += len(expected.turns)
		}
	}
	if world == fast(run) && finished > model.finished {
		count(run, "replies finished", finished - model.finished)
		model.finished = finished
	}
	chat_check_screen(run, world)
}

// What is wrong with a thread's messages, if anything.
chat_thread_wrong :: proc(state: ^t3.State, thread: ^t3.Thread, expected: ^Chat_Thread) -> string {
	messages := thread.messages[expected.old:]
	running := thread.status == .Running
	for turn, turn_idx in expected.turns {
		script := state.scripts[turn.script]
		may_lack := turn.stopped || (running && turn_idx == len(expected.turns) - 1)
		if turn.text != "" {
			if len(messages) == 0 || messages[0].kind != .User do return "a sent message is gone"
			if string(messages[0].text[:]) != turn.text do return "a sent message has another text"
			messages = messages[1:]
		}
		steps := 0
		if len(messages) > 0 && messages[0].kind == .Work {
			work := messages[0].work
			steps = len(work)
			if steps > len(script.work) do return "more work than the agent did"
			for entry, i in work {
				if entry != script.work[i] do return "work of another reply"
			}
			messages = messages[1:]
		}
		if steps < len(script.work) && !may_lack do return "work is missing"

		if len(messages) == 0 || messages[0].kind != .Assistant {
			if !may_lack || turn.stopped do return "no reply"
			continue
		}
		reply := string(messages[0].text[:])
		messages = messages[1:]
		if turn.stopped {
			if strings.has_prefix(reply, "Stopped.") do continue
			CUT :: "\n\n_Interrupted._"
			if !strings.has_suffix(reply, CUT) do return "a stopped reply went on"
			reply = reply[:len(reply) - len(CUT)]
		}
		if !strings.has_prefix(script.reply, reply) do return "the text of another reply"
		if len(reply) < len(script.reply) && !may_lack do return "the reply is cut short"
	}
	if len(messages) > 0 do return "more messages than were sent"
	if running && len(expected.turns) == 0 do return "running with nothing asked"
	return ""
}

chat_check_screen :: proc(run: ^Run, world: ^World) {
	model := (^Chat_Model)(run.model)
	LIST :: "the sidebar lists the threads"
	// The fast copy leaves out the rows out of view.
	if model.sidebar_open && world == slow(run) {
		rows := chat_rows(world)
		expected := chat_rows_expected(model)
		check(run, len(rows) == len(expected), LIST, "%d rows, not %d", len(rows), len(expected))
		if run.failed do return
		for row, i in rows {
			label := model.projects[expected[i].project].name
			if expected[i].thread != nil do label = expected[i].thread.title
			check(run, row.label == label, LIST, "row %d is %q, not %q", i, row.label, label)
		}
	}
	if model.narrow && model.diff_open do return

	OPEN :: "the open thread is on screen"
	headed := false
	for node in world.harness.out.a11y {
		if node.role == .Heading &&
		   node.rect.y < t3.HEADER_H &&
		   node.label == model.selected.title {
			headed = true
		}
		if node.role != .Static_Text || !strings.contains(node.label, "msg ") do continue
		if !node_within(world, node, .Scroll_Area, "Conversation") do continue

		found := false
		for turn in model.selected.turns do found ||= turn.text == node.label
		check(run, found, OPEN, "%q is from another thread", node.label)
	}
	check(run, headed, OPEN, "its title is missing")

	thread := chat_selected(world)
	if conversation, ok := node_find(world, .Scroll_Area, "Conversation");
	   ok && thread.stick && !run.down {
		scroll := dui.scroll_state(&world.harness.ui, conversation.id)
		left := scroll.content.y - scroll.view.y - scroll.offset.y
		// Its last line shows; the padding below may not.
		check(run, left < 18, "the conversation follows the reply", "%v left below", left)
	}
}
