package doui

import "base:runtime"
import "core:fmt"
import "core:math"

Variant :: enum u8 {
	Default,
	Primary,
	Secondary,
	Outline,
	Ghost,
	Danger,
	Link,
}

Button_Size :: enum u8 {
	Medium,
	Small,
	Large,
	Icon,
}

Button :: struct {
	variant:    Variant,
	size:       Button_Size,
	icon:       Icon,
	icon_right: Icon,
	disabled:   bool,
	width:      Size,
	key:        u64,
	label:      string,
	selected:   bool,
}

@(private)
variant_box :: proc(ui: ^Context, v: Variant, selected: bool) -> Box {
	t := &ui.theme
	b: Box
	switch v {
	case .Default, .Outline:
		b.fill = t.bg
		b.border = t.input
		b.border_width = 1
		b.hover = {fill = t.hover}
		b.pressed = {fill = t.secondary_hover}
	case .Primary:
		b.fill = t.primary
		b.text.color = t.primary_fg
		b.hover = {fill = t.primary_hover}
	case .Secondary:
		b.fill = t.secondary
		b.hover = {fill = t.secondary_hover}
	case .Ghost:
		b.hover = {fill = t.hover}
		b.pressed = {fill = t.secondary_hover}
	case .Danger:
		b.fill = t.danger
		b.text.color = t.danger_fg
		b.hover = {fill = t.danger_hover}
	case .Link:
		b.text.color = t.ring
	}
	if selected do b.fill = t.secondary_hover
	return b
}

@(private)
button_box :: proc(ui: ^Context, o: Button) -> Box {
	t := &ui.theme
	b := variant_box(ui, o.variant, o.selected)
	h := t.control_h
	px: f32 = 14
	switch o.size {
	case .Medium:
	case .Small:
		h = 28
		px = 10
	case .Large:
		h = 40
		px = 20
	case .Icon:
		px = 0
	}
	b.dir = .Row
	b.align = .Center
	b.justify = .Center
	b.gap = 6
	b.height = fixed(h)
	b.width = o.width
	if o.size == .Icon && o.width == {} do b.width = fixed(h)
	b.padding = {px, 0, px, 0}
	b.radius = t.radius
	b.clickable = true
	b.focusable = true
	b.disabled = o.disabled
	b.cursor = .Pointer
	b.role = .Button
	b.label = o.label
	b.text.weight = .Medium
	b.key = o.key
	return b
}

button :: proc(ui: ^Context, label: string, o: Button = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	b := button_box(ui, o)
	if len(b.label) == 0 && len(label) == 0 && o.icon != .None do b.label = fmt.tprint(o.icon)
	enter_node(ui, id, b)
	if o.icon != .None do icon_child(ui, id, 1, o.icon, 16)
	if len(label) > 0 {
		i := add_node(ui, sub_id(id, 2), .Text, {})
		n := &ui.nodes[i]
		n.text = tclone(ui, label)
		n.a11y.label = n.text
	}
	if o.icon_right != .None do icon_child(ui, id, 3, o.icon_right, 16)
	leave(ui)
	return r
}

icon_button :: proc(ui: ^Context, ic: Icon, label: string, o: Button = {}, loc := #caller_location) -> Result {
	oo := o
	oo.icon = ic
	oo.size = .Icon
	oo.label = label
	if oo.variant == .Default do oo.variant = .Ghost
	return button(ui, "", oo, loc)
}

@(private)
button_custom_end :: proc(ui: ^Context, o: Button, loc: runtime.Source_Code_Location) {
	leave(ui)
}

@(require_results, deferred_in = button_custom_end)
button_box_begin :: proc(ui: ^Context, o: Button, loc := #caller_location) -> bool {
	id := make_id(ui, loc, o.key)
	enter_node(ui, id, button_box(ui, o))
	return true
}

Check :: struct {
	disabled: bool,
	key:      u64,
	mixed:    bool,
}

@(private)
Check_Draw :: struct {
	on:    bool,
	mixed: bool,
}

