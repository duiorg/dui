package vopr

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:mem/virtual"
import "core:os"
import "core:strings"

Config :: struct {
	scenario: string,
	seed:     u64,
	platform: dui.Platform,
	size:     [2]int,
	motion:   int,
	// Windows high contrast: dui draws in the system's few colours.
	forced:   bool,
}

Minimum :: struct {
	name:  string,
	count: int,
}

// One app and what is known about it.
Scenario :: struct {
	name:     string,
	size:     [2]int,
	// Steps of one seed in the fixed run; 0 is STEPS.
	steps:    int,
	// Seeds in the fixed run; 0 is SEEDS.
	seeds:    int,
	// One copy runs, not two (solo.odin), and App actions in a burst are built together with the
	// one after them.
	solo:     bool,
	// How fast animations run; 0 is off.
	motion:   int,
	// How often each kind of action comes up, before the seed skews it.
	weights:  [Action_Kind]int,
	keys:     []dui.Key,
	// How far the two copies may differ, where each works out by its own guesses where things are.
	slack:    f32,
	// Holds a rows list, whose bar shifts a little as it goes on measuring rows past the view.
	measures: bool,
	// Known gap: a box out of view skips its glide, so while the slow copy still glides one, only
	// what each command is, its colour, place, opacity and text must agree.
	glides:   bool,
	// Its check finds what it drew by colour, which high contrast replaces.
	by_color: bool,
	app:      proc(ui: ^dui.UI, state: rawptr),
	create:   proc(config: Config) -> rawptr,
	model:    proc(run: ^Run) -> rawptr,
	// The scenario's own idea of what to do next; false leaves it to the general one.
	generate: proc(run: ^Run) -> (Action, bool),
	// False for an action that lands too close to an edge to call.
	allow:    proc(run: ^Run, action: Action, effect: Effect) -> bool,
	// Sees the screen and the action before dui gets it, and works out what should happen.
	predict:  proc(run: ^Run, action: Action, effect: Effect),
	// Brings the copies back together where they may drift apart, before they are compared.
	sync:     proc(run: ^Run),
	// Carries out an App action on one world.
	apply:    proc(run: ^Run, world: ^World, action: Action),
	// The state and the screen must match the model.
	check:    proc(run: ^Run, world: ^World),
	// What a batch of seeds must have reached, or it tests less than it claims.
	minimums: []Minimum,
}

Run :: struct {
	config:    Config,
	scenario:  ^Scenario,
	rng:       Rng,
	swarm:     Swarm,
	worlds:    [2]World,
	model:     rawptr,
	step:      int,
	builds:    int,
	trace:     u64,
	counts:    map[string]int,
	pointer:   dui.Vec2,
	press:     dui.Id,
	down:      bool,
	blurred:   bool,
	// In a solo run: the last action was an edit that no frame has shown yet.
	unbuilt:   bool,
	// The app has passed a value no real one would, so only a crash or a hang counts.
	extreme:   bool,
	// The app has asked for something that goes on for longer than a run waits at its end.
	lasts:     bool,
	// The app has made a box clickable without asking whether it was clicked.
	unheard:   bool,
	// Frames in a row that dui gave up on.
	gave_up:   int,
	// The text the last action's wheel must scroll, if any.
	wheel:     Wheel_Text,
	// The control the last action clicks, if any.
	click:     Click_Due,
	// Until then a wheel goes on with the gesture before it.
	wheel_until: f64,
	failed:    bool,
	failure:   string,
	detail:    string,
	record:    ^os.File,
	// A saved scenario: each step must find its control, or it no longer tests what it was kept for.
	saved:     bool,
	arena:     virtual.Arena,
	allocator: mem.Allocator,
	last:      Action,
}

// The run on this thread, for the crash report.
@(thread_local)
current_run: ^Run

fast :: proc(run: ^Run) -> ^World {
	return &run.worlds[0]
}

slow :: proc(run: ^Run) -> ^World {
	return &run.worlds[1]
}

