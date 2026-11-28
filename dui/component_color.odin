package dui

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"

Swatch :: struct {
	name:  string,
	color: Color,
}

DEFAULT_SWATCHES := [?]Swatch {
	{"Red", {239, 68, 68, 255}},
	{"Orange", {249, 115, 22, 255}},
	{"Yellow", {234, 179, 8, 255}},
	{"Green", {34, 197, 94, 255}},
	{"Blue", {59, 130, 246, 255}},
	{"Purple", {139, 92, 246, 255}},
	{"Pink", {236, 72, 153, 255}},
	{"Gray", {113, 113, 122, 255}},
}

Color_Well :: struct {
	label:    string,
	no_alpha: bool,
	swatches: []Swatch,
	disabled: bool,
	key:      u64,
}

@(private)
Color_Well_State :: struct {
	hue:         f32,
	saturation:  f32,
	brightness:  f32,
	alpha:       f32,
	last:        Color,
	synced:      bool,
	open:        bool,
	hex:         strings.Builder,
	tip:         Id,
	hex_focused: bool,
	dragging:    bool,
	grab:        Vec2,
}

@(private = "file")
color_well_destroy :: proc(ui: ^Context, data: rawptr) {
	well_state := (^Color_Well_State)(data)
	strings.builder_destroy(&well_state.hex)
}

@(private = "file")
AREA_W :: 224
@(private = "file")
AREA_H :: 150
@(private = "file")
BAR_H :: 14
@(private = "file")
THUMB :: 14

// HSV in 0..1, hue in degrees.
hsv_to_color :: proc(hue, saturation, brightness: f32, alpha: f32 = 1) -> Color {
	hue_deg := math.mod(hue, 360)
	if hue_deg < 0 do hue_deg += 360

	chroma := brightness * saturation
	middle := chroma * (1 - abs(math.mod(hue_deg / 60, 2) - 1))
	min_channel := brightness - chroma

	red, green, blue: f32
	switch {
	case hue_deg < 60:
		red = chroma
		green = middle
	case hue_deg < 120:
		red = middle
		green = chroma
	case hue_deg < 180:
		green = chroma
		blue = middle
	case hue_deg < 240:
		green = middle
		blue = chroma
	case hue_deg < 300:
		red = middle
		blue = chroma
	case:
		red = chroma
		blue = middle
	}

	to_byte :: proc(channel: f32) -> u8 {
		return u8(clamp(math.round(channel * 255), 0, 255))
	}

	return {to_byte(red + min_channel), to_byte(green + min_channel), to_byte(blue + min_channel), to_byte(alpha)}
}

color_to_hsv :: proc(color: Color) -> (hue, saturation, brightness: f32) {
	red := f32(color.r) / 255
	green := f32(color.g) / 255
	blue := f32(color.b) / 255
	max_channel := max(red, green, blue)
	min_channel := min(red, green, blue)
	delta := max_channel - min_channel

	brightness = max_channel
	if max_channel > 0 {
		saturation = delta / max_channel
	}

	if delta > 0 {
		switch max_channel {
		case red:
			hue = 60 * math.mod((green - blue) / delta, 6)
		case green:
			hue = 60 * ((blue - red) / delta + 2)
		case:
			hue = 60 * ((red - green) / delta + 4)
		}
	}
	if hue < 0 do hue += 360

	return hue, saturation, brightness
}

color_hex :: proc(color: Color, allocator := context.temp_allocator) -> string {
	if color.a == 255 {
		return fmt.aprintf("#%02X%02X%02X", color.r, color.g, color.b, allocator = allocator)
	}

	return fmt.aprintf("#%02X%02X%02X%02X", color.r, color.g, color.b, color.a, allocator = allocator)
}

