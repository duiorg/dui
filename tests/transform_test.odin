package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:math"
import "core:testing"

// Box.transform: the matrix, input through it, its commands and its transitions.

near2 :: proc(a, b: dui.Vec2, within: f32 = 0.01) -> bool {
	return abs(a.x - b.x) <= within && abs(a.y - b.y) <= within
}

@(test)
transform_matrix_maps_points :: proc(t: ^testing.T) {
	rect := dui.Rect{100, 100, 40, 20}

	// A quarter turn about the centre: the top-left corner goes to the top-right of the turned box.
	m, back := dui.transform_matrix({rotate = math.PI / 2}, rect)
	got, ok := dui.mat3_point(m, {100, 100})
	testing.expect(t, ok && near2(got, {130, 90}), "quarter turn")
	testing.expect(t, !back, "front")

	// Scale about the top-left corner.
	m, _ = dui.transform_matrix({scale = {2, 3}, origin = {-0.5, -0.5}}, rect)
	got, _ = dui.mat3_point(m, {140, 120})
	testing.expect(t, near2(got, {180, 160}), "scale about a corner")

	// Skew leans x by tan(angle) per px down from the origin.
	m, _ = dui.transform_matrix({skew = {math.PI / 4, 0}}, rect)
	got, _ = dui.mat3_point(m, {120, 120})
	testing.expect(t, near2(got, {130, 120}), "skew")

	// Coming closer in perspective grows the box about its origin.
	m, _ = dui.transform_matrix({translate_z = 100, perspective = 200}, rect)
	got, _ = dui.mat3_point(m, {140, 110})
	testing.expect(t, near2(got, {160, 110}), "translate_z in perspective")
	testing.expect(t, !dui.mat3_affine(m), "perspective makes it projective")

	// A matrix of one's own replaces the fields.
	m, _ = dui.transform_matrix({mat = {1, 0, 5, 0, 1, 7, 0, 0, 1}, rotate = 1}, rect)
	got, _ = dui.mat3_point(m, {100, 100})
	testing.expect(t, near2(got, {105, 107}), "own matrix")

	inverse, invertible := dui.mat3_inverse(m)
	back_to, _ := dui.mat3_point(inverse, got)
	testing.expect(t, invertible && near2(back_to, {100, 100}), "inverse")
}

@(test)
transform_backface :: proc(t: ^testing.T) {
	rect := dui.Rect{0, 0, 10, 10}
	_, back := dui.transform_matrix({rotate_y = math.PI, backface_hidden = true}, rect)
	testing.expect(t, back, "turned around shows its back")
	_, back = dui.transform_matrix({rotate_x = 2, perspective = 300, backface_hidden = true}, rect)
	testing.expect(t, back, "tipped over in perspective shows its back")
	_, back = dui.transform_matrix({rotate_y = 1, perspective = 300, backface_hidden = true}, rect)
	testing.expect(t, !back, "a partial turn still faces the viewer")
	// A mirror is not a back face, as in CSS.
	_, back = dui.transform_matrix({scale = {-1, 1}, backface_hidden = true}, rect)
	testing.expect(t, !back, "mirror")
	_, back = dui.transform_matrix({rotate_y = math.PI}, rect)
	testing.expect(t, !back, "backface shown unless hidden")
	testing.expect(t, !dui.transform_set({origin = {0.3, 0}}), "origin alone changes nothing")
	testing.expect(t, !dui.transform_set({scale = {1, 1}}), "scale 1 changes nothing")
	testing.expect(t, dui.transform_set({rotate_x = 0.1}), "rotate_x")
}

Tr_App :: struct {
	card:      dui.Transform,
	inner:     dui.Transform,
	clicks:    int,
	inner_hit: int,
	region:    dui.Vec2,
	clip:      bool,
	hover:     dui.Transform,
	props:     dui.Transition_Properties,
}

