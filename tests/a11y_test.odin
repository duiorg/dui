package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Fold_App :: struct {
	opened:  int,
	starred: int,
}

fold_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Fold_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		card := doui.enter(
			ui,
			{
				dir = .Row,
				gap = 8,
				padding = doui.all(8),
				role = .Button,
				role_name = "project",
				clickable = true,
				focusable = true,
			},
		)
		doui.text(ui, "Alpha")
		doui.text(ui, "Edited today")
		if doui.icon_button(ui, .Plus, "Star").clicked {
			state.starred += 1
		}
		doui.leave(ui)
		if doui.interact(ui, card).clicked {
			state.opened += 1
		}

		doui.button(ui, "Plain", {role_name = "card"})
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
		if node.id == card.id {
			card_idx = node_idx
		}
		if node.role == .Static_Text {
			testing.expectf(t, node.label != "Alpha" && node.label != "Edited today", "folded text %q", node.label)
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
	testing.expect_value(t, card.role, doui.Role.Button)
	testing.expect_value(t, card.role_name, "project")
	testing.expect_value(t, doui.role_name(card), "project")

	plain := dt.find(&harness, "card", "Plain")
	testing.expect_value(t, plain.role, doui.Role.Button)
	testing.expect(t, dt.has(&harness, "button", "Star"), "enum name still matches")
	testing.expect(t, !dt.has(&harness, "button", "Plain"), "custom name replaces enum name")

	dump := dt.dump(&harness)
	testing.expectf(t, strings.contains(dump, "project \"Alpha Edited today\""), "dump:\n%s", dump)
	testing.expectf(t, strings.contains(dump, "\n  button \"Star\""), "dump:\n%s", dump)

	dt.click_on(&harness, "project", "Alpha")
	testing.expect_value(t, state.opened, 1)
}
