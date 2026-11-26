package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

KIT_SVG :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><path d="M2 2h12v12H2z" fill="currentColor"/></svg>`
KIT_TICK :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 12"><path d="M1 6l3 3 7-7" stroke="currentColor"/></svg>`

Kit_Action :: enum {
	None,
	Open,
	Open_At,
	Open_Rect,
	Close,
	Toggle,
}

Kit_Menu :: struct {
	action:   Kit_Action,
	at:       doui.Vec2,
	menu:     doui.Id,
	anchor:   doui.Id,
	open:     bool,
	last:     string,
	grid:     bool,
	style:    doui.Menu_Style,
	rename:   doui.Id,
	shape:    doui.Id,
	trailing: doui.Id,
}

kit_menu_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Kit_Menu)(data)
	state.menu = doui.id(ui, "kit menu")
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.button(ui, "Anchor")
		state.anchor = ui.last_id
	}

	switch state.action {
	case .None:
	case .Open:
		doui.open_menu(ui, state.menu, state.anchor)
	case .Open_At:
		doui.open_menu_at(ui, state.menu, state.at)
	case .Open_Rect:
		doui.open_menu_rect(ui, state.menu, {400, 300, 50, 20})
	case .Close:
		doui.close_menu(ui, state.menu)
	case .Toggle:
		doui.toggle_menu(ui, state.menu, state.anchor)
	}
	state.action = .None

	if doui.menu(ui, {}, {id = state.menu, style = &state.style}) {
		if doui.menu_item(ui, "Shape", {icon_svg = KIT_SVG}) {
			state.last = "shape"
		}
		state.shape = ui.last_id
		if doui.menu_item_begin(ui, "Rename", {shortcut = "R"}) {
			state.last = "rename"
		}
		state.rename = doui.current_id(ui)
		doui.menu_item_text(ui)
		doui.svg(ui, KIT_SVG, {width = doui.fixed(12), height = doui.fixed(12)})
		doui.menu_item_end(ui)
		if doui.menu_check(ui, "Grid", &state.grid) {
			state.last = "grid"
		}
		state.trailing = ui.last_id
		doui.menu_separator(ui)
		if doui.menu_item(ui, "Photo", {icon_image = "photo.png"}) {
			state.last = "photo"
		}
	}
	state.open = doui.menu_open(ui, state.menu)
}

kit_node :: proc(harness: ^dt.Harness, id: doui.Id) -> (doui.Node, bool) {
	for node in harness.ui.nodes {
		if node.id == id {
			return node, true
		}
	}
	return {}, false
}

kit_svg_commands :: proc(harness: ^dt.Harness, markup: string) -> int {
	count := 0
	for command in harness.out.commands {
		if command.kind == .Svg && command.text == markup {
			count += 1
		}
	}
	return count
}

kit_menu_start :: proc(harness: ^dt.Harness, state: ^Kit_Menu) {
	harness.images["photo.png"] = {16, 16}
	dt.start(harness, kit_menu_app, state)
	state.style = harness.ui.styles.menu
}

@(test)
menu_item_icon_sources :: proc(t: ^testing.T) {
	state: Kit_Menu
	harness: dt.Harness
	kit_menu_start(&harness, &state)
	defer dt.stop(&harness)

	state.action = .Open
	dt.frame(&harness)
	testing.expect(t, state.open, "menu open")
	testing.expect_value(t, kit_svg_commands(&harness, KIT_SVG), 2)

	image_drawn := false
	for command in harness.out.commands {
		if command.kind == .Image && command.image == "photo.png" {
			image_drawn = true
		}
	}
	testing.expect(t, image_drawn, "image icon drawn")

	icon, _ := kit_node(&harness, doui.sub_id(state.shape, 1))
	shape_label, _ := kit_node(&harness, doui.sub_id(state.shape, 2))
	testing.expect_value(t, icon.box.svg, KIT_SVG)
	testing.expect(t, icon.x < shape_label.x, "item svg icon leads")

	label, has_label := kit_node(&harness, doui.sub_id(state.rename, 2))
	testing.expect(t, has_label, "rename label placed")

	content: doui.Node
	for node in harness.ui.nodes {
		if node.box.svg == KIT_SVG && node.w == 12 {
			content = node
		}
	}
	testing.expect(t, content.x > label.x, "begin content after menu_item_text")
	testing.expect_value(t, dt.find(&harness, .Menu_Item, "Rename").shortcut, "R")

	dt.click_on(&harness, .Menu_Item, "Rename")
	testing.expect_value(t, state.last, "rename")
	testing.expect(t, !state.open, "click closes")
}