// A 100x100 card at (100, 100) holding a 20x20 button at its centre and a region over its lower
// half.
tr_app :: proc(ui: ^dui.UI, data: rawptr) {
	app := (^Tr_App)(data)
	if dui.box(
		ui,
		{
			position = .Absolute,
			offset = {50, 50},
			width = dui.fixed(200),
			height = dui.fixed(200),
			clip = app.clip,
		},
	) {
		card := dui.Box {
			position = .Absolute,
			offset = {50, 50},
			width = dui.fixed(100),
			height = dui.fixed(100),
			fill = {200, 200, 200, 255},
			label = "Card",
			role = .Group,
			clickable = true,
			transform = app.card,
			hover = {transform = app.hover},
			transition = {properties = app.props, duration = 0.2, ease = dui.LINEAR},
		}
		if dui.box(ui, card) {
			if ui.last_id != 0 && dui.interact(ui, ui.last_id).clicked do app.clicks += 1

			inner := dui.Box {
				position  = .Absolute,
				offset    = {40, 10},
				width     = dui.fixed(20),
				height    = dui.fixed(20),
				fill      = {0, 0, 255, 255},
				label     = "Inner",
				role      = .Button,
				clickable = true,
				transform = app.inner,
			}
			if dui.box(ui, inner) {
			}
			if dui.interact(ui, ui.last_id).clicked do app.inner_hit += 1

			r := dui.region(
				ui,
				{
					position = .Absolute,
					offset = {0, 50},
					width = dui.fixed(100),
					height = dui.fixed(50),
				},
			)
			if r.hovered do app.region = r.pointer
		}
	}
}

tr_hovered :: proc(harness: ^dt.Harness, label: string) -> bool {
	for node in harness.ui.nodes {
		if .Has_Label in node.bits && harness.ui.node_extras[node.extra_idx].label == label {
			return dui.is_hovered(&harness.ui, node.id)
		}
	}
	return false
}

tr_start :: proc(harness: ^dt.Harness, app: ^Tr_App) {
	dt.start(harness, tr_app, app, {400, 400})
}

@(test)
transform_hits_follow_rotation :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {rotate = math.PI / 4},
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	// The card spans 100..200; turned 45 degrees, its tips reach 150 +- 70.7.
	dt.move(&harness, {150, 85})
	testing.expect(t, tr_hovered(&harness, "Card"), "the top tip, above the layout rect")
	dt.move(&harness, {104, 104})
	testing.expect(t, !tr_hovered(&harness, "Card"), "a layout corner the turn moved off")
}

@(test)
transform_hits_through_perspective :: proc(t: ^testing.T) {
	card := dui.Transform {
		rotate_y    = 1.0,
		perspective = 200,
	}
	app := Tr_App {
		card = card,
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	m, _ := dui.transform_matrix(card, {100, 100, 100, 100})
	left_top, _ := dui.mat3_point(m, {100, 100})
	right_top, _ := dui.mat3_point(m, {200, 100})

	// The near (left) edge grows past the layout rect; the far (right) one shrinks inside it.
	dt.move(&harness, {left_top.x + 2, 98})
	testing.expect(t, tr_hovered(&harness, "Card"), "above the layout rect on the near side")
	dt.move(&harness, {right_top.x - 2, 102})
	testing.expect(t, !tr_hovered(&harness, "Card"), "inside the layout rect off the far side")

	// The button at the card's centre is hit where it is drawn.
	inner_centre, _ := dui.mat3_point(m, {150, 120})
	dt.click(&harness, inner_centre)
	testing.expect_value(t, app.inner_hit, 1)
}

@(test)
transform_nested_and_clipped :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {scale = {2, 2}},
		inner = {rotate = math.PI / 4},
		clip = true,
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	// The card grows to 50..250; the inner box at its (40, 10) is at 130..170 x 70..110 and turned.
	dt.move(&harness, {150, 64})
	testing.expect(t, tr_hovered(&harness, "Inner"), "the inner box's top tip")
	dt.move(&harness, {133, 73})
	testing.expect(t, !tr_hovered(&harness, "Inner"), "its corner the turn moved off")

	// The clipping parent spans 50..250: past it the grown card can't be hit.
	dt.move(&harness, {60, 60})
	testing.expect(t, tr_hovered(&harness, "Card"), "grown card inside the clip")
	dt.move(&harness, {255, 150})
	testing.expect(t, !tr_hovered(&harness, "Card"), "grown card past the clip")
}

@(test)
transform_region_pointer_is_local :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {scale = {2, 2}, origin = {-0.5, -0.5}},
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	// The region is at the card's (0, 50); scaled about the card's corner it sits at (100, 200).
	dt.move(&harness, {100 + 30, 200 + 20})
	dt.frame(&harness)
	testing.expect(t, near2(app.region, {15, 10}), "region pointer in its own px")
}

@(test)
transform_backface_hidden_not_drawn_or_hit :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {rotate_y = math.PI, perspective = 500, backface_hidden = true},
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	for command in harness.out.commands {
		testing.expect(t, command.kind != .Transform_Begin, "a hidden back draws nothing")
	}
	dt.move(&harness, {150, 150})
	testing.expect(t, !tr_hovered(&harness, "Card"), "nor takes the pointer")
}