// The first failed check ends the run. name says which rule broke and is what the reducer keeps
// looking for, so it never holds values.
check :: proc(run: ^Run, ok: bool, name: string, format := "", args: ..any) {
	if ok || run.failed do return

	run.failed = true
	run.failure = strings.clone(name, run.allocator)
	run.detail = fmt.aprintf(format, ..args, allocator = run.allocator)
}

count :: proc(run: ^Run, name: string, amount := 1) {
	run.counts[name] += amount
}

run_start :: proc(run: ^Run, config: Config, record: ^os.File = nil) {
	run.config = config
	run.scenario = scenario_find(config.scenario)
	run.record = record
	run.rng = {config.seed * 0x2545f4914f6cdd1d + 0x9e37}
	_ = virtual.arena_init_growing(&run.arena)
	run.allocator = virtual.arena_allocator(&run.arena)
	run.counts = make(map[string]int, 32, run.allocator)
	run.swarm = swarm_pick(run)
	current_run = run

	for &world, i in worlds_live(run) {
		world_start(run, &world, i == 1)
	}
	if run.scenario.model != nil {
		context.allocator = run.allocator
		run.model = run.scenario.model(run)
	}
	if !run.scenario.solo do check_step(run)
}

worlds_live :: proc(run: ^Run) -> []World {
	if run.scenario.solo do return run.worlds[:1]
	return run.worlds[:]
}

run_stop :: proc(run: ^Run) {
	for &world in worlds_live(run) {
		world_stop(&world)
	}
	virtual.arena_destroy(&run.arena)
	current_run = nil
}

run_step :: proc(run: ^Run, action: Action) {
	if run.failed do return

	action := action
	if run.record != nil {
		if action.step == 0 do action.step = run.step + 1
		line := fmt.tprintf("%s\n", action_string(action))
		_, _ = os.write_string(run.record, line)
	}
	run.last = action
	if run.scenario.solo {
		solo_step(run, action)
		run.step += 1
		free_all(context.temp_allocator)
		return
	}

	if action.kind == .Click {
		// Far enough from the last one not to be a double click.
		for &world in run.worlds {
			world_wait(run, &world, world.harness.time + 0.6)
		}
		wait_past_due(run)
	}
	focus_before := fast(run).harness.ui.focus
	effect, ok := effect_of(run, action)
	if ok && run.scenario.allow != nil do ok = run.scenario.allow(run, action, effect)
	if ok {
		if run.scenario.predict != nil {
			context.allocator = run.allocator
			run.scenario.predict(run, action, effect)
		}
		wheel_expect(run, action, effect)
		click_expect(run, action, effect)
		for &world in run.worlds {
			perform(run, &world, action, effect)
		}
		wheel_check(run)
		click_check(run)
		if action.kind == .Wait do wait_past_due(run)
		focus_follow(run, focus_before)
		if run.scenario.measures do frames_even(run)
		if run.scenario.sync != nil && !run.failed do run.scenario.sync(run)
		focus_age_follow(run)
		when DUMP do dump_step(run, action)
		effect_done(run, action, effect)
		check_step(run)
	}
	run.step += 1
	free_all(context.temp_allocator)
}

// The slow copy draws more frames, for what moves off screen, so a timer may start up to a frame
// later in it. A wait never ends with one gone off in only one copy.
@(private = "file")
wait_past_due :: proc(run: ^Run) {
	until: f64
	for &world in run.worlds {
		harness := &world.harness
		wake_at := harness.out.wake_at
		if wake_at > harness.time && wake_at <= harness.time + TICK do until = max(until, wake_at)
	}
	if until == 0 do return

	for &world in run.worlds {
		world_wait(run, &world, until)
	}
}

// A rows list knows more heights after each build, and how far a scroll goes depends on those, so
// the copy that built less catches up.
@(private = "file")
frames_even :: proc(run: ^Run) {
	fast_ui := &fast(run).harness.ui
	slow_ui := &slow(run).harness.ui
	for !run.failed && fast_ui.frame != slow_ui.frame {
		behind := fast(run)
		if slow_ui.frame < fast_ui.frame do behind = slow(run)
		world_frame(run, behind)
	}
}

