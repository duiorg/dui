package doui

import "core:math"

@(private)
in_flow :: #force_inline proc(n: ^Node) -> bool {
	return .Layer not_in n.flags && n.box.position == .Flow
}

@(private)
apply_size :: proc(s: Size, pref, mn: f32) -> (f32, f32) {
	p, m := pref, mn
	switch s.kind {
	case .Fixed:
		return s.value, s.value
	case .Percent:
		return s.min, s.min
	case .Fit, .Grow:
		p = max(p, s.min)
		m = max(m, s.min)
		if s.max > 0 {
			p = min(p, s.max)
			m = min(m, s.max)
		}
	}
	return p, m
}

@(private)
clamp_size :: proc(s: Size, v: f32) -> f32 {
	r := max(v, s.min)
	if s.max > 0 do r = min(r, s.max)
	return r
}

@(private)
grid_count :: proc(n: ^Node, inner: f32) -> int {
	if len(n.box.columns) > 0 do return len(n.box.columns)
	g := n.box.gap
	k := int(math.floor((inner + g) / (n.box.fill_min + g)))
	return max(1, k)
}

@(private)
measure_w :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if .Layer in ui.nodes[c].flags do continue
		measure_w(ui, c)
	}
	n = &ui.nodes[i]
	pad := n.box.padding.left + n.box.padding.right
	pref, mn: f32
	switch n.kind {
	case .Text:
		if n.spans != nil {
			rl := layout_rich(ui, n.spans, n.style, 0, ui.temp)
			n.rich = rl
			pref = rl.width + pad
			mn = (n.wrap ? rl.max_word : rl.width) + pad
			break
		}
		tl := layout_text(ui, n.text, n.style, 0, ui.temp)
		n.layout = tl
		pref = tl.width
		mn = n.wrap ? tl.max_word : (n.box.clip ? 0 : tl.width)
		pref += pad
		mn += pad
	case .Box:
		count := 0
		if .Grid in n.flags && len(n.box.columns) > 0 {
			k := len(n.box.columns)
			cp := make([]f32, k, ui.temp)
			cm := make([]f32, k, ui.temp)
			col := 0
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				span := clamp(ch.box.span, 1, k)
				if col + span > k do col = 0
				if span == 1 {
					cp[col] = max(cp[col], ch.pref_w)
					cm[col] = max(cm[col], ch.min_w)
				}
				col = (col + span) % k
			}
			for s, j in n.box.columns {
				if s.kind == .Fixed {
					cp[j] = s.value
					cm[j] = s.value
				}
				pref += cp[j]
				mn += cm[j]
			}
			pref += n.box.gap * f32(k - 1)
			mn += n.box.gap * f32(k - 1)
		} else if .Grid in n.flags {
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				pref = max(pref, ch.pref_w)
				mn = max(mn, ch.min_w)
			}
			pref = max(pref, n.box.fill_min)
		} else if n.box.dir == .Row {
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				count += 1
				cpref := ch.box.width.kind == .Percent ? ch.min_w : ch.pref_w
				pref += cpref
				if n.box.wrap {
					mn = max(mn, ch.min_w)
				} else {
					mn += ch.min_w
				}
			}
			if count > 1 {
				pref += n.box.gap * f32(count - 1)
				if !n.box.wrap do mn += n.box.gap * f32(count - 1)
			}
		} else {
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				pref = max(pref, ch.pref_w)
				mn = max(mn, ch.min_w)
			}
		}
		pref += pad
		mn += pad
		if .Scroll_X in n.flags do mn = pad
	}
	n.pref_w, n.min_w = apply_size(n.box.width, pref, mn)
}

@(private)
main_size :: proc(s: Size, pref, mn, inner: f32) -> f32 {
	switch s.kind {
	case .Fixed:
		return s.value
	case .Percent:
		return clamp_size(s, inner * s.value / 100)
	case .Grow:
		return mn
	case .Fit:
		return pref
	}
	return pref
}

