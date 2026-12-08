// The same random jumps in a bigger and bigger area: L1, then L2, then RAM.
package main

import "core:fmt"
import "core:math/rand"
import "core:time"

//+show
main :: proc() {
	measure("64 KB", 64 << 10) // fits in L1 (128 KB)
	measure("8 MB", 8 << 20) // fits in L2 (16 MB)
	measure("512 MB", 512 << 20) // only fits in RAM
}

measure :: proc(name: string, bytes: int) {
	// each slot holds the index of the next one to visit
	next := make([]int, bytes / size_of(int))
	defer delete(next)
	make_random_loop(next) // through every slot

	JUMPS :: 20_000_000
	at := 0
	// warm up first: an idle core starts at a low speed
	for _ in 0 ..< JUMPS do at = next[at]
	start := time.tick_now()
	for _ in 0 ..< JUMPS {
		at = next[at] // waits for the read before it
	}
	took := time.tick_since(start)
	ns := f64(time.duration_nanoseconds(took)) / JUMPS
	fmt.printfln("%-7s %6.1f ns per read", name, ns)
	if at == -1 do fmt.println(at) // keeps the loop alive
}
//-show

// Sattolo's shuffle.
make_random_loop :: proc(next: []int) {
	for &x, i in next do x = i
	for i := len(next) - 1; i > 0; i -= 1 {
		j := rand.int_max(i)
		next[i], next[j] = next[j], next[i]
	}
}
