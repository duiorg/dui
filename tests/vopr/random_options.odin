package vopr

// Fills any struct of options by looking at its type, so a field added to dui is tried without
// anything here naming it. A value is set one leaf at a time, by its path and as text, which is
// what a replay saves: "options.width.kind" to "Fixed", "labels.2" to "Two".

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:reflect"
import "core:strconv"
import "core:strings"

Option_Edit :: struct {
	path:  string,
	value: string,
}

Option_Place :: struct {
	data: rawptr,
	info: ^runtime.Type_Info,
}

// What can't be picked at random, by the last part of its path.
OPTION_SKIPPED := []string {
	// Each node is in a scope of its own, which names it.
	"key",
	"id",
	// An app's names for its rows, which must differ.
	"keys",
	"row_keys",
	// Flags dui keeps for itself.
	"extra",
	"ease",
}

// What a user reads, types or passes as a name; empty, long, cut across scripts and lines.
OPTION_TEXTS := []string {
	"a",
	"",
	" ",
	"Two words",
	"\n",
	"one\ntwo",
	"👨‍👩‍👧 é",
	"שלום abc",
	"a name that is too long to fit in most of the places it goes",
	"&&x",
}
OPTION_SVGS := []string {
	`<svg viewBox="0 0 8 8"><path d="M0 0h8v8z"/></svg>`,
	`<svg viewBox="0 0 0 0"/>`,
	"not a picture",
}
OPTION_PICTURE :: "picture.png"
OPTION_PICTURES := []string{OPTION_PICTURE, "missing.png"}

// What dui keeps for itself in a value the app only holds on to for it.
OPTION_DUI_OWN := []typeid{dui.Table_State, dui.Tree_State, dui.Selection, dui.Reorder}

OPTION_NUMBERS := []f64{0, 0.5, 1, 2, 4, 13.3, 40, 100, 260, 900}
OPTION_HOSTILE_NUMBERS := []f64{-1, -4, -40, -200, 1e-30, 0.001, 1e5, 1e8, -1e8}
OPTION_INTS := []int{0, 1, 1, 2, 2, 3, 4, 7, 15, 30}
OPTION_HOSTILE_INTS := []int{-1, -2, 5, 64, 1000, 1 << 31, -1 << 40}

// The most an app passes, in pixels or items.
OPTION_MOST :: 2000
OPTION_LEAST :: 0.01
// What can go either way.
OPTION_SIGNED := []string{"translate", "rotate", "rotate_x", "rotate_y", "skew", "offset", "origin"}

// Whether an edit in words passes a number no real app would. Nobody minds how that looks, only
// that it doesn't bring the app down.
option_extreme :: proc(text: string) -> bool {
	rest := text
	verb := strings.split_iterator(&rest, " ") or_else ""
	if verb != "set" do return false

	_, _ = strings.split_iterator(&rest, " ")
	path := strings.split_iterator(&rest, " ") or_else ""
	// A box that moves off the pointer loses its hover and comes back, over and over, as on the web.
	hover_moves := strings.contains(path, ".hover.trans")
	if hover_moves && rest == "true" do return true

	number := strconv.parse_f64(rest) or_return
	if hover_moves && number != 0 do return true
	// A matrix of numbers at random is no transform.
	if strings.contains(path, ".mat.") && number != 0 && number != 1 do return true
	if number == 0 || (path == "value" && number == -1) do return false
	if abs(number) > OPTION_MOST || abs(number) < OPTION_LEAST do return true
	if number > 0 do return false

	for name in strings.split_iterator(&path, ".") {
		for signed in OPTION_SIGNED {
			if name == signed do return false
		}
	}
	return true
}

// Whether an edit in words makes an animation or a timer last for seconds.
option_lasts :: proc(text: string) -> bool {
	rest := text
	verb := strings.split_iterator(&rest, " ") or_else ""
	if verb != "set" do return false

	_, _ = strings.split_iterator(&rest, " ")
	path := strings.split_iterator(&rest, " ") or_else ""
	number := strconv.parse_f64(rest) or_return
	if number <= 1 do return false

	for name in ([]string{"duration", "delay", "smooth"}) {
		if strings.has_suffix(path, name) do return true
	}
	return false
}