@(private)
check_draw :: proc(ui: ^Context, n: ^Node) {
	d := (^Check_Draw)(n.draw_data)
	r := node_rect(n)
	if d.mixed do draw_icon(ui, .Minus, rect_inset(r, 1), ui.theme.primary_fg)
	else if d.on do draw_icon(ui, .Check, rect_inset(r, 0), ui.theme.primary_fg)
}

checkbox :: proc(ui: ^Context, label: string, value: ^bool, o: Check = {}, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	if r.clicked && !o.disabled {
		value^ = !value^
		r.changed = true
		ui.dirty = true
	}
	on := value^
	i := enter_node(
		ui,
		id,
		{dir = .Row, align = .Center, gap = 8, clickable = true, focusable = true, disabled = o.disabled, role = .Checkbox, cursor = .Pointer, focus = {border = {1, 1, 1, 0}}},
	)
	if on && !o.mixed do ui.nodes[i].a11y.states += {.Checked}
	if o.mixed do ui.nodes[i].a11y.states += {.Mixed}
	bx := add_node(
		ui,
		sub_id(id, 1),
		.Box,
		{
			width = fixed(16),
			height = fixed(16),
			radius = 4,
			fill = on || o.mixed ? t.primary : t.bg,
			border = on || o.mixed ? t.primary : t.input,
			border_width = 1,
		},
	)
	d := new(Check_Draw, ui.temp)
	d^ = {on, o.mixed}
	ui.nodes[bx].draw = check_draw
	ui.nodes[bx].draw_data = d
	if r.focus_visible do ring_on(ui, bx)
	if len(label) > 0 do label_text(ui, id, label)
	leave(ui)
	return r
}

@(private)
ring_on :: proc(ui: ^Context, i: i32) {
	n := &ui.nodes[i]
	n.box.shadow = {color = ui.theme.ring, spread = 2}
}

@(private)
label_text :: proc(ui: ^Context, id: Id, label: string) {
	i := add_node(ui, sub_id(id, 2), .Text, {})
	set_text(ui, i, label)
	ui.nodes[i].wrap = false
}

@(private)
Switch_Draw :: struct {
	t: f32,
}

@(private)
switch_draw :: proc(ui: ^Context, n: ^Node) {
	d := (^Switch_Draw)(n.draw_data)
	r := node_rect(n)
	k := r.h - 4
	x := r.x + 2 + d.t * (r.w - 4 - k)
	draw_shadow(ui, {x, r.y + 2, k, k}, k / 2, {color = ui.theme.shadow, offset = {0, 1}, blur = 3})
	draw_rect(ui, {x, r.y + 2, k, k}, ui.theme.bg, k / 2)
}

Switch_State :: struct {
	t:    f32,
	from: f32,
	at:   f64,
	init: bool,
}

toggle_switch :: proc(ui: ^Context, label: string, value: ^bool, o: Check = {}, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	if r.clicked && !o.disabled {
		value^ = !value^
		r.changed = true
		ui.dirty = true
	}
	st, _ := get_state(ui, sub_id(id, 0x5717), Switch_State)
	target: f32 = value^ ? 1 : 0
	if !st.init {
		st.t = target
		st.init = true
	}
	if st.t != target {
		if st.at == 0 {
			st.from = st.t
			st.at = ui.time
		}
		k := f32(clamp((ui.time - st.at) / 0.12, 0, 1))
		st.t = st.from + (target - st.from) * k
		if k >= 1 {
			st.t = target
			st.at = 0
		} else {
			wake(ui, ui.time + 1.0 / 120)
		}
	} else {
		st.at = 0
	}
	i := enter_node(ui, id, {dir = .Row, align = .Center, gap = 8, clickable = true, focusable = true, disabled = o.disabled, role = .Switch, cursor = .Pointer, focus = {border = {1, 1, 1, 0}}})
	if value^ do ui.nodes[i].a11y.states += {.Checked}
	track := blend(t.input, t.primary, st.t)
	bx := add_node(ui, sub_id(id, 1), .Box, {width = fixed(36), height = fixed(20), radius = 10, fill = track})
	d := new(Switch_Draw, ui.temp)
	d.t = st.t
	ui.nodes[bx].draw = switch_draw
	ui.nodes[bx].draw_data = d
	if r.focus_visible do ring_on(ui, bx)
	if len(label) > 0 do label_text(ui, id, label)
	leave(ui)
	return r
}

