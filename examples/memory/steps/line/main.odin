// A read is cheap when its neighbours share the cost of fetching the line.
package main

import "core:fmt"
import "core:time"

main :: proc() {
	//+show
	// 64 million numbers of 4 bytes each
	numbers := make([]u32, 64_000_000)
	for &n in numbers do n = 1

	// a line is 128 bytes, so it holds 32 numbers
	for step in ([]int{1, 8, 32}) {
		best := max(time.Duration)
		reads := 0
		for _ in 0 ..< 5 { 	// keep the fastest of 5 runs
			reads = 0
			start := time.tick_now()
			for i := 0; i < len(numbers); i += step {
				numbers[i] += 1
				reads += 1
			}
			best = min(best, time.tick_since(start))
		}
		ns := f64(time.duration_nanoseconds(best)) / f64(reads)
		fmt.printfln("step %2d: %4.1f ns per number", step, ns)
	}
	//-show
}