option_info :: proc(info: ^runtime.Type_Info) -> ^runtime.Type_Info {
	return runtime.type_info_base(info)
}

// Maybe(T) counts as a T that starts out unset.
option_maybe :: proc(info: ^runtime.Type_Info) -> (^runtime.Type_Info, bool) {
	union_info, ok := option_info(info).variant.(^runtime.Type_Info_Union)
	if !ok || len(union_info.variants) != 1 do return nil, false
	return union_info.variants[0], true
}

// Procs are the app's code, and a style is a whole theme; a widget goes by its own without one.
option_fillable :: proc(name: string, info: ^runtime.Type_Info) -> bool {
	for skipped in OPTION_SKIPPED {
		if name == skipped do return false
	}
	for own in OPTION_DUI_OWN {
		if info.id == own do return false
	}
	#partial switch variant in option_info(info).variant {
	case ^runtime.Type_Info_Procedure:
		return false
	case ^runtime.Type_Info_Pointer:
		return name != "style" && variant.elem != nil
	}
	return true
}

// The value at path in a struct. Slices grow to hold what the path names, and what is behind a
// pointer is made when it isn't there yet.
option_at :: proc(root: Option_Place, path: string) -> (place: Option_Place, ok: bool) {
	at := root
	rest := path
	for name in strings.split_iterator(&rest, ".") {
		if payload, is_maybe := option_maybe(at.info); is_maybe {
			reflect.set_union_variant_type_info(any{at.data, at.info.id}, payload)
			at.info = payload
		}
		#partial switch variant in option_info(at.info).variant {
		case ^runtime.Type_Info_Struct:
			found := false
			for i in 0 ..< int(variant.field_count) {
				if variant.names[i] != name do continue

				at = {rawptr(uintptr(at.data) + variant.offsets[i]), variant.types[i]}
				found = true
				break
			}
			if !found do return {}, false
		case ^runtime.Type_Info_Array:
			idx := strconv.parse_int(name) or_return
			if idx < 0 || idx >= variant.count do return {}, false
			at = {rawptr(uintptr(at.data) + uintptr(idx * variant.elem_size)), variant.elem}
		case ^runtime.Type_Info_Slice:
			idx := strconv.parse_int(name) or_return
			raw := (^runtime.Raw_Slice)(at.data)
			if idx < 0 || idx >= OPTION_ITEMS_MAX do return {}, false
			if idx >= raw.len {
				raw.data = option_items_grow(raw.data, raw.len, idx + 1, variant.elem_size)
				raw.len = idx + 1
			}
			at = {rawptr(uintptr(raw.data) + uintptr(idx * variant.elem_size)), variant.elem}
		case ^runtime.Type_Info_Dynamic_Array:
			idx := strconv.parse_int(name) or_return
			raw := (^runtime.Raw_Dynamic_Array)(at.data)
			if idx < 0 || idx >= OPTION_ITEMS_MAX do return {}, false
			if idx >= raw.len {
				raw.data = option_items_grow(raw.data, raw.len, idx + 1, variant.elem_size)
				raw.len = idx + 1
				raw.cap = idx + 1
				raw.allocator = context.allocator
			}
			at = {rawptr(uintptr(raw.data) + uintptr(idx * variant.elem_size)), variant.elem}
		case ^runtime.Type_Info_Pointer:
			if name != "to" do return {}, false
			pointer := (^rawptr)(at.data)
			if pointer^ == nil do pointer^ = option_items_grow(nil, 0, 1, variant.elem.size)
			at = {pointer^, variant.elem}
		case:
			return {}, false
		}
	}
	return at, true
}

OPTION_ITEMS_MAX :: 4096

@(private = "file")
option_items_grow :: proc(old: rawptr, old_count, count, size: int) -> rawptr {
	fresh, _ := mem.alloc(max(count * size, 1), 16)
	mem.copy(fresh, old, old_count * size)
	return fresh
}