// Accepts RGB, RGBA, RRGGBB and RRGGBBAA, with or without a leading #.
parse_color_hex :: proc(text: string) -> (Color, bool) {
	digits := strings.trim_space(text)
	digits = strings.trim_prefix(digits, "#")
	for digit in digits {
		if !strings.contains_rune("0123456789abcdefABCDEF", digit) {
			return {}, false
		}
	}

	expanded: string
	switch len(digits) {
	case 3, 4:
		builder := strings.builder_make(context.temp_allocator)
		for digit in digits {
			strings.write_rune(&builder, digit)
			strings.write_rune(&builder, digit)
		}
		expanded = strings.to_string(builder)
	case 6, 8:
		expanded = digits
	case:
		return {}, false
	}

	color := Color{0, 0, 0, 255}
	for channel_idx in 0 ..< len(expanded) / 2 {
		hex_pair := expanded[channel_idx * 2:][:2]
		channel, _ := strconv.parse_uint(hex_pair, 16)
		color[channel_idx] = u8(channel)
	}

	return color, true
}

@(private = "file")
round_step :: proc(value: f32) -> f32 {
	return clamp(math.round(value * 100) / 100, 0, 1)
}

@(private = "file")
percent_text :: proc(value: f32) -> string {
	return fmt.tprintf("%d%%", int(math.round(value * 100)))
}

// Normal slider keys: arrows step, Shift+arrows and Page keys jump, Home and End go to the ends.
@(private = "file")
bar_keys :: proc(ui: ^Context, channel: ^f32, step, page, lo, hi: f32) -> bool {
	keys := struct {
		step, page, lo, hi: f32,
	}{step, page, lo, hi}

	value := channel^
	for key in ([?]Key{.Right, .Up}) {
		if key_pressed(ui, key) {
			value += keys.step
		}
		if key_pressed(ui, key, {.Shift}) {
			value += keys.page
		}
	}
	for key in ([?]Key{.Left, .Down}) {
		if key_pressed(ui, key) {
			value -= keys.step
		}
		if key_pressed(ui, key, {.Shift}) {
			value -= keys.page
		}
	}

	if key_pressed(ui, .Page_Up) do value += keys.page
	if key_pressed(ui, .Page_Down) do value -= keys.page
	if key_pressed(ui, .Home) do value = keys.lo
	if key_pressed(ui, .End) do value = keys.hi

	value = clamp(value, keys.lo, keys.hi)
	if value == channel^ do return false

	channel^ = value

	return true
}

@(private = "file")
value_tip :: proc(ui: ^Context, id, target: Id, content: string) {
	style := &ui.styles.tooltip
	tip_box := surface_layer_box(style.surface, fit(), .Tooltip, "")
	tip_box.text = style.text

	layer_begin(
		ui,
		id,
		{
			anchor = {to = target, side = .Top, align = .Center, offset = style.offset},
			passthrough = true,
			box = tip_box,
		},
	)

	label_idx := add_node(ui, sub_id(id, 1), .Text, {})
	set_text(ui, label_idx, content)
	layer_end(ui)
}

@(private = "file")
Bar :: struct {
	label:    string,
	text:     string,
	fraction: f32,
	segments: []Gradient,
	thumb:    Color,
}

@(private = "file")
bar :: proc(ui: ^Context, id: Id, options: Bar) -> Result {
	result := interact(ui, id)
	bar_idx := enter_node(
		ui,
		id,
		{
			dir = .Row,
			width = fixed(AREA_W),
			height = fixed(BAR_H),
			radius = BAR_H / 2,
			clip = true,
			clickable = true,
			focusable = true,
			role = .Slider,
			label = options.label,
			cursor = .Pointer,
			border = ui.styles.field.border,
			border_width = 1,
			border_above = true,
		},
	)
	bar_node := &ui.nodes[bar_idx]
	bar_node.a11y.value = tclone(ui, options.text)
	bar_node.a11y.num = f64(options.fraction)
	bar_node.a11y.max = 1

	for gradient, segment_idx in options.segments {
		add_node(ui, sub_id(id, 0x6a + u64(segment_idx)), .Box, {width = grow(), height = grow(), gradient = gradient})
	}

	thumb_box := Box {
		position = .Absolute,
		anchor = {options.fraction, 0.5},
		pivot = {options.fraction, 0.5},
		width = fixed(THUMB),
		height = fixed(THUMB),
		radius = THUMB / 2,
		fill = options.thumb,
		border = {255, 255, 255, 255},
		border_width = 2,
		shadow = {color = {0, 0, 0, 90}, blur = 2},
	}
	add_node(ui, sub_id(id, 0x7b), .Box, thumb_box)
	leave(ui)

	return result
}

