package doui

Anim_State :: struct {
	from:  f32,
	to:    f32,
	value: f32,
	at:    f64,
}

animate :: proc(ui: ^Context, id: Id, target: f32) -> f32 {
	st, fresh := get_state(ui, sub_id(id, 0xa417), Anim_State)
	if fresh do st^ = {from = target, to = target, value = target}
	return anim_step(ui, st, target)
}

presence :: proc(ui: ^Context, id: Id, open: bool) -> f32 {
	sid := sub_id(id, 0x9e5)
	if !open {
		st := peek_state(ui, sid, Anim_State)
		if st == nil || st.value <= 0 do return 0
	}
	st, _ := get_state(ui, sid, Anim_State)
	return anim_step(ui, st, open ? 1 : 0)
}

mix_color :: proc(a, b: Color, t: f32) -> Color {
	a, b := a, b
	if a.a == 0 do a = {b.r, b.g, b.b, 0}
	if b.a == 0 do b = {a.r, a.g, a.b, 0}
	return blend(a, b, t)
}

@(private)
mix_look :: proc(base, to: Look, text: Color, t: f32) -> Look {
	if t <= 0 do return base
	l := base
	if to.fill.a == 255 do l.fill = mix_color(base.fill, to.fill, t)
	if to.fill.a > 0 && to.fill.a < 255 do l.tint = {to.fill.r, to.fill.g, to.fill.b, u8(f32(to.fill.a) * t)}
	if to.border.a > 0 do l.border = mix_color(base.border, to.border, t)
	if to.text.a > 0 do l.text = mix_color(base.text.a > 0 ? base.text : text, to.text, t)
	return l
}

@(private)
anim_step :: proc(ui: ^Context, st: ^Anim_State, target: f32) -> f32 {
	d := ui.theme.motion
	if d <= 0 {
		st^ = {from = target, to = target, value = target}
		return target
	}
	if st.to != target {
		st.from = st.value
		st.to = target
		st.at = ui.time
	}
	if st.value != target {
		span := f64(d * abs(target - st.from))
		k := span > 0 ? f32(clamp((ui.time - st.at) / span, 0, 1)) : 1
		st.value = st.from + (target - st.from) * k
		if k >= 1 {
			st.value = target
		} else {
			wake(ui, ui.time + 1.0 / 120)
		}
	}
	v := st.value
	return v * v * (3 - 2 * v)
}