// Lets go of everything and waits: whatever was going on must come to rest by itself.
run_settle :: proc(run: ^Run) {
	if run.scenario.solo {
		solo_end(run)
		return
	}

	run_step(run, {kind = .Cancel})
	run_step(run, {kind = .Activate})
	run_step(run, {kind = .Wait, ms = 12_000})
	for &world in run.worlds {
		check_rest(run, &world)
	}
	if !run.failed do check_quiet(run)
}

// What an action comes down to on the screen as it is.
Effect :: struct {
	pos:        dui.Vec2,
	target:     dui.A11y_Node,
	has_target: bool,
	// The control this action clicks, by pointer, keyboard or assistive technology.
	clicks:     dui.A11y_Node,
	has_click:  bool,
	nth:        int,
}

// False when the action has nothing to act on, or lands too close to an edge to call: a reduced
// scenario may have lost the step that put the target there.
effect_of :: proc(run: ^Run, action: Action) -> (Effect, bool) {
	effect: Effect
	world := fast(run)
	if action.role != .None {
		node, ok := node_find(world, action.role, action.label, action.nth)
		may_miss := !run.saved || action.gone
		check(
			run,
			ok || may_miss,
			"a saved step finds its control",
			"it isn't on screen; point the step at another, or add gone=1 if that is right",
		)
		if !ok do return {}, false

		effect.target = node
		effect.has_target = true
		percent := dui.Vec2{f32(action.at.x), f32(action.at.y)} / 100
		effect.pos = {node.rect.x + node.rect.w * percent.x, node.rect.y + node.rect.h * percent.y}
	} else {
		effect.pos = {f32(action.at.x), f32(action.at.y)}
	}

	#partial switch action.kind {
	case .Key, .Key_Down, .Key_Up, .Type, .Compose:
		// The system sends keys to the window in front.
		if run.blurred do return {}, false
	}

	#partial switch action.kind {
	case .Press, .Release, .Click:
		pos := effect.pos
		if action.kind == .Release && action.role == .None && action.at == {} {
			pos = run.pointer
			effect.pos = pos
		}
		hit, found, clear := hit_at(world, pos)
		if !clear do return {}, false

		enabled := found && .Disabled not_in hit.states
		same_press := action.kind == .Click || (run.down && run.press == hit.id)
		if enabled && action.kind != .Press && same_press {
			effect.clicks = hit
			effect.has_click = true
		}
		if action.kind == .Click && run.down do return {}, false
		if action.kind == .Press && run.down do return {}, false
		if action.kind == .Release && !run.down do return {}, false
	case .Key:
		if action.mods != {} do break

		node, focused := node_focused(world)
		if !focused || !node.clickable || .Disabled in node.states do break

		takes: bool
		#partial switch node.role {
		case .Button, .Tab:
			takes = action.key == .Enter || action.key == .Space
		case .Link:
			// As in browsers: Space scrolls.
			takes = action.key == .Enter
		case .Checkbox, .Switch:
			takes = action.key == .Space
		}
		if takes {
			effect.clicks = node
			effect.has_click = true
		}
	case .A11y_Press:
		if !effect.has_target do return {}, false

		if effect.target.clickable && .Disabled not_in effect.target.states {
			effect.clicks = effect.target
			effect.has_click = true
		}
	case .A11y_Set:
		if !effect.has_target do return {}, false
	}
	if effect.has_click do effect.nth = node_nth(world, effect.clicks)
	return effect, true
}

effect_done :: proc(run: ^Run, action: Action, effect: Effect) {
	#partial switch action.kind {
	case .Move, .Click:
		run.pointer = effect.pos
		if action.kind == .Click do run.blurred = false
	case .Press:
		run.pointer = effect.pos
		run.down = true
		run.blurred = false
		run.press = fast(run).harness.ui.active
	case .Release:
		run.pointer = effect.pos
		run.down = false
		run.press = 0
	case .Wheel:
		run.pointer = effect.pos
		run.press = fast(run).harness.ui.active
	case .Cancel:
		run.down = false
		run.press = 0
	case .Blur:
		run.down = false
		run.press = 0
		run.blurred = true
	case .Activate:
		run.blurred = false
	}
}

