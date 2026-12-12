#+build !js
#+private
package dui

import "core:math"

text_init :: proc(renderer: ^Renderer) -> bool {
	if !fonts_init(&renderer.fonts) do return false

	shaper_init(&renderer.shaper)
	atlas_init(&renderer.atlas)
	atlas_init(&renderer.emoji, TEX_RGBA8, EMOJI_PAGES)
	glyph_store_init(&renderer.store)
	return true
}

text_destroy :: proc(renderer: ^Renderer) {
	shaper_destroy(&renderer.shaper)
	atlas_destroy(&renderer.atlas)
	atlas_destroy(&renderer.emoji)
	glyph_store_destroy(&renderer.store)
	raster_scratch_destroy(&renderer.raster_scratch)
	fonts_destroy(&renderer.fonts)
}

text_begin_frame :: proc(renderer: ^Renderer) {
	renderer.frame += 1
	shape_cache_trim(&renderer.shaper)
	atlas_begin_frame(renderer, &renderer.atlas)
	atlas_begin_frame(renderer, &renderer.emoji)
	glyph_store_begin_frame(&renderer.store)
}

text_end_frame :: proc(renderer: ^Renderer) {
}

text_upload :: proc(renderer: ^Renderer) {
	atlas_upload(renderer, &renderer.atlas)
	atlas_upload(renderer, &renderer.emoji)
	glyph_store_upload(renderer, &renderer.store)
}

set_density :: proc(renderer: ^Renderer, density: f32) {
	if density == renderer.density do return

	renderer.density = density
	atlas_reset(renderer, &renderer.atlas)
	atlas_reset(renderer, &renderer.emoji)
}