@(private)
flex_distribute :: proc(ui: ^Context, sizes: []f32, kinds: []Size, prefs, mins: []f32, inner: f32) {
	used: f32
	for s in sizes do used += s
	rem := inner - used
	if rem > 0.01 {
		for _ in 0 ..< 4 {
			total: f32
			for k, j in kinds {
				if k.kind != .Grow do continue
				if k.max > 0 && sizes[j] >= k.max do continue
				total += k.value > 0 ? k.value : 1
			}
			if total <= 0 || rem <= 0.01 do break
			given: f32
			for k, j in kinds {
				if k.kind != .Grow do continue
				if k.max > 0 && sizes[j] >= k.max do continue
				wgt := k.value > 0 ? k.value : 1
				add := rem * wgt / total
				if k.max > 0 && sizes[j] + add > k.max do add = k.max - sizes[j]
				sizes[j] += add
				given += add
			}
			rem -= given
		}
	} else if rem < -0.01 {
		shrinkable: f32
		for k, j in kinds {
			if k.kind == .Fit do shrinkable += max(0, sizes[j] - mins[j])
		}
		if shrinkable > 0 {
			f := min(1, -rem / shrinkable)
			for k, j in kinds {
				if k.kind == .Fit do sizes[j] -= max(0, sizes[j] - mins[j]) * f
			}
		}
	}
}

@(private)
grid_tracks :: proc(ui: ^Context, n: ^Node, inner: f32) -> []f32 {
	k := grid_count(n, inner)
	tracks := make([]f32, k, ui.temp)
	g := n.box.gap
	if len(n.box.columns) == 0 {
		w := (inner - g * f32(k - 1)) / f32(k)
		for &t in tracks do t = w
		return tracks
	}
	cp := make([]f32, k, ui.temp)
	cm := make([]f32, k, ui.temp)
	col := 0
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if !in_flow(ch) do continue
		span := clamp(ch.box.span, 1, k)
		if col + span > k do col = 0
		if span == 1 {
			cp[col] = max(cp[col], ch.pref_w)
			cm[col] = max(cm[col], ch.min_w)
		}
		col = (col + span) % k
	}
	for s, j in n.box.columns {
		tracks[j] = main_size(s, cp[j], cm[j], inner)
	}
	flex_distribute(ui, tracks, n.box.columns, cp, cm, inner - g * f32(k - 1))
	return tracks
}

@(private)
cross_size :: proc(ch: ^Node, s: Size, pref, mn, inner: f32, stretch: bool) -> f32 {
	switch s.kind {
	case .Fixed:
		return s.value
	case .Percent:
		return clamp_size(s, inner * s.value / 100)
	case .Grow:
		return clamp_size(s, inner)
	case .Fit:
		if stretch do return clamp_size(s, inner)
		return max(min(pref, inner), mn)
	}
	return pref
}

@(private)
relayout_text :: proc(ui: ^Context, n: ^Node) {
	if n.kind != .Text do return
	pad := n.box.padding.left + n.box.padding.right
	avail := n.w - pad
	if n.rich != nil {
		if n.wrap && avail < n.rich.width - 0.01 do n.rich = layout_rich(ui, n.spans, n.style, max(avail, 1), ui.temp)
		return
	}
	if n.layout == nil do return
	if n.wrap {
		if avail < n.layout.width - 0.01 do n.layout = layout_text(ui, n.text, n.style, max(avail, 1), ui.temp)
	} else if n.box.clip && avail < n.layout.width - 0.01 {
		n.layout = ellipsize(ui, n, avail)
	}
}

@(private)
ellipsize :: proc(ui: ^Context, n: ^Node, avail: f32) -> ^Text_Layout {
	tl := n.layout
	if len(tl.lines) == 0 do return tl
	font := resolve_font(ui, n.style)
	ell := shape(ui, font, n.style.size, "…")
	l := tl.lines[0]
	cut := l.start
	for c in l.shape.clusters {
		if c.x + c.w - l.x0 + ell.width > avail do break
		cut = l.para_start + int(c.offset) + 1
		for cut < len(n.text) && (n.text[cut] & 0xC0) == 0x80 do cut += 1
	}
	s := concat2(ui, n.text[:min(cut, len(n.text))], "…")
	return layout_text(ui, s, n.style, 0, ui.temp)
}

concat2 :: proc(ui: ^Context, a, b: string) -> string {
	buf := make([]u8, len(a) + len(b), ui.temp)
	copy(buf, a)
	copy(buf[len(a):], b)
	return string(buf)
}