// Sets the leaf at path from its text; false when there is no such leaf or it can't hold that.
option_set :: proc(root: Option_Place, edit: Option_Edit, id_of: proc(node: int) -> dui.Id) -> bool {
	at := option_at(root, edit.path) or_return
	if payload, ok := option_maybe(at.info); ok {
		reflect.set_union_variant_type_info(any{at.data, at.info.id}, payload)
		at.info = payload
	}
	if at.info.id == dui.Id {
		// "@5" is the node 5 of the same UI.
		number := strconv.parse_int(strings.trim_prefix(edit.value, "@")) or_return
		(^dui.Id)(at.data)^ = id_of(number)
		return true
	}

	if at.info.id == strings.Builder {
		builder := strings.builder_make()
		strings.write_string(&builder, edit.value)
		(^strings.Builder)(at.data)^ = builder
		return true
	}

	base := option_info(at.info)
	target := any{at.data, base.id}
	#partial switch variant in base.variant {
	case ^runtime.Type_Info_Boolean:
		(^bool)(at.data)^ = strconv.parse_bool(edit.value) or_return
		return true
	case ^runtime.Type_Info_Integer:
		number := strconv.parse_i128(edit.value) or_return
		option_bits_set(at.data, base.size, u64(number))
		return true
	case ^runtime.Type_Info_Float:
		number := strconv.parse_f64(edit.value) or_return
		switch &value in target {
		case f32:
			value = f32(number)
		case f64:
			value = number
		case:
			return false
		}
		return true
	case ^runtime.Type_Info_String:
		(^string)(at.data)^ = strings.clone(edit.value)
		return true
	case ^runtime.Type_Info_Enum:
		for name, i in variant.names {
			if name != edit.value do continue

			option_bits_set(at.data, base.size, u64(variant.values[i]))
			return true
		}
	case ^runtime.Type_Info_Bit_Set:
		number := strconv.parse_u64(edit.value) or_return
		option_bits_set(at.data, base.size, number)
		return true
	}
	return false
}

@(private = "file")
option_bits_set :: proc(data: rawptr, size: int, bits: u64) {
	bits := bits
	mem.copy(data, &bits, min(size, size_of(bits)))
}

Option_Maker :: struct {
	rng:     ^Rng,
	// How often, in percent, a number is one an app should never pass.
	hostile: int,
	// How many of a struct's fields this seed sets, in percent, and where they start: a few that
	// are declared together, as those that work together are, meet in ways that any of them
	// at random would not.
	in_play: int,
	salt:    u64,
	// One number this seed keeps coming back to, so that two fields get the same.
	number:  f64,
	// How often, in percent, it is whether the widget is disabled.
	disables: int,
	nodes:   [dynamic]int,
	edits:   [dynamic]Option_Edit,
}

// Picks one field of the struct at info, leaves it in maker.edits as one or more leaves, and
// returns the path to it, which is what option_reset takes.
option_field_random :: proc(maker: ^Option_Maker, info: ^runtime.Type_Info, path: string) -> string {
	fields := option_info(info).variant.(^runtime.Type_Info_Struct)
	// Of all its options, an app turns this one on and off the most.
	if rng_chance(maker.rng, maker.disables) {
		for i in 0 ..< int(fields.field_count) {
			if fields.names[i] != "disabled" || fields.types[i].id != bool do continue

			field_path := "disabled"
			if path != "" do field_path = fmt.tprintf("%s.disabled", path)
			option_put(maker, field_path, "true")
			return field_path
		}
	}
	names := make([dynamic]int, context.temp_allocator)
	fillable := make([dynamic]int, context.temp_allocator)
	for i in 0 ..< int(fields.field_count) {
		if !option_fillable(fields.names[i], fields.types[i]) do continue

		append(&fillable, i)
	}
	first := 0
	// Size and place come first in a Box, and go wrong together the most.
	if maker.salt % 2 == 0 do first = int(maker.salt / 2 % u64(max(len(fillable), 1)))
	for i in 0 ..< len(fillable) * maker.in_play / 100 {
		append(&names, fillable[(first + i) % len(fillable)])
	}
	if len(names) == 0 do names = fillable
	if len(names) == 0 do return ""

	picked := rng_pick(maker.rng, names[:])
	name := fields.names[picked]
	field_path := name
	if path != "" do field_path = fmt.tprintf("%s.%s", path, name)
	// Options inside options, as a Presence's box: one field of those.
	if name == "box" do return option_field_random(maker, fields.types[picked], field_path)

	option_random(maker, fields.types[picked], field_path)
	return field_path
}

