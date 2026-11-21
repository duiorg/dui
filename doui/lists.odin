package doui

import "base:runtime"
import "core:strings"

List_Ctx :: struct {
	id:       Id,
	selected: ^int,
	count:    int,
	ids:      [dynamic]Id,
	changed:  bool,
	commit:   int,
	follow:   bool,
	node:     i32,
}

Listbox :: struct {
	width:  Size,
	height: Size,
	label:  string,
	key:    u64,
}

@(private)
listbox_end :: proc(ui: ^Context, selected: ^int, o: Listbox, loc: runtime.Source_Code_Location) {
	lc := &ui.lists[len(ui.lists) - 1]
	moved := roving_end(ui, lc.id, {vertical = true, typeahead = true, home_end = true})
	if moved != 0 && lc.follow {
		for x, k in lc.ids {
			if x == moved && lc.selected^ != k {
				lc.selected^ = k
				lc.changed = true
				ui.dirty = true
			}
		}
	}
	pop(&ui.lists)
	scroll_finish(ui)
}

@(require_results, deferred_in = listbox_end)
listbox :: proc(ui: ^Context, selected: ^int, o: Listbox = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	b := Box {
		width        = o.width,
		height       = o.height,
		padding      = all(4),
		border       = t.border,
		border_width = 1,
		radius       = t.radius,
		role         = .Listbox,
		label        = o.label,
	}
	if b.width == {} do b.width = grow()
	i := scroll_begin(ui, id, b, false)
	append(&ui.lists, List_Ctx{id = id, selected = selected, ids = make([dynamic]Id, 0, 16, ui.temp), commit = -1, follow = true, node = i})
	roving_begin(ui, id)
	return true
}

Option :: struct {
	disabled: bool,
	key:      u64,
	icon:     Icon,
	hint:     string,
}

option :: proc(ui: ^Context, label: string, o: Option = {}, loc := #caller_location) -> Result {
	lc := &ui.lists[len(ui.lists) - 1]
	t := &ui.theme
	k := lc.count
	lc.count += 1
	id := sub_id(lc.id, u64(k) * 7919 + o.key + 1)
	append(&lc.ids, id)
	r := interact(ui, id)
	if r.clicked && !o.disabled {
		if lc.selected^ != k {
			lc.selected^ = k
			lc.changed = true
			r.changed = true
		}
		lc.commit = k
		ui.dirty = true
	}
	sel := lc.selected^ == k
	hl := r.focused && (ui.focus_visible || r.hovered)
	fill: Color
	if sel do fill = t.secondary_hover
	else if hl do fill = t.hover
	i := enter_node(
		ui,
		id,
		{
			dir = .Row,
			align = .Center,
			gap = 8,
			width = grow(),
			padding = {8, 6, 8, 6},
			radius = t.radius_sm,
			clickable = true,
			focusable = true,
			disabled = o.disabled,
			role = .Option,
			label = label,
			fill = fill,
			hover = sel ? {} : {fill = t.hover},
			cursor = .Pointer,
			focus = {border = {1, 1, 1, 0}},
		},
		{.Roving_Item},
	)
	if sel {
		ui.nodes[i].a11y.states += {.Selected}
		mark_stop(ui, id)
	}
	if o.icon != .None do icon_child(ui, id, 1, o.icon, 16)
	ti := add_node(ui, sub_id(id, 2), .Text, {width = grow()})
	set_text(ui, ti, label)
	ui.nodes[ti].wrap = false
	if len(o.hint) > 0 {
		hi := add_node(ui, sub_id(id, 3), .Text, {text = {color = t.muted_fg, size = t.small_size}})
		set_text(ui, hi, o.hint)
		ui.nodes[hi].wrap = false
	}
	if sel && !lc.follow do icon_child(ui, id, 4, .Check, 14)
	leave(ui)
	if r.focused && ui.focus_by_key do reveal(ui, id)
	r.selected = sel
	return r
}

