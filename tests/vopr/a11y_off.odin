package vopr

// The tree left out: a native host builds no accessibility tree while no assistive technology is
// on (UI.a11y_off). A seed runs as usual, then again with the tree going off and on at random
// builds, and that second run must put out the same: commands, focus, cursor, flags, wakes and
// announcements every build, and the same tree whenever it is on, also right as it comes back.
//   vopr --a11y-off APP FIRST COUNT STEPS

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:mem/virtual"
import "core:os"

// Seeds of each app that a fixed run checks this way.
A11Y_OFF_SEEDS :: 1

A11y_Off_Mode :: enum {
	None,
	Record,
	Compare,
}

A11y_Off_Build :: struct {
	// The digest of the build's output without its tree.
	output:    u64,
	tree:      []dui.A11y_Node,
	tree_hash: u64,
	changed:   bool,
}

A11y_Off :: struct {
	mode:      A11y_Off_Mode,
	hashing:   bool,
	builds:    [2][dynamic]A11y_Off_Build,
	at:        [2]int,
	rng:       Rng,
	arena:     virtual.Arena,
	allocator: mem.Allocator,
	// How often the second run turned the tree on and off, to know it did.
	turned_on: int,
	off:       int,
}

a11y_off: A11y_Off

// Called after every build of either copy, from digest_build; true when it took the build.
a11y_off_build :: proc(run: ^Run, world: ^World) -> bool {
	pass := &a11y_off
	if pass.mode == .None || pass.hashing do return false

	harness := &world.harness
	ui := &harness.ui
	out := harness.out
	copy_idx := int(world.slow)
	build_idx := pass.at[copy_idx]
	pass.at[copy_idx] += 1

	tree := out.a11y
	changed := out.a11y_changed
	out.a11y = nil
	out.a11y_changed = false
	pass.hashing = true
	digest.mode = .Run
	digest_build(run, world)
	digest.mode = .Off
	pass.hashing = false
	out.a11y = tree
	out.a11y_changed = changed
	output := digest.running[copy_idx]

	if pass.mode == .Record {
		prev_builds := pass.builds[copy_idx][:]
		recorded: A11y_Off_Build
		if !changed && len(prev_builds) > 0 {
			prev := prev_builds[len(prev_builds) - 1]
			recorded = {
				output    = output,
				tree      = prev.tree,
				tree_hash = prev.tree_hash,
				changed   = false,
			}
		} else {
			recorded = {
				output    = output,
				tree      = tree_clone(tree, pass.allocator),
				tree_hash = a11y_full_hash(tree),
				changed   = changed,
			}
		}
		append(&pass.builds[copy_idx], recorded)
		return true
	}

	recorded := pass.builds[copy_idx][:]
	check(run, build_idx < len(recorded), "the tree left out builds as often", "build %d", build_idx)
	if run.failed do return true

	want := recorded[build_idx]
	check(run, output == want.output, "the tree left out changes nothing else", "build %d", build_idx)
	built := tree_built(ui)
	if built {
		same := a11y_full_hash(out.a11y) == want.tree_hash
		check(run, same, "the tree comes out the same", "build %d", build_idx)
	} else {
		// What the checks after the build read.
		check(run, len(out.a11y) == 0, "the tree left out is left out", "build %d", build_idx)
		out.a11y = want.tree
		out.a11y_changed = want.changed
	}
	if run.failed do return true

	if !rng_chance(&pass.rng, 15) do return true

	if tree_off(ui) {
		tree_turn(ui, true)
		pass.turned_on += 1
		same := a11y_full_hash(out.a11y) == want.tree_hash
		check(run, same, "the tree comes back the same", "build %d", build_idx)
		out.a11y_changed = want.changed
	} else {
		tree_turn(ui, false)
		pass.off += 1
	}
	return true
}

// tests/same.nu builds these tests against an older dui too, which may have no tree to leave out
// (#defined can't see into another package).
@(private = "file")
has_a11y_off :: proc() -> bool {
	return #exists("../../dui/a11y_off.odin")
}

@(private = "file")
tree_off :: proc(ui: ^dui.UI) -> bool {
	when #exists("../../dui/a11y_off.odin") {
		return ui.a11y_off
	} else {
		return false
	}
}

@(private = "file")
tree_built :: proc(ui: ^dui.UI) -> bool {
	when #exists("../../dui/a11y_off.odin") {
		return !ui.a11y_off || ui.a11y_frame == ui.frame
	} else {
		return true
	}
}

@(private = "file")
tree_turn :: proc(ui: ^dui.UI, on: bool) {
	when #exists("../../dui/a11y_off.odin") do dui.a11y_tree_set(ui, on)
}

