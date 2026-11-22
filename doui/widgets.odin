package doui

import "base:runtime"
import "core:fmt"
import "core:math"

SWITCH_DURATION :: 0.12
SLIDER_THUMB :: 16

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
variant_box :: proc(ui: ^Context, variant: Variant, selected: bool) -> Box {
	theme := &ui.theme
	box: Box
	switch variant {
	case .Default, .Outline:
		box.fill = theme.bg
		box.border = theme.input
		box.border_width = 1
		box.hover = {
			fill = theme.hover,
		}
		box.pressed = {
			fill = theme.secondary_hover,
		}
	case .Primary:
		box.fill = theme.primary
		box.text.color = theme.primary_fg
		box.hover = {
			fill = theme.primary_hover,
		}
	case .Secondary:
		box.fill = theme.secondary
		box.hover = {
			fill = theme.secondary_hover,
		}
	case .Ghost:
		box.hover = {
			fill = theme.hover,
		}
		box.pressed = {
			fill = theme.secondary_hover,
		}
	case .Danger:
		box.fill = theme.danger
		box.text.color = theme.danger_fg
		box.hover = {
			fill = theme.danger_hover,
		}
	case .Link:
		box.text.color = theme.ring
	}

	if selected {
		box.fill = theme.secondary_hover
	}
	return box
}

@(private)
button_box :: proc(ui: ^Context, options: Button) -> Box {
	theme := &ui.theme
	box := variant_box(ui, options.variant, options.selected)

	height := theme.control_h
	padding_x: f32 = 14
	switch options.size {
	case .Medium:
	case .Small:
		height = 28
		padding_x = 10
	case .Large:
		height = 40
		padding_x = 20
	case .Icon:
		padding_x = 0
	}

	box.dir = .Row
	box.align = .Center
	box.justify = .Center
	box.gap = 6
	box.height = fixed(height)
	box.width = options.width
	if options.size == .Icon && options.width == {} {
		box.width = fixed(height)
	}
	box.padding = {padding_x, 0, padding_x, 0}
	box.radius = theme.radius
	box.clickable = true
	box.focusable = true
	box.disabled = options.disabled
	box.cursor = .Pointer
	box.role = .Button
	box.label = options.label
	box.text.weight = .Medium
	box.key = options.key
	return box
}

button :: proc(ui: ^Context, label: string, options: Button = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, options.key)
	result := interact(ui, id)

	box := button_box(ui, options)
	if len(box.label) == 0 && len(label) == 0 && options.icon != .None {
		box.label = fmt.tprint(options.icon)
	}
	enter_node(ui, id, box)

	if options.icon != .None {
		icon_child(ui, id, 1, options.icon, 16)
	}

	if len(label) > 0 {
		label_idx := add_node(ui, sub_id(id, 2), .Text, {})
		label_node := &ui.nodes[label_idx]
		label_node.text = tclone(ui, label)
		label_node.a11y.label = label_node.text
	}

	if options.icon_right != .None {
		icon_child(ui, id, 3, options.icon_right, 16)
	}

	leave(ui)
	return result
}

icon_button :: proc(ui: ^Context, icon: Icon, label: string, options: Button = {}, loc := #caller_location) -> Result {
	icon_options := options
	icon_options.icon = icon
	icon_options.size = .Icon
	icon_options.label = label
	if icon_options.variant == .Default {
		icon_options.variant = .Ghost
	}
	return button(ui, "", icon_options, loc)
}

@(private)
button_custom_end :: proc(ui: ^Context, options: Button, loc: runtime.Source_Code_Location) {
	leave(ui)
}

