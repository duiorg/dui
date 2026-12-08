#+build darwin, linux
package video

import dui "../dui"
import "core:math"

// Values from the time alone, so a frame looks the same however you got to it.

// 0 until start, then eased to 1 over duration seconds.
ramp :: proc(t, start, duration: f64, ease: dui.Ease = dui.EASE_OUT) -> f32 {
	if duration <= 0 do return 1 if t >= start else 0

	return dui.ease_progress(ease, f32(clamp((t - start) / duration, 0, 1)))
}

// 0 until start, then a spring to 1 that overshoots when underdamped.
spring :: proc(t, start: f64, params := dui.Spring{}) -> f32 {
	stiffness := params.stiffness if params.stiffness > 0 else dui.SPRING_STIFFNESS
	damping := params.damping if params.damping > 0 else dui.SPRING_DAMPING
	mass := params.mass if params.mass > 0 else 1

	value, velocity: f32
	left := f32(t - start)
	for left > 0 {
		step := min(left, dui.SPRING_STEP)
		velocity += (stiffness * (1 - value) - damping * velocity) / mass * step
		value += velocity * step
		left -= step
		if math.abs(1 - value) < 0.001 && math.abs(velocity) < 0.01 do return 1
	}
	return value
}

// For Box.opacity, where 0 means unset: keeps a faded out box invisible.
fade :: proc(amount: f32) -> f32 {
	return clamp(amount, dui.MIN_OPACITY, 1)
}