@(private)
gpu_draw_text :: proc(renderer: ^Renderer, command: ^Command) {
	zone(.Render_Text)

	if command.color.a == 0 || len(command.text) == 0 {
		return
	}

	fonts := &renderer.fonts
	face_idx := primary_face(fonts, command.font)
	if face_idx == NO_FACE do return

	face := &fonts.faces[face_idx]
	density := renderer.density
	em := command.size * density
	if em <= 0 do return

	clip := renderer.clip
	baseline := (command.rect.y + face.ascent * command.size) * density
	if baseline + em < clip.y || baseline - 2 * em > clip.y + clip.w {
		return
	}

	pen_x := command.rect.x * density
	clip_right := clip.x + clip.z

	// Fast ASCII bitmap path: zero HarfBuzz, zero shaper cache, hoisted bucket/slot/ratio,
	// direct-mapped L1 atlas cache, and in-place Instance writes.
	if !command.rtl && !face.png && !face.colr && em < VECTOR_MIN_EM && !batch_rotated(&renderer.batch) {
		tbl := face_ascii(face, renderer.shaper.buffer)
		if face_ascii_can_fast(tbl, command.text) {
			atlas := &renderer.atlas
			batch := &renderer.batch
			fast := atlas.fast
			size, bucket := glyph_bucket(em)
			subpixel := em <= SUBPIXEL_MAX
			y := math.round(baseline) if subpixel else baseline
			face_bucket_key := u64(face_idx) << 48 | u64(bucket) << 2
			face_hash := (bucket * 7919) ~ (u32(face_idx) * 389)
			frame := renderer.frame
			color := command.color
			shift := batch.space.shift
			has_shift := shift != {}
			clip_shifted := clip
			if has_shift && clip_shifted.z < 1e8 do clip_shifted.xy += shift
			xform := batch.space.xform
			clip_xform := batch.space.clip_xform
			outer := batch.space.outer
			clip_min_x := clip.x - em * 1.5

			last_page: i32 = -1
			last_slot: u8 = 0
			last_texel: f32 = 1.0 / ATLAS_SIZE
			last_size: f32 = 0
			last_ratio: f32 = 0
			last_magnify: f32 = 0

			bytes := transmute([]u8)command.text
			n := len(bytes)
			has_kern := tbl.has_kern
			space_blank := tbl.space_blank

			cur := bytes[0] - ASCII_MIN
			for i in 0 ..< n {
				adv_em := tbl.advance[cur]
				next_c: u8
				if i + 1 < n {
					next_c = bytes[i + 1] - ASCII_MIN
					if has_kern do adv_em += tbl.kern[cur][next_c]
				}
				glyph_x := pen_x
				pen_x += adv_em * em
				c_idx := cur
				cur = next_c

				if c_idx == 0 && space_blank do continue
				if glyph_x > clip_right do break
				if glyph_x < clip_min_x do continue

				bin: u32
				x := glyph_x
				if subpixel {
					pixel_x := math.floor(glyph_x)
					subpixel_bin := u32((glyph_x - pixel_x) * SUBPIXEL_BINS + 0.5)
					if subpixel_bin == SUBPIXEL_BINS {
						pixel_x += 1
						subpixel_bin = 0
					}
					bin = subpixel_bin
					x = pixel_x
				}

				gid := tbl.glyph[c_idx]
				key := face_bucket_key | u64(gid) << 32 | u64(bin)
				fast_idx := (((gid << 2) | bin) ~ face_hash) & ATLAS_FAST_MASK

				entry: Glyph_Entry
				ok := false
				if len(fast) > 0 {
					slot := &fast[fast_idx]
					if slot.key == key {
						if slot.entry.page == NO_CELL do continue
						cached_page := &atlas.pages[slot.entry.page]
						if cached_page.gen == slot.entry.gen {
							if cached_page.last_frame != frame {
								cached_page.last_frame = frame
							}
							entry = slot.entry
							ok = true
						}
					}
				}
				if !ok {
					entry, ok = atlas_glyph_slow(renderer, face_idx, gid, size, key, fast_idx)
					if !ok do continue
				}

				if i32(entry.page) != last_page {
					last_page = i32(entry.page)
					page := &atlas.pages[last_page]
					last_slot = batch_slot(batch, page.texture)
					last_texel = 1.0 / f32(page.size)
				}
				if entry.size != last_size {
					last_size = entry.size
					last_ratio = em / last_size
					last_magnify = last_ratio if last_ratio > 1.05 else 0
				}

				rx := x + f32(entry.offset_x) * last_ratio
				ry := y + f32(entry.offset_y) * last_ratio
				if has_shift {
					rx += shift.x
					ry += shift.y
				}
				dst := batch_alloc(batch)
				dst^ = Instance {
					rect       = {rx, ry, f32(entry.w) * last_ratio, f32(entry.h) * last_ratio},
					clip       = clip_shifted,
					uv         = {
						f32(entry.x) * last_texel,
						f32(entry.y) * last_texel,
						f32(entry.x + entry.w) * last_texel,
						f32(entry.y + entry.h) * last_texel,
					},
					color0     = color,
					params     = {0, 0, last_magnify, 1},
					meta       = {u8(Instance_Kind.Glyph), 0, last_slot, 0},
					xform      = xform,
					clip_xform = clip_xform,
					outer      = outer,
				}
			}
			return
		}
	}

	shaped := shape_line(renderer, command.font, command.text, command.rtl)
	glyphs := pool_glyphs(&renderer.shaper, shaped)

	for visual_idx in 0 ..< len(glyphs) {
		glyph := glyphs[len(glyphs) - 1 - visual_idx] if command.rtl else glyphs[visual_idx]
		glyph_x := pen_x
		pen_x += glyph.advance * em

		if .Hidden in glyph.flags do continue
		if glyph_x > clip_right do break
		if glyph_x + em * 1.5 < clip.x do continue

		x := glyph_x + glyph.offset_x * em
		y := baseline - glyph.offset_y * em
		push_glyph(renderer, int(glyph.face), glyph.id, em, x, y, command.color)
	}
}

