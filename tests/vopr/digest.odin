package vopr

// The golden digest: what every build of every fixed seed and saved scenario puts out, hashed by
// value, so an old and a new dui can be compared bit for bit (tests/same.nu).
//   vopr digest OUT [app]                one line a run: each copy's running hash and builds
//   vopr --digest-builds RUN             every build's own hash, one line each
//   vopr --digest-text COPY BUILD RUN    that build written out field by field
// RUN is APP SEED, or a saved scenario's FILE.

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:hash/xxhash"
import "core:os"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:time"

Digest_Mode :: enum {
	Off,
	Run,
	Builds,
	Text,
}

// Everything a build puts out, as one value to walk.
Digest_Frame :: struct {
	out:           dui.Output,
	focus:         dui.Id,
	focus_visible: bool,
	clipboard:     string,
	panel_open:    bool,
	panels_shown:  int,
	// Only on the build that showed it: its strings belong to the app.
	panel:         dui.File_Panel,
}

Digest :: struct {
	mode:         Digest_Mode,
	running:      [2]u64,
	builds:       [2]int,
	panels_shown: [2]int,
	ids:          [2]map[dui.Id]u32,
	copy_idx:     int,
	text_copy:    int,
	text_build:   int,
	buffer:       [dynamic]u8,
	text:         strings.Builder,
}

digest: Digest

// Hashing walks a plan worked out once per type from its type info, so no field is left out
// and none needs listing by hand.
Op_Kind :: enum u8 {
	Bytes,
	String,
	Slice,
	Pointer,
	// Only whether it is nil: what it points to is the app's.
	Rawptr,
	// A command's union: only the part its kind uses.
	Command_Union,
	// A gradient's stops up to its count.
	Gradient,
	// Made from where in the source it was made, so it moves with any edit: by when it first came
	// out in this copy instead.
	Id,
}

Op :: struct {
	kind:      Op_Kind,
	offset:    int,
	size:      int,
	name:      string,
	type:      typeid,
	elem:      ^Plan,
	elem_size: int,
}

Plan :: struct {
	// One op a field, for writing out.
	ops:           [dynamic]Op,
	// Neighbouring plain fields in one op, for hashing.
	merged:        [dynamic]Op,
	// True when merged contains only .Bytes ops (no strings, slices, pointers or ids).
	plain_bytes:   bool,
	// True when the entire element is one contiguous .Bytes op covering elem_size.
	flat_bytes:    bool,
	plain_size:    int,
}

@(private = "file")
plans: map[typeid]^Plan

@(private = "file")
command_plans: [dui.Command_Kind]^Plan

@(private = "file")
COMMAND_KIND_OFFSET :: offset_of(dui.Command, kind)

plan_of :: proc(type: typeid) -> ^Plan {
	if plan, ok := plans[type]; ok do return plan

	plan := new(Plan)
	plans[type] = plan
	plan_add(plan, type_info_of(type), 0, "")
	for op in plan.ops {
		last := len(plan.merged) - 1
		mergeable := last >= 0 && op.kind == .Bytes && plan.merged[last].kind == .Bytes
		if mergeable && plan.merged[last].offset + plan.merged[last].size == op.offset {
			plan.merged[last].size += op.size
			continue
		}
		append(&plan.merged, op)
	}
	plan.plain_bytes = true
	for op in plan.merged {
		if op.kind != .Bytes {
			plan.plain_bytes = false
			break
		}
		plan.plain_size += op.size
	}
	info := type_info_of(type)
	plan.flat_bytes =
		plan.plain_bytes &&
		len(plan.merged) == 1 &&
		plan.merged[0].offset == 0 &&
		plan.merged[0].size == info.size
	return plan
}

@(private = "file")
path_join :: proc(parent, name: string) -> string {
	if parent == "" do return name
	if name == "" do return parent
	if strings.has_prefix(name, "[") do return strings.concatenate({parent, name})
	return strings.concatenate({parent, ".", name})
}