option_random :: proc(maker: ^Option_Maker, info: ^runtime.Type_Info, path: string) {
	rng := maker.rng
	name := path[strings.last_index_byte(path, '.') + 1:]
	if !option_fillable(name, info) do return
	if payload, ok := option_maybe(info); ok {
		option_random(maker, payload, path)
		return
	}

	// Types whose parts only make sense together.
	switch info.id {
	case dui.Size:
		option_size_random(maker, path)
		return
	case dui.Color:
		for part in 0 ..< 3 do option_add(maker, path, part, rng_below(rng, 256))
		option_add(maker, path, 3, rng_pick(rng, []int{0, 1, 128, 255, 255, 255}))
		return
	case dui.Gradient:
		count := rng_range(rng, 1, dui.MAX_GRADIENT_STOPS)
		option_add(maker, path, "count", count)
		option_add(maker, path, "angle", rng_pick(rng, []int{0, 45, 90}))
		for stop in 0 ..< count {
			stop_path := fmt.tprintf("%s.stops.%d", path, stop)
			option_add(maker, stop_path, "pos", f32(stop) / f32(max(count - 1, 1)))
			option_random(maker, type_info_of(dui.Color), fmt.tprintf("%s.color", stop_path))
		}
		return
	case strings.Builder:
		option_put(maker, path, rng_pick(rng, OPTION_TEXTS))
		return
	case dui.Id:
		if len(maker.nodes) > 0 do option_put(maker, path, fmt.tprintf("@%d", rng_pick(rng, maker.nodes[:])))
		return
	}

	#partial switch variant in option_info(info).variant {
	case ^runtime.Type_Info_Boolean:
		option_put(maker, path, fmt.tprint(rng_chance(rng, 90)))
	case ^runtime.Type_Info_Integer:
		number := rng_pick(rng, OPTION_INTS)
		if variant.signed && rng_chance(rng, maker.hostile) do number = rng_pick(rng, OPTION_HOSTILE_INTS)
		option_put(maker, path, fmt.tprint(number))
	case ^runtime.Type_Info_Float:
		number := rng_pick(rng, OPTION_NUMBERS)
		if rng_chance(rng, maker.hostile) {
			number = rng_pick(rng, OPTION_HOSTILE_NUMBERS)
			if rng_chance(rng, 60) do number = maker.number
			// What only the wide type can hold.
			if info.size == 8 && rng_chance(rng, 40) do number = 1e300
		}
		if info.size == 4 do number = clamp(number, -1e8, 1e8)
		option_put(maker, path, fmt.tprintf("%g", number))
	case ^runtime.Type_Info_String:
		texts := OPTION_TEXTS
		if strings.contains(name, "svg") || name == "markup" do texts = OPTION_SVGS
		if strings.contains(name, "image") || name == "src" do texts = OPTION_PICTURES
		option_put(maker, path, rng_pick(rng, texts))
	case ^runtime.Type_Info_Enum:
		// Mostly not the first, which it is already.
		names := variant.names
		if len(names) > 1 && rng_chance(rng, 85) do names = names[1:]
		option_put(maker, path, rng_pick(rng, names))
	case ^runtime.Type_Info_Bit_Set:
		bits: u64
		last := int(min(variant.upper - variant.lower, 63))
		for _ in 0 ..< rng_range(rng, 1, 3) do bits |= 1 << uint(rng_range(rng, 0, last))
		option_put(maker, path, fmt.tprint(bits))
	case ^runtime.Type_Info_Array:
		for i in 0 ..< variant.count do option_random(maker, variant.elem, fmt.tprintf("%s.%d", path, i))
	case ^runtime.Type_Info_Slice:
		option_items_random(maker, variant.elem, path)
	case ^runtime.Type_Info_Dynamic_Array:
		option_items_random(maker, variant.elem, path)
	case ^runtime.Type_Info_Pointer:
		option_random(maker, variant.elem, fmt.tprintf("%s.to", path))
	case ^runtime.Type_Info_Struct:
		// One part at least, or the whole would stay as it was.
		must := rng_below(rng, int(variant.field_count))
		for i in 0 ..< int(variant.field_count) {
			if i != must && !rng_chance(rng, 30) do continue
			option_random(maker, variant.types[i], fmt.tprintf("%s.%s", path, variant.names[i]))
		}
	case:
		fmt.panicf("nothing here can fill %s, a %v: teach option_random, or leave it out with OPTION_SKIPPED", path, info.id)
	}
}