@(private)
push_glyph :: proc(
	renderer: ^Renderer,
	face_idx: int,
	glyph: u32,
	em, pen_x, baseline: f32,
	color: Color,
) {
	if renderer.fonts.faces[face_idx].png {
		entry, ok, pending := emoji_glyph(renderer, face_idx, glyph, em)
		if pending do return

		if ok {
			push_emoji(renderer, entry, em, pen_x, baseline, color)
			return
		}
	}

	if renderer.fonts.faces[face_idx].colr {
		program, ok, pending := color_glyph(renderer, face_idx, glyph)
		if pending do return

		if ok {
			x := math.round(pen_x)
			y := math.round(baseline)
			bbox := program.bbox
			color_instance := Instance {
				rect   = {
					x + bbox[0] * em,
					y - bbox[3] * em,
					(bbox[2] - bbox[0]) * em,
					(bbox[3] - bbox[1]) * em,
				},
				clip   = renderer.clip,
				uv     = {bbox[0], bbox[3], bbox[2], bbox[1]},
				color0 = color,
				params = {1, 0, 0, 1},
				meta   = {u8(Instance_Kind.Color), 0, 0, 0},
				extra  = {u16(program.base), u16(program.base >> 16)},
			}
			batch_push(&renderer.batch, color_instance)
			return
		}
	}

	// Turned or scaled text draws from curves: atlas bitmaps would blur.
	if em >= VECTOR_MIN_EM || batch_rotated(&renderer.batch) {
		vector, ok, _ := vector_glyph(renderer, face_idx, glyph)
		if !ok do return

		bbox := vector.bbox
		y := baseline
		if em <= SUBPIXEL_MAX do y = math.round(baseline)

		vector_instance := Instance {
			rect   = {
				pen_x + bbox[0] * em,
				y - bbox[3] * em,
				(bbox[2] - bbox[0]) * em,
				(bbox[3] - bbox[1]) * em,
			},
			clip   = renderer.clip,
			uv     = {bbox[0], bbox[3], bbox[2], bbox[1]},
			color0 = color,
			params = {1, 0, 0, 1},
			meta   = {u8(Instance_Kind.Vector), 0, 0, 0},
			extra  = {u16(vector.base), u16(vector.base >> 16)},
		}
		batch_push(&renderer.batch, vector_instance)
		return
	}

	bin: u32
	x := pen_x
	y := baseline
	if em <= SUBPIXEL_MAX {
		pixel_x := math.floor(pen_x)
		subpixel_bin := u32((pen_x - pixel_x) * SUBPIXEL_BINS + 0.5)
		if subpixel_bin == SUBPIXEL_BINS {
			pixel_x += 1
			subpixel_bin = 0
		}

		bin = subpixel_bin
		x = pixel_x
		y = math.round(baseline)
	}

	entry, ok := atlas_glyph(renderer, face_idx, glyph, em, bin)
	if !ok do return

	ratio := em / entry.size
	page := &renderer.atlas.pages[entry.page]
	slot := batch_slot(&renderer.batch, page.texture)
	texel: f32 = 1.0 / f32(page.size)

	magnify: f32 = 0
	if ratio > 1.05 do magnify = ratio

	glyph_instance := Instance {
		rect   = {
			x + f32(entry.offset_x) * ratio,
			y + f32(entry.offset_y) * ratio,
			f32(entry.w) * ratio,
			f32(entry.h) * ratio,
		},
		clip   = renderer.clip,
		uv     = {
			f32(entry.x) * texel,
			f32(entry.y) * texel,
			f32(entry.x + entry.w) * texel,
			f32(entry.y + entry.h) * texel,
		},
		color0 = color,
		params = {0, 0, magnify, 1},
		meta   = {u8(Instance_Kind.Glyph), 0, slot, 0},
	}
	batch_push(&renderer.batch, glyph_instance)
}