@(private)
distribute_w :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	if n.kind == .Text {
		relayout_text(ui, n)
		return
	}
	pad := n.box.padding.left + n.box.padding.right
	inner := max(0, n.w - pad)
	count := 0
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if in_flow(&ui.nodes[c]) do count += 1
	}
	if .Grid in n.flags {
		tracks := grid_tracks(ui, n, inner)
		n.tracks = tracks
		k := len(tracks)
		col := 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			span := clamp(ch.box.span, 1, k)
			if col + span > k do col = 0
			w: f32
			for j in col ..< col + span do w += tracks[j]
			w += n.box.gap * f32(span - 1)
			if ch.box.width.kind == .Fixed do w = min(w, ch.box.width.value)
			ch.w = w
			col = (col + span) % k
		}
	} else if n.box.dir == .Row && !n.box.wrap {
		sizes := make([]f32, count, ui.temp)
		kinds := make([]Size, count, ui.temp)
		prefs := make([]f32, count, ui.temp)
		mins := make([]f32, count, ui.temp)
		j := 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			kinds[j] = ch.box.width
			prefs[j] = ch.pref_w
			mins[j] = ch.min_w
			sizes[j] = main_size(ch.box.width, ch.pref_w, ch.min_w, inner)
			j += 1
		}
		gaps := count > 1 ? n.box.gap * f32(count - 1) : 0
		flex_distribute(ui, sizes, kinds, prefs, mins, inner - gaps)
		j = 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			ch.w = sizes[j]
			j += 1
		}
	} else if n.box.dir == .Row {
		line_start := n.first
		x: f32
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			w := main_size(ch.box.width, ch.pref_w, ch.min_w, inner)
			if ch.box.width.kind == .Grow do w = max(ch.pref_w, ch.min_w)
			w = min(w, inner)
			ch.w = w
		}
		_ = line_start
		_ = x
		wrap_grow(ui, n, inner)
	} else {
		stretch := n.box.align == .Stretch
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			ch.w = cross_size(ch, ch.box.width, ch.pref_w, ch.min_w, inner, stretch)
		}
	}
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if .Layer in ch.flags do continue
		if ch.box.position == .Absolute {
			ch.w = cross_size(ch, ch.box.width, ch.pref_w, ch.min_w, inner, false)
		}
		distribute_w(ui, c)
	}
}

@(private)
wrap_grow :: proc(ui: ^Context, n: ^Node, inner: f32) {
	c := n.first
	for c >= 0 {
		for c >= 0 && !in_flow(&ui.nodes[c]) do c = ui.nodes[c].next
		if c < 0 do break
		first := c
		used: f32
		cnt := 0
		last := c
		for c >= 0 {
			ch := &ui.nodes[c]
			if !in_flow(ch) {
				c = ch.next
				continue
			}
			add := ch.w + (cnt > 0 ? n.box.gap : 0)
			if cnt > 0 && used + add > inner + 0.01 do break
			used += add
			cnt += 1
			last = c
			c = ch.next
		}
		rem := inner - used
		total: f32
		for k := first; k >= 0; k = ui.nodes[k].next {
			ch := &ui.nodes[k]
			if in_flow(ch) && ch.box.width.kind == .Grow do total += ch.box.width.value > 0 ? ch.box.width.value : 1
			if k == last do break
		}
		if rem > 0 && total > 0 {
			for k := first; k >= 0; k = ui.nodes[k].next {
				ch := &ui.nodes[k]
				if in_flow(ch) && ch.box.width.kind == .Grow {
					wgt := ch.box.width.value > 0 ? ch.box.width.value : 1
					ch.w = clamp_size(ch.box.width, ch.w + rem * wgt / total)
				}
				if k == last do break
			}
		}
	}
}