@(private = "file")
plan_add :: proc(plan: ^Plan, info: ^runtime.Type_Info, offset: int, name: string) {
	base := runtime.type_info_base(info)
	leaf := Op {
		kind   = .Bytes,
		offset = offset,
		size   = info.size,
		name   = name,
		type   = info.id,
	}
	if info.id == dui.Id {
		leaf.kind = .Id
		append(&plan.ops, leaf)
		return
	}
	#partial switch variant in base.variant {
	case ^runtime.Type_Info_Integer,
	     ^runtime.Type_Info_Float,
	     ^runtime.Type_Info_Boolean,
	     ^runtime.Type_Info_Enum,
	     ^runtime.Type_Info_Bit_Set,
	     ^runtime.Type_Info_Rune:
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_String:
		leaf.kind = .String
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_Array:
		for i in 0 ..< variant.count {
			element_name := fmt.aprintf("%s[%d]", name, i)
			plan_add(plan, variant.elem, offset + i * variant.elem_size, element_name)
		}
	case ^runtime.Type_Info_Slice:
		leaf.kind = .Slice
		leaf.elem = plan_of(variant.elem.id)
		leaf.elem_size = variant.elem_size
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_Dynamic_Array:
		leaf.kind = .Slice
		leaf.elem = plan_of(variant.elem.id)
		leaf.elem_size = variant.elem_size
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_Pointer:
		leaf.kind = .Rawptr
		if variant.elem != nil && variant.elem.id == dui.Gradient {
			leaf.kind = .Gradient
		} else if variant.elem != nil {
			leaf.kind = .Pointer
			leaf.elem = plan_of(variant.elem.id)
		}
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_Multi_Pointer, ^runtime.Type_Info_Procedure:
		leaf.kind = .Rawptr
		append(&plan.ops, leaf)
	case ^runtime.Type_Info_Struct:
		if .raw_union in variant.flags {
			fmt.assertf(plan == plans[dui.Command], "digest: a union outside Command, at %s", name)
			command_plans_make(variant)
			leaf.kind = .Command_Union
			append(&plan.ops, leaf)
			return
		}
		for field_idx in 0 ..< int(variant.field_count) {
			field_name := variant.names[field_idx]
			field_type := variant.types[field_idx]
			_, is_struct := runtime.type_info_base(field_type).variant.(^runtime.Type_Info_Struct)
			// Padding, which nothing sets; Command's union has no name either.
			if field_name == "_" && !is_struct do continue

			if .Using in variant.field_flags[field_idx] do field_name = ""
			field_offset := offset + int(variant.offsets[field_idx])
			plan_add(plan, field_type, field_offset, path_join(name, field_name))
		}
	case:
		fmt.panicf("digest: can't hash %s, a %v", name, info.id)
	}
}

// Which part of the union each kind of command uses. The rest holds whatever was there before.
@(private = "file")
command_part :: proc(kind: dui.Command_Kind) -> string {
	switch kind {
	case .Rect:
		return "_rect"
	case .Text, .Svg:
		return "_text"
	case .Image, .Shadow:
		return "_image"
	case .Line:
		return "_line"
	case .Gpu, .Host:
		return "_gpu"
	case .Transform_Begin:
		return "_mat"
	case .Clip:
		return "_clip"
	case .Group_Begin, .Group_End, .Transform_End:
		return ""
	}
	return ""
}

@(private = "file")
command_plans_make :: proc(union_info: ^runtime.Type_Info_Struct) {
	for kind in dui.Command_Kind {
		command_plans[kind] = new(Plan)
		part := command_part(kind)
		if part == "" do continue

		found := false
		for field_idx in 0 ..< int(union_info.field_count) {
			if union_info.names[field_idx] != part do continue

			command_plans[kind] = plan_of(union_info.types[field_idx].id)
			found = true
		}
		fmt.assertf(found, "digest: Command has no %s", part)
	}
}

@(private = "file")
bytes_write :: #force_inline proc(buffer: ^[dynamic]u8, data: rawptr, size: int) {
	at := len(buffer)
	if at + size > cap(buffer) do reserve(buffer, max(2 * cap(buffer), at + size, 4096))
	(^runtime.Raw_Dynamic_Array)(buffer).len = at + size
	runtime.mem_copy_non_overlapping(&buffer[at], data, size)
}

