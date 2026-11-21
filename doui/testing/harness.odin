package doui_testing

import doui ".."
import "core:fmt"
import "core:mem"
import "core:strings"
import "core:unicode/utf8"

App :: proc(ui: ^doui.Context, data: rawptr)

Harness :: struct {
	ui:     doui.Context,
	clip:   [dynamic]u8,
	time:   f64,
	size:   doui.Vec2,
	app:    App,
	data:   rawptr,
	out:    ^doui.Output,
	frames: int,
	runs:   int,
}

@(private)
fake_shape :: proc(user: rawptr, font: doui.Font, size: f32, text: string, out: ^doui.Shaped) {
	w := size * 0.6
	x: f32
	for r, i in text {
		_ = r
		append(&out.clusters, doui.Cluster{offset = i32(i), x = x, w = w})
		x += w
	}
	out.width = x
	out.ascent = size * 0.8
	out.descent = size * 0.2
}

@(private)
fake_clip_get :: proc(user: rawptr, allocator: mem.Allocator) -> string {
	h := (^Harness)(user)
	return strings.clone(string(h.clip[:]), allocator)
}

@(private)
fake_clip_set :: proc(user: rawptr, text: string) {
	h := (^Harness)(user)
	clear(&h.clip)
	append(&h.clip, text)
}

start :: proc(h: ^Harness, app: App, data: rawptr = nil, size := doui.Vec2{800, 600}, platform := doui.Platform.Mac) {
	h.app = app
	h.data = data
	h.size = size
	h.time = 1
	doui.init(&h.ui, {user = h, platform = platform, shape = fake_shape, clipboard_get = fake_clip_get, clipboard_set = fake_clip_set})
	h.ui.theme.motion = 0
	frame(h)
}

stop :: proc(h: ^Harness) {
	doui.destroy(&h.ui)
	delete(h.clip)
}

frame :: proc(h: ^Harness) {
	for k in 0 ..< 6 {
		doui.begin(&h.ui, h.size, h.time)
		h.app(&h.ui, h.data)
		h.out = doui.end(&h.ui)
		h.runs += 1
		if !h.out.rerun do break
		_ = k
	}
	h.frames += 1
}

advance :: proc(h: ^Harness, dt: f64) {
	end := h.time + dt
	for {
		w := h.out.wake_at
		if w > h.time && w <= end {
			h.time = w
			frame(h)
			continue
		}
		break
	}
	h.time = end
	frame(h)
}

tick :: proc(h: ^Harness) {
	h.time += 0.016
}

move :: proc(h: ^Harness, p: doui.Vec2) {
	tick(h)
	doui.input_pointer_move(&h.ui, p)
	frame(h)
}

press :: proc(h: ^Harness, p: doui.Vec2, b := doui.Mouse_Button.Left) {
	tick(h)
	doui.input_pointer_button(&h.ui, b, true, p)
	frame(h)
}

release :: proc(h: ^Harness, p: doui.Vec2, b := doui.Mouse_Button.Left) {
	tick(h)
	doui.input_pointer_button(&h.ui, b, false, p)
	frame(h)
}

click :: proc(h: ^Harness, p: doui.Vec2, b := doui.Mouse_Button.Left) {
	h.time += 0.6
	move(h, p)
	press(h, p, b)
	release(h, p, b)
}

double_click :: proc(h: ^Harness, p: doui.Vec2) {
	click(h, p)
	press(h, p)
	release(h, p)
}

triple_click :: proc(h: ^Harness, p: doui.Vec2) {
	double_click(h, p)
	press(h, p)
	release(h, p)
}

drag :: proc(h: ^Harness, from, to: doui.Vec2, steps := 6) {
	h.time += 0.6
	move(h, from)
	press(h, from)
	for k in 1 ..= steps {
		t := f32(k) / f32(steps)
		move(h, from + (to - from) * t)
	}
	release(h, to)
}

wheel :: proc(h: ^Harness, p: doui.Vec2, d: doui.Vec2) {
	tick(h)
	doui.input_wheel(&h.ui, d, p)
	frame(h)
}

key :: proc(h: ^Harness, k: doui.Key, mods: doui.Mods = {}) {
	tick(h)
	doui.input_key(&h.ui, k, mods)
	frame(h)
}

