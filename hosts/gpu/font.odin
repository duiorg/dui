package doui_gpu

import doui "../../doui"
import "core:c"
import "core:os"
import "core:strings"

SYNTHETIC_SKEW :: 0.25
SYNTHETIC_BOLD :: 1.0 / 24
BOLD_WEIGHT :: 700

DEFAULT_ASCENT :: 0.9
DEFAULT_DESCENT :: 0.25

Font_File :: struct {
	path: string,
	data: []u8,
}

Face :: struct {
	file:          int,
	bold:          bool,
	italic:        bool,
	face:          FT_Face,
	harfbuzz_font: Hb_Font,
	em_per_unit:   f32,
	ascent:        f32,
	descent:       f32,
	space_advance: f32,
	embolden:      f32,
	colr:          bool,
}

Fonts :: struct {
	library:   FT_Library,
	files:     [dynamic]Font_File,
	faces:     [dynamic]Face,
	fonts:     [dynamic]int,
	fallbacks: [dynamic]int,
	variants:  map[u64]int,
}

NO_FACE :: -1

fonts_init :: proc(fonts: ^Fonts) -> bool {
	return FT_Init_FreeType(&fonts.library) == 0
}

fonts_destroy :: proc(fonts: ^Fonts) {
	for &face in fonts.faces {
		if face.harfbuzz_font != nil {
			hb_font_destroy(face.harfbuzz_font)
		}
		if face.face != nil {
			_ = FT_Done_Face(face.face)
		}
	}
	if fonts.library != nil {
		_ = FT_Done_FreeType(fonts.library)
	}
	for file in fonts.files {
		delete(file.path)
		delete(file.data)
	}

	delete(fonts.files)
	delete(fonts.faces)
	delete(fonts.fonts)
	delete(fonts.fallbacks)
	delete(fonts.variants)
}

@(private)
file_intern :: proc(fonts: ^Fonts, path: cstring) -> int {
	for file, file_idx in fonts.files {
		if file.path == string(path) {
			return file_idx
		}
	}

	data, err := os.read_entire_file(string(path), context.allocator)
	if err != nil {
		data = nil
	}

	append(&fonts.files, Font_File{path = strings.clone(string(path)), data = data})
	return len(fonts.files) - 1
}

@(private)
face_intern :: proc(fonts: ^Fonts, file: int, bold, italic: bool) -> int {
	key := u64(file) << 2 | u64(bold) << 1 | u64(italic)
	if face_idx, ok := fonts.variants[key]; ok {
		return face_idx
	}

	face_idx := face_open(fonts, file, bold, italic)
	fonts.variants[key] = face_idx
	return face_idx
}

@(private)
face_open :: proc(fonts: ^Fonts, file: int, bold, italic: bool) -> int {
	data := fonts.files[file].data
	if len(data) == 0 {
		return NO_FACE
	}

	ft_face: FT_Face
	open_error := FT_New_Memory_Face(fonts.library, raw_data(data), c.long(len(data)), 0, &ft_face)
	if open_error != 0 {
		return NO_FACE
	}
	if ft_face.units_per_em == 0 {
		_ = FT_Done_Face(ft_face)
		return NO_FACE
	}

	blob := hb_blob_create(raw_data(data), c.uint(len(data)), HB_MEMORY_MODE_READONLY, nil, nil)
	hb_face := hb_face_create(blob, 0)
	harfbuzz_font := hb_font_create(hb_face)
	hb_face_destroy(hb_face)
	hb_blob_destroy(blob)

	face := Face {
		file          = file,
		bold          = bold,
		italic        = italic,
		face          = ft_face,
		harfbuzz_font = harfbuzz_font,
		em_per_unit   = 1 / f32(ft_face.units_per_em),
	}
	if bold && !face_set_weight(fonts, ft_face, harfbuzz_font, BOLD_WEIGHT) {
		face.embolden = SYNTHETIC_BOLD * f32(ft_face.units_per_em)
	}

	face.ascent = f32(ft_face.ascender) * face.em_per_unit
	face.descent = f32(-ft_face.descender) * face.em_per_unit
	if face.ascent <= 0 && face.descent <= 0 {
		face.ascent = DEFAULT_ASCENT
		face.descent = DEFAULT_DESCENT
	}

	space_glyph: u32
	_ = hb_font_get_nominal_glyph(harfbuzz_font, ' ', &space_glyph)
	space_units := f32(hb_font_get_glyph_h_advance(harfbuzz_font, space_glyph)) + face.embolden
	face.space_advance = space_units * face.em_per_unit
	face.colr = face_has_colr(&face)

	append(&fonts.faces, face)
	return len(fonts.faces) - 1
}

@(private)
face_set_weight :: proc(fonts: ^Fonts, face: FT_Face, harfbuzz_font: Hb_Font, wght: f32) -> bool {
	if face.face_flags & FT_FACE_FLAG_MULTIPLE_MASTERS == 0 {
		return false
	}

	mm_var: ^FT_MM_Var
	if FT_Get_MM_Var(face, &mm_var) != 0 {
		return false
	}
	defer FT_Done_MM_Var(fonts.library, mm_var)

	coords: [16]c.long
	axis_count := min(int(mm_var.num_axis), len(coords))
	found := false
	for axis_idx in 0 ..< axis_count {
		axis := &mm_var.axis[axis_idx]
		coords[axis_idx] = axis.def
		if axis.tag == c.ulong(hb_tag("wght")) {
			coords[axis_idx] = clamp(c.long(wght * 65536), axis.minimum, axis.maximum)
			found = true
		}
	}
	if !found {
		return false
	}

	_ = FT_Set_Var_Design_Coordinates(face, c.uint(axis_count), raw_data(coords[:]))
	variation := Hb_Variation{hb_tag("wght"), wght}
	hb_font_set_variations(harfbuzz_font, &variation, 1)
	return true
}

face_has :: proc(face: ^Face, codepoint: rune) -> bool {
	glyph: u32
	return bool(hb_font_get_nominal_glyph(face.harfbuzz_font, codepoint, &glyph))
}

add_font :: proc(renderer: ^Renderer, path: cstring, bold := false, italic := false) -> doui.Font {
	fonts := &renderer.fonts
	file := file_intern(fonts, path)
	append(&fonts.fonts, face_intern(fonts, file, bold, italic))
	return doui.Font(len(fonts.fonts) - 1)
}

add_fallback :: proc(renderer: ^Renderer, path: cstring) {
	fonts := &renderer.fonts
	file := file_intern(fonts, path)
	if len(fonts.files[file].data) > 0 {
		append(&fonts.fallbacks, file)
	}
}

@(private)
primary_face :: proc(fonts: ^Fonts, font: doui.Font) -> int {
	font_idx := int(font)
	if font_idx < 0 || font_idx >= len(fonts.fonts) || fonts.fonts[font_idx] == NO_FACE {
		font_idx = 0
	}
	if font_idx >= len(fonts.fonts) {
		return NO_FACE
	}
	return fonts.fonts[font_idx]
}