@(private = "file")
option_items_random :: proc(maker: ^Option_Maker, elem: ^runtime.Type_Info, path: string) {
	for i in 0 ..< rng_range(maker.rng, 1, 4) {
		option_random(maker, elem, fmt.tprintf("%s.%d", path, i))
	}
}

@(private = "file")
option_size_random :: proc(maker: ^Option_Maker, path: string) {
	rng := maker.rng
	kind := rng_pick(rng, []dui.Size_Kind{.Fit, .Grow, .Grow, .Fixed, .Fixed, .Percent})
	option_add(maker, path, "kind", kind)
	switch kind {
	case .Fit:
	case .Grow:
		option_add(maker, path, "value", rng_pick(rng, []f32{1, 1, 0, 2, 0.5}))
	case .Fixed:
		option_random(maker, type_info_of(f32), fmt.tprintf("%s.value", path))
	case .Percent:
		option_add(maker, path, "value", rng_pick(rng, []f32{0, 25, 50, 100, 150}))
	}
	if rng_chance(rng, 15) do option_random(maker, type_info_of(f32), fmt.tprintf("%s.min", path))
	if rng_chance(rng, 15) do option_random(maker, type_info_of(f32), fmt.tprintf("%s.max", path))
}

@(private = "file")
option_add :: proc(maker: ^Option_Maker, path: string, part, value: any) {
	option_put(maker, fmt.tprintf("%s.%v", path, part), fmt.tprint(value))
}

@(private = "file")
option_put :: proc(maker: ^Option_Maker, path, value: string) {
	append(&maker.edits, Option_Edit{path, value})
}

// Puts the field at path back to what it is in fresh, another value of the same struct.
option_reset :: proc(root, fresh: Option_Place, path: string) -> bool {
	at := option_at(root, path) or_return
	from := option_at(fresh, path) or_return
	mem.copy(at.data, from.data, at.info.size)
	return true
}

// A hash of everything in a value, what its slices and strings hold included.
option_hash :: proc(data: rawptr, info: ^runtime.Type_Info, seed: u64) -> u64 {
	hash := seed
	base := option_info(info)
	#partial switch variant in base.variant {
	case ^runtime.Type_Info_Struct:
		for i in 0 ..< int(variant.field_count) {
			hash = option_hash(rawptr(uintptr(data) + variant.offsets[i]), variant.types[i], hash)
		}
	case ^runtime.Type_Info_String:
		hash = dui.mix(hash, dui.hash_string((^string)(data)^))
	case ^runtime.Type_Info_Slice:
		raw := (^runtime.Raw_Slice)(data)
		hash = option_items_hash(raw.data, raw.len, variant.elem, hash)
	case ^runtime.Type_Info_Dynamic_Array:
		raw := (^runtime.Raw_Dynamic_Array)(data)
		hash = option_items_hash(raw.data, raw.len, variant.elem, hash)
	case ^runtime.Type_Info_Pointer:
		pointer := (^rawptr)(data)^
		if pointer != nil && variant.elem != nil do hash = option_hash(pointer, variant.elem, hash + 1)
	case ^runtime.Type_Info_Procedure:
	case:
		hash = dui.mix(hash, dui.hash_string(string(([^]u8)(data)[:base.size])))
	}
	return hash
}

@(private = "file")
option_items_hash :: proc(data: rawptr, count: int, elem: ^runtime.Type_Info, seed: u64) -> u64 {
	hash := dui.mix(seed, u64(count))
	for i in 0 ..< count {
		hash = option_hash(rawptr(uintptr(data) + uintptr(i * elem.size)), elem, hash)
	}
	return hash
}
