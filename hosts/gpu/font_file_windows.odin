package doui_gpu

import "core:os"

@(private)
font_file_read :: proc(path: cstring) -> (data: []u8, mapped: bool) {
	bytes, err := os.read_entire_file(string(path), context.allocator)
	if err != nil {
		return nil, false
	}
	return bytes, false
}

@(private)
font_file_free :: proc(data: []u8, mapped: bool) {
	delete(data)
}
