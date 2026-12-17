package vopr

import dui "../../dui"
import "core:math"

// A value that glides, a color that fades and a panel that comes and goes, all turned around
// halfway at random: each is where its curve says, ends exactly where it was sent, and then asks
// for no more frames.
ANIMATION := Scenario {
	name = "animation",
	size = {460, 300},
	by_color = true,
	motion = 1,
	weights = #partial{
		.Wait = 10,
		.Move = 2,
		.Press = 2,
		.Click = 5,
		.Key = 2,
		.Resize = 1,
		.Blur = 1,
		.A11y_Press = 2,
		.App = 5,
	},
	app = motion_app,
	create = proc(config: Config) -> rawptr {
		return new(Motion_State)
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Motion_Model)
	},
	predict = motion_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		motion_change(&(^Motion_State)(world.state).wanted, action.value)
	},
	check = motion_check,
	minimums = {
		{"seen halfway", 89},
		{"turned around halfway", 27},
		{"arrived", 24},
		{"panel fading", 15},
		{"panel gone", 78},
	},
}

GLIDE_TIME :: 0.5
PANEL_FILL :: dui.Color{230, 240, 230, 255}
SPRING_TIME :: 3.0
PANEL_TIME :: 0.3
FADE_TIME :: 0.4
// A glide turned around counts from up to a frame earlier.
MOTION_LEAD :: 1.0 / 60

Motion_Wanted :: struct {
	place:  int,
	spring: int,
	warm:   bool,
	open:   bool,
	inside: int,
}

Motion_State :: struct {
	wanted:    Motion_Wanted,
	x:         f32,
	spring:    f32,
	color:     dui.Color,
	// Where the glide was when it was last sent somewhere, and when.
	aim:       int,
	from:      f32,
	turned_at: f64,
}

Motion_Track :: struct {
	from:   f32,
	to:     f32,
	start:  f64,
	moving: bool,
}

Motion_Model :: struct {
	wanted:    Motion_Wanted,
	glide:     [2]Motion_Track,
	spring_at: f64,
	warm_at:   f64,
	panel_at:  f64,
	was:       Motion_Wanted,
}

motion_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Motion_State)(data)
	wanted := &state.wanted
	if dui.column(ui, {padding = dui.all(12), gap = 10, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Left").clicked do wanted.place = 0
			if dui.button(ui, "Right").clicked do wanted.place = 300
			if dui.button(ui, "Panel").clicked do wanted.open = !wanted.open
			if dui.button(ui, "Warm").clicked do wanted.warm = !wanted.warm
		}
		if state.aim != wanted.place {
			state.aim = wanted.place
			state.from = state.x
			state.turned_at = ui.time
		}
		state.x = dui.tween(
			ui,
			f32(wanted.place),
			dui.Timing{duration = GLIDE_TIME, ease = dui.LINEAR},
		)
		state.spring = dui.tween(ui, f32(wanted.spring), dui.Timing{ease = dui.Spring{}})
		target := dui.Color{0, 0, 200, 255}
		if wanted.warm do target = {200, 0, 0, 255}
		state.color = dui.tween(ui, target, dui.Timing{duration = FADE_TIME, ease = dui.EASE})
		if dui.row(ui, {height = dui.fixed(20)}) {
			if dui.box(ui, {width = dui.fixed(state.x)}) {}
			if dui.box(ui, {width = dui.fixed(20), height = dui.fixed(20), fill = state.color}) {}
		}
		panel := dui.Presence {
			timing = {duration = PANEL_TIME, ease = dui.LINEAR},
			padding = dui.all(8),
			role = .Group,
			label = "Details",
			fill = PANEL_FILL,
		}
		if dui.presence(ui, wanted.open, panel) {
			if dui.button(ui, "Inside").clicked do wanted.inside += 1
		}
	}
}

motion_change :: proc(wanted: ^Motion_Wanted, value: int) {
	switch value % 4 {
	case 0, 1:
		wanted.place = value / 4 % 11 * 30
	case 2:
		wanted.spring = value / 4 % 5 * 50
	case 3:
		wanted.open = !wanted.open
		wanted.warm = !wanted.warm
	}
}