Select :: struct {
	placeholder: string,
	width:       Size,
	disabled:    bool,
	label:       string,
	key:         u64,
}

Select_State :: struct {
	open: bool,
}

select :: proc(ui: ^Context, value: ^int, options: []string, o: Select = {}, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	st, _ := get_state(ui, sub_id(id, 0x5e1ec7), Select_State)
	r := interact(ui, id)
	lid := sub_id(id, 0x1a)
	if !o.disabled {
		if r.clicked {
			st.open = !st.open
			ui.dirty = true
		}
		if r.focused && !st.open {
			if key_pressed(ui, .Down) || key_pressed(ui, .Up) {
				st.open = true
				ui.dirty = true
			}
			for &ev in ui.events {
				if ev.kind != .Text || ev.handled do continue
				ev.handled = true
				q := strings.to_lower(ev.text, ui.temp)
				n := len(options)
				for j in 1 ..= n {
					k := (max(value^, 0) + j) % n
					if strings.has_prefix(strings.to_lower(options[k], ui.temp), q) {
						if value^ != k {
							value^ = k
							r.changed = true
							ui.dirty = true
						}
						break
					}
				}
			}
		}
	}
	if st.open && layer_dismissed(ui, lid) do st.open = false
	w := o.width
	if w == {} do w = fixed(200)
	b := variant_box(ui, .Outline, false)
	b.dir = .Row
	b.align = .Center
	b.gap = 8
	b.width = w
	b.height = fixed(t.control_h)
	b.padding = {12, 0, 10, 0}
	b.radius = t.radius
	b.clickable = true
	b.focusable = true
	b.disabled = o.disabled
	b.role = .Combobox
	b.label = o.label
	b.cursor = .Pointer
	i := enter_node(ui, id, b)
	n := &ui.nodes[i]
	n.a11y.states += {.Has_Popup}
	if st.open do n.a11y.states += {.Expanded}
	cur := o.placeholder
	has := value^ >= 0 && value^ < len(options)
	if has do cur = options[value^]
	n.a11y.value = tclone(ui, cur)
	ti := add_node(ui, sub_id(id, 1), .Text, {width = grow(), text = {color = has ? {} : t.muted_fg}})
	set_text(ui, ti, cur)
	ui.nodes[ti].wrap = false
	ui.nodes[ti].flags += {.Hidden_A11y}
	icon_child(ui, id, 2, .Chevron_Down, 14, t.muted_fg)
	leave(ui)
	if st.open {
		pb := popover_box(ui, fit(), 4, .Listbox, o.label)
		pb.gap = 0
		layer_begin(ui, lid, {anchor = {to = id, side = .Bottom, align = .Start, offset = 4, match_width = true}, dismissable = true, autofocus = true, box = pb})
		sel := value^
		sid := sub_id(lid, 0x5c)
		si := scroll_begin(ui, sid, {width = grow(), height = {kind = .Fit, max = 280}}, false)
		_ = si
		append(&ui.lists, List_Ctx{id = lid, selected = (^int)(rawptr(&sel)), ids = make([dynamic]Id, 0, len(options), ui.temp), commit = -1, follow = false})
		roving_begin(ui, lid)
		for opt, k in options {
			orr := option(ui, opt, {key = 0})
			if k == value^ do ui.nodes[find_node_back(ui, orr.id)].flags += {.Autofocus}
		}
		lc := &ui.lists[len(ui.lists) - 1]
		roving_end(ui, lid, {vertical = true, typeahead = true, home_end = true})
		commit := lc.commit
		pop(&ui.lists)
		scroll_finish(ui)
		if key_pressed(ui, .Escape) || key_pressed(ui, .Tab) || key_pressed(ui, .Tab, {.Shift}) {
			st.open = false
			ui.dirty = true
		}
		layer_end(ui)
		if commit >= 0 {
			if value^ != commit {
				value^ = commit
				r.changed = true
			}
			st.open = false
			ui.dirty = true
		}
	}
	ui.last_id = id
	ui.last_node = i
	r.open = st.open
	return r
}

