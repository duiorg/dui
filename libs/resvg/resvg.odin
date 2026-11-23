package resvg

foreign import svgr "../../build/lib/libsvgr.a"

when !#exists("../../build/lib/libsvgr.a") {
	#panic("doui: run mise run libs")
}

Svgr_Doc :: distinct rawptr

@(default_calling_convention = "c")
foreign svgr {
	svgr_parse :: proc(data: [^]u8, len: uint, color: u32) -> Svgr_Doc ---
	svgr_render :: proc(doc: Svgr_Doc, w, h, y0, rows: u32, out: [^]u8) -> bool ---
	svgr_free :: proc(doc: Svgr_Doc) ---
}