perform :: proc(run: ^Run, world: ^World, action: Action, effect: Effect) {
	if run.failed do return

	harness := &world.harness
	ui := &harness.ui
	pos := effect.pos
	between :: proc(run: ^Run, world: ^World, burst: bool) {
		if !burst do world_frame(run, world)
	}

	switch action.kind {
	case .Wait:
		world_wait(run, world, harness.time + f64(action.ms) / 1000)
		return
	case .Move:
		world_tick(world)
		dui.input_pointer_move(ui, pos)
		check_unseen_move(run, world)
		return
	case .Press:
		world_tick(world)
		dui.input_pointer_move(ui, pos)
		between(run, world, action.burst)
		dui.input_pointer_button(ui, .Left, true, pos)
	case .Release:
		world_tick(world)
		if pos != run.pointer {
			dui.input_pointer_move(ui, pos)
			between(run, world, action.burst)
		}
		dui.input_pointer_button(ui, .Left, false, pos)
	case .Click:
		dui.input_pointer_move(ui, pos)
		between(run, world, action.burst)
		button := dui.Mouse_Button.Left
		if action.value == RIGHT_BUTTON do button = .Right
		dui.input_pointer_button(ui, button, true, pos)
		between(run, world, action.burst)
		world_tick(world)
		dui.input_pointer_button(ui, button, false, pos)
	case .Key:
		world_tick(world)
		dui.input_key(ui, action.key, action.mods)
		between(run, world, action.burst)
		dui.input_key(ui, action.key, action.mods, down = false)
		ui.mods = {}
	case .Key_Down:
		world_tick(world)
		dui.input_key(ui, action.key, action.mods)
	case .Key_Up:
		world_tick(world)
		dui.input_key(ui, action.key, action.mods, down = false)
		ui.mods = {}
	case .Type:
		world_tick(world)
		dui.input_text(ui, action.text)
	case .Compose:
		world_tick(world)
		dui.input_compose(ui, action.text, len(action.text))
	case .Wheel:
		world_tick(world)
		by := dui.Vec2{f32(action.by.x), f32(action.by.y)}
		dui.input_wheel(ui, by, pos, action.value == 1)
	case .Resize:
		world_tick(world)
		harness.size = {f32(action.by.x), f32(action.by.y)}
	case .Blur:
		world_tick(world)
		dui.input_window_focus(ui, false)
	case .Activate:
		world_tick(world)
		dui.input_window_focus(ui, true)
	case .Cancel:
		world_tick(world)
		dui.input_pointer_cancel(ui)
	case .A11y_Press:
		world_tick(world)
		dui.input_a11y(ui, effect.target.id, .Press)
	case .A11y_Set:
		world_tick(world)
		dui.input_a11y(ui, effect.target.id, .Set_Value, fmt.tprint(action.value))
	case .App:
		world_tick(world)
		if run.scenario.apply != nil {
			context.allocator = mem.dynamic_arena_allocator(&world.app_arena)
			run.scenario.apply(run, world, action)
		}
	}
	world_frame(run, world)
}

crash_report :: proc(prefix, message: string, loc: runtime.Source_Code_Location) -> ! {
	run := current_run
	fmt.eprintfln("%s at %s(%d:%d): %s", prefix, loc.file_path, loc.line, loc.column, message)
	if run != nil {
		file_name := loc.file_path
		if slash := strings.last_index_any(file_name, "/\\"); slash >= 0 {
			file_name = file_name[slash + 1:]
		}
		fmt.printfln("failure %s %s %d", prefix, file_name, loc.line)
		fmt.printfln("detail step %d, %s: %s", run.step, action_string(run.last), message)
	}
	os.exit(EXIT_FAILED)
}

// Infinity or NaN times 0 is NaN.
finite :: #force_inline proc(rect: dui.Rect) -> bool {
	return rect.x * 0 + rect.y * 0 + rect.w * 0 + rect.h * 0 == 0
}