Combobox :: struct {
	placeholder: string,
	width:       Size,
	label:       string,
	key:         u64,
	empty:       string,
}

Combobox_State :: struct {
	open:     bool,
	active:   int,
	field_id: Id,
}

@(private)
contains_fold :: proc(ui: ^Context, s, q: string) -> bool {
	if len(q) == 0 do return true
	return strings.contains(strings.to_lower(s, ui.temp), strings.to_lower(q, ui.temp))
}

combobox :: proc(ui: ^Context, query: ^strings.Builder, value: ^int, items: []string, o: Combobox = {}, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	st, _ := get_state(ui, sub_id(id, 0xc0b0), Combobox_State)
	lid := sub_id(id, 0x1a)
	q := strings.to_string(query^)
	show_all := value^ >= 0 && value^ < len(items) && items[value^] == q
	filtered := make([dynamic]int, 0, len(items), ui.temp)
	for it, k in items {
		if show_all || contains_fold(ui, it, q) do append(&filtered, k)
	}
	if st.active >= len(filtered) do st.active = len(filtered) - 1
	if st.active < 0 do st.active = 0
	committed := -1
	focused := st.field_id != 0 && ui.focus == st.field_id
	if focused {
		if key_peek(ui, .Down) || key_peek(ui, .Up) {
			down := key_pressed(ui, .Down)
			if !down do _ = key_pressed(ui, .Up)
			if !st.open {
				st.open = true
				st.active = 0
				if show_all {
					for k, j in filtered {
						if k == value^ do st.active = j
					}
				}
			} else if len(filtered) > 0 {
				st.active = (st.active + (down ? 1 : -1) + len(filtered)) % len(filtered)
			}
			ui.dirty = true
		}
		if st.open && key_peek(ui, .Enter) {
			_ = key_pressed(ui, .Enter)
			if len(filtered) > 0 do committed = filtered[st.active]
		}
		if st.open && key_pressed(ui, .Escape) {
			st.open = false
			ui.dirty = true
		}
	}
	if st.open && layer_dismissed(ui, lid) do st.open = false
	w := o.width
	if w == {} do w = fixed(240)
	enter_node(ui, id, {width = w})
	fr := field(ui, query, {placeholder = o.placeholder, label = o.label, width = grow()})
	st.field_id = fr.id
	fi := find_node_back(ui, fr.id)
	ui.nodes[fi].a11y.role = .Combobox
	ui.nodes[fi].a11y.states += {.Has_Popup}
	if fr.changed {
		st.open = true
		st.active = 0
		ui.dirty = true
	}
	if fr.clicked && !st.open {
		st.open = true
		ui.dirty = true
	}
	if !fr.focused && st.open && !is_hovered(ui, lid) do st.open = false
	if st.open {
		ui.nodes[fi].a11y.states += {.Expanded}
		pb := popover_box(ui, fit(), 4, .Listbox, o.label)
		pb.gap = 0
		layer_begin(ui, lid, {anchor = {to = id, side = .Bottom, align = .Start, offset = 4, match_width = true}, dismissable = true, box = pb, extra = {.No_Blur}})
		scroll_begin(ui, sub_id(lid, 0x5c), {width = grow(), height = {kind = .Fit, max = 260}}, false)
		if len(filtered) == 0 {
			enter_node(ui, sub_id(lid, 0xe), {padding = all(8), text = {color = t.muted_fg}})
			ei := add_node(ui, sub_id(lid, 0xf), .Text, {})
			set_text(ui, ei, len(o.empty) > 0 ? o.empty : "No results")
			leave(ui)
		}
		for k, j in filtered {
			oid := sub_id(lid, u64(k) + 1)
			r := interact(ui, oid)
			if r.hovered && ui.pointer.moved do st.active = j
			if r.clicked do committed = k
			active := j == st.active
			sel := k == value^
			i := enter_node(
				ui,
				oid,
				{
					dir = .Row,
					align = .Center,
					gap = 8,
					width = grow(),
					padding = {8, 6, 8, 6},
					radius = t.radius_sm,
					clickable = true,
					role = .Option,
					label = items[k],
					fill = active ? t.hover : {},
				},
			)
			if active {
				ui.nodes[i].a11y.states += {.Selected}
				ui.nodes[fi].a11y.active = oid
				if focused && ui.keyboard_mode do reveal(ui, oid)
			}
			ti := add_node(ui, sub_id(oid, 2), .Text, {width = grow()})
			set_text(ui, ti, items[k])
			ui.nodes[ti].wrap = false
			if sel do icon_child(ui, oid, 3, .Check, 14)
			leave(ui)
		}
		scroll_finish(ui)
		layer_end(ui)
	}
	leave(ui)
	res := fr
	res.id = id
	if committed >= 0 {
		if value^ != committed {
			value^ = committed
			res.changed = true
		}
		strings.builder_reset(query)
		strings.write_string(query, items[committed])
		set_field_selection(ui, fr.id, len(items[committed]), len(items[committed]))
		st.open = false
		ui.dirty = true
		res.submitted = true
	} else {
		res.changed = false
	}
	res.open = st.open
	ui.last_id = id
	return res
}

