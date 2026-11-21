package doui

Anim_State :: struct {
	from:  f32,
	to:    f32,
	value: f32,
	at:    f64,
}

animate :: proc(ui: ^Context, id: Id, target: f32) -> f32 {
	anim_state, fresh := get_state(ui, sub_id(id, 0xa417), Anim_State)
	if fresh {
		anim_state^ = {
			from  = target,
			to    = target,
			value = target,
		}
	}
	return anim_step(ui, anim_state, target)
}

presence :: proc(ui: ^Context, id: Id, open: bool) -> f32 {
	state_id := sub_id(id, 0x9e5)

	if !open {
		existing := peek_state(ui, state_id, Anim_State)
		if existing == nil || existing.value <= 0 {
			return 0
		}
	}

	anim_state, _ := get_state(ui, state_id, Anim_State)

	target: f32 = 0
	if open {
		target = 1
	}
	return anim_step(ui, anim_state, target)
}

mix_color :: proc(a, b: Color, t: f32) -> Color {
	a, b := a, b
	if a.a == 0 {
		a = {b.r, b.g, b.b, 0}
	}
	if b.a == 0 {
		b = {a.r, a.g, a.b, 0}
	}
	return blend(a, b, t)
}

@(private)
mix_look :: proc(base, to: Look, text: Color, t: f32) -> Look {
	if t <= 0 {
		return base
	}

	look := base
	if to.fill.a == 255 {
		look.fill = mix_color(base.fill, to.fill, t)
	}

	if to.fill.a > 0 && to.fill.a < 255 {
		tint_alpha := u8(f32(to.fill.a) * t)
		look.tint = {to.fill.r, to.fill.g, to.fill.b, tint_alpha}
	}

	if to.border.a > 0 {
		look.border = mix_color(base.border, to.border, t)
	}

	if to.text.a > 0 {
		base_text := text
		if base.text.a > 0 {
			base_text = base.text
		}
		look.text = mix_color(base_text, to.text, t)
	}
	return look
}

@(private)
anim_step :: proc(ui: ^Context, anim_state: ^Anim_State, target: f32) -> f32 {
	motion := ui.theme.motion
	if motion <= 0 {
		anim_state^ = {
			from  = target,
			to    = target,
			value = target,
		}
		return target
	}

	if anim_state.to != target {
		anim_state.from = anim_state.value
		anim_state.to = target
		anim_state.at = ui.time
	}

	if anim_state.value != target {
		span := f64(motion * abs(target - anim_state.from))

		progress: f32 = 1
		if span > 0 {
			progress = f32(clamp((ui.time - anim_state.at) / span, 0, 1))
		}

		anim_state.value = anim_state.from + (target - anim_state.from) * progress
		if progress >= 1 {
			anim_state.value = target
		} else {
			wake(ui, ui.time + 1.0 / 120)
		}
	}

	value := anim_state.value
	return value * value * (3 - 2 * value)
}
