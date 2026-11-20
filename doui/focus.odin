package doui

import "core:strings"
import "core:unicode/utf8"

register_focus :: proc(ui: ^Context, idx: i32) {
	n := &ui.nodes[idx]
	e := Focus_Entry {
		id   = n.id,
		node = idx,
		trap = n.trap,
		tab  = .No_Tab not_in n.flags,
	}
	if .Roving_Item in n.flags && len(ui.groups) > 0 {
		e.group = ui.groups[len(ui.groups) - 1]
		n.group = e.group
	}
	append(&ui.focus_order, e)
}

set_focus :: proc(ui: ^Context, id: Id, keyboard: bool) {
	if ui.focus != id {
		ui.focus = id
		ui.dirty = true
	}
	ui.focus_visible = keyboard && id != 0
	ui.focus_by_key = keyboard
}

focus :: proc(ui: ^Context, id: Id) {
	set_focus(ui, id, ui.keyboard_mode)
}

blur :: proc(ui: ^Context) {
	set_focus(ui, 0, false)
}

focused :: proc(ui: ^Context) -> Id {
	return ui.focus
}

mark_stop :: proc(ui: ^Context, id: Id) {
	for i := len(ui.focus_order) - 1; i >= 0; i -= 1 {
		if ui.focus_order[i].id == id {
			ui.focus_order[i].stop = true
			return
		}
	}
}

@(private)
active_trap :: proc(ui: ^Context) -> Id {
	best: Id
	order: u64
	for l in ui.layers {
		if l.modal && l.order >= order {
			best = l.id
			order = l.order
		}
	}
	return best
}

@(private)
tab_candidates :: proc(ui: ^Context) -> [dynamic]Focus_Entry {
	trap := active_trap(ui)
	out := make([dynamic]Focus_Entry, 0, len(ui.focus_order), ui.temp)
	for e in ui.focus_order {
		if !e.tab do continue
		if trap != 0 && !node_inside_layer(ui, e.node, trap) do continue
		if e.group != 0 {
			stop := group_stop(ui, e.group)
			if stop != e.id do continue
		}
		append(&out, e)
	}
	return out
}

@(private)
node_inside_layer :: proc(ui: ^Context, node: i32, layer: Id) -> bool {
	i := node
	for n := 0; i >= 0 && n < 512; n += 1 {
		if ui.nodes[i].id == layer do return true
		i = ui.nodes[i].parent
	}
	return false
}

node_inside :: proc(ui: ^Context, node: i32, ancestor: i32) -> bool {
	i := node
	for n := 0; i >= 0 && n < 512; n += 1 {
		if i == ancestor do return true
		i = ui.nodes[i].parent
	}
	return false
}

@(private)
group_stop :: proc(ui: ^Context, g: Id) -> Id {
	first: Id
	stop: Id
	for e in ui.focus_order {
		if e.group != g do continue
		if e.id == ui.focus do return e.id
		if first == 0 do first = e.id
		if e.stop && stop == 0 do stop = e.id
	}
	return stop != 0 ? stop : first
}

focus_next :: proc(ui: ^Context, backwards: bool) {
	c := tab_candidates(ui)
	if len(c) == 0 do return
	at := -1
	for e, i in c {
		if e.id == ui.focus {
			at = i
			break
		}
	}
	if at < 0 {
		cur := -1
		for e, i in ui.focus_order {
			if e.id == ui.focus do cur = int(e.node)
			_ = i
		}
		if cur >= 0 {
			for e, i in c {
				if int(e.node) > cur {
					at = backwards ? i : i - 1
					break
				}
			}
			if at < 0 do at = backwards ? 0 : len(c) - 1
		}
	}
	next: int
	if at < 0 {
		next = backwards ? len(c) - 1 : 0
	} else if backwards {
		next = (at - 1 + len(c)) % len(c)
	} else {
		next = (at + 1) % len(c)
	}
	set_focus(ui, c[next].id, true)
}

Roving :: struct {
	horizontal: bool,
	vertical:   bool,
	loop:       bool,
	typeahead:  bool,
	home_end:   bool,
}

roving_begin :: proc(ui: ^Context, group: Id) {
	append(&ui.groups, group)
}

roving_end :: proc(ui: ^Context, group: Id, o: Roving) -> Id {
	pop(&ui.groups)
	members := make([dynamic]Focus_Entry, 0, 16, ui.temp)
	at := -1
	for e in ui.focus_order {
		if e.group != group do continue
		if e.id == ui.focus do at = len(members)
		append(&members, e)
	}
	if at < 0 || len(members) == 0 do return 0
	target := -1
	for &ev in ui.events {
		if ev.handled do continue
		if ev.kind == .Key && ev.mods == {} {
			step := 0
			#partial switch ev.key {
			case .Down:
				if o.vertical do step = 1
			case .Up:
				if o.vertical do step = -1
			case .Right:
				if o.horizontal do step = 1
			case .Left:
				if o.horizontal do step = -1
			case .Home:
				if o.home_end {
					target = 0
					ev.handled = true
					continue
				}
			case .End:
				if o.home_end {
					target = len(members) - 1
					ev.handled = true
					continue
				}
			}
			if step == 0 do continue
			cur := target >= 0 ? target : at
			nx := cur + step
			if nx < 0 do nx = o.loop ? len(members) - 1 : 0
			if nx >= len(members) do nx = o.loop ? 0 : len(members) - 1
			target = nx
			ev.handled = true
		} else if ev.kind == .Text && o.typeahead {
			cur := target >= 0 ? target : at
			if t := typeahead_match(ui, members[:], cur, ev.text); t >= 0 do target = t
			ev.handled = true
		}
	}
	if target < 0 || target == at do return 0
	set_focus(ui, members[target].id, true)
	return members[target].id
}

typeahead_match :: proc(ui: ^Context, members: []Focus_Entry, cur: int, typed: string) -> int {
	if ui.time - ui.typeahead_t > 0.7 do clear(&ui.typeahead)
	ui.typeahead_t = ui.time
	append(&ui.typeahead, typed)
	q := strings.to_lower(string(ui.typeahead[:]), ui.temp)
	same := true
	r0, _ := utf8.decode_rune_in_string(q)
	for r in q {
		if r != r0 do same = false
	}
	n := len(members)
	start := same && len(q) > 1 ? cur + 1 : cur
	if len(q) == 1 do start = cur + 1
	key := same ? q[:utf8.rune_size(r0)] : q
	for k in 0 ..< n {
		i := (start + k) % n
		label := strings.to_lower(ui.nodes[members[i].node].a11y.label, ui.temp)
		if strings.has_prefix(label, key) do return i
	}
	return -1
}