Tabs :: struct {
	key:   u64,
	label: string,
	width: Size,
}

@(private)
tabs_end :: proc(ui: ^Context, selected: ^int, labels: []string, o: Tabs, loc: runtime.Source_Code_Location) {
	leave(ui)
	leave(ui)
}

@(require_results, deferred_in = tabs_end)
tabs :: proc(ui: ^Context, selected: ^int, labels: []string, o: Tabs = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	w := o.width
	if w == {} do w = grow()
	enter_node(ui, id, {width = w, gap = 12})
	lid := sub_id(id, 1)
	enter_node(ui, lid, {dir = .Row, padding = all(4), gap = 4, fill = t.muted, radius = t.radius, role = .Tab_List, label = o.label})
	roving_begin(ui, lid)
	ids := make([]Id, len(labels), ui.temp)
	for lab, k in labels {
		tid := sub_id(id, u64(k) + 100)
		ids[k] = tid
		r := interact(ui, tid)
		if r.clicked && selected^ != k {
			selected^ = k
			ui.dirty = true
		}
		sel := selected^ == k
		b := Box {
			padding   = {12, 5, 12, 5},
			radius    = t.radius_sm,
			clickable = true,
			focusable = true,
			role      = .Tab,
			cursor    = .Pointer,
			text      = {weight = .Medium, color = sel ? t.fg : t.muted_fg},
			hover     = sel ? {} : {text = t.fg},
		}
		if sel {
			b.fill = t.bg
			b.shadow = {color = with_alpha(t.shadow, t.shadow.a / 2), offset = {0, 1}, blur = 2}
		}
		i := enter_node(ui, tid, b, {.Roving_Item})
		if sel {
			ui.nodes[i].a11y.states += {.Selected}
			mark_stop(ui, tid)
		}
		ti := add_node(ui, sub_id(tid, 1), .Text, {})
		set_text(ui, ti, lab)
		ui.nodes[ti].wrap = false
		leave(ui)
	}
	moved := roving_end(ui, lid, {horizontal = true, loop = true, home_end = true})
	for x, k in ids {
		if x == moved && selected^ != k {
			selected^ = k
			ui.dirty = true
		}
	}
	leave(ui)
	label := ""
	if selected^ >= 0 && selected^ < len(labels) do label = labels[selected^]
	enter_node(ui, sub_id(id, 2), {width = grow(), gap = 12, role = .Tab_Panel, label = label})
	return true
}