// raw_ids writes ids as they are, for a hash compared within one copy, which leaves the digest's
// numbering alone.
plan_hash :: proc(plan: ^Plan, base: rawptr, buffer: ^[dynamic]u8, raw_ids := false) {
	for op in plan.merged {
		at := rawptr(uintptr(base) + uintptr(op.offset))
		switch op.kind {
		case .Bytes:
			bytes_write(buffer, at, op.size)
		case .String:
			text := (^string)(at)^
			length := len(text)
			bytes_write(buffer, &length, size_of(int))
			if length > 0 do bytes_write(buffer, raw_data(text), length)
		case .Slice:
			raw := (^runtime.Raw_Slice)(at)^
			bytes_write(buffer, &raw.len, size_of(int))
			if raw.len == 0 do continue
			elem := op.elem
			if elem.flat_bytes {
				bytes_write(buffer, raw.data, raw.len * op.elem_size)
			} else if elem.plain_bytes {
				total := raw.len * elem.plain_size
				start := len(buffer)
				if start + total > cap(buffer) do reserve(buffer, max(2 * cap(buffer), start + total, 4096))
				(^runtime.Raw_Dynamic_Array)(buffer).len = start + total
				dst := uintptr(&buffer[start])
				src := uintptr(raw.data)
				for _ in 0 ..< raw.len {
					for sub in elem.merged {
						runtime.mem_copy_non_overlapping(rawptr(dst), rawptr(src + uintptr(sub.offset)), sub.size)
						dst += uintptr(sub.size)
					}
					src += uintptr(op.elem_size)
				}
			} else {
				for i in 0 ..< raw.len {
					element := rawptr(uintptr(raw.data) + uintptr(i * op.elem_size))
					plan_hash(elem, element, buffer, raw_ids)
				}
			}
		case .Pointer:
			pointer := (^rawptr)(at)^
			is_set := pointer != nil
			bytes_write(buffer, &is_set, 1)
			if is_set do plan_hash(op.elem, pointer, buffer, raw_ids)
		case .Rawptr:
			is_set := (^rawptr)(at)^ != nil
			bytes_write(buffer, &is_set, 1)
		case .Command_Union:
			kind := (^dui.Command_Kind)(uintptr(base) + COMMAND_KIND_OFFSET)^
			plan_hash(command_plans[kind], at, buffer, raw_ids)
		case .Id:
			if raw_ids {
				bytes_write(buffer, at, size_of(dui.Id))
				continue
			}
			number := id_number((^dui.Id)(at)^)
			bytes_write(buffer, &number, size_of(u32))
		case .Gradient:
			gradient := (^^dui.Gradient)(at)^
			is_set := gradient != nil
			bytes_write(buffer, &is_set, 1)
			if !is_set do continue

			bytes_write(buffer, &gradient.angle, size_of(f32))
			bytes_write(buffer, &gradient.count, size_of(u32))
			stop_count := min(int(gradient.count), dui.MAX_GRADIENT_STOPS)
			bytes_write(buffer, &gradient.stops, stop_count * size_of(dui.Gradient_Stop))
		}
	}
}