type :: proc(h: ^Harness, s: string) {
	for r in s {
		tick(h)
		buf, n := utf8.encode_rune(r)
		doui.input_text(&h.ui, string(buf[:n]))
		frame(h)
	}
}

paste_text :: proc(h: ^Harness, s: string) {
	tick(h)
	doui.input_text(&h.ui, s)
	frame(h)
}

compose :: proc(h: ^Harness, s: string, cursor: int) {
	tick(h)
	doui.input_compose(&h.ui, s, cursor)
	frame(h)
}

a11y :: proc(h: ^Harness, target: doui.Id, action: doui.A11y_Action, text := "") {
	tick(h)
	doui.input_a11y(&h.ui, target, action, text)
	frame(h)
}

find :: proc(h: ^Harness, role: doui.Role, label: string, loc := #caller_location) -> doui.A11y_Node {
	n, ok := doui.a11y_find(h.out.a11y, role, label)
	if !ok {
		fmt.eprintfln("%v: no %v %q in tree:\n%s", loc, role, label, dump(h))
		panic("doui_testing: node not found", loc)
	}
	return n
}

has :: proc(h: ^Harness, role: doui.Role, label: string) -> bool {
	_, ok := doui.a11y_find(h.out.a11y, role, label)
	return ok
}

center :: proc(n: doui.A11y_Node) -> doui.Vec2 {
	return {n.rect.x + n.rect.w / 2, n.rect.y + n.rect.h / 2}
}

click_on :: proc(h: ^Harness, role: doui.Role, label: string, loc := #caller_location) {
	click(h, center(find(h, role, label, loc)))
}

hover_on :: proc(h: ^Harness, role: doui.Role, label: string, loc := #caller_location) {
	move(h, center(find(h, role, label, loc)))
}

focused :: proc(h: ^Harness) -> doui.A11y_Node {
	for n in h.out.a11y {
		if .Focused in n.states do return n
	}
	return {}
}

dump :: proc(h: ^Harness) -> string {
	return doui.a11y_dump(h.out.a11y, context.temp_allocator)
}

clipboard :: proc(h: ^Harness) -> string {
	return string(h.clip[:])
}

set_clipboard :: proc(h: ^Harness, s: string) {
	clear(&h.clip)
	append(&h.clip, s)
}

@(private)
index_of :: proc(h: ^Harness, id: doui.Id) -> int {
	for n, i in h.out.a11y {
		if n.id == id do return i
	}
	return -1
}

@(private)
under :: proc(h: ^Harness, i, root: int) -> bool {
	k := i
	for k >= 0 {
		if k == root do return true
		k = int(h.out.a11y[k].parent)
	}
	return false
}

find_in :: proc(h: ^Harness, within: doui.A11y_Node, role: doui.Role, label: string, loc := #caller_location) -> doui.A11y_Node {
	n, ok := lookup_in(h, within, role, label)
	if !ok {
		fmt.eprintfln("%v: no %v %q under %q in tree:\n%s", loc, role, label, within.label, dump(h))
		panic("doui_testing: node not found", loc)
	}
	return n
}

lookup_in :: proc(h: ^Harness, within: doui.A11y_Node, role: doui.Role, label: string) -> (doui.A11y_Node, bool) {
	root := index_of(h, within.id)
	if root < 0 do return {}, false
	for n, i in h.out.a11y {
		if n.role == role && n.label == label && under(h, i, root) do return n, true
	}
	return {}, false
}

has_in :: proc(h: ^Harness, role0: doui.Role, label0: string, role: doui.Role, label: string) -> bool {
	w, ok := doui.a11y_find(h.out.a11y, role0, label0)
	if !ok do return false
	_, ok2 := lookup_in(h, w, role, label)
	return ok2
}

click_in :: proc(h: ^Harness, role0: doui.Role, label0: string, role: doui.Role, label: string, loc := #caller_location) {
	w := find(h, role0, label0, loc)
	click(h, center(find_in(h, w, role, label, loc)))
}

h_press_drag :: proc(h: ^Harness, from, to: doui.Vec2, check: proc(h: ^Harness) -> bool) -> bool {
	h.time += 0.6
	move(h, from)
	press(h, from)
	seen := false
	for k in 1 ..= 8 {
		t := f32(k) / 8
		move(h, from + (to - from) * t)
		if check != nil && check(h) do seen = true
	}
	release(h, to)
	return seen
}
