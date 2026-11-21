package doui

State_Entry :: struct {
	data:    rawptr,
	type:    typeid,
	frame:   u64,
	destroy: proc(ui: ^Context, data: rawptr),
	path:    [16]Id,
	depth:   int,
}

@(private)
state_path :: proc(ui: ^Context, e: ^State_Entry) {
	e.depth = min(len(ui.stack), len(e.path))
	for k in 0 ..< e.depth do e.path[k] = ui.nodes[ui.stack[k]].id
}

@(private)
state_hidden :: proc(ui: ^Context, e: ^State_Entry) -> bool {
	if len(ui.culled) == 0 do return false
	for k in 0 ..< e.depth do if e.path[k] in ui.culled do return true
	return false
}

get_state :: proc(
	ui: ^Context,
	id: Id,
	$T: typeid,
	destroy: proc(ui: ^Context, data: rawptr) = nil,
) -> (
	s: ^T,
	fresh: bool,
) {
	if e, ok := &ui.states[id]; ok {
		if e.type == T {
			e.frame = ui.frame
			state_path(ui, e)
			return (^T)(e.data), false
		}
		state_free(ui, e)
		delete_key(&ui.states, id)
	}
	p := new(T, ui.allocator)
	ui.states[id] = {
		data    = p,
		type    = T,
		frame   = ui.frame,
		destroy = destroy,
	}
	state_path(ui, &ui.states[id])
	return p, true
}

peek_state :: proc(ui: ^Context, id: Id, $T: typeid) -> ^T {
	if e, ok := ui.states[id]; ok && e.type == T do return (^T)(e.data)
	return nil
}

state :: proc(ui: ^Context, $T: typeid, loc := #caller_location) -> ^T {
	h := mix(mix(u64(current_scope(ui)), loc_hash(loc)), 0x5717e)
	s, _ := get_state(ui, Id(h), T)
	return s
}

state_free :: proc(ui: ^Context, e: ^State_Entry) {
	if e.destroy != nil do e.destroy(ui, e.data)
	free(e.data, ui.allocator)
	e.data = nil
}

gc_states :: proc(ui: ^Context) {
	dead := make([dynamic]Id, 0, 8, ui.temp)
	for k, &e in ui.states {
		if e.frame < ui.frame && !state_hidden(ui, &e) do append(&dead, k)
	}
	for k in dead {
		e := &ui.states[k]
		state_free(ui, e)
		delete_key(&ui.states, k)
	}
}