// The side of a card that faces away can't be reached by keyboard or screen reader either.
@(test)
transform_backface_hidden_takes_no_focus :: proc(t: ^testing.T) {
	Flip_App :: struct {
		flipped: bool,
		deletes: int,
	}
	flip_app :: proc(ui: ^dui.UI, data: rawptr) {
		app := (^Flip_App)(data)
		front: f32 = 0
		if app.flipped do front = math.PI

		if dui.box(ui, {width = dui.fixed(200), height = dui.fixed(100)}) {
			face := dui.Box {
				position = .Absolute,
				transform = {rotate_y = front, perspective = 500, backface_hidden = true},
			}
			if dui.box(ui, face) {
				if dui.button(ui, "Flip").clicked do app.flipped = true
			}
			face.transform.rotate_y = front - math.PI
			if dui.box(ui, face) {
				if dui.button(ui, "Delete").clicked do app.deletes += 1
			}
		}
		dui.button(ui, "After")
	}

	app: Flip_App
	harness: dt.Harness
	dt.start(&harness, flip_app, &app, {400, 400}, .Windows)
	defer dt.stop(&harness)

	testing.expect(t, !dt.has(&harness, .Button, "Delete"), "the back isn't read out")
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Flip")
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "After")

	dt.click_on(&harness, .Button, "Flip")
	dt.frame(&harness)
	testing.expect(t, !dt.has(&harness, .Button, "Flip"), "nor the front once it is turned")
	dt.click_on(&harness, .Button, "Delete")
	testing.expect_value(t, app.deletes, 1)
	dt.key(&harness, .Tab, {.Shift})
	dt.key(&harness, .Tab)
	dt.key(&harness, .Enter)
	testing.expect(t, dt.focused(&harness).label != "Flip", "focus never goes to the hidden side")
}

@(test)
transform_commands_and_a11y :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {rotate = math.PI / 2, scale = {2, 1}},
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)

	begins, ends := 0, 0
	for command in harness.out.commands {
		if command.kind == .Transform_Begin {
			begins += 1
			m, _ := dui.transform_matrix(app.card, {100, 100, 100, 100})
			testing.expect(t, command.mat == m, "the box's matrix")
			testing.expect(t, command.rect.w >= 100, "what it covers")
		}
		if command.kind == .Transform_End do ends += 1
	}
	testing.expect_value(t, begins, 1)
	testing.expect_value(t, ends, 1)

	// Turned a quarter and stretched in x: on screen it is 100 wide and 200 tall.
	card := dt.find(&harness, .Group, "Card")
	testing.expect(t, near2({card.rect.w, card.rect.h}, {100, 200}, 0.5), "a11y rect on screen")
}

@(test)
transform_transitions :: proc(t: ^testing.T) {
	app := Tr_App {
		card = {rotate_y = 0.5, perspective = 400},
		hover = {scale = {1.2, 1.2}},
	}
	harness: dt.Harness
	tr_start(&harness, &app)
	defer dt.stop(&harness)
	harness.ui.styles.motion = 1

	card_transform :: proc(harness: ^dt.Harness) -> dui.Transform {
		for &node in harness.ui.nodes {
			if .Has_Label in node.bits && harness.ui.node_extras[node.extra_idx].label == "Card" {
				if .Has_Transform in node.bits {
					return harness.ui.node_extras[node.extra_idx].transform
				}
				return {}
			}
		}
		return {}
	}

	// Not opted in: hovering snaps to the hover look, which replaces the whole transform.
	dt.move(&harness, {150, 150})
	dt.frame(&harness)
	shown := card_transform(&harness)
	testing.expect(t, near2(shown.scale, {1.2, 1.2}), "hover scale")
	testing.expect_value(t, shown.rotate_y, 0)
	testing.expect_value(t, shown.perspective, 0)

	dt.move(&harness, {390, 390})
	dt.frame(&harness)
	app.props = {.Transform}
	dt.frame(&harness)
	dt.move(&harness, {150, 150})
	dt.frame(&harness)
	dt.advance(&harness, 0.1)
	shown = card_transform(&harness)
	testing.expect(t, shown.scale.x > 1.01 && shown.scale.x < 1.19, "scale eases")
	testing.expect(t, shown.rotate_y > 0.01 && shown.rotate_y < 0.49, "rotate_y eases")
	testing.expect(t, shown.perspective > 400, "perspective eases out toward none")

	dt.advance(&harness, 0.5)
	shown = card_transform(&harness)
	testing.expect(t, near2(shown.scale, {1.2, 1.2}) && shown.rotate_y == 0, "settles")
}