// A copy that outlives the frame: strings and slices too, found from the type so none is missed.
@(private = "file")
tree_clone :: proc(nodes: []dui.A11y_Node, allocator: mem.Allocator) -> []dui.A11y_Node {
	copied := nodes
	value_clone(&copied, type_info_of([]dui.A11y_Node), allocator)
	return copied
}

@(private = "file")
value_clone :: proc(data: rawptr, info: ^runtime.Type_Info, allocator: mem.Allocator) {
	#partial switch variant in runtime.type_info_base(info).variant {
	case ^runtime.Type_Info_Struct:
		for field_idx in 0 ..< variant.field_count {
			field := rawptr(uintptr(data) + variant.offsets[field_idx])
			value_clone(field, variant.types[field_idx], allocator)
		}
	case ^runtime.Type_Info_String:
		text := (^string)(data)
		bytes := make([]u8, len(text^), allocator)
		copy(bytes, text^)
		text^ = string(bytes)
	case ^runtime.Type_Info_Slice:
		raw := (^runtime.Raw_Slice)(data)
		size := raw.len * variant.elem_size
		bytes, _ := mem.alloc_bytes_non_zeroed(size, variant.elem.align, allocator)
		mem.copy(raw_data(bytes), raw.data, size)
		raw.data = raw_data(bytes)
		for item_idx in 0 ..< raw.len {
			item := rawptr(uintptr(raw.data) + uintptr(item_idx * variant.elem_size))
			value_clone(item, variant.elem, allocator)
		}
	case ^runtime.Type_Info_Array:
		for item_idx in 0 ..< variant.count {
			item := rawptr(uintptr(data) + uintptr(item_idx * variant.elem_size))
			value_clone(item, variant.elem, allocator)
		}
	case ^runtime.Type_Info_Pointer, ^runtime.Type_Info_Dynamic_Array, ^runtime.Type_Info_Map:
		fmt.panicf("a11y off: can't copy a %v in a node", info.id)
	}
}

// One child's seeds: each runs as usual, then with the tree going off and on.
a11y_off_child :: proc(args: []string) {
	scenario := scenario_find(args[0])
	first := int_arg(args[1])
	seed_count := int_arg(args[2])
	steps := int_arg(args[3])
	watchdog_start()

	pass := &a11y_off
	if pass.allocator.procedure == nil {
		_ = virtual.arena_init_growing(&pass.arena)
		pass.allocator = virtual.arena_allocator(&pass.arena)
	}
	pass.turned_on = 0
	pass.off = 0
	for seed in first ..< first + seed_count {
		say("seed %d", seed)
		config := config_pick(scenario, u64(seed))
		actions := make([dynamic]Action)
		for &builds in pass.builds do builds = make([dynamic]A11y_Off_Build, pass.allocator)

		digest_reset()
		pass.mode = .Record
		pass.at = {}
		seed_run(config, steps, &actions, nil)

		digest_reset()
		pass.mode = .Compare
		pass.at = {}
		pass.rng = {u64(seed) * 0x9e3779b97f4a7c15 + 0xa11}
		actions_run(config, actions[:])
		for copy_idx in 0 ..< 2 {
			if pass.at[copy_idx] == len(pass.builds[copy_idx]) do continue

			say("failure the tree left out builds as often")
			say("detail copy %d: %d builds, %d before", copy_idx, pass.at[copy_idx], len(pass.builds[copy_idx]))
			os.exit(EXIT_FAILED)
		}

		pass.mode = .None
		delete(actions)
		virtual.arena_free_all(&pass.arena)
	}
	say("count %d turned on", pass.turned_on)
	say("count %d turned off", pass.off)
}

// The fixed run's part, the first seeds of every app: jobs that go first in its pool, as they
// take the longest.
a11y_off_jobs :: proc() -> [dynamic]Job {
	jobs: [dynamic]Job
	for scenario in SCENARIOS {
		if !has_a11y_off() do break

		job := job_seeds(scenario, 1, A11Y_OFF_SEEDS, scenario_steps(scenario))
		job.args[0] = "--a11y-off"
		append(&jobs, job)
	}
	return jobs
}

// Says how they went; returns how many failed.
a11y_off_report :: proc(jobs: []Job) -> int {
	failures := 0
	turned_on := 0
	for job in jobs {
		turned_on += job.result.counts["turned on"]
		if job.result.ok do continue

		failures += 1
		fmt.printfln("FAIL a11y off %s seed %d: %s", job.name, job.result.seed, job.result.failure)
		fmt.printfln("     %s", job.result.detail)
	}
	if has_a11y_off() && failures == 0 && turned_on == 0 {
		failures += 1
		fmt.println("FAIL a11y off: the tree never came back on")
	}
	fmt.printfln(
		"vopr a11y off: %d apps, %d seeds, the tree back on %d times: %d failed",
		len(SCENARIOS),
		len(jobs) * A11Y_OFF_SEEDS,
		turned_on,
		failures,
	)
	return failures
}
