package unibreak

import "core:c"

foreign import unibreak "../../build/lib/libunibreak.a"

when !#exists("../../build/lib/libunibreak.a") {
	#panic("doui: run mise run libs")
}

LINEBREAK_MUSTBREAK :: 0
LINEBREAK_ALLOWBREAK :: 1
GRAPHEMEBREAK_BREAK :: 0

@(default_calling_convention = "c")
foreign unibreak {
	set_linebreaks_utf8 :: proc(s: [^]u8, len: c.size_t, lang: cstring, brks: [^]u8) ---
	set_graphemebreaks_utf8 :: proc(s: [^]u8, len: c.size_t, lang: cstring, brks: [^]u8) ---
	set_wordbreaks_utf8 :: proc(s: [^]u8, len: c.size_t, lang: cstring, brks: [^]u8) ---
}
