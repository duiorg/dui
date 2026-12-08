package dui_tests

import dui "../dui"
import "base:runtime"
import "core:os"
import "core:sync"
import "core:testing"
import "core:time"

PORTRAIT :: "examples/gallery/assets/portrait.png"

Fake_Device :: struct {
	next:     u32,
	uploads:  int,
	releases: int,
	levels:   i32,
}

fake_upload :: proc(user: rawptr, decoded: ^dui.Decoded) -> u32 {
	device := (^Fake_Device)(user)
	device.next += 1
	device.uploads += 1
	device.levels = decoded.levels
	return device.next
}

fake_release :: proc(user: rawptr, texture: u32) {
	(^Fake_Device)(user).releases += 1
}

@(private)
wait_arrival :: proc(cache: ^dui.Image_Cache) -> bool {
	deadline := time.tick_now()
	for time.tick_since(deadline) < 5 * time.Second {
		if dui.image_cache_poll(cache) do return true
		time.sleep(time.Millisecond)
	}
	return false
}

@(test)
image_decode_bytes_and_file :: proc(t: ^testing.T) {
	bytes, err := os.read_entire_file(PORTRAIT, context.allocator)
	testing.expect(t, err == nil, "read portrait")
	defer delete(bytes)

	size, _, probed := dui.image_probe(bytes)
	testing.expect(t, probed, "probe")
	testing.expect_value(t, size, [2]i32{600, 900})

	full, ok := dui.image_decode(bytes)
	testing.expect(t, ok, "decode")
	testing.expect_value(t, full.w, 600)
	testing.expect_value(t, full.levels, 1)
	testing.expect_value(t, len(full.pixels), 600 * 900 * 4)
	delete(full.pixels)

	small, small_ok := dui.image_decode_file(PORTRAIT, max_px = 90, mips = true)
	testing.expect(t, small_ok, "decode file")
	testing.expect_value(t, small.h, 90)
	testing.expect_value(t, small.size, [2]i32{600, 900})
	testing.expect(t, small.levels > 1, "mips")
	delete(small.pixels)

	_, bad := dui.image_decode({1, 2, 3})
	testing.expect(t, !bad, "garbage fails")
}

@(private)
cache_reader_thread: int

@(private)
cache_source_calls: int

cache_source :: proc(src: string, allocator: runtime.Allocator) -> ([]u8, bool) {
	sync.atomic_store(&cache_reader_thread, sync.current_thread_id())
	sync.atomic_add(&cache_source_calls, 1)
	data, err := os.read_entire_file(src, allocator)
	return data, err == nil
}

@(test)
image_cache_loads_on_worker_and_evicts :: proc(t: ^testing.T) {
	device: Fake_Device
	cache: dui.Image_Cache
	dui.image_cache_init(&cache, fake_upload, fake_release, &device)
	defer dui.image_cache_destroy(&cache)
	cache.source = cache_source

	cache.frame = 1
	id := dui.image_cache_intern(&cache, PORTRAIT)
	info := dui.image_cache_ask(&cache, id, 64)
	testing.expect_value(t, info.state, dui.Image_State.Loading)
	testing.expect(t, wait_arrival(&cache), "decode arrives")
	testing.expect(
		t,
		cache_reader_thread != 0 && cache_reader_thread != sync.current_thread_id(),
		"read on a worker",
	)

	info = dui.image_cache_ask(&cache, id, 64)
	testing.expect_value(t, info.state, dui.Image_State.Ready)
	testing.expect_value(t, info.size, dui.Vec2{600, 900})
	testing.expect(t, device.levels > 1, "uploaded with mips")
	texture, ready := dui.image_cache_draw(&cache, id, 64)
	testing.expect(t, ready && texture == device.next, "draw gives the texture")
	small := cache.list[id].h
	testing.expect(t, small <= 256, "decoded near the asked size")

	// Drawn much bigger: end of frame reloads it bigger and keeps the old texture until then.
	cache.frame = 2
	dui.image_cache_draw(&cache, id, 800)
	dui.image_cache_end_frame(&cache)
	testing.expect(t, cache.list[id].upgrading, "reloads bigger")
	testing.expect(t, wait_arrival(&cache), "bigger decode arrives")
	testing.expect(t, cache.list[id].h > small, "bigger texture")
	testing.expect_value(t, device.releases, 1)

	// Over budget and not drawn lately: the texture goes, the entry stays.
	cache.budget = 0
	cache.frame = 10
	dui.image_cache_end_frame(&cache)
	testing.expect_value(t, cache.list[id].state, dui.Cache_State.Idle)
	testing.expect_value(t, cache.evicted, 1)
	testing.expect_value(t, cache.bytes, 0)

	// The owner's own schedule forgets it.
	cache.frame = 100
	dui.image_cache_sweep(&cache, 50)
	_, known := dui.image_cache_find(&cache, PORTRAIT)
	testing.expect(t, !known, "swept")
}

