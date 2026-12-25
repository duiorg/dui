package gpu_test

// The golden digest of pixels, so an old and a new dui can be compared bit for bit (tests/same.nu):
// the API tests' images, and each stress screen as a new renderer draws it and as the worn one did.
//   gpu-tests digest OUT                   one line an image: its name and the hash of its pixels
//   gpu-tests digest OUT --save DIR NAME   the same, and NAME's pixels into DIR
//   gpu-tests digest-diff A B              where two saved images differ

import dui "../../dui"
import "core:fmt"
import "core:hash/xxhash"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"

Digest :: struct {
	on:        bool,
	lines:     [dynamic]string,
	// Images by test so far, for their names.
	counts:    map[string]int,
	save_dir:  string,
	save_name: string,
}

digest: Digest

image_digest :: proc(pixels: []u8, w: int, loc := #caller_location) {
	if !digest.on do return

	digest.counts[loc.procedure] += 1
	name := fmt.aprintf("%s.%d", loc.procedure, digest.counts[loc.procedure])
	digest_add(name, pixels, w)
}

stress_digest_add :: proc(name: string, worn, fresh: []u8, w, h: int) {
	if !digest.on do return

	digest_add(fmt.aprintf("stress %s new", name), fresh, w)
	digest_add(fmt.aprintf("stress %s worn", name), worn, w)
}

@(private = "file")
digest_add :: proc(name: string, pixels: []u8, w: int) {
	hash := xxhash.XXH3_64_default(pixels)
	append(&digest.lines, fmt.aprintf("%s %016x %d", name, hash, w))
	if name != digest.save_name do return

	_ = os.make_directory_all(digest.save_dir)
	path := fmt.tprintf("%s/%s", digest.save_dir, strings.join(strings.fields(name), "-"))
	width := i32(w)
	file_bytes := slice.concatenate([][]u8{slice.bytes_from_ptr(&width, 4), pixels})
	_ = os.write_entire_file(fmt.tprintf("%s.rgba", path), file_bytes)
	if w > 0 do pixels_save(pixels, w, len(pixels) / 4 / w, fmt.tprintf("%s.png", path))
}

// A worker: some stress seeds, their lines on stdout.
stress_digest_seeds :: proc(args: []string) -> int {
	digest.on = true
	counts: Stress_Counts
	for arg in args {
		seed, _ := strconv.parse_u64(arg)
		if !stress_seed(seed, &counts) do append(&digest.lines, fmt.aprintf("stress %d failed", seed))
	}
	for line in digest.lines do fmt.println(line)
	return 0
}

digest_main :: proc(renderer: ^dui.Renderer, args: []string) -> int {
	if len(args) != 1 && len(args) != 4 {
		fmt.eprintln("usage: gpu-tests digest OUT [--save DIR NAME]")
		return 2
	}
	digest.on = true
	if len(args) == 4 {
		digest.save_dir = args[2]
		digest.save_name = args[3]
	}

	// One stress screen to save: only its seed.
	if strings.has_prefix(digest.save_name, "stress ") {
		name := strings.fields(digest.save_name)[1]
		seed, _ := strconv.parse_u64(name[:strings.index_byte(name, '-')])
		counts: Stress_Counts
		defer stress_renderers_close()
		stress_seed(seed, &counts)
		return digest_write(args[0])
	}

	seeds := make([dynamic]u64)
	for seed in 1 ..= u64(STRESS_SEEDS) {
		append(&seeds, seed)
	}
	append(&seeds, ..STRESS_SAVED[:])
	worker_count := clamp(os.get_processor_core_count(), 1, 8)
	executable, _ := os.get_executable_path(context.allocator)
	workers := make([]^os.File, worker_count)
	processes := make([]os.Process, worker_count)
	for &output, worker_idx in workers {
		command := make([dynamic]string)
		append(&command, executable, "stress", "digest-seeds")
		for seed_idx := worker_idx; seed_idx < len(seeds); seed_idx += worker_count {
			append(&command, fmt.aprint(seeds[seed_idx]))
		}
		output_end, input_end, pipe_err := os.pipe()
		if pipe_err != nil {
			fmt.eprintln("digest: no pipe")
			return 2
		}
		process, start_err := os.process_start({command = command[:], stdout = input_end, stderr = os.stderr})
		os.close(input_end)
		if start_err != nil {
			fmt.eprintln("digest: can't start a worker")
			return 2
		}
		output = output_end
		processes[worker_idx] = process
	}

	draw_into_target(renderer)
	glyphs_draw(renderer)
	glyphs_retry_after_budget(renderer)
	pass_keeps_order(renderer)
	gpu_region_order(renderer)
	gpu_box_draws_without_input(renderer)
	renderer_images(renderer)
	transform_draws(renderer)
	opacity_group_bounds(renderer)

	for output, worker_idx in workers {
		text, _ := os.read_entire_file(output, context.allocator)
		_, _ = os.process_wait(processes[worker_idx])
		os.close(output)
		for line in strings.split_lines(strings.trim_space(string(text))) {
			if line != "" do append(&digest.lines, line)
		}
	}
	return digest_write(args[0])
}

@(private = "file")
digest_write :: proc(path: string) -> int {
	slice.sort(digest.lines[:])
	text := strings.concatenate({strings.join(digest.lines[:], "\n"), "\n"})
	if err := os.write_entire_file(path, transmute([]u8)text); err != nil {
		fmt.eprintfln("cannot write %s: %v", path, err)
		return 2
	}
	fmt.printfln("gpu digest: %d images", len(digest.lines))
	return 0
}

// Where two images saved by digest --save differ.
digest_diff :: proc(args: []string) -> int {
	old_bytes, old_err := os.read_entire_file(args[0], context.allocator)
	new_bytes, new_err := os.read_entire_file(args[1], context.allocator)
	if old_err != nil || new_err != nil || len(old_bytes) < 4 || len(new_bytes) < 4 {
		fmt.println("can't read the saved images")
		return 2
	}
	w := int((^i32)(raw_data(old_bytes))^)
	old_pixels := old_bytes[4:]
	new_pixels := new_bytes[4:]
	if len(old_pixels) != len(new_pixels) || w <= 0 {
		fmt.printfln("sizes differ: %d and %d bytes", len(old_pixels), len(new_pixels))
		return 0
	}
	found := pixels_differ(old_pixels, new_pixels, w, 0)
	fmt.printfln(
		"%d px differ by up to %d, in %d,%d to %d,%d",
		found.count,
		found.worst,
		found.x0,
		found.y0,
		found.x1,
		found.y1,
	)
	return 0
}