@(require_results, deferred_in = button_custom_end)
button_box_begin :: proc(ui: ^Context, options: Button, loc := #caller_location) -> bool {
	id := make_id(ui, loc, options.key)
	enter_node(ui, id, button_box(ui, options))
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
check_draw :: proc(ui: ^Context, node: ^Node) {
	check := (^Check_Draw)(node.draw_data)
	rect := node_rect(node)
	if check.mixed {
		draw_icon(ui, .Minus, rect_inset(rect, 1), ui.theme.primary_fg)
	} else if check.on {
		draw_icon(ui, .Check, rect_inset(rect, 0), ui.theme.primary_fg)
	}
}

checkbox :: proc(ui: ^Context, label: string, value: ^bool, options: Check = {}, loc := #caller_location) -> Result {
	theme := &ui.theme
	id := make_id(ui, loc, options.key)
	result := interact(ui, id)
	if result.clicked && !options.disabled {
		value^ = !value^
		result.changed = true
		ui.dirty = true
	}

	on := value^
	row_idx := enter_node(
		ui,
		id,
		{
			dir = .Row,
			align = .Center,
			gap = 8,
			clickable = true,
			focusable = true,
			disabled = options.disabled,
			role = .Checkbox,
			cursor = .Pointer,
			focus = {border = {1, 1, 1, 0}},
		},
	)
	if on && !options.mixed {
		ui.nodes[row_idx].a11y.states += {.Checked}
	}
	if options.mixed {
		ui.nodes[row_idx].a11y.states += {.Mixed}
	}

	fill := theme.bg
	border := theme.input
	if on || options.mixed {
		fill = theme.primary
		border = theme.primary
	}

	box_idx := add_node(
		ui,
		sub_id(id, 1),
		.Box,
		{width = fixed(16), height = fixed(16), radius = 4, fill = fill, border = border, border_width = 1},
	)

	check := new(Check_Draw, ui.temp)
	check^ = {on, options.mixed}
	ui.nodes[box_idx].draw = check_draw
	ui.nodes[box_idx].draw_data = check

	if result.focus_visible {
		ring_on(ui, box_idx)
	}
	if len(label) > 0 {
		label_text(ui, id, label)
	}

	leave(ui)
	return result
}

@(private)
ring_on :: proc(ui: ^Context, node_idx: i32) {
	node := &ui.nodes[node_idx]
	node.box.shadow = {
		color  = ui.theme.ring,
		spread = 2,
	}
}

@(private)
label_text :: proc(ui: ^Context, id: Id, label: string) {
	label_idx := add_node(ui, sub_id(id, 2), .Text, {})
	set_text(ui, label_idx, label)
	ui.nodes[label_idx].wrap = false
}

@(private)
Switch_Draw :: struct {
	t: f32,
}

@(private)
switch_draw :: proc(ui: ^Context, node: ^Node) {
	switch_data := (^Switch_Draw)(node.draw_data)
	rect := node_rect(node)
	knob := rect.h - 4
	x := rect.x + 2 + switch_data.t * (rect.w - 4 - knob)
	knob_rect := Rect{x, rect.y + 2, knob, knob}

	draw_shadow(ui, knob_rect, knob / 2, {color = ui.theme.shadow, offset = {0, 1}, blur = 3})
	draw_rect(ui, knob_rect, ui.theme.bg, knob / 2)
}

Switch_State :: struct {
	t:    f32,
	from: f32,
	at:   f64,
	init: bool,
}

toggle_switch :: proc(
	ui: ^Context,
	label: string,
	value: ^bool,
	options: Check = {},
	loc := #caller_location,
) -> Result {
	theme := &ui.theme
	id := make_id(ui, loc, options.key)
	result := interact(ui, id)
	if result.clicked && !options.disabled {
		value^ = !value^
		result.changed = true
		ui.dirty = true
	}

	switch_state, _ := get_state(ui, sub_id(id, 0x5717), Switch_State)

	target: f32 = 0
	if value^ {
		target = 1
	}

	if !switch_state.init {
		switch_state.t = target
		switch_state.init = true
	}

	if switch_state.t != target {
		if switch_state.at == 0 {
			switch_state.from = switch_state.t
			switch_state.at = ui.time
		}

		progress := f32(clamp((ui.time - switch_state.at) / SWITCH_DURATION, 0, 1))
		switch_state.t = switch_state.from + (target - switch_state.from) * progress
		if progress >= 1 {
			switch_state.t = target
			switch_state.at = 0
		} else {
			wake(ui, ui.time + 1.0 / 120)
		}
	} else {
		switch_state.at = 0
	}

	row_idx := enter_node(
		ui,
		id,
		{
			dir = .Row,
			align = .Center,
			gap = 8,
			clickable = true,
			focusable = true,
			disabled = options.disabled,
			role = .Switch,
			cursor = .Pointer,
			focus = {border = {1, 1, 1, 0}},
		},
	)
	if value^ {
		ui.nodes[row_idx].a11y.states += {.Checked}
	}

	track := blend(theme.input, theme.primary, switch_state.t)
	track_idx := add_node(ui, sub_id(id, 1), .Box, {width = fixed(36), height = fixed(20), radius = 10, fill = track})

	switch_data := new(Switch_Draw, ui.temp)
	switch_data.t = switch_state.t
	ui.nodes[track_idx].draw = switch_draw
	ui.nodes[track_idx].draw_data = switch_data

	if result.focus_visible {
		ring_on(ui, track_idx)
	}
	if len(label) > 0 {
		label_text(ui, id, label)
	}

	leave(ui)
	return result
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
radio_dot_draw :: proc(ui: ^Context, node: ^Node) {
	rect := node_rect(node)
	dot := rect.w * 0.5
	dot_rect := Rect{rect.x + (rect.w - dot) / 2, rect.y + (rect.h - dot) / 2, dot, dot}
	draw_rect(ui, dot_rect, ui.theme.primary, dot / 2)
}

radio_group :: proc(
	ui: ^Context,
	value: ^int,
	options: []string,
	group: Radio_Group = {},
	loc := #caller_location,
) -> Result {
	theme := &ui.theme
	id := make_id(ui, loc, group.key)

	group_result: Result
	group_result.id = id

	dir := Dir.Column
	gap: f32 = 10
	if group.horizontal {
		dir = .Row
		gap = 16
	}
	enter_node(ui, id, {dir = dir, gap = gap, role = .Radio_Group, label = group.label})
	roving_begin(ui, id)

	for option, option_idx in options {
		option_id := sub_id(id, u64(option_idx) + 100)
		result := interact(ui, option_id)
		if result.clicked && !group.disabled && value^ != option_idx {
			value^ = option_idx
			group_result.changed = true
			ui.dirty = true
		}

		selected := value^ == option_idx
		row_idx := enter_node(
			ui,
			option_id,
			{
				dir = .Row,
				align = .Center,
				gap = 8,
				clickable = true,
				focusable = true,
				disabled = group.disabled,
				role = .Radio,
				cursor = .Pointer,
				focus = {border = {1, 1, 1, 0}},
			},
			{.Roving_Item},
		)
		if selected {
			ui.nodes[row_idx].a11y.states += {.Checked}
			mark_stop(ui, option_id)
		}

		border := theme.input
		if selected {
			border = theme.primary
		}

		circle_idx := add_node(
			ui,
			sub_id(option_id, 1),
			.Box,
			{width = fixed(16), height = fixed(16), radius = 8, fill = theme.bg, border = border, border_width = 1},
		)
		if selected {
			ui.nodes[circle_idx].draw = radio_dot_draw
		}
		if result.focus_visible {
			ring_on(ui, circle_idx)
		}

		label_text(ui, option_id, option)
		leave(ui)
	}

	moved := roving_end(ui, id, {horizontal = true, vertical = true, loop = true})
	if moved != 0 && !group.disabled {
		for _, option_idx in options {
			if sub_id(id, u64(option_idx) + 100) == moved && value^ != option_idx {
				value^ = option_idx
				group_result.changed = true
				ui.dirty = true
			}
		}
	}

	leave(ui)
	return group_result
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
slider_draw :: proc(ui: ^Context, node: ^Node) {
	slider_data := (^Slider_Draw)(node.draw_data)
	theme := &ui.theme
	rect := node_rect(node)
	thumb: f32 = SLIDER_THUMB

	track_y := rect.y + (rect.h - 6) / 2
	draw_rect(ui, {rect.x, track_y, rect.w, 6}, theme.secondary_hover, 3)

	thumb_x := rect.x + slider_data.t * (rect.w - thumb)
	draw_rect(ui, {rect.x, track_y, thumb_x + thumb / 2 - rect.x, 6}, theme.primary, 3)

	thumb_y := rect.y + (rect.h - thumb) / 2
	if ui.focus == node.id && ui.focus_visible {
		ring_rect := Rect{thumb_x - 4, thumb_y - 4, thumb + 8, thumb + 8}
		draw_rect(ui, ring_rect, with_alpha(theme.ring, 70), (thumb + 8) / 2)
	}

	thumb_rect := Rect{thumb_x, thumb_y, thumb, thumb}
	draw_shadow(ui, thumb_rect, thumb / 2, {color = theme.shadow, offset = {0, 1}, blur = 3})
	draw_rect(ui, thumb_rect, theme.bg, thumb / 2, theme.primary, 2)
}

slider :: proc(
	ui: ^Context,
	value: ^f32,
	options: Slider = {min = 0, max = 100, step = 1},
	loc := #caller_location,
) -> Result {
	id := make_id(ui, loc, options.key)
	result := interact(ui, id)

	lo := options.min
	hi := options.max
	if hi <= lo {
		hi = lo + 1
	}

	step := (hi - lo) / 100
	if options.step > 0 {
		step = options.step
	}

	old_value := value^
	new_value := clamp(value^, lo, hi)

	if !options.disabled {
		if ui.active == id && ui.pointer.down[.Left] && result.rect.w > 0 {
			thumb: f32 = SLIDER_THUMB
			track_w := max(1, result.rect.w - thumb)
			fraction := clamp((ui.pointer.pos.x - result.rect.x - thumb / 2) / track_w, 0, 1)
			new_value = lo + fraction * (hi - lo)
			new_value = lo + math.round((new_value - lo) / step) * step
		}

		if result.focused {
			big_step := max(step, (hi - lo) / 10)
			if key_pressed(ui, .Right) || key_pressed(ui, .Up) {
				new_value += step
			}
			if key_pressed(ui, .Left) || key_pressed(ui, .Down) {
				new_value -= step
			}
			if key_pressed(ui, .Page_Up) {
				new_value += big_step
			}
			if key_pressed(ui, .Page_Down) {
				new_value -= big_step
			}
			if key_pressed(ui, .Home) {
				new_value = lo
			}
			if key_pressed(ui, .End) {
				new_value = hi
			}
		}

		if ui.a11y_step_id == id {
			new_value += f32(ui.a11y_step) * step
			ui.a11y_step_id = 0
		}
	}

	new_value = clamp(new_value, lo, hi)
	if new_value != old_value {
		value^ = new_value
		result.changed = true
		ui.dirty = true
	}

	width := options.width
	if width == {} {
		width = grow()
	}

	slider_idx := add_node(
		ui,
		id,
		.Box,
		{
			width = width,
			height = fixed(20),
			clickable = true,
			focusable = true,
			disabled = options.disabled,
			role = .Slider,
			label = options.label,
			cursor = .Pointer,
			focus = {border = {1, 1, 1, 0}},
			key = options.key,
		},
	)

	node := &ui.nodes[slider_idx]
	node.a11y.num = f64(new_value)
	node.a11y.min = f64(lo)
	node.a11y.max = f64(hi)
	node.a11y.value = fmt.aprint(new_value, allocator = ui.temp)

	slider_data := new(Slider_Draw, ui.temp)
	slider_data.t = (new_value - lo) / (hi - lo)
	node.draw = slider_draw
	node.draw_data = slider_data

	ui.last_id = id
	ui.last_node = slider_idx
	return result
}

progress :: proc(ui: ^Context, fraction: f32, label: string = "", loc := #caller_location) {
	theme := &ui.theme
	id := make_id(ui, loc)

	bar_box := Box {
		width  = grow(),
		height = fixed(8),
		radius = 4,
		fill   = theme.secondary_hover,
		clip   = true,
		role   = .Slider,
		label  = label,
	}
	bar_idx := enter_node(ui, id, bar_box)

	node := &ui.nodes[bar_idx]
	node.a11y.num = f64(fraction)
	node.a11y.max = 1
	node.a11y.states += {.Read_Only}

	fill_width := percent(clamp(fraction, 0, 1) * 100)
	add_node(ui, sub_id(id, 1), .Box, {width = fill_width, height = grow(), fill = theme.primary, radius = 4})
	leave(ui)
}

badge :: proc(ui: ^Context, content: string, variant: Variant = .Secondary, loc := #caller_location) {
	theme := &ui.theme
	box := variant_box(ui, variant, false)
	box.hover = {}
	box.pressed = {}
	box.padding = {8, 2, 8, 2}
	box.radius = 999
	box.text.size = theme.small_size
	box.text.weight = .Medium

	id := make_id(ui, loc)
	enter_node(ui, id, box)
	text_idx := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, text_idx, content)
	ui.nodes[text_idx].wrap = false
	leave(ui)
}

kbd :: proc(ui: ^Context, content: string, loc := #caller_location) {
	theme := &ui.theme
	id := make_id(ui, loc)

	key_box := Box {
		padding = {6, 1, 6, 1},
		radius = 4,
		fill = theme.muted,
		border = theme.border,
		border_width = 1,
		text = {size = theme.small_size, mono = true, color = theme.muted_fg},
	}
	enter_node(ui, id, key_box)
	text_idx := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, text_idx, content)
	ui.nodes[text_idx].wrap = false
	leave(ui)
}

label :: proc(ui: ^Context, content: string, loc := #caller_location) -> Result {
	return text(ui, content, {weight = .Medium, size = ui.theme.text_size}, loc)
}

muted :: proc(ui: ^Context, content: string, loc := #caller_location) -> Result {
	return text(ui, content, {color = ui.theme.muted_fg, size = ui.theme.small_size + 1}, loc)
}

@(private)
card_end :: proc(ui: ^Context, box: Box, loc: runtime.Source_Code_Location) {
	leave(ui)
}

@(require_results, deferred_in = card_end)
card :: proc(ui: ^Context, box: Box = {}, loc := #caller_location) -> bool {
	theme := &ui.theme
	card_box := box
	if card_box.padding == {} {
		card_box.padding = all(20)
	}
	if card_box.gap == 0 {
		card_box.gap = 12
	}
	if card_box.fill.a == 0 {
		card_box.fill = theme.bg
	}
	if card_box.border.a == 0 {
		card_box.border = theme.border
	}
	if card_box.border_width == 0 {
		card_box.border_width = 1
	}
	if card_box.radius == 0 {
		card_box.radius = theme.radius_lg
	}
	if card_box.shadow == {} {
		card_box.shadow = {
			color  = with_alpha(theme.shadow, theme.shadow.a / 3),
			offset = {0, 1},
			blur   = 3,
		}
	}

	enter(ui, card_box, loc)
	return true
}

link :: proc(ui: ^Context, content: string, key: u64 = 0, loc := #caller_location) -> Result {
	theme := &ui.theme
	id := make_id(ui, loc, key)
	result := interact(ui, id)

	color := theme.ring
	if result.hovered {
		color = theme.primary_hover
	}

	link_box := Box {
		clickable = true,
		focusable = true,
		role = .Link,
		cursor = .Pointer,
		text = {color = color},
	}
	link_idx := add_node(ui, id, .Text, link_box)
	set_text(ui, link_idx, content)
	ui.nodes[link_idx].wrap = false
	if result.hovered {
		ui.nodes[link_idx].draw = underline_draw
	}

	ui.last_id = id
	ui.last_node = link_idx
	return result
}

@(private)
underline_draw :: proc(ui: ^Context, node: ^Node) {
	if node.layout == nil {
		return
	}
	draw_rect(ui, {node.x, node.y + node.h - 2, node.layout.width, 1}, node.style.color)
}

Disclosure :: struct {
	key: u64,
}

@(private)
disclosure_end :: proc(
	ui: ^Context,
	title: string,
	open: ^bool,
	options: Disclosure,
	loc: runtime.Source_Code_Location,
	ok: bool,
) {
	if ok {
		leave(ui)
	}
	leave(ui)
}

@(require_results, deferred_in_out = disclosure_end)
disclosure :: proc(
	ui: ^Context,
	title: string,
	open: ^bool,
	options: Disclosure = {},
	loc := #caller_location,
) -> bool {
	theme := &ui.theme
	id := make_id(ui, loc, options.key)
	enter_node(ui, sub_id(id, 0xd15), {width = grow(), gap = 4})

	header_id := sub_id(id, 1)
	result := interact(ui, header_id)
	if result.clicked {
		open^ = !open^
		ui.dirty = true
	}

	header_idx := enter_node(
		ui,
		header_id,
		{
			dir = .Row,
			align = .Center,
			gap = 6,
			width = grow(),
			padding = {4, 6, 4, 6},
			radius = theme.radius_sm,
			clickable = true,
			focusable = true,
			role = .Button,
			hover = {fill = theme.hover},
			cursor = .Pointer,
		},
	)

	chevron := Icon.Chevron_Right
	if open^ {
		ui.nodes[header_idx].a11y.states += {.Expanded}
		chevron = .Chevron_Down
	} else {
		ui.nodes[header_idx].a11y.states += {.Collapsed}
	}
	icon_child(ui, header_id, 2, chevron, 14, theme.muted_fg)

	title_idx := add_node(ui, sub_id(header_id, 3), .Text, {text = {weight = .Medium}})
	set_text(ui, title_idx, title)
	leave(ui)

	if !open^ {
		return false
	}

	enter_node(ui, sub_id(id, 2), {width = grow(), padding = {24, 0, 0, 4}, gap = 8})
	return true
}