@(test)
menu_trailing_check_and_hairline :: proc(t: ^testing.T) {
	state: Kit_Menu
	harness: dt.Harness
	kit_menu_start(&harness, &state)
	defer dt.stop(&harness)

	state.grid = true
	state.action = .Open
	dt.frame(&harness)
	leading, has_leading := kit_node(&harness, doui.sub_id(state.trailing, 1))
	label, _ := kit_node(&harness, doui.sub_id(state.trailing, 2))
	testing.expect(t, has_leading && leading.x < label.x, "check leads by default")
	separator := dt.find(&harness, .Separator, "")
	testing.expect_value(t, separator.rect.h, 1)

	state.style.check_trailing = true
	state.style.separator_px = 1
	harness.ui.density = 2
	dt.frame(&harness)
	_, has_leading = kit_node(&harness, doui.sub_id(state.trailing, 1))
	trailing, has_trailing := kit_node(&harness, doui.sub_id(state.trailing, 5))
	label, _ = kit_node(&harness, doui.sub_id(state.trailing, 2))
	testing.expect(t, !has_leading, "no leading slot")
	testing.expect(t, has_trailing && trailing.x > label.x, "check trails")
	testing.expect(t, .Checked in dt.find(&harness, .Menu_Item, "Grid").states, "checked state")
	testing.expect_value(t, dt.find(&harness, .Separator, "").rect.h, 0.5)

	dt.click_on(&harness, .Menu_Item, "Grid")
	testing.expect(t, !state.grid, "toggled")
	state.action = .Open
	dt.frame(&harness)
	_, has_trailing = kit_node(&harness, doui.sub_id(state.trailing, 5))
	testing.expect(t, !has_trailing, "unchecked has no trailing check")
}

@(test)
menu_open_programmatic :: proc(t: ^testing.T) {
	state: Kit_Menu
	harness: dt.Harness
	kit_menu_start(&harness, &state)
	defer dt.stop(&harness)

	testing.expect(t, !state.open, "starts closed")
	state.action = .Open_At
	state.at = {300, 200}
	dt.frame(&harness)
	testing.expect(t, state.open, "open at point")
	menu := dt.find(&harness, .Menu, "")
	testing.expect_value(t, menu.rect.x, 300)
	testing.expect_value(t, menu.rect.y, 200 + harness.ui.styles.menu.context_offset)

	dt.key(&harness, .Escape)
	testing.expect(t, !state.open, "escape closes")

	state.action = .Open
	dt.frame(&harness)
	anchor := dt.find(&harness, .Button, "Anchor")
	menu = dt.find(&harness, .Menu, "")
	testing.expect_value(t, menu.rect.x, anchor.rect.x)
	testing.expect_value(t, menu.rect.y, anchor.rect.y + anchor.rect.h + harness.ui.styles.menu.offset)
	testing.expect(t, .Expanded in dt.find(&harness, .Button, "Anchor").states, "anchor expanded")
	testing.expect(t, doui.menu_open(&harness.ui, state.anchor), "open by anchor")
	testing.expect(t, doui.menu_open(&harness.ui), "any menu open")

	state.action = .Toggle
	dt.frame(&harness)
	testing.expect(t, !state.open, "toggle closes")
	state.action = .Toggle
	dt.frame(&harness)
	testing.expect(t, state.open, "toggle opens")
	state.action = .Close
	dt.frame(&harness)
	testing.expect(t, !state.open, "close")
	testing.expect(t, !doui.menu_open(&harness.ui), "nothing open")

	state.action = .Open_Rect
	dt.frame(&harness)
	menu = dt.find(&harness, .Menu, "")
	testing.expect_value(t, menu.rect.x, 400)
	testing.expect_value(t, menu.rect.y, 320 + harness.ui.styles.menu.offset)

	dt.click(&harness, {700, 50})
	testing.expect(t, !state.open, "outside click dismisses")
}

Kit_Controls :: struct {
	button:     doui.Button_Style,
	check:      doui.Check_Style,
	clicks:     int,
	row:        int,
	on:         bool,
	locked:     bool,
	selected:   bool,
	quiet:      doui.Id,
	disabled:   doui.Id,
	picked:     doui.Id,
	indicator:  doui.Id,
	locked_box: doui.Id,
}

