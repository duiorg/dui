package doui_sdl_renderer

import doui "../../doui"
import "core:math"
import "core:slice"
import "core:strings"
import sdl "vendor:sdl3"
import ttf "vendor:sdl3/ttf"

Font_Spec :: struct {
	path:   cstring,
	bold:   bool,
	italic: bool,
}

@(private)
Text_Entry :: struct {
	text:  ^ttf.Text,
	frame: u64,
}

Renderer :: struct {
	r:         ^sdl.Renderer,
	engine:    ^ttf.TextEngine,
	density:   f32,
	specs:     [dynamic]Font_Spec,
	fallbacks: [dynamic]cstring,
	fonts:     map[u64]^ttf.Font,
	extra:     [dynamic]^ttf.Font,
	texts:     map[u64]Text_Entry,
	frame:     u64,
	verts:     [dynamic]sdl.Vertex,
	idx:       [dynamic]i32,
	pts:       [dynamic][2]f32,
	nrm:       [dynamic][2]f32,
	pts2:      [dynamic][2]f32,
	nrm2:      [dynamic][2]f32,
}

init :: proc(rd: ^Renderer, r: ^sdl.Renderer, density: f32) -> bool {
	rd.r = r
	rd.density = density
	if !ttf.Init() do return false
	rd.engine = ttf.CreateRendererTextEngine(r)
	_ = sdl.SetRenderDrawBlendMode(r, {.BLEND})
	return rd.engine != nil
}

destroy :: proc(rd: ^Renderer) {
	for _, e in rd.texts do ttf.DestroyText(e.text)
	for _, f in rd.fonts do ttf.CloseFont(f)
	for f in rd.extra do ttf.CloseFont(f)
	delete(rd.texts)
	delete(rd.fonts)
	delete(rd.extra)
	delete(rd.specs)
	delete(rd.fallbacks)
	delete(rd.verts)
	delete(rd.idx)
	delete(rd.pts)
	delete(rd.nrm)
	delete(rd.pts2)
	delete(rd.nrm2)
	if rd.engine != nil do ttf.DestroyRendererTextEngine(rd.engine)
}

add_font :: proc(rd: ^Renderer, path: cstring, bold := false, italic := false) -> doui.Font {
	append(&rd.specs, Font_Spec{path, bold, italic})
	return doui.Font(len(rd.specs) - 1)
}

add_fallback :: proc(rd: ^Renderer, path: cstring) {
	append(&rd.fallbacks, path)
}

set_density :: proc(rd: ^Renderer, d: f32) {
	if d == rd.density do return
	rd.density = d
	for _, e in rd.texts do ttf.DestroyText(e.text)
	clear(&rd.texts)
}

@(private)
get_font :: proc(rd: ^Renderer, font: doui.Font, px: f32) -> ^ttf.Font {
	key := u64(font) << 32 | u64(u32(px * 4))
	if f, ok := rd.fonts[key]; ok do return f
	idx := int(font)
	if idx >= len(rd.specs) do idx = 0
	if len(rd.specs) == 0 do return nil
	spec := rd.specs[idx]
	f := ttf.OpenFont(spec.path, px)
	if f == nil do return nil
	style: ttf.FontStyleFlags
	if spec.bold do style += {.BOLD}
	if spec.italic do style += {.ITALIC}
	if style != {} do ttf.SetFontStyle(f, style)
	ttf.SetFontHinting(f, .LIGHT_SUBPIXEL)
	for fb in rd.fallbacks {
		ff := ttf.OpenFont(fb, px)
		if ff == nil do continue
		append(&rd.extra, ff)
		_ = ttf.AddFallbackFont(f, ff)
	}
	rd.fonts[key] = f
	return f
}