@(private = "file")
plan_text :: proc(plan: ^Plan, base: rawptr, prefix: string, out: ^strings.Builder) {
	for op in plan.ops {
		at := rawptr(uintptr(base) + uintptr(op.offset))
		path := path_join(prefix, op.name)
		switch op.kind {
		case .Bytes:
			fmt.sbprintfln(out, "%s = %v", path, any{at, op.type})
		case .String:
			fmt.sbprintfln(out, "%s = %q", path, (^string)(at)^)
		case .Slice:
			raw := (^runtime.Raw_Slice)(at)^
			for i in 0 ..< raw.len {
				element := rawptr(uintptr(raw.data) + uintptr(i * op.elem_size))
				plan_text(op.elem, element, fmt.tprintf("%s[%d]", path, i), out)
			}
			// After the elements, so one taken out shows where, not as a shorter list.
			fmt.sbprintfln(out, "%s.len = %d", path, raw.len)
		case .Pointer:
			pointer := (^rawptr)(at)^
			if pointer == nil {
				fmt.sbprintfln(out, "%s = nil", path)
			} else {
				plan_text(op.elem, pointer, path, out)
			}
		case .Rawptr:
			pointer := "set"
			if (^rawptr)(at)^ == nil do pointer = "nil"
			fmt.sbprintfln(out, "%s = %s", path, pointer)
		case .Command_Union:
			kind := (^dui.Command_Kind)(uintptr(base) + COMMAND_KIND_OFFSET)^
			plan_text(command_plans[kind], at, prefix, out)
		case .Id:
			fmt.sbprintfln(out, "%s = #%d", path, id_number((^dui.Id)(at)^))
		case .Gradient:
			gradient := (^^dui.Gradient)(at)^
			if gradient == nil {
				fmt.sbprintfln(out, "%s = nil", path)
				continue
			}
			fmt.sbprintfln(out, "%s.angle = %v", path, gradient.angle)
			fmt.sbprintfln(out, "%s.count = %v", path, gradient.count)
			for stop, i in gradient.stops[:min(int(gradient.count), dui.MAX_GRADIENT_STOPS)] {
				fmt.sbprintfln(out, "%s.stops[%d] = %v", path, i, stop)
			}
		}
	}
}

// How far two floats of a field may differ, by the field's path; -1 skips the field.
Compare_Slack :: proc(path: string) -> f32

// The first field in which a and b differ, written out with both values, or "".
plan_compare :: proc(plan: ^Plan, a, b: rawptr, prefix: string, slack: Compare_Slack) -> string {
	for op in plan.ops {
		at_a := rawptr(uintptr(a) + uintptr(op.offset))
		at_b := rawptr(uintptr(b) + uintptr(op.offset))
		switch op.kind {
		case .Bytes, .Id:
			if runtime.memory_compare(at_a, at_b, op.size) == 0 do continue

			path := path_join(prefix, op.name)
			allowed := slack(path)
			if allowed < 0 do continue
			if op.type == f32 && near((^f32)(at_a)^, (^f32)(at_b)^, allowed) do continue
			if op.type == f64 && abs((^f64)(at_a)^ - (^f64)(at_b)^) <= f64(allowed) do continue
			return fmt.tprintf("%s is %v and %v", path, any{at_a, op.type}, any{at_b, op.type})
		case .String:
			text_a := (^string)(at_a)^
			text_b := (^string)(at_b)^
			if text_a == text_b do continue

			path := path_join(prefix, op.name)
			if slack(path) < 0 do continue
			return fmt.tprintf("%s is %q and %q", path, text_a, text_b)
		case .Slice:
			raw_a := (^runtime.Raw_Slice)(at_a)^
			raw_b := (^runtime.Raw_Slice)(at_b)^
			path := path_join(prefix, op.name)
			if slack(path) < 0 do continue
			if raw_a.len != raw_b.len {
				return fmt.tprintf("%s has %d and %d", path, raw_a.len, raw_b.len)
			}
			for i in 0 ..< raw_a.len {
				element_a := rawptr(uintptr(raw_a.data) + uintptr(i * op.elem_size))
				element_b := rawptr(uintptr(raw_b.data) + uintptr(i * op.elem_size))
				element_path := fmt.tprintf("%s[%d]", path, i)
				differs := plan_compare(op.elem, element_a, element_b, element_path, slack)
				if differs != "" do return differs
			}
		case .Pointer:
			pointer_a := (^rawptr)(at_a)^
			pointer_b := (^rawptr)(at_b)^
			path := path_join(prefix, op.name)
			if (pointer_a == nil) != (pointer_b == nil) do return fmt.tprintf("%s is nil in one", path)
			if pointer_a == nil do continue

			differs := plan_compare(op.elem, pointer_a, pointer_b, path, slack)
			if differs != "" do return differs
		case .Rawptr:
			if ((^rawptr)(at_a)^ == nil) == ((^rawptr)(at_b)^ == nil) do continue
			return fmt.tprintf("%s is nil in one", path_join(prefix, op.name))
		case .Command_Union:
			kind := (^dui.Command_Kind)(uintptr(a) + COMMAND_KIND_OFFSET)^
			differs := plan_compare(command_plans[kind], at_a, at_b, prefix, slack)
			if differs != "" do return differs
		case .Gradient:
			gradient_a := (^^dui.Gradient)(at_a)^
			gradient_b := (^^dui.Gradient)(at_b)^
			path := path_join(prefix, op.name)
			if (gradient_a == nil) != (gradient_b == nil) do return fmt.tprintf("%s is nil in one", path)
			if gradient_a == nil do continue

			stop_count := min(int(gradient_a.count), dui.MAX_GRADIENT_STOPS)
			same := gradient_a.angle == gradient_b.angle && gradient_a.count == gradient_b.count
			same &&= slice.equal(gradient_a.stops[:stop_count], gradient_b.stops[:stop_count])
			if !same do return fmt.tprintf("%s is %v and %v", path, gradient_a^, gradient_b^)
		}
	}
	return ""
}

