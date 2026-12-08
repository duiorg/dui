// The OS gives addresses first, and real RAM only when a page is first written.
package main

import "core:fmt"
import "core:mem/virtual"
import "core:time"

main :: proc() {
	//odinfmt: disable
	//+show
	PAGE :: 16 * 1024 // 16 KB, this Mac's page size
	SIZE :: 1 << 30 // 1 GB = 65,536 pages

	// 1 GB. "commit" means: allowed to use it
	memory, _ := virtual.reserve_and_commit(SIZE)

	for pass in 1 ..= 2 {
		start := time.tick_now()
		for i := 0; i < SIZE; i += PAGE {
			memory[i] = 1 // one byte in each page
		}
		took := time.tick_since(start)
		fmt.printfln("pass %d: %6.1f ms", pass,
			time.duration_milliseconds(took))
	}
	//-show
	//odinfmt: enable
}