blend :: proc(a, b: Color, t: f32) -> Color {
	k := clamp(t, 0, 1)
	return {
		u8(f32(a.r) + (f32(b.r) - f32(a.r)) * k),
		u8(f32(a.g) + (f32(b.g) - f32(a.g)) * k),
		u8(f32(a.b) + (f32(b.b) - f32(a.b)) * k),
		u8(f32(a.a) + (f32(b.a) - f32(a.a)) * k),
	}
}

Radio_Group :: struct {
	horizontal: bool,
	disabled:   bool,
	label:      string,
	key:        u64,
}

@(private)
radio_dot_draw :: proc(ui: ^Context, n: ^Node) {
	r := node_rect(n)
	d := r.w * 0.5
	draw_rect(ui, {r.x + (r.w - d) / 2, r.y + (r.h - d) / 2, d, d}, ui.theme.primary, d / 2)
}

radio_group :: proc(ui: ^Context, value: ^int, options: []string, o: Radio_Group = {}, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	res: Result
	res.id = id
	enter_node(ui, id, {dir = o.horizontal ? .Row : .Column, gap = o.horizontal ? 16 : 10, role = .Radio_Group, label = o.label})
	roving_begin(ui, id)
	for opt, k in options {
		oid := sub_id(id, u64(k) + 100)
		r := interact(ui, oid)
		if r.clicked && !o.disabled && value^ != k {
			value^ = k
			res.changed = true
			ui.dirty = true
		}
		sel := value^ == k
		i := enter_node(
			ui,
			oid,
			{dir = .Row, align = .Center, gap = 8, clickable = true, focusable = true, disabled = o.disabled, role = .Radio, cursor = .Pointer, focus = {border = {1, 1, 1, 0}}},
			{.Roving_Item},
		)
		if sel {
			ui.nodes[i].a11y.states += {.Checked}
			mark_stop(ui, oid)
		}
		bx := add_node(ui, sub_id(oid, 1), .Box, {width = fixed(16), height = fixed(16), radius = 8, fill = t.bg, border = sel ? t.primary : t.input, border_width = 1})
		if sel do ui.nodes[bx].draw = radio_dot_draw
		if r.focus_visible do ring_on(ui, bx)
		label_text(ui, oid, opt)
		leave(ui)
	}
	moved := roving_end(ui, id, {horizontal = true, vertical = true, loop = true})
	if moved != 0 && !o.disabled {
		for _, k in options {
			if sub_id(id, u64(k) + 100) == moved && value^ != k {
				value^ = k
				res.changed = true
				ui.dirty = true
			}
		}
	}
	leave(ui)
	return res
}

Slider :: struct {
	min:      f32,
	max:      f32,
	step:     f32,
	width:    Size,
	disabled: bool,
	label:    string,
	key:      u64,
}

@(private)
Slider_Draw :: struct {
	t: f32,
}

@(private)
slider_draw :: proc(ui: ^Context, n: ^Node) {
	d := (^Slider_Draw)(n.draw_data)
	th := &ui.theme
	r := node_rect(n)
	k: f32 = 16
	ty := r.y + (r.h - 6) / 2
	draw_rect(ui, {r.x, ty, r.w, 6}, th.secondary_hover, 3)
	x := r.x + d.t * (r.w - k)
	draw_rect(ui, {r.x, ty, x + k / 2 - r.x, 6}, th.primary, 3)
	cy := r.y + (r.h - k) / 2
	if ui.focus == n.id && ui.focus_visible {
		draw_rect(ui, {x - 4, cy - 4, k + 8, k + 8}, with_alpha(th.ring, 70), (k + 8) / 2)
	}
	draw_shadow(ui, {x, cy, k, k}, k / 2, {color = th.shadow, offset = {0, 1}, blur = 3})
	draw_rect(ui, {x, cy, k, k}, th.bg, k / 2, th.primary, 2)
}