@(private = "file")
id_number :: proc(id: dui.Id) -> u32 {
	if id == 0 do return 0

	ids := &digest.ids[digest.copy_idx]
	if number, ok := ids[id]; ok do return number

	number := u32(len(ids) + 1)
	ids[id] = number
	return number
}

digest_reset :: proc() {
	for &ids in digest.ids do clear(&ids)
	digest.running = {}
	digest.builds = {}
	digest.panels_shown = {}
}

// Called after every build of either copy.
digest_build :: proc(run: ^Run, world: ^World) {
	if a11y_off_build(run, world) do return
	if digest.mode == .Off do return

	harness := &world.harness
	copy_idx := int(world.slow)
	digest.copy_idx = copy_idx
	digest.builds[copy_idx] += 1
	frame := Digest_Frame {
		out           = harness.out^,
		focus         = harness.ui.focus,
		focus_visible = harness.ui.focus_visible,
		clipboard     = string(harness.clip[:]),
		panel_open    = harness.panel_open,
		panels_shown  = harness.panels_shown,
	}
	if harness.panels_shown != digest.panels_shown[copy_idx] do frame.panel = harness.panel
	digest.panels_shown[copy_idx] = harness.panels_shown

	plan := plan_of(Digest_Frame)
	is_text_build := copy_idx == digest.text_copy && digest.builds[copy_idx] == digest.text_build
	if digest.mode == .Text && is_text_build {
		if run.step == 0 && run.last == {} {
			say("# step 0: before any action")
		} else {
			say("# step %d: %s", run.step, action_string(run.last))
		}
		strings.builder_reset(&digest.text)
		plan_text(plan, &frame, "", &digest.text)
		_, _ = os.write_string(os.stdout, strings.to_string(digest.text))
		os.exit(0)
	}

	clear(&digest.buffer)
	plan_hash(plan, &frame, &digest.buffer)
	digest.running[copy_idx] = xxhash.XXH3_64_with_seed(digest.buffer[:], digest.running[copy_idx])
	if digest.mode == .Builds {
		build_hash := xxhash.XXH3_64_with_seed(digest.buffer[:], 0)
		say("build %d %d %d %016x", copy_idx, digest.builds[copy_idx], run.step, build_hash)
	}
}

// One run as the fixed one does it, carrying on past nothing: a failed check ends it, and is
// part of what is compared.
@(private = "file")
digest_run :: proc(config: Config, steps: int, actions: []Action, saved: bool) -> string {
	digest_reset()
	run := new(Run)
	defer free(run)
	run_start(run, config)
	for step in 0 ..< steps {
		if run.failed do break

		sync.atomic_add(&progress, 1)
		action: Action
		if saved {
			action = actions[step]
		} else {
			action = action_next(run)
			action.label = strings.clone(action.label, run.allocator)
			action.text = strings.clone(action.text, run.allocator)
		}
		run_step(run, action)
	}
	if !run.failed do run_settle(run)

	status := "ok"
	if run.failed do status = fmt.aprintf("failed at step %d: %s", run.step - 1, run.failure)
	run_stop(run)
	return status
}

