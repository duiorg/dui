package doui

import "base:runtime"

mix :: #force_inline proc "contextless" (a, b: u64) -> u64 {
	x := a ~ (b + 0x9e3779b97f4a7c15 + (a << 6) + (a >> 2))
	x ~= x >> 33
	x *= 0xff51afd7ed558ccd
	x ~= x >> 33
	x *= 0xc4ceb9fe1a85ec53
	x ~= x >> 33
	return x
}

hash_string :: proc "contextless" (s: string) -> u64 {
	h: u64 = 0xcbf29ce484222325
	for i in 0 ..< len(s) {
		h ~= u64(s[i])
		h *= 0x100000001b3
	}
	return h
}

loc_hash :: #force_inline proc "contextless" (loc: runtime.Source_Code_Location) -> u64 {
	return mix(mix(u64(uintptr(raw_data(loc.file_path))), u64(loc.line)), u64(loc.column))
}

current_scope :: proc(ui: ^Context) -> Id {
	if len(ui.scopes) == 0 do return 0
	return ui.scopes[len(ui.scopes) - 1]
}

make_id :: proc(ui: ^Context, loc: runtime.Source_Code_Location, key: u64 = 0) -> Id {
	h := mix(mix(u64(current_scope(ui)), loc_hash(loc)), key)
	n := ui.seen[Id(h)]
	ui.seen[Id(h)] = n + 1
	if n > 0 do h = mix(h, u64(n))
	if h == 0 do h = 1
	return Id(h)
}

sub_id :: proc(id: Id, tag: u64) -> Id {
	return Id(mix(u64(id), tag))
}

id :: proc(ui: ^Context, name: string) -> Id {
	return Id(mix(u64(current_scope(ui)), hash_string(name)))
}

@(private)
scope_push :: proc(ui: ^Context, key: u64) {
	append(&ui.scopes, Id(mix(u64(current_scope(ui)), key)))
}

@(private)
scope_end_int :: proc(ui: ^Context, key: int) {
	pop(&ui.scopes)
}

@(private)
scope_end_string :: proc(ui: ^Context, key: string) {
	pop(&ui.scopes)
}

@(private)
scope_end_id :: proc(ui: ^Context, key: Id) {
	pop(&ui.scopes)
}

@(deferred_in = scope_end_int)
scope_int :: proc(ui: ^Context, key: int) {
	scope_push(ui, u64(key) + 0x51)
}

@(deferred_in = scope_end_string)
scope_string :: proc(ui: ^Context, key: string) {
	scope_push(ui, hash_string(key))
}

@(deferred_in = scope_end_id)
scope_id :: proc(ui: ^Context, key: Id) {
	scope_push(ui, u64(key))
}

scope :: proc {
	scope_int,
	scope_string,
	scope_id,
}

push_scope :: proc(ui: ^Context, key: u64) {
	scope_push(ui, key)
}

pop_scope :: proc(ui: ^Context) {
	pop(&ui.scopes)
}