shape :: proc(user: rawptr, font: doui.Font, size: f32, text: string, out: ^doui.Shaped) {
	rd := (^Renderer)(user)
	d := rd.density
	f := get_font(rd, font, size * d)
	if f == nil {
		doui.fallback_shape(size, text, out)
		return
	}
	out.ascent = f32(ttf.GetFontAscent(f)) / d
	out.descent = f32(-ttf.GetFontDescent(f)) / d
	if len(text) == 0 do return
	t := ttf.CreateText(nil, f, raw_data(text), uint(len(text)))
	if t == nil {
		doui.fallback_shape(size, text, out)
		return
	}
	defer ttf.DestroyText(t)
	w, h: i32
	_ = ttf.GetTextSize(t, &w, &h)
	out.width = f32(w) / d
	sub: ttf.SubString
	ok := ttf.GetTextSubString(t, 0, &sub)
	for n := 0; ok && n <= len(text); n += 1 {
		if sub.length > 0 {
			append(
				&out.clusters,
				doui.Cluster {
					offset = sub.offset,
					x = f32(sub.rect.x) / d,
					w = f32(sub.rect.w) / d,
				},
			)
		}
		if sub.flags.text_end || int(sub.offset + sub.length) >= len(text) do break
		nx: ttf.SubString
		ok = ttf.GetNextTextSubString(t, sub, &nx)
		if nx.offset <= sub.offset do break
		sub = nx
	}
	slice.sort_by(out.clusters[:], proc(a, b: doui.Cluster) -> bool {return a.offset < b.offset})
	for i in 0 ..< len(out.clusters) {
		end := i + 1 < len(out.clusters) ? out.clusters[i + 1].x : out.width
		if end > out.clusters[i].x do out.clusters[i].w = end - out.clusters[i].x
	}
}

@(private)
text_for :: proc(rd: ^Renderer, font: doui.Font, size: f32, s: string) -> ^ttf.Text {
	px := size * rd.density
	key := doui.mix(doui.mix(u64(font) + 1, u64(u32(px * 4))), doui.hash_string(s)) ~ u64(len(s))
	if e, ok := &rd.texts[key]; ok {
		e.frame = rd.frame
		return e.text
	}
	f := get_font(rd, font, px)
	if f == nil do return nil
	t := ttf.CreateText(rd.engine, f, raw_data(s), uint(len(s)))
	if t == nil do return nil
	rd.texts[key] = {t, rd.frame}
	return t
}

@(private)
evict :: proc(rd: ^Renderer) {
	if rd.frame % 120 != 0 || len(rd.texts) < 512 do return
	dead := make([dynamic]u64, 0, 64, context.temp_allocator)
	for k, e in rd.texts {
		if e.frame + 240 < rd.frame do append(&dead, k)
	}
	for k in dead {
		ttf.DestroyText(rd.texts[k].text)
		delete_key(&rd.texts, k)
	}
}

@(private)
fcol :: proc(c: doui.Color, a: f32 = 1) -> sdl.FColor {
	return {f32(c.r) / 255, f32(c.g) / 255, f32(c.b) / 255, f32(c.a) / 255 * a}
}

@(private)
flush :: proc(rd: ^Renderer) {
	if len(rd.idx) == 0 do return
	_ = sdl.RenderGeometry(
		rd.r,
		nil,
		raw_data(rd.verts),
		i32(len(rd.verts)),
		raw_data(rd.idx),
		i32(len(rd.idx)),
	)
	clear(&rd.verts)
	clear(&rd.idx)
}

@(private)
vert :: proc(rd: ^Renderer, p: [2]f32, c: sdl.FColor) -> i32 {
	append(&rd.verts, sdl.Vertex{position = {p.x, p.y}, color = c})
	return i32(len(rd.verts) - 1)
}

@(private)
contour :: proc(pts, nrm: ^[dynamic][2]f32, r: doui.Rect, radius: f32, segs: int) {
	clear(pts)
	clear(nrm)
	rr := clamp(radius, 0, min(r.w, r.h) / 2)
	centers := [4][2]f32 {
		{r.x + r.w - rr, r.y + r.h - rr},
		{r.x + rr, r.y + r.h - rr},
		{r.x + rr, r.y + rr},
		{r.x + r.w - rr, r.y + rr},
	}
	for c, k in centers {
		a0 := f32(k) * math.PI / 2
		if rr < 0.01 {
			a := a0 + math.PI / 4
			append(pts, c)
			append(nrm, [2]f32{math.cos(a), math.sin(a)} * math.SQRT_TWO)
			continue
		}
		for s in 0 ..= segs {
			a := a0 + f32(s) / f32(segs) * math.PI / 2
			n := [2]f32{math.cos(a), math.sin(a)}
			append(pts, c + n * rr)
			append(nrm, n)
		}
	}
}