motion_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Motion_Model)(run.model)
	if action.kind == .App do motion_change(&model.wanted, action.value)
	if !effect.has_click do return

	switch effect.clicks.label {
	case "Left":
		model.wanted.place = 0
	case "Right":
		model.wanted.place = 300
	case "Panel":
		model.wanted.open = !model.wanted.open
	case "Warm":
		model.wanted.warm = !model.wanted.warm
	case "Inside":
		model.wanted.inside += 1
	}
}

motion_check :: proc(run: ^Run, world: ^World) {
	model := (^Motion_Model)(run.model)
	state := (^Motion_State)(world.state)
	now := world.harness.time
	check(
		run,
		state.wanted == model.wanted,
		"clicks do what they say",
		"%v, not %v",
		state.wanted,
		model.wanted,
	)
	if run.failed do return

	which := 0
	if world.slow do which = 1
	track := &model.glide[which]
	target := f32(model.wanted.place)
	if track.to != target {
		if track.moving && !world.slow do count(run, "turned around halfway")
		track.from = state.from
		track.to = target
		track.start = state.turned_at
		track.moving = true
	}
	if track.moving {
		since := f32(now - track.start)
		least := track.from + (track.to - track.from) * clamp(since / GLIDE_TIME, 0, 1)
		most :=
			track.from + (track.to - track.from) * clamp((since + MOTION_LEAD) / GLIDE_TIME, 0, 1)
		low := min(least, most) - 0.5
		high := max(least, most) + 0.5
		on_curve := state.x >= low && state.x <= high
		check(
			run,
			on_curve,
			"a glide follows its curve",
			"%v after %v s, not %v to %v",
			state.x,
			since,
			low,
			high,
		)
		if since >= GLIDE_TIME {
			track.moving = false
			if !world.slow do count(run, "arrived")
		} else if !world.slow && since > 0.05 {
			count(run, "seen halfway")
		}
	}
	if !track.moving {
		check(
			run,
			state.x == target,
			"a glide ends where it was sent",
			"%v, not %v",
			state.x,
			target,
		)
	}
	if world.slow {
		was := &model.was
		if was.spring != model.wanted.spring do model.spring_at = now
		if was.warm != model.wanted.warm do model.warm_at = now
		if was.open != model.wanted.open do model.panel_at = now
		was^ = model.wanted
	}
	spring_rests := now - model.spring_at > SPRING_TIME && model.was.spring == model.wanted.spring
	if spring_rests {
		RULE :: "a spring settles"
		check(
			run,
			state.spring == f32(model.wanted.spring),
			RULE,
			"%v, not %v",
			state.spring,
			model.wanted.spring,
		)
	}
	sound := math.is_nan(state.spring) == false && abs(state.spring) < 400
	check(run, sound, "a spring stays in bounds", "%v", state.spring)

	fade_rests := now - model.warm_at > FADE_TIME && model.was.warm == model.wanted.warm
	target_color := dui.Color{0, 0, 200, 255}
	if model.wanted.warm do target_color = {200, 0, 0, 255}
	if fade_rests do check(run, state.color == target_color, "a fade ends on its color", "%v", state.color)

	// One on its way out is still painted, but gone for assistive technology.
	_, listed := node_find(world, .Group, "Details")
	shown := false
	for command in world.harness.out.commands {
		if command.kind == .Rect && command.color.rgb == PANEL_FILL.rgb && command.color.a > 0 do shown = true
	}
	check(
		run,
		listed == model.wanted.open,
		"a screen reader finds an open panel only",
		"it does: %v",
		listed,
	)
	panel_rests := now - model.panel_at > PANEL_TIME && model.was.open == model.wanted.open
	if panel_rests {
		check(run, shown == model.wanted.open, "a closed panel goes", "it shows: %v", shown)
		if !model.wanted.open && !world.slow && model.panel_at > 0 do count(run, "panel gone")
	} else if !world.slow && shown && !model.wanted.open {
		count(run, "panel fading")
	}
	if spring_rests && fade_rests && panel_rests && !track.moving {
		check(run, !world.harness.out.next_frame, "what is at rest asks for no frames")
	}
}