// The run a child is given: APP SEED or FILE.
@(private = "file")
digest_child_run :: proc(args: []string) -> string {
	watchdog_start()
	if len(args) == 1 {
		config, actions, ok := scenario_read(args[0])
		if !ok do os.exit(2)
		return digest_run(config, len(actions), actions[:], true)
	}
	scenario := scenario_find(args[0])
	if scenario == nil {
		fmt.eprintfln("no such app: %q", args[0])
		os.exit(2)
	}
	config := config_pick(scenario, u64(int_arg(args[1])))
	return digest_run(config, scenario_steps(scenario), nil, false)
}

digest_child :: proc(args: []string) {
	switch args[0] {
	case "--digest":
		digest.mode = .Run
		defer digest.mode = .Off
		status := digest_child_run(args[1:])
		say(
			"digest %016x %d %016x %d %s",
			digest.running[0],
			digest.builds[0],
			digest.running[1],
			digest.builds[1],
			status,
		)
	case "--digest-builds":
		digest.mode = .Builds
		status := digest_child_run(args[1:])
		say("end %s", status)
	case "--digest-text":
		digest.mode = .Text
		digest.text_copy = int_arg(args[1])
		digest.text_build = int_arg(args[2])
		digest_child_run(args[3:])
		say("# no such build")
	}
}

// The parent: every fixed seed and saved scenario in a child of its own, written to OUT sorted.
digest_main :: proc(args: []string) -> int {
	if len(args) == 0 {
		fmt.eprintln("usage: vopr digest OUT [app]")
		return 2
	}
	started := time.tick_now()
	only: ^Scenario
	if len(args) > 1 {
		only = scenario_find(args[1])
		if only == nil {
			fmt.eprintfln("no such app: %q", args[1])
			return 2
		}
	}

	jobs: [dynamic]Job
	for scenario in SCENARIOS {
		if only != nil && scenario != only do continue

		for seed in 1 ..= SEEDS {
			job_args := slice.clone([]string{"--digest", scenario.name, fmt.aprint(seed)})
			append(&jobs, Job{args = job_args, scenario = scenario, name = scenario.name})
		}
	}
	saved, _ := os.read_all_directory_by_path(SAVED_DIR, context.allocator)
	for file in saved {
		if !strings.has_suffix(file.name, ".txt") do continue
		if only != nil {
			config, _, ok := scenario_read(file.fullpath)
			if !ok || config.scenario != only.name do continue
		}
		job_args := slice.clone([]string{"--digest", file.fullpath})
		append(&jobs, Job{args = job_args, name = file.name})
	}
	jobs_run(jobs[:])

	lines: [dynamic]string
	builds := 0
	for job in jobs {
		run_name := fmt.aprintf("saved %s", job.name)
		if job.scenario != nil do run_name = fmt.aprintf("%s %s", job.name, job.args[2])
		if !job.result.ok || job.result.digest == "" {
			append(&lines, fmt.aprintf("%s crash %s", run_name, job.result.failure))
			continue
		}
		append(&lines, fmt.aprintf("%s %s", run_name, job.result.digest))
		fields := strings.fields(job.result.digest)
		builds += int_arg(fields[1]) + int_arg(fields[3])
	}
	slice.sort(lines[:])
	text := strings.concatenate({strings.join(lines[:], "\n"), "\n"})
	if err := os.write_entire_file(args[0], transmute([]u8)text); err != nil {
		fmt.eprintfln("cannot write %s: %v", args[0], err)
		return 2
	}
	elapsed := time.duration_seconds(time.tick_since(started))
	fmt.printfln("digest: %d runs, %d builds in %.1f s", len(lines), builds, elapsed)
	return 0
}