@(private)
segs_for :: proc(radius: f32) -> int {
	return clamp(int(radius / 2) + 2, 2, 12)
}

@(private)
fill_rrect :: proc(rd: ^Renderer, r: doui.Rect, radius: f32, c: sdl.FColor) {
	if r.w <= 0 || r.h <= 0 || c.a <= 0 do return
	segs := segs_for(radius)
	contour(&rd.pts, &rd.nrm, r, radius, segs)
	n := len(rd.pts)
	clear_c := sdl.FColor{c.r, c.g, c.b, 0}
	base := i32(len(rd.verts))
	center := vert(rd, {r.x + r.w / 2, r.y + r.h / 2}, c)
	for i in 0 ..< n {
		_ = vert(rd, rd.pts[i] - rd.nrm[i] * 0.5, c)
		_ = vert(rd, rd.pts[i] + rd.nrm[i] * 0.5, clear_c)
	}
	_ = base
	for i in 0 ..< n {
		j := (i + 1) % n
		ii := center + 1 + i32(i) * 2
		jj := center + 1 + i32(j) * 2
		append(&rd.idx, center, ii, jj)
		append(&rd.idx, ii, ii + 1, jj + 1, ii, jj + 1, jj)
	}
}

@(private)
stroke_rrect :: proc(rd: ^Renderer, r: doui.Rect, radius, bw: f32, c: sdl.FColor) {
	if r.w <= 0 || r.h <= 0 || c.a <= 0 || bw <= 0 do return
	segs := segs_for(radius)
	contour(&rd.pts, &rd.nrm, r, radius, segs)
	inner := doui.Rect{r.x + bw, r.y + bw, r.w - 2 * bw, r.h - 2 * bw}
	contour(&rd.pts2, &rd.nrm2, inner, max(0, radius - bw), segs)
	if len(rd.pts2) != len(rd.pts) || inner.w <= 0 || inner.h <= 0 {
		fill_rrect(rd, r, radius, c)
		return
	}
	n := len(rd.pts)
	cc := sdl.FColor{c.r, c.g, c.b, 0}
	ca := c
	if bw < 1 do ca.a *= bw
	first := i32(len(rd.verts))
	for i in 0 ..< n {
		_ = vert(rd, rd.pts[i] + rd.nrm[i] * 0.5, cc)
		_ = vert(rd, rd.pts[i] - rd.nrm[i] * 0.5, ca)
		_ = vert(rd, rd.pts2[i] + rd.nrm2[i] * 0.5, ca)
		_ = vert(rd, rd.pts2[i] - rd.nrm2[i] * 0.5, cc)
	}
	for i in 0 ..< n {
		j := (i + 1) % n
		a := first + i32(i) * 4
		b := first + i32(j) * 4
		for k in i32(0) ..< 3 {
			append(&rd.idx, a + k, a + k + 1, b + k + 1, a + k, b + k + 1, b + k)
		}
	}
}

@(private)
shadow_rrect :: proc(rd: ^Renderer, r: doui.Rect, radius, blur: f32, c: sdl.FColor) {
	b := max(blur, 1)
	inner := doui.Rect{r.x + b / 2, r.y + b / 2, r.w - b, r.h - b}
	if inner.w <= 0 || inner.h <= 0 do inner = {r.x + r.w / 2 - 0.5, r.y + r.h / 2 - 0.5, 1, 1}
	segs := segs_for(radius + b)
	contour(&rd.pts, &rd.nrm, inner, max(0, radius - b / 2), segs)
	n := len(rd.pts)
	steps := [5][2]f32{{0, 1}, {0.25, 0.62}, {0.5, 0.3}, {0.75, 0.1}, {1, 0}}
	center := vert(rd, {r.x + r.w / 2, r.y + r.h / 2}, c)
	first := center + 1
	for i in 0 ..< n {
		for st in steps {
			col := c
			col.a *= st[1]
			_ = vert(rd, rd.pts[i] + rd.nrm[i] * b * st[0], col)
		}
	}
	k := i32(len(steps))
	for i in 0 ..< n {
		j := (i + 1) % n
		a := first + i32(i) * k
		bb := first + i32(j) * k
		append(&rd.idx, center, a, bb)
		for q in i32(0) ..< k - 1 {
			append(&rd.idx, a + q, a + q + 1, bb + q + 1, a + q, bb + q + 1, bb + q)
		}
	}
}

