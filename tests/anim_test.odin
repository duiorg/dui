package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

A_App :: struct {
	on:         bool,
	open:       bool,
	wide:       bool,
	swapped:    bool,
	clicks:     int,
	properties: dui.Transition_Properties,
	tweened:    f32,
	target:     f32,
	ease:       dui.Ease,
}

GREY :: dui.Color{200, 200, 200, 255}
BLUE :: dui.Color{0, 0, 255, 255}

a_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^A_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		fill := GREY
		if state.on do fill = BLUE

		if dui.box(
			ui,
			{
				width = dui.fixed(100),
				height = dui.fixed(40),
				fill = fill,
				label = "Card",
				role = .Group,
				hover = {translate = {0, -10}},
				transition = {duration = 0.2, ease = dui.LINEAR, properties = state.properties},
			},
		) {
		}

		width: f32 = 100
		if state.wide do width = 300

		if dui.box(
			ui,
			{
				width = dui.fixed(width),
				height = dui.fixed(20),
				label = "Panel",
				role = .Group,
				transition = {properties = {.Size}, size = {duration = 0.2, ease = dui.LINEAR}},
			},
		) {
		}

		if dui.row(ui, {gap = 10}) {
			names := [2]string{"First", "Second"}
			if state.swapped do names = {"Second", "First"}

			for name in names {
				if dui.box(
					ui,
					{
						key = u64(len(name)),
						width = dui.fixed(50),
						height = dui.fixed(20),
						label = name,
						role = .Group,
						transition = {
							properties = {.Position},
							position = {duration = 0.2, ease = dui.LINEAR},
						},
					},
				) {
				}
			}
		}

		if dui.presence(ui, state.open, {timing = {duration = 0.2}}) {
			if dui.button(ui, "Inside").clicked {
				state.clicks += 1
			}
		}

		state.tweened = dui.tween(ui, state.target, {duration = 0.2, ease = state.ease})
	}
}

a_node :: proc(harness: ^dt.Harness, label: string) -> ^dui.Node {
	ui := &harness.ui
	for &node in ui.nodes {
		node_label: string
		if node.a11y_idx >= 0 {
			node_label = ui.node_a11ys[node.a11y_idx].label
		} else if node.kind == .Text && node.text_idx >= 0 {
			node_label = ui.node_texts[node.text_idx].text
		} else if .Has_Label in node.bits {
			node_label = ui.node_extras[node.extra_idx].label
		}
		if node_label == label do return &node
	}

	return nil
}

a_start :: proc(harness: ^dt.Harness, state: ^A_App) {
	dt.start(harness, a_app, state)
	harness.ui.styles.motion = 1
	dt.frame(harness)
}

@(test)
cubic_bezier_curves :: proc(t: ^testing.T) {
	testing.expect_value(t, dui.cubic_bezier(dui.EASE_OUT, 0), 0)
	testing.expect_value(t, dui.cubic_bezier(dui.EASE_OUT, 1), 1)
	testing.expect(t, abs(dui.cubic_bezier(dui.LINEAR, 0.3) - 0.3) < 0.001, "linear")
	testing.expect(t, dui.cubic_bezier(dui.EASE_OUT, 0.5) > 0.6, "ease out is ahead halfway")
	testing.expect(t, dui.cubic_bezier(dui.EASE_IN, 0.5) < 0.4, "ease in is behind halfway")
	testing.expect(
		t,
		dui.cubic_bezier({0.34, 1.56, 0.64, 1}, 0.6) > 1,
		"y outside 0..1 overshoots",
	)
}

@(test)
box_fill_transitions :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	state.on = true
	dt.frame(&harness)
	testing.expect(t, harness.out.wake_at > 0, "starts animating")

	dt.advance(&harness, 0.1)
	middle := a_node(&harness, "Card").fill
	testing.expect(t, middle.b > 60 && middle.b < 240, "halfway between grey and blue")
	testing.expect(t, middle.r > 60 && middle.r < 160, "red channel halfway")

	state.on = false
	dt.frame(&harness)
	reversed := a_node(&harness, "Card").fill
	testing.expect(
		t,
		abs(int(reversed.b) - int(middle.b)) < 30,
		"reversing starts from the current color",
	)

	dt.advance(&harness, 0.5)
	testing.expect_value(t, a_node(&harness, "Card").fill, GREY)
	testing.expect_value(t, harness.out.wake_at, 0)
}