@(private)
measure_h :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if .Layer in ui.nodes[c].flags do continue
		measure_h(ui, c)
	}
	n = &ui.nodes[i]
	pad := n.box.padding.top + n.box.padding.bottom
	pref, mn: f32
	switch n.kind {
	case .Text:
		pref = n.rich != nil ? n.rich.height : n.layout != nil ? n.layout.height : 0
		mn = pref
	case .Box:
		if .Grid in n.flags {
			rows := grid_rows(ui, n)
			n.row_heights = rows
			rg := n.box.row_gap > 0 ? n.box.row_gap : n.box.gap
			for r in rows do pref += r
			if len(rows) > 1 do pref += rg * f32(len(rows) - 1)
			mn = pref
		} else if n.box.dir == .Row && n.box.wrap {
			pref = wrap_height(ui, n, n.w - n.box.padding.left - n.box.padding.right, false)
			mn = pref
		} else if n.box.dir == .Row {
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				pref = max(pref, ch.pref_h)
				mn = max(mn, ch.min_h)
			}
		} else {
			count := 0
			for c := n.first; c >= 0; c = ui.nodes[c].next {
				ch := &ui.nodes[c]
				if !in_flow(ch) do continue
				count += 1
				pref += ch.box.height.kind == .Percent ? ch.min_h : ch.pref_h
				mn += ch.min_h
			}
			if count > 1 {
				pref += n.box.gap * f32(count - 1)
				mn += n.box.gap * f32(count - 1)
			}
		}
		if .Scroll_Y in n.flags do mn = 0
	}
	pref += pad
	mn += pad
	n.pref_h, n.min_h = apply_size(n.box.height, pref, mn)
}

@(private)
grid_rows :: proc(ui: ^Context, n: ^Node) -> []f32 {
	k := max(1, len(n.tracks))
	rows := make([dynamic]f32, 0, 8, ui.temp)
	col := 0
	cur: f32
	started := false
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if !in_flow(ch) do continue
		span := clamp(ch.box.span, 1, k)
		if col + span > k || (started && col == 0) {
			append(&rows, cur)
			cur = 0
			col = 0
		}
		started = true
		cur = max(cur, ch.pref_h)
		col += span
		if col >= k do col = 0
	}
	if started do append(&rows, cur)
	return rows[:]
}

@(private)
wrap_height :: proc(ui: ^Context, n: ^Node, inner: f32, place_children: bool) -> f32 {
	total: f32
	lines := 0
	c := n.first
	rg := n.box.row_gap > 0 ? n.box.row_gap : n.box.gap
	y := n.y + n.box.padding.top
	for c >= 0 {
		for c >= 0 && !in_flow(&ui.nodes[c]) do c = ui.nodes[c].next
		if c < 0 do break
		first := c
		used: f32
		cnt := 0
		lh: f32
		last := c
		for c >= 0 {
			ch := &ui.nodes[c]
			if !in_flow(ch) {
				c = ch.next
				continue
			}
			add := ch.w + (cnt > 0 ? n.box.gap : 0)
			if cnt > 0 && used + add > inner + 0.01 do break
			used += add
			cnt += 1
			lh = max(lh, place_children ? ch.h : ch.pref_h)
			last = c
			c = ch.next
		}
		if place_children {
			free := inner - used
			x := n.x + n.box.padding.left
			extra: f32
			switch n.box.justify {
			case .Start:
			case .Center:
				x += free / 2
			case .End:
				x += free
			case .Between:
				if cnt > 1 do extra = free / f32(cnt - 1)
			}
			for k := first; k >= 0; k = ui.nodes[k].next {
				ch := &ui.nodes[k]
				if in_flow(ch) {
					if n.box.align == .Stretch do ch.h = lh
					ch.x = x
					ch.y = y + align_off(n.box.align, lh, ch.h)
					x += ch.w + n.box.gap + extra
				}
				if k == last do break
			}
			y += lh + rg
		}
		if lines > 0 do total += rg
		total += lh
		lines += 1
	}
	return total
}

@(private)
align_off :: proc(a: Align, space, size: f32) -> f32 {
	switch a {
	case .Start, .Stretch:
		return 0
	case .Center:
		return (space - size) / 2
	case .End:
		return space - size
	}
	return 0
}