slider :: proc(ui: ^Context, value: ^f32, o: Slider = {min = 0, max = 100, step = 1}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, o.key)
	r := interact(ui, id)
	lo := o.min
	hi := o.max
	if hi <= lo do hi = lo + 1
	step := o.step > 0 ? o.step : (hi - lo) / 100
	old := value^
	v := clamp(value^, lo, hi)
	if !o.disabled {
		if ui.active == id && ui.pointer.down[.Left] && r.rect.w > 0 {
			k: f32 = 16
			f := clamp((ui.pointer.pos.x - r.rect.x - k / 2) / max(1, r.rect.w - k), 0, 1)
			v = lo + f * (hi - lo)
			v = lo + math.round((v - lo) / step) * step
		}
		if r.focused {
			big := max(step, (hi - lo) / 10)
			if key_pressed(ui, .Right) || key_pressed(ui, .Up) do v += step
			if key_pressed(ui, .Left) || key_pressed(ui, .Down) do v -= step
			if key_pressed(ui, .Page_Up) do v += big
			if key_pressed(ui, .Page_Down) do v -= big
			if key_pressed(ui, .Home) do v = lo
			if key_pressed(ui, .End) do v = hi
		}
		if ui.a11y_step_id == id {
			v += f32(ui.a11y_step) * step
			ui.a11y_step_id = 0
		}
	}
	v = clamp(v, lo, hi)
	if v != old {
		value^ = v
		r.changed = true
		ui.dirty = true
	}
	w := o.width
	if w == {} do w = grow()
	i := add_node(
		ui,
		id,
		.Box,
		{width = w, height = fixed(20), clickable = true, focusable = true, disabled = o.disabled, role = .Slider, label = o.label, cursor = .Pointer, focus = {border = {1, 1, 1, 0}}, key = o.key},
	)
	n := &ui.nodes[i]
	n.a11y.num = f64(v)
	n.a11y.min = f64(lo)
	n.a11y.max = f64(hi)
	n.a11y.value = fmt.aprint(v, allocator = ui.temp)
	d := new(Slider_Draw, ui.temp)
	d.t = (v - lo) / (hi - lo)
	n.draw = slider_draw
	n.draw_data = d
	ui.last_id = id
	ui.last_node = i
	return r
}

progress :: proc(ui: ^Context, fraction: f32, label: string = "", loc := #caller_location) {
	t := &ui.theme
	id := make_id(ui, loc)
	i := enter_node(ui, id, {width = grow(), height = fixed(8), radius = 4, fill = t.secondary_hover, clip = true, role = .Slider, label = label})
	n := &ui.nodes[i]
	n.a11y.num = f64(fraction)
	n.a11y.max = 1
	n.a11y.states += {.Read_Only}
	add_node(ui, sub_id(id, 1), .Box, {width = percent(clamp(fraction, 0, 1) * 100), height = grow(), fill = t.primary, radius = 4})
	leave(ui)
}

badge :: proc(ui: ^Context, s: string, v: Variant = .Secondary, loc := #caller_location) {
	t := &ui.theme
	b := variant_box(ui, v, false)
	b.hover = {}
	b.pressed = {}
	b.padding = {8, 2, 8, 2}
	b.radius = 999
	b.text.size = t.small_size
	b.text.weight = .Medium
	id := make_id(ui, loc)
	enter_node(ui, id, b)
	i := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, i, s)
	ui.nodes[i].wrap = false
	leave(ui)
}

