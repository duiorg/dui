// One array, then pointers to particles allocated one by one: in order and shuffled.
package main

import "core:fmt"
import "core:math/rand"
import "core:time"

//+show
Particle :: struct {
	// 32 bytes: 4 fit in a line
	pos, vel:   [3]f32,
	life, size: f32,
}
FRAMES :: 50
DT :: 0.016 // seconds per frame

main :: proc() {
	array := make([]Particle, 1_000_000) // side by side
	pointers := make([]^Particle, 1_000_000)
	for &p in pointers do p = new_clone(array[0]) // one by one
	report_gap(pointers) // where did they land?

	start := time.tick_now()
	for _ in 0 ..< FRAMES {
		for &p in array do p.pos += p.vel * DT
	}
	report("array", start)
	walk("pointers", pointers) // in the order they were made
	rand.shuffle(pointers)
	walk("shuffled", pointers)
}

walk :: proc(name: string, pointers: []^Particle) {
	start := time.tick_now()
	for _ in 0 ..< FRAMES {
		for p in pointers do p.pos += p.vel * DT
	}
	report(name, start)
}
//-show

report_gap :: proc(pointers: []^Particle) {
	seen: map[int]int
	for i in 1 ..< len(pointers) {
		seen[int(uintptr(pointers[i])) - int(uintptr(pointers[i - 1]))] += 1
	}
	most, gap := 0, 0
	for distance, count in seen do if count > most do most, gap = count, distance
	fmt.printfln(
		"%.1f%% are %d bytes after the one before",
		100 * f64(most) / f64(len(pointers) - 1),
		gap,
	)
}

report :: proc(name: string, start: time.Tick) {
	ms := time.duration_milliseconds(time.tick_since(start)) / FRAMES
	fmt.printfln("%-9s %5.1f ms per frame", name, ms)
}