kit_controls_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Kit_Controls)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.button(ui, "First")
		if doui.icon_button(ui, .None, "Quiet", {icon_svg = KIT_SVG, focusable = false}).clicked {
			state.clicks += 1
		}
		state.quiet = ui.last_id
		doui.button(ui, "Second")
		doui.icon_button(ui, .Plus, "Off", {disabled = true, style = &state.button})
		state.disabled = ui.last_id
		doui.icon_button(ui, .Plus, "Picked", {selected = state.selected, style = &state.button})
		state.picked = ui.last_id

		row := doui.Box {
			dir       = .Row,
			gap       = 8,
			clickable = true,
			focusable = true,
			role      = .Button,
			label     = "Row",
		}
		row_id := doui.make_id(ui, #location())
		if doui.interact(ui, row_id).clicked {
			state.row += 1
		}
		doui.enter_node(ui, row_id, row)
		doui.checkbox(ui, "", &state.on, {indicator = true, style = &state.check})
		state.indicator = ui.last_id
		doui.text(ui, "Row text")
		doui.leave(ui)

		doui.checkbox(ui, "Locked", &state.locked, {disabled = true, style = &state.check})
		state.locked_box = ui.last_id
	}
}

kit_controls_start :: proc(harness: ^dt.Harness, state: ^Kit_Controls) {
	dt.start(harness, kit_controls_app, state)
	state.button = harness.ui.styles.button
	state.check = harness.ui.styles.checkbox
	dt.frame(harness)
}

@(test)
icon_button_sources_focus_and_looks :: proc(t: ^testing.T) {
	state: Kit_Controls
	harness: dt.Harness
	kit_controls_start(&harness, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, kit_svg_commands(&harness, KIT_SVG), 1)
	dt.click_on(&harness, .Button, "First")
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Second")
	dt.click_on(&harness, .Button, "Quiet")
	testing.expect_value(t, state.clicks, 1)

	faint := doui.rgb(0xaabbcc)
	disabled, _ := kit_node(&harness, state.disabled)
	testing.expect(t, disabled.style.color != faint, "default look")
	state.button.disabled = {
		text    = faint,
		opacity = 1,
	}
	dt.frame(&harness)
	disabled, _ = kit_node(&harness, state.disabled)
	testing.expect_value(t, disabled.style.color, faint)
	testing.expect_value(t, disabled.box.opacity, 1)

	pressed := doui.rgb(0x112233)
	ink := doui.rgb(0x445566)
	state.button.variants[.Ghost].selected = pressed
	state.button.variants[.Ghost].selected_text = ink
	state.selected = true
	dt.frame(&harness)
	picked := dt.find(&harness, .Button, "Picked")
	dt.move(&harness, dt.center(picked))
	node, _ := kit_node(&harness, state.picked)
	testing.expect_value(t, node.look.fill, pressed)
	testing.expect_value(t, node.style.color, ink)
}

@(test)
checkbox_indicator_and_looks :: proc(t: ^testing.T) {
	state: Kit_Controls
	harness: dt.Harness
	kit_controls_start(&harness, &state)
	defer dt.stop(&harness)

	check := dt.find(&harness, .Checkbox, "")
	testing.expect(t, .Read_Only in check.states, "indicator is read only")
	dt.click(&harness, dt.center(check))
	testing.expect_value(t, state.row, 1)
	testing.expect(t, !state.on, "indicator does not toggle")
	testing.expect(t, dt.focused(&harness).label != "", "focus goes to the row")
	testing.expect_value(t, dt.focused(&harness).role, doui.Role.Button)

	state.on = true
	state.check.tick_svg = KIT_TICK
	state.check.tick_inset = 2
	dt.frame(&harness)
	testing.expect_value(t, kit_svg_commands(&harness, KIT_TICK), 1)

	locked_fill := doui.rgb(0xdddddd)
	locked_mark := doui.rgb(0x777777)
	state.locked = true
	state.check.disabled_on = {
		fill = locked_fill,
		mark = locked_mark,
	}
	dt.frame(&harness)
	box, _ := kit_node(&harness, doui.sub_id(state.locked_box, 1))
	testing.expect_value(t, box.box.fill, locked_fill)
	faded := false
	for command in harness.out.commands {
		if command.kind == .Svg && command.text == KIT_TICK && command.color == locked_mark {
			faded = command.opacity < 1
			testing.expect_value(t, command.opacity, 1)
		}
	}
	testing.expect(t, !faded, "locked tick not faded")
}

Kit_Field :: struct {
	text:  strings.Builder,
	style: doui.Field_Style,
	id:    doui.Id,
}

kit_field_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Kit_Field)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		state.id = doui.id(ui, "kit field")
		doui.field(ui, &state.text, {id = state.id, label = "Name", style = &state.style})
		doui.button(ui, "Other")
	}
}