@(test)
motion_off_snaps :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	harness.ui.styles.motion = 0
	state.on = true
	dt.frame(&harness)
	testing.expect_value(t, a_node(&harness, "Card").fill, BLUE)

	harness.ui.styles.motion = 1
	harness.ui.prefers_reduced_motion = true
	state.on = false
	dt.frame(&harness)
	testing.expect_value(t, a_node(&harness, "Card").fill, GREY)
}

@(test)
translate_is_opt_in :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	rest_y := a_node(&harness, "Card").y
	card := dt.find(&harness, .Group, "Card")
	dt.move(&harness, dt.center(card))
	dt.frame(&harness)
	testing.expect_value(t, a_node(&harness, "Card").y, rest_y - 10)

	dt.move(&harness, {700, 500})
	dt.frame(&harness)
	state.properties = {.Colors, .Translate}
	dt.frame(&harness)
	dt.move(&harness, dt.center(card))
	dt.frame(&harness)
	dt.advance(&harness, 0.1)
	lifted := a_node(&harness, "Card").y
	testing.expect(t, lifted < rest_y - 1 && lifted > rest_y - 9, "translate eases when opted in")
}

@(test)
size_and_position_animate :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	first_x := a_node(&harness, "First").x
	second_x := a_node(&harness, "Second").x

	state.wide = true
	state.swapped = true
	dt.frame(&harness)
	dt.advance(&harness, 0.1)

	width := a_node(&harness, "Panel").w
	testing.expect(t, width > 120 && width < 280, "width is halfway")

	moving := a_node(&harness, "First").x
	testing.expect(t, moving > first_x + 5 && moving < second_x - 5, "position is halfway")

	dt.advance(&harness, 0.5)
	testing.expect_value(t, a_node(&harness, "Panel").w, 300)
	testing.expect_value(t, a_node(&harness, "First").x, second_x)
	testing.expect_value(t, harness.out.wake_at, 0)
}

@(test)
presence_keeps_content_while_closing :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	testing.expect(t, !dt.has(&harness, .Button, "Inside"), "closed at start")

	state.open = true
	dt.frame(&harness)
	dt.advance(&harness, 0.5)
	inside := dt.center(dt.find(&harness, .Button, "Inside"))
	dt.click(&harness, inside)
	testing.expect_value(t, state.clicks, 1)

	state.open = false
	dt.frame(&harness)
	dt.advance(&harness, 0.05)
	testing.expect(t, a_node(&harness, "Inside") != nil, "still drawn while fading out")
	dt.click(&harness, inside)
	testing.expect_value(t, state.clicks, 1)

	grouped := 0
	for command in harness.out.commands {
		if command.kind == .Group_Begin {
			grouped += 1
			testing.expect(t, command.opacity > 0 && command.opacity < 1, "fading group opacity")
		}
		if command.kind == .Group_End do grouped -= 1
	}
	testing.expect_value(t, grouped, 0)

	dt.advance(&harness, 0.5)
	testing.expect(t, a_node(&harness, "Inside") == nil, "gone after the fade")
}

a_quarter :: proc(progress: f32) -> f32 {
	return 0.25
}

@(test)
tween_uses_custom_ease_and_springs :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	state.ease = a_quarter
	state.target = 100
	dt.frame(&harness)
	dt.advance(&harness, 0.1)
	testing.expect_value(t, state.tweened, 25)
	dt.advance(&harness, 0.2)
	testing.expect_value(t, state.tweened, 100)

	state.ease = dui.Spring {
		stiffness = 300,
		damping   = 8,
	}
	state.target = 0
	dt.frame(&harness)
	lowest: f32 = 100
	for _ in 0 ..< 60 {
		dt.advance(&harness, 1.0 / 60)
		lowest = min(lowest, state.tweened)
	}
	testing.expect(t, lowest < -1, "a loose spring overshoots")

	dt.advance(&harness, 5)
	testing.expect_value(t, state.tweened, 0)
	testing.expect_value(t, harness.out.wake_at, 0)
}

@(test)
moving_target_keeps_moving :: proc(t: ^testing.T) {
	state: A_App
	harness: dt.Harness
	a_start(&harness, &state)
	defer dt.stop(&harness)

	state.ease = dui.EASE_OUT
	for step in 1 ..= 30 {
		state.target = f32(step) * 10
		dt.advance(&harness, 1.0 / 60)
	}
	testing.expect(t, state.tweened > 150, "follows a target that changes every frame")
}