@(private)
distribute_h :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	if n.kind == .Text do return
	pad := n.box.padding.top + n.box.padding.bottom
	inner := max(0, n.h - pad)
	count := 0
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if in_flow(&ui.nodes[c]) do count += 1
	}
	if .Grid in n.flags {
		k := max(1, len(n.tracks))
		col := 0
		row := 0
		started := false
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			span := clamp(ch.box.span, 1, k)
			if col + span > k || (started && col == 0) {
				if started do row += 1
				col = 0
			}
			started = true
			rh := row < len(n.row_heights) ? n.row_heights[row] : ch.pref_h
			ch.h = cross_size(ch, ch.box.height, ch.pref_h, ch.min_h, rh, n.box.align == .Stretch)
			col += span
			if col >= k do col = 0
		}
	} else if n.box.dir == .Column {
		sizes := make([]f32, count, ui.temp)
		kinds := make([]Size, count, ui.temp)
		prefs := make([]f32, count, ui.temp)
		mins := make([]f32, count, ui.temp)
		j := 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			kinds[j] = ch.box.height
			prefs[j] = ch.pref_h
			mins[j] = ch.min_h
			sizes[j] = main_size(ch.box.height, ch.pref_h, ch.min_h, inner)
			j += 1
		}
		gaps := count > 1 ? n.box.gap * f32(count - 1) : 0
		if .Scroll_Y in n.flags {
			for k, jj in kinds {
				if k.kind == .Grow do sizes[jj] = max(prefs[jj], mins[jj])
			}
		} else {
			flex_distribute(ui, sizes, kinds, prefs, mins, inner - gaps)
		}
		j = 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			ch.h = sizes[j]
			j += 1
		}
	} else if n.box.wrap {
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			ch.h = cross_size(ch, ch.box.height, ch.pref_h, ch.min_h, ch.pref_h, false)
		}
	} else {
		stretch := n.box.align == .Stretch
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			ch.h = cross_size(ch, ch.box.height, ch.pref_h, ch.min_h, inner, stretch)
		}
	}
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if .Layer in ch.flags do continue
		if ch.box.position == .Absolute {
			ch.h = cross_size(ch, ch.box.height, ch.pref_h, ch.min_h, inner, false)
		}
		distribute_h(ui, c)
	}
}

@(private)
place :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	if n.kind == .Text do return
	pl := n.box.padding.left
	pt := n.box.padding.top
	inner_w := max(0, n.w - pl - n.box.padding.right)
	inner_h := max(0, n.h - pt - n.box.padding.bottom)
	cx := n.x + pl
	cy := n.y + pt
	count := 0
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		if in_flow(&ui.nodes[c]) do count += 1
	}
	if .Grid in n.flags {
		k := max(1, len(n.tracks))
		rg := n.box.row_gap > 0 ? n.box.row_gap : n.box.gap
		col := 0
		row := 0
		y := cy
		started := false
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			span := clamp(ch.box.span, 1, k)
			if col + span > k || (started && col == 0) {
				if started {
					y += (row < len(n.row_heights) ? n.row_heights[row] : 0) + rg
					row += 1
				}
				col = 0
			}
			started = true
			x := cx
			for j in 0 ..< col do x += n.tracks[j] + n.box.gap
			rh := row < len(n.row_heights) ? n.row_heights[row] : ch.h
			ch.x = x
			ch.y = y + align_off(n.box.align, rh, ch.h)
			col += span
			if col >= k do col = 0
		}
	} else if n.box.dir == .Row && n.box.wrap {
		wrap_height(ui, n, inner_w, true)
	} else {
		row := n.box.dir == .Row
		used: f32
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			used += row ? ch.w : ch.h
		}
		if count > 1 do used += n.box.gap * f32(count - 1)
		space := row ? inner_w : inner_h
		free := space - used
		off: f32
		extra: f32
		switch n.box.justify {
		case .Start:
		case .Center:
			off = free / 2
		case .End:
			off = free
		case .Between:
			if count > 1 do extra = max(0, free) / f32(count - 1)
		}
		if free < 0 && (.Scroll_X in n.flags || .Scroll_Y in n.flags) do off = 0
		for c := n.first; c >= 0; c = ui.nodes[c].next {
			ch := &ui.nodes[c]
			if !in_flow(ch) do continue
			if row {
				ch.x = cx + off
				ch.y = cy + align_off(n.box.align, inner_h, ch.h)
				off += ch.w + n.box.gap + extra
			} else {
				ch.y = cy + off
				ch.x = cx + align_off(n.box.align, inner_w, ch.w)
				off += ch.h + n.box.gap + extra
			}
		}
	}
	right, bottom: f32
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if !in_flow(ch) do continue
		right = max(right, ch.x + ch.w - cx)
		bottom = max(bottom, ch.y + ch.h - cy)
	}
	n.content_w = right + pl + n.box.padding.right
	n.content_h = bottom + pt + n.box.padding.bottom
	for c := n.first; c >= 0; c = ui.nodes[c].next {
		ch := &ui.nodes[c]
		if .Layer in ch.flags do continue
		if ch.box.position == .Absolute {
			ch.x = n.x + ch.box.offset.x
			ch.y = n.y + ch.box.offset.y
		} else if n.scroll != {} {
			shift_tree(ui, c, -n.scroll)
		}
		place(ui, c)
	}
}