@(test)
field_hover_look :: proc(t: ^testing.T) {
	state: Kit_Field
	harness: dt.Harness
	dt.start(&harness, kit_field_app, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.text)
	}
	state.style = harness.ui.styles.field
	hover_fill := doui.rgb(0xf0f0f0)
	hover_border := doui.rgb(0xc0c0c0)
	focus_fill := doui.rgb(0xffffee)
	state.style.hover_fill = hover_fill
	state.style.hover_border = hover_border
	state.style.focus_fill = focus_fill
	dt.frame(&harness)

	dt.move(&harness, dt.center(dt.find(&harness, .Button, "Other")))
	node, _ := kit_node(&harness, state.id)
	testing.expect_value(t, node.box.fill, harness.ui.styles.field.fill)
	testing.expect_value(t, node.box.border, harness.ui.styles.field.border)

	field := dt.find(&harness, .Text_Field, "Name")
	dt.move(&harness, dt.center(field))
	dt.frame(&harness)
	node, _ = kit_node(&harness, state.id)
	testing.expect_value(t, node.box.fill, hover_fill)
	testing.expect_value(t, node.box.border, hover_border)

	dt.click(&harness, dt.center(field))
	dt.frame(&harness)
	node, _ = kit_node(&harness, state.id)
	testing.expect_value(t, node.box.fill, focus_fill)
	testing.expect_value(t, node.box.border, harness.ui.styles.field.focus_border)
}

Kit_Grid :: struct {
	items:  [dynamic]string,
	result: doui.Reorder,
	moves:  int,
}

kit_grid_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Kit_Grid)(data)
	if doui.column(ui, {padding = doui.all(20)}) {
		grid := doui.Box {
			dir     = .Row,
			wrap    = true,
			width   = doui.fixed(320),
			gap     = 10,
			row_gap = 20,
			role    = .Group,
			label   = "Favourites",
		}
		if doui.reorder(ui, &state.result, grid) {
			for item, item_idx in state.items {
				doui.scope(ui, item)
				card := doui.Box {
					width  = doui.fixed(100),
					height = doui.fixed(60),
					fill   = LIGHT_MUTED,
					role   = .Group,
					label  = item,
				}
				if doui.reorder_item(ui, item_idx, card) {
					doui.text(ui, item)
				}
			}
		}
		if state.result.moved {
			moved := state.items[state.result.from]
			ordered_remove(&state.items, state.result.from)
			inject_at(&state.items, state.result.to, moved)
			state.moves += 1
		}
	}
}

@(test)
reorder_wrapping_grid :: proc(t: ^testing.T) {
	state: Kit_Grid
	append(&state.items, "a", "b", "c", "d", "e", "f")
	harness: dt.Harness
	dt.start(&harness, kit_grid_app, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	a := dt.find(&harness, .Group, "a")
	b := dt.find(&harness, .Group, "b")
	d := dt.find(&harness, .Group, "d")
	e := dt.find(&harness, .Group, "e")
	testing.expect_value(t, d.rect.y, a.rect.y + 80)
	testing.expect_value(t, d.rect.x, a.rect.x)

	harness.time += 1
	dt.move(&harness, dt.center(a))
	dt.press(&harness, dt.center(a))
	dt.move(&harness, dt.center(a) + {10, 10})
	dt.move(&harness, dt.center(e))
	dt.frame(&harness)
	testing.expect_value(t, state.result.dragging, 0)
	testing.expect_value(t, state.result.insert, 4)
	testing.expect_value(t, dt.find(&harness, .Group, "b").rect, a.rect)
	testing.expect_value(t, dt.find(&harness, .Group, "d").rect.x, dt.find(&harness, .Group, "c").rect.x + 110)
	testing.expect_value(t, dt.find(&harness, .Group, "e").rect, d.rect)

	preview := doui.drag_preview_rect(&harness.ui)
	testing.expect(t, preview.y > a.rect.y + 40, "preview follows both axes")

	dt.move(&harness, dt.center(b) + {0, 5})
	dt.frame(&harness)
	testing.expect_value(t, state.result.insert, 1)

	dt.move(&harness, dt.center(e))
	dt.frame(&harness)
	dt.release(&harness, dt.center(e))
	testing.expect_value(t, state.moves, 1)
	testing.expect_value(t, state.items[0], "b")
	testing.expect_value(t, state.items[3], "e")
	testing.expect_value(t, state.items[4], "a")
}

Kit_Small :: struct {
	smooth: Maybe(f32),
	scroll: doui.Id,
	open:   bool,
	gap:    doui.Id,
}

kit_small_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Kit_Small)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 4}) {
		doui.text(ui, "Caption", {role_name = "caption"})
		if doui.row(ui, {}) {
			doui.text(ui, "x")
			doui.gap(ui, 12, 0)
			state.gap = ui.last_id
			doui.text(ui, "y")
		}
		if doui.scroll(
			ui,
			{height = doui.fixed(100), width = doui.fixed(200), role = .Group, label = "List"},
			smooth = state.smooth,
		) {
			state.scroll = doui.current_id(ui)
			for line in 0 ..< 40 {
				doui.scope(ui, line)
				doui.text(ui, "line")
			}
		}
	}
	if doui.dialog(ui, &state.open, {title = "Clipped", clip = true}) {
		doui.text(ui, "Body")
	}
}