@(private = "file")
pointer_fraction :: proc(ui: ^Context, rect: Rect, grab: Vec2 = {}) -> Vec2 {
	if rect.w <= 0 || rect.h <= 0 do return {}

	pos := ui.pointer.pos - grab

	return {clamp((pos.x - rect.x) / rect.w, 0, 1), clamp((pos.y - rect.y) / rect.h, 0, 1)}
}

// A button showing a colour; it opens a panel with a saturation and brightness area,
// hue and alpha sliders, a hex field and swatches.
color_well :: proc(ui: ^Context, value: ^Color, options: Color_Well = {}, loc := #caller_location) -> Result {
	id := make_id(ui, loc, options.key)
	result := interact(ui, id)
	well_state, _ := get_state(ui, sub_id(id, 0xc01), Color_Well_State, color_well_destroy)

	if !well_state.synced || value^ != well_state.last {
		well_state.hue, well_state.saturation, well_state.brightness = color_to_hsv(value^)
		well_state.alpha = f32(value^.a) / 255
		well_state.last = value^
		well_state.synced = true
	}

	box := button_box(ui, {variant = .Outline, width = fixed(44), disabled = options.disabled, label = options.label})
	box.padding = all(4)
	well_idx := enter_node(ui, id, box)
	well := &ui.nodes[well_idx]
	well.a11y.value = color_hex(value^, ui.temp)
	well.a11y.states += {.Has_Popup}
	if well_state.open {
		well.a11y.states += {.Expanded}
	}

	add_node(
		ui,
		sub_id(id, 1),
		.Box,
		{
			width = grow(),
			height = grow(),
			radius = 4,
			fill = value^,
			border = ui.styles.field.border,
			border_width = 1,
		},
	)
	leave(ui)

	if result.clicked && !options.disabled {
		well_state.open = !well_state.open
		ui.dirty = true
	}

	changed := false
	apply := proc(well_state: ^Color_Well_State, value: ^Color) -> bool {
		next_color := hsv_to_color(well_state.hue, well_state.saturation, well_state.brightness, well_state.alpha)
		well_state.last = next_color
		if next_color == value^ do return false

		value^ = next_color

		return true
	}

	push_scope(ui, u64(id))
	if popover(ui, &well_state.open, {label = options.label, anchor = id}) {
		area_id := sub_id(id, 0xa4ea)
		sat_id := sub_id(id, 0x5a7)
		bright_id := sub_id(id, 0xb41)
		hue_id := sub_id(id, 0x40e)
		alpha_id := sub_id(id, 0xa1f)

		edited := false
		area_rect := rect_of(ui, area_id)
		on_area := ui.active == area_id || ui.active == sat_id || ui.active == bright_id
		if on_area && ui.pointer.down[.Left] {
			if ui.active == area_id && ui.focus != sat_id {
				set_focus(ui, sat_id, false)
			}
			if !well_state.dragging {
				well_state.grab = {}
				if ui.active != area_id {
					thumb := Vec2 {
						area_rect.x + well_state.saturation * area_rect.w,
						area_rect.y + (1 - well_state.brightness) * area_rect.h,
					}
					well_state.grab = ui.pointer.pos - thumb
				}
			}
			pointer_at := pointer_fraction(ui, area_rect, well_state.grab)
			well_state.saturation = round_step(pointer_at.x)
			well_state.brightness = round_step(1 - pointer_at.y)
			well_state.dragging = true
			edited = true
		} else if well_state.dragging {
			well_state.dragging = false
			result.committed = true
		}

		// Each axis is its own slider; a key on the other axis moves focus to it, so Home and End act on the last axis used.
		handover := [2][]Key{{.Up, .Down, .Page_Up, .Page_Down}, {.Left, .Right}}
		for channel_ids, axis in ([2][2]Id{{sat_id, bright_id}, {bright_id, sat_id}}) {
			if ui.focus != channel_ids[0] do continue

			for key in handover[axis] {
				if key_peek(ui, key) || key_peek(ui, key, {.Shift}) {
					set_focus(ui, channel_ids[1], ui.focus_visible)
					break
				}
			}
			break
		}

		if ui.focus == sat_id && bar_keys(ui, &well_state.saturation, 0.01, 0.1, 0, 1) {
			edited = true
		}
		if ui.focus == bright_id && bar_keys(ui, &well_state.brightness, 0.01, 0.1, 0, 1) {
			edited = true
		}

		hue_color := hsv_to_color(well_state.hue, 1, 1)
		enter_node(
			ui,
			area_id,
			{
				width = fixed(AREA_W),
				height = fixed(AREA_H),
				radius = 6,
				clickable = true,
				cursor = .Pointer,
				gradient = linear_gradient(90, {255, 255, 255, 255}, hue_color),
			},
		)
		add_node(
			ui,
			sub_id(area_id, 1),
			.Box,
			{
				position = .Absolute,
				width = fixed(AREA_W),
				height = fixed(AREA_H),
				radius = 6,
				gradient = linear_gradient(180, {0, 0, 0, 0}, {0, 0, 0, 255}),
			},
		)
		// Both axes sit on the thumb, so a click on it keeps the colour.
		channel :: proc(
			ui: ^Context,
			id: Id,
			label: string,
			amount: f32,
			thumb_pos: Vec2,
			fill: Color,
			extra: Node_Flags,
		) {
			channel_idx := add_node(
				ui,
				id,
				.Box,
				{
					position = .Absolute,
					anchor = thumb_pos,
					pivot = {0.5, 0.5},
					width = fixed(THUMB),
					height = fixed(THUMB),
					radius = THUMB / 2,
					clickable = true,
					focusable = true,
					role = .Slider,
					label = label,
					cursor = .Pointer,
					fill = fill,
					border = {255, 255, 255, 255},
					border_width = 2,
					shadow = {color = {0, 0, 0, 120}, blur = 3},
				},
				extra,
			)
			channel_node := &ui.nodes[channel_idx]
			channel_node.a11y.value = percent_text(amount)
			channel_node.a11y.num = f64(amount)
			channel_node.a11y.max = 1
		}

		thumb_at := Vec2{well_state.saturation, 1 - well_state.brightness}
		thumb_fill := hsv_to_color(well_state.hue, well_state.saturation, well_state.brightness)
		channel(ui, bright_id, "Brightness", well_state.brightness, thumb_at, thumb_fill, {.No_Tab})
		channel(ui, sat_id, "Saturation", well_state.saturation, thumb_at, thumb_fill, {})
		leave(ui)

		if ui.focus == hue_id && bar_keys(ui, &well_state.hue, 1, 10, 0, 360) {
			well_state.tip = hue_id
			edited = true
		}

		if ui.active == hue_id && ui.pointer.down[.Left] {
			hue_pointer := pointer_fraction(ui, rect_of(ui, hue_id))
			well_state.hue = math.round(hue_pointer.x * 360)
			well_state.tip = hue_id
			edited = true
		}

		hue_segments := make([]Gradient, 6, ui.temp)
		for segment_idx in 0 ..< 6 {
			hue_segments[segment_idx] = linear_gradient(
				90,
				hsv_to_color(f32(segment_idx) * 60, 1, 1),
				hsv_to_color(f32(segment_idx + 1) * 60, 1, 1),
			)
		}

		hue_text := fmt.tprintf("%d°", int(math.round(well_state.hue)))
		bar(
			ui,
			hue_id,
			{
				label = "Hue",
				text = hue_text,
				fraction = well_state.hue / 360,
				segments = hue_segments,
				thumb = hue_color,
			},
		)
		if well_state.tip == hue_id && (ui.focus == hue_id || ui.active == hue_id) {
			value_tip(ui, sub_id(hue_id, 0x717), hue_id, hue_text)
		}

		if !options.no_alpha {
			if ui.focus == alpha_id && bar_keys(ui, &well_state.alpha, 0.01, 0.1, 0, 1) {
				well_state.tip = alpha_id
				edited = true
			}

			if ui.active == alpha_id && ui.pointer.down[.Left] {
				alpha_pointer := pointer_fraction(ui, rect_of(ui, alpha_id))
				well_state.alpha = round_step(alpha_pointer.x)
				well_state.tip = alpha_id
				edited = true
			}

			opaque := hsv_to_color(well_state.hue, well_state.saturation, well_state.brightness)
			alpha_text := percent_text(well_state.alpha)
			bar(
				ui,
				alpha_id,
				{
					label = "Alpha",
					text = alpha_text,
					fraction = well_state.alpha,
					segments = {linear_gradient(90, with_alpha(opaque, 0), opaque)},
					thumb = opaque,
				},
			)
			if well_state.tip == alpha_id && (ui.focus == alpha_id || ui.active == alpha_id) {
				value_tip(ui, sub_id(alpha_id, 0x717), alpha_id, alpha_text)
			}
		}

		if ui.focus != hue_id && ui.focus != alpha_id && ui.active != hue_id && ui.active != alpha_id {
			well_state.tip = 0
		}

		if edited && apply(well_state, value) {
			changed = true
		}

		hex_now := color_hex(value^)
		hex_field_id := sub_id(id, 0x4e8)
		editing := ui.focus == hex_field_id || well_state.hex_focused
		if !editing && strings.to_string(well_state.hex) != hex_now {
			strings.builder_reset(&well_state.hex)
			strings.write_string(&well_state.hex, hex_now)
		}

		hex := field(ui, &well_state.hex, {label = "Hex", width = fixed(AREA_W), mono = true, id = hex_field_id})
		well_state.hex_focused = hex.focused
		if hex.committed {
			if parsed, ok := parse_color_hex(strings.to_string(well_state.hex)); ok {
				value^ = parsed
				well_state.hue, well_state.saturation, well_state.brightness = color_to_hsv(parsed)
				well_state.alpha = f32(parsed.a) / 255
				well_state.last = parsed
				changed = true
				result.committed = true
			}
			strings.builder_reset(&well_state.hex)
			strings.write_string(&well_state.hex, color_hex(value^))
			ui.dirty = true
		}

		swatches := options.swatches
		if swatches == nil do swatches = DEFAULT_SWATCHES[:]

		list_id := sub_id(id, 0x5a1c)
		enter_node(
			ui,
			list_id,
			{dir = .Row, gap = 6, wrap = true, width = fixed(AREA_W), role = .Listbox, label = "Swatches"},
		)
		roving_begin(ui, list_id)
		for swatch, swatch_idx in swatches {
			swatch_id := sub_id(list_id, u64(swatch_idx) + 1)
			swatch_result := interact(ui, swatch_id)
			if swatch_result.clicked && value^ != swatch.color {
				value^ = swatch.color
				well_state.hue, well_state.saturation, well_state.brightness = color_to_hsv(swatch.color)
				well_state.alpha = 1
				well_state.last = swatch.color
				changed = true
				result.committed = true
				ui.dirty = true
			}

			selected := value^ == swatch.color
			swatch_box := Box {
				width        = fixed(22),
				height       = fixed(22),
				radius       = 11,
				fill         = swatch.color,
				clickable    = true,
				focusable    = true,
				role         = .Option,
				label        = swatch.name,
				cursor       = .Pointer,
				border       = with_alpha(ui.styles.text.color, 40),
				border_width = 1,
			}
			if selected {
				swatch_box.border = ui.styles.text.color
				swatch_box.border_width = 2
			}

			swatch_node_idx := enter_node(ui, swatch_id, swatch_box, {.Roving_Item})
			if selected {
				ui.nodes[swatch_node_idx].a11y.states += {.Selected}
				mark_stop(ui, swatch_id)
				icon_child(ui, swatch_id, 1, .Check, 14, {255, 255, 255, 255})
			}
			leave(ui)
		}

		roving_end(ui, list_id, {horizontal = true, home_end = true})
		leave(ui)

		enter_node(ui, sub_id(id, 0xc105), {dir = .Row, width = fixed(AREA_W), justify = .End})
		if button(ui, "Close", {size = .Small, key = u64(id) ~ 0xc105}).clicked {
			well_state.open = false
			result.committed = true
			ui.dirty = true
		}
		leave(ui)
	}
	pop_scope(ui)

	if changed {
		result.changed = true
		ui.dirty = true
	}

	ui.last_id = id
	ui.last_node = well_idx

	return result
}
