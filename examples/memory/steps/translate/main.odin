// Where an address falls: which page, and which cache line inside it.
package main

import "core:fmt"
import "core:mem"

main :: proc() {
	//odinfmt: disable
	//+show
	PAGE :: 16 * 1024 // 16 KB, this Mac's page size
	LINE :: 128 // bytes the CPU moves at once

	// 100,000 numbers of 4 bytes, starting where a page starts
	numbers, _ := mem.make_aligned([]u32, 100_000, PAGE)
	first := uintptr(&numbers[0])

	for i in ([]int{0, 31, 32, 5000}) {
		// bytes from the start of the array
		address := uintptr(&numbers[i]) - first
		page := address / PAGE // which page
		offset := address % PAGE // where inside the page
		line := offset / LINE // which line of the page
		fmt.printfln("[%4d] page %d  offset %5d  line %3d",
			i, page, offset, line)
	}
	//-show
	//odinfmt: enable
}