@(test)
image_cache_bytes_and_stale_decodes :: proc(t: ^testing.T) {
	bytes, err := os.read_entire_file(PORTRAIT, context.allocator)
	testing.expect(t, err == nil, "read portrait")
	defer delete(bytes)

	device: Fake_Device
	cache: dui.Image_Cache
	dui.image_cache_init(&cache, fake_upload, fake_release, &device)
	defer dui.image_cache_destroy(&cache)

	id := dui.image_cache_intern_bytes(&cache, "pasted-1", bytes)
	_, _ = dui.image_cache_draw(&cache, id, 100)
	testing.expect(t, wait_arrival(&cache), "bytes decode")
	_, ready := dui.image_cache_draw(&cache, id, 100)
	testing.expect(t, ready, "ready from bytes")

	// Forgotten while loading: the late decode is dropped without an upload.
	other := dui.image_cache_intern(&cache, PORTRAIT)
	_ = dui.image_cache_ask(&cache, other, 100)
	dui.image_cache_forget(&cache, other)
	uploads := device.uploads
	for dui.decode_pending(cache.decoder) > 0 {
		dui.image_cache_poll(&cache)
		time.sleep(time.Millisecond)
	}
	testing.expect_value(t, device.uploads, uploads)

	missing := dui.image_cache_intern(&cache, "no/such/file.png")
	_ = dui.image_cache_ask(&cache, missing, 100)
	testing.expect(t, wait_arrival(&cache), "failure arrives")
	testing.expect_value(
		t,
		dui.image_cache_ask(&cache, missing, 100).state,
		dui.Image_State.Failed,
	)
}

@(test)
decoder_backpressure_and_stop :: proc(t: ^testing.T) {
	decoder: dui.Decoder
	for i in 0 ..< dui.DECODE_MAX_DONE + 6 {
		dui.decode_submit(&decoder, {image = i32(i), src = PORTRAIT, max_px = 32})
	}

	deadline := time.tick_now()
	for dui.decode_done_count(&decoder) < dui.DECODE_MAX_DONE &&
	    time.tick_since(deadline) < 5 * time.Second {
		time.sleep(time.Millisecond)
	}
	time.sleep(20 * time.Millisecond)
	testing.expect_value(t, dui.decode_done_count(&decoder), dui.DECODE_MAX_DONE)
	testing.expect(t, dui.decode_pending(&decoder) > dui.DECODE_MAX_DONE, "workers wait for room")

	decoded, ok := dui.decode_take_one(&decoder)
	testing.expect(t, ok && decoded.pixels != nil && decoded.size == {600, 900}, "a decode")
	dui.decoded_free(&decoded)

	dui.decode_stop(&decoder)
	testing.expect(t, !decoder.started, "stopped")
	testing.expect_value(t, dui.decode_pending(&decoder), 0)
}