@(test)
small_options :: proc(t: ^testing.T) {
	state: Kit_Small
	harness: dt.Harness
	dt.start(&harness, kit_small_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, dt.find(&harness, "caption", "Caption").label, "Caption")

	gap, _ := kit_node(&harness, state.gap)
	testing.expect_value(t, gap.w, 12)
	testing.expect_value(t, gap.h, 0)

	harness.ui.styles.motion = 1
	list := dt.find(&harness, .Group, "List")
	dt.wheel(&harness, dt.center(list), {0, -30})
	smoothed := doui.scroll_state(&harness.ui, state.scroll).offset.y
	testing.expect(t, smoothed < 30, "theme smooths")

	state.smooth = 0
	scroll := doui.scroll_state(&harness.ui, state.scroll)
	target := scroll.offset.y + scroll.pending.y + 30
	dt.wheel(&harness, dt.center(list), {0, -30})
	testing.expect_value(t, scroll.offset.y, target)
	testing.expect_value(t, scroll.pending, doui.Vec2{})

	harness.ui.styles.motion = 0
	state.open = true
	dt.frame(&harness)
	for node in harness.ui.nodes {
		if node.a11y.role == .Dialog {
			testing.expect(t, node.box.clip, "dialog panel clips")
		}
	}
}

@(test)
menu_icon_colors :: proc(t: ^testing.T) {
	state: Kit_Menu
	harness: dt.Harness
	kit_menu_start(&harness, &state)
	defer dt.stop(&harness)

	state.action = .Open
	dt.frame(&harness)
	icon, _ := kit_node(&harness, doui.sub_id(state.shape, 1))
	testing.expect_value(t, icon.box.text.color, doui.Color{})

	state.style.icon = doui.rgb(0xff0000)
	state.style.icon_hover = doui.rgb(0x0000ff)
	dt.frame(&harness)
	icon, _ = kit_node(&harness, doui.sub_id(state.shape, 1))
	testing.expect_value(t, icon.box.text.color, doui.rgb(0xff0000))

	dt.hover_on(&harness, .Menu_Item, "Shape")
	dt.frame(&harness)
	icon, _ = kit_node(&harness, doui.sub_id(state.shape, 1))
	testing.expect_value(t, icon.box.text.color, doui.rgb(0x0000ff))
}

@(test)
menu_tick_svg :: proc(t: ^testing.T) {
	state: Kit_Menu
	harness: dt.Harness
	kit_menu_start(&harness, &state)
	defer dt.stop(&harness)

	state.grid = true
	state.style.tick_svg = KIT_TICK
	state.style.tick_inset = 2
	state.action = .Open
	dt.frame(&harness)
	testing.expect_value(t, kit_svg_commands(&harness, KIT_TICK), 1)
	leading, _ := kit_node(&harness, doui.sub_id(state.trailing, 1))
	label, _ := kit_node(&harness, doui.sub_id(state.trailing, 2))
	testing.expect(t, leading.x < label.x, "tick leads")
	for command in harness.out.commands {
		if command.kind == .Svg && command.text == KIT_TICK {
			testing.expect_value(t, command.rect.w, leading.w - 4)
		}
	}

	state.style.check_trailing = true
	state.style.check = doui.rgb(0x00ff00)
	dt.frame(&harness)
	testing.expect_value(t, kit_svg_commands(&harness, KIT_TICK), 1)
	trailing, has_trailing := kit_node(&harness, doui.sub_id(state.trailing, 5))
	label, _ = kit_node(&harness, doui.sub_id(state.trailing, 2))
	testing.expect(t, has_trailing && trailing.x > label.x, "tick trails")
	for command in harness.out.commands {
		if command.kind == .Svg && command.text == KIT_TICK {
			testing.expect_value(t, command.color, doui.rgb(0x00ff00))
		}
	}
}
