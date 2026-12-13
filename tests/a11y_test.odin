package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Fold_App :: struct {
	opened:  int,
	starred: int,
}

fold_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Fold_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		card := dui.enter(
			ui,
			{
				dir = .Row,
				gap = 8,
				padding = dui.all(8),
				role = .Button,
				role_name = "project",
				clickable = true,
				focusable = true,
			},
		)
		dui.text(ui, "Alpha")
		dui.text(ui, "Edited today")
		if dui.icon_button(ui, .Plus, "Star").clicked {
			state.starred += 1
		}
		dui.leave(ui)
		if dui.interact(ui, card).clicked {
			state.opened += 1
		}

		dui.button(ui, "Plain", {role_name = "card"})
	}
}

@(test)
button_folds_text_but_keeps_interactive_children :: proc(t: ^testing.T) {
	state: Fold_App
	harness: dt.Harness
	dt.start(&harness, fold_app, &state)
	defer dt.stop(&harness)

	card := dt.find(&harness, .Button, "Alpha Edited today")
	star := dt.find(&harness, .Button, "Star")
	card_idx := -1
	for node, node_idx in harness.out.a11y {
		if node.id == card.id do card_idx = node_idx
		if node.role == .Static_Text {
			testing.expectf(
				t,
				node.label != "Alpha" && node.label != "Edited today",
				"folded text %q",
				node.label,
			)
		}
	}
	testing.expect_value(t, int(star.parent), card_idx)

	dt.click(&harness, dt.center(star))
	testing.expect_value(t, state.starred, 1)
	testing.expect_value(t, state.opened, 0)

	dt.click(&harness, {card.rect.x + 4, card.rect.y + card.rect.h / 2})
	testing.expect_value(t, state.opened, 1)
}

@(test)
custom_role_names :: proc(t: ^testing.T) {
	state: Fold_App
	harness: dt.Harness
	dt.start(&harness, fold_app, &state)
	defer dt.stop(&harness)

	card := dt.find(&harness, "project", "Alpha")
	testing.expect_value(t, card.role, dui.Role.Button)
	testing.expect_value(t, card.role_name, "project")
	testing.expect_value(t, dui.role_name(card), "project")

	plain := dt.find(&harness, "card", "Plain")
	testing.expect_value(t, plain.role, dui.Role.Button)
	testing.expect(t, dt.has(&harness, "button", "Star"), "enum name still matches")
	testing.expect(t, !dt.has(&harness, "button", "Plain"), "custom name replaces enum name")

	dump := dt.dump(&harness)
	testing.expectf(t, strings.contains(dump, "project \"Alpha Edited today\""), "dump:\n%s", dump)
	testing.expectf(t, strings.contains(dump, "\n  button \"Star\""), "dump:\n%s", dump)

	dt.click_on(&harness, "project", "Alpha")
	testing.expect_value(t, state.opened, 1)
}

@(test)
descriptions_follow_reordered_and_hidden_targets :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		button := dui.button(ui, "Save")
		if (^bool)(data)^ do dui.text(ui, "Inserted")
		hint := dui.text(ui, "Visible")
		hidden: dui.Result
		if dui.box(ui, {hidden = true}) {
			hidden = dui.text(ui, "Hidden")
		}
		dui.describe(ui, button.id, hint.id, dui.Id(0xdead), hidden.id)
	}
	insert := false
	harness: dt.Harness
	dt.start(&harness, app, &insert)
	defer dt.stop(&harness)
	for flag in ([3]bool{false, true, false}) {
		insert = flag
		dt.frame(&harness)
		testing.expect_value(t, dt.find(&harness, .Button, "Save").description, "Visible Hidden")
	}
}