@(private)
line :: proc(rd: ^Renderer, a, b: [2]f32, w: f32, c: sdl.FColor) {
	d := b - a
	l := math.sqrt(d.x * d.x + d.y * d.y)
	if l < 0.001 do return
	t := d / l
	n := [2]f32{-t.y, t.x}
	ext := t * (w * 0.35)
	a2 := a - ext
	b2 := b + ext
	hw := w / 2
	cc := sdl.FColor{c.r, c.g, c.b, 0}
	ca := c
	if w < 1 do ca.a *= w
	inner := max(hw - 0.5, 0)
	first := i32(len(rd.verts))
	for off in ([4]f32{-(hw + 0.5), -inner, inner, hw + 0.5}) {
		col := (off == -(hw + 0.5) || off == hw + 0.5) ? cc : ca
		_ = vert(rd, a2 + n * off, col)
		_ = vert(rd, b2 + n * off, col)
	}
	for k in i32(0) ..< 3 {
		p := first + k * 2
		append(&rd.idx, p, p + 1, p + 3, p, p + 3, p + 2)
	}
}

render :: proc(rd: ^Renderer, cmds: []doui.Command, clear_color: doui.Color) {
	rd.frame += 1
	d := rd.density
	cc := fcol(clear_color)
	_ = sdl.SetRenderDrawColorFloat(rd.r, cc.r, cc.g, cc.b, 1)
	_ = sdl.SetRenderClipRect(rd.r, nil)
	_ = sdl.RenderClear(rd.r)
	S :: proc(r: doui.Rect, d: f32) -> doui.Rect {return {r.x * d, r.y * d, r.w * d, r.h * d}}
	for c in cmds {
		switch c.kind {
		case .Rect:
			r := S(c.rect, d)
			if c.color.a > 0 do fill_rrect(rd, r, c.radius * d, fcol(c.color))
			if c.border.a > 0 && c.border_width > 0 do stroke_rrect(rd, r, c.radius * d, c.border_width * d, fcol(c.border))
		case .Shadow:
			fill := S(c.rect, d)
			shadow_rrect(rd, fill, c.radius * d, c.width * d, fcol(c.color))
		case .Line:
			line(rd, c.a * d, c.b * d, c.width * d, fcol(c.color))
		case .Text:
			flush(rd)
			t := text_for(rd, c.font, c.size, c.text)
			if t != nil {
				_ = ttf.SetTextColor(t, c.color.r, c.color.g, c.color.b, c.color.a)
				_ = ttf.DrawRendererText(t, math.round(c.rect.x * d), math.round(c.rect.y * d))
			}
		case .Clip:
			flush(rd)
			if c.rect.w < 0 {
				_ = sdl.SetRenderClipRect(rd.r, nil)
			} else {
				x0 := i32(math.floor(c.rect.x * d))
				y0 := i32(math.floor(c.rect.y * d))
				x1 := i32(math.ceil((c.rect.x + c.rect.w) * d))
				y1 := i32(math.ceil((c.rect.y + c.rect.h) * d))
				rr := sdl.Rect{x0, y0, max(0, x1 - x0), max(0, y1 - y0)}
				if rr.w == 0 || rr.h == 0 do rr = {-10, -10, 1, 1}
				_ = sdl.SetRenderClipRect(rd.r, &rr)
			}
		case .Host:
		}
	}
	flush(rd)
	_ = sdl.SetRenderClipRect(rd.r, nil)
	evict(rd)
}

screenshot :: proc(rd: ^Renderer, path: string) -> bool {
	s := sdl.RenderReadPixels(rd.r, nil)
	if s == nil do return false
	defer sdl.DestroySurface(s)
	cpath := strings.clone_to_cstring(path, context.temp_allocator)
	return sdl.SavePNG(s, cpath)
}
