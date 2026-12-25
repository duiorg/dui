package vopr

// One copy of an app, run only as a window runs it: a frame when something happens or dui asks for
// one, and none to help the test along. What it checks holds for any app:
//   it doesn't crash or hang
//   it doesn't go on rebuilding forever
//   when nothing happens, the picture stays the same
//   left alone, it goes idle
//   with culling and memo off, the last picture is the same
// Pictures are drawn by the GPU and compared by pixel (shot.odin), so a difference nobody can
// see is none.

import dui "../../dui"

// Frames in a row that dui gives up on before it counts as rebuilding forever.
SOLO_GIVE_UPS :: 5

require_pixels: bool
pixel_checks: int

solo_step :: proc(run: ^Run, action: Action) {
	world := fast(run)
	if run.unbuilt && action.kind != .App {
		run.unbuilt = false
		world_frame(run, world)
	}
	if action.kind == .App {
		world_tick(world)
		run.scenario.apply(run, world, action)
		run.unbuilt = action.burst
		if run.unbuilt do return

		world_frame(run, world)
		solo_check(run, world)
		return
	}

	// Far enough from the last one not to be a double click.
	if action.kind == .Click do world_wait(run, world, world.harness.time + 0.6)
	effect, ok := effect_of(run, action)
	if !ok || run.failed do return

	if run.scenario.predict != nil {
		context.allocator = run.allocator
		run.scenario.predict(run, action, effect)
	}
	wheel_expect(run, action, effect)
	click_expect(run, action, effect)
	perform(run, world, action, effect)
	wheel_check(run)
	click_check(run)
	effect_done(run, action, effect)
	// Not after an edit, which changes what this compares.
	if run.scenario.check != nil do run.scenario.check(run, world)
	solo_check(run, world)
}

@(private = "file")
solo_check :: proc(run: ^Run, world: ^World) {
	step := run.step
	// A reduced scenario checks at the same actions.
	if run.last.step > 0 do step = run.last.step - 1
	if !run.failed && step % run.swarm.idle_every == 0 do solo_idle(run, world, "an idle frame changes nothing")
}

// Frames for nothing, as moves of the pointer bring. Some things take two to show.
solo_idle :: proc(run: ^Run, world: ^World, name: string) {
	// Frames that dui has asked for may well change something.
	out := world.harness.out
	due := out.next_frame || (out.wake_at > 0 && out.wake_at <= world.harness.time + TICK)
	if due do return

	before := shot_take(world)
	measured := solo_rows_measured(world)
	world_frame(run, world)
	world_frame(run, world)
	// Known gap: a list goes on measuring rows past the view in each frame, which moves its bar.
	if solo_rows_measured(world) != measured do return

	after := shot_take(world)
	when REMEASURES {
		// What changed size out of view may show it by any frame until all is measured at rest. From
		// then on nothing may change.
		if after.hash != before.hash && world.harness.ui.remeasure.at > 0 {
			count(run, "sizes caught up")
			// Not by world_wait, which comes back here.
			world.harness.time = max(world.harness.time, world.harness.ui.remeasure.at + TICK)
			world_frame(run, world)
			world_frame(run, world)
			before = shot_take(world)
			world_frame(run, world)
			after = shot_take(world)
		}
	}
	solo_same(run, before, after, name)
}

@(private = "file")
solo_rows_measured :: proc(world: ^World) -> int {
	total := 0
	for _, entry in world.harness.ui.states {
		if entry.type != dui.Rows_State do continue
		for block in (^dui.Rows_State)(entry.data).heights.blocks do total += block.known
	}
	return total
}

// Every frame ends here.
solo_settles :: proc(run: ^Run, world: ^World) {
	if world.harness.ui.reruns == 0 {
		run.gave_up = 0
		return
	}
	run.gave_up += 1
	forever := run.gave_up >= SOLO_GIVE_UPS && !run.extreme
	check(run, !forever, "dui stops rebuilding", "it gave up %d frames in a row", run.gave_up)
}

solo_end :: proc(run: ^Run) {
	run_step(run, {kind = .Cancel})
	run_step(run, {kind = .Activate})
	run_step(run, {kind = .Wait, ms = 12_000})
	world := fast(run)
	for _ in run.gave_up ..< SOLO_GIVE_UPS {
		if run.gave_up == 0 do break
		world_frame(run, world)
	}

	if run.scenario.sync != nil do run.scenario.sync(run)
	if !run.failed do check_quiet(run)

	// Last, as it leaves the app as no app would be.
	with_shortcuts := shot_take(world)
	world.slow = true
	world_frame(run, world)
	solo_same(run, with_shortcuts, shot_take(world), "culling and memo don't show", require_pixels)
}

@(private = "file")
solo_same :: proc(run: ^Run, before, after: Shot, name: string, force_draw := false) {
	if run.failed || run.extreme do return

	count(run, "pictures compared")
	if !force_draw && before.hash == after.hash do return

	count(run, "pictures drawn")
	where_at, differ := shots_differ(before, after)
	check(run, !differ, name, "the picture changed in %v", where_at)
}
