// Same numbers, same sum, only the order of visiting changes.
package main

import "core:fmt"
import "core:math/rand"
import "core:time"

//+show
main :: proc() {
	N :: 32_000_000
	numbers := make([]u32, N)
	order := make([]u32, N) // which index to read next
	for i in 0 ..< N {
		numbers[i] = u32(i)
		order[i] = u32(i) // 0, 1, 2, 3...
	}
	sum_all("in order", numbers, order)

	rand.shuffle(order) // same indexes, random order
	sum_all("shuffled", numbers, order)
}

sum_all :: proc(name: string, numbers, order: []u32) {
	start := time.tick_now()
	sum: u64
	for i in order {
		sum += u64(numbers[i])
	}
	ms := time.duration_milliseconds(time.tick_since(start))
	fmt.printfln("%s: %6.1f ms  (sum %d)", name, ms, sum)
}
//-show