@(private)
shift_tree :: proc(ui: ^Context, i: i32, d: Vec2) {
	ui.nodes[i].x += d.x
	ui.nodes[i].y += d.y
}

layout :: proc(ui: ^Context) {
	if len(ui.nodes) == 0 do return
	measure_w(ui, 0)
	root := &ui.nodes[0]
	root.w = ui.size.x
	distribute_w(ui, 0)
	measure_h(ui, 0)
	root = &ui.nodes[0]
	root.h = ui.size.y
	distribute_h(ui, 0)
	root = &ui.nodes[0]
	root.x = 0
	root.y = 0
	place(ui, 0)
	for l in ui.layers {
		layout_layer(ui, l)
	}
}

@(private)
find_node :: proc(ui: ^Context, id: Id) -> i32 {
	for n, i in ui.nodes {
		if n.id == id do return i32(i)
	}
	return -1
}

node_rect :: proc(n: ^Node) -> Rect {
	return {n.x, n.y, n.w, n.h}
}

@(private)
layout_layer :: proc(ui: ^Context, l: Layer) {
	i := l.node
	margin: f32 = 8
	vw := ui.size.x
	vh := ui.size.y
	measure_w(ui, i)
	n := &ui.nodes[i]
	a := l.anchor
	ar := a.rect
	if a.to != 0 {
		if k := find_node(ui, a.to); k >= 0 {
			ar = node_rect(&ui.nodes[k])
		} else if p, ok := ui.prev[a.to]; ok {
			ar = p.rect
		}
	}
	if a.mode == .Fill {
		n.w = vw
	} else {
		w := n.pref_w
		if a.match_width do w = max(w, ar.w)
		n.w = min(w, vw - 2 * margin)
	}
	distribute_w(ui, i)
	measure_h(ui, i)
	n = &ui.nodes[i]
	w := n.w
	h := n.pref_h
	x, y: f32
	switch a.mode {
	case .Fill:
		x, y = 0, 0
		h = vh
	case .Point, .Rect:
		side := a.side
		if a.mode == .Point {
			ar = {a.rect.x, a.rect.y, 0, 0}
		}
		below := vh - margin - (ar.y + ar.h + a.offset)
		above := ar.y - a.offset - margin
		right_space := vw - margin - (ar.x + ar.w + a.offset)
		left_space := ar.x - a.offset - margin
		switch side {
		case .Bottom:
			if h > below && above > below do side = .Top
		case .Top:
			if h > above && below > above do side = .Bottom
		case .Right:
			if w > right_space && left_space > right_space do side = .Left
		case .Left:
			if w > left_space && right_space > left_space do side = .Right
		}
		switch side {
		case .Bottom:
			y = ar.y + ar.h + a.offset
			h = min(h, max(below, 40))
		case .Top:
			h = min(h, max(above, 40))
			y = ar.y - a.offset - h
		case .Right:
			x = ar.x + ar.w + a.offset
		case .Left:
			x = ar.x - a.offset - w
		}
		if side == .Bottom || side == .Top {
			switch a.align {
			case .Start, .Stretch:
				x = ar.x
			case .Center:
				x = ar.x + (ar.w - w) / 2
			case .End:
				x = ar.x + ar.w - w
			}
		} else {
			h = min(h, vh - 2 * margin)
			switch a.align {
			case .Start, .Stretch:
				y = ar.y
			case .Center:
				y = ar.y + (ar.h - h) / 2
			case .End:
				y = ar.y + ar.h - h
			}
		}
		x = clamp(x, margin, max(margin, vw - margin - w))
		y = clamp(y, margin, max(margin, vh - margin - h))
	}
	n.h = h
	if h < n.pref_h - 0.5 do n.flags += {.Clip}
	distribute_h(ui, i)
	n = &ui.nodes[i]
	n.x = x
	n.y = y
	place(ui, i)
}