kbd :: proc(ui: ^Context, s: string, loc := #caller_location) {
	t := &ui.theme
	id := make_id(ui, loc)
	enter_node(ui, id, {padding = {6, 1, 6, 1}, radius = 4, fill = t.muted, border = t.border, border_width = 1, text = {size = t.small_size, mono = true, color = t.muted_fg}})
	i := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, i, s)
	ui.nodes[i].wrap = false
	leave(ui)
}

label :: proc(ui: ^Context, s: string, loc := #caller_location) -> Result {
	return text(ui, s, {weight = .Medium, size = ui.theme.text_size}, loc)
}

muted :: proc(ui: ^Context, s: string, loc := #caller_location) -> Result {
	return text(ui, s, {color = ui.theme.muted_fg, size = ui.theme.small_size + 1}, loc)
}

@(private)
card_end :: proc(ui: ^Context, b: Box, loc: runtime.Source_Code_Location) {
	leave(ui)
}

@(require_results, deferred_in = card_end)
card :: proc(ui: ^Context, b: Box = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	bb := b
	if bb.padding == {} do bb.padding = all(20)
	if bb.gap == 0 do bb.gap = 12
	if bb.fill.a == 0 do bb.fill = t.bg
	if bb.border.a == 0 do bb.border = t.border
	if bb.border_width == 0 do bb.border_width = 1
	if bb.radius == 0 do bb.radius = t.radius_lg
	if bb.shadow == {} do bb.shadow = {color = with_alpha(t.shadow, t.shadow.a / 3), offset = {0, 1}, blur = 3}
	enter(ui, bb, loc)
	return true
}

link :: proc(ui: ^Context, s: string, key: u64 = 0, loc := #caller_location) -> Result {
	t := &ui.theme
	id := make_id(ui, loc, key)
	r := interact(ui, id)
	col := r.hovered ? t.primary_hover : t.ring
	i := add_node(ui, id, .Text, {clickable = true, focusable = true, role = .Link, cursor = .Pointer, text = {color = col}})
	set_text(ui, i, s)
	ui.nodes[i].wrap = false
	if r.hovered do ui.nodes[i].draw = underline_draw
	ui.last_id = id
	ui.last_node = i
	return r
}

@(private)
underline_draw :: proc(ui: ^Context, n: ^Node) {
	if n.layout == nil do return
	draw_rect(ui, {n.x, n.y + n.h - 2, n.layout.width, 1}, n.style.color)
}

Disclosure :: struct {
	key: u64,
}

@(private)
disclosure_end :: proc(ui: ^Context, title: string, open: ^bool, o: Disclosure, loc: runtime.Source_Code_Location, ok: bool) {
	if ok do leave(ui)
	leave(ui)
}

@(require_results, deferred_in_out = disclosure_end)
disclosure :: proc(ui: ^Context, title: string, open: ^bool, o: Disclosure = {}, loc := #caller_location) -> bool {
	t := &ui.theme
	id := make_id(ui, loc, o.key)
	enter_node(ui, sub_id(id, 0xd15), {width = grow(), gap = 4})
	hid := sub_id(id, 1)
	r := interact(ui, hid)
	if r.clicked {
		open^ = !open^
		ui.dirty = true
	}
	i := enter_node(
		ui,
		hid,
		{dir = .Row, align = .Center, gap = 6, width = grow(), padding = {4, 6, 4, 6}, radius = t.radius_sm, clickable = true, focusable = true, role = .Button, hover = {fill = t.hover}, cursor = .Pointer},
	)
	ui.nodes[i].a11y.states += open^ ? {.Expanded} : {.Collapsed}
	icon_child(ui, hid, 2, open^ ? .Chevron_Down : .Chevron_Right, 14, t.muted_fg)
	ti := add_node(ui, sub_id(hid, 3), .Text, {text = {weight = .Medium}})
	set_text(ui, ti, title)
	leave(ui)
	if !open^ do return false
	enter_node(ui, sub_id(id, 2), {width = grow(), padding = {24, 0, 0, 4}, gap = 8})
	return true
}
