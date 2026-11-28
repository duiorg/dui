#+build !js
#+private
package dui

import "base:runtime"
import "core:strings"

foreign import carbon "system:Carbon.framework"

@(private = "file")
Event_Type_Spec :: struct {
	class: u32,
	kind:  u32,
}

@(private = "file")
Event_Hot_Key_Id :: struct {
	signature: u32,
	id:        u32,
}

@(private = "file")
Event_Handler :: proc "c" (call_ref: rawptr, event: rawptr, user: rawptr) -> i32

@(default_calling_convention = "c")
@(private = "file")
foreign carbon {
	GetApplicationEventTarget :: proc() -> rawptr ---
	InstallEventHandler :: proc(target: rawptr, handler: Event_Handler, count: u32, types: [^]Event_Type_Spec, user: rawptr, out_ref: ^rawptr) -> i32 ---
	RegisterEventHotKey :: proc(code, modifiers: u32, id: Event_Hot_Key_Id, target: rawptr, options: u32, out_ref: ^rawptr) -> i32 ---
	UnregisterEventHotKey :: proc(ref: rawptr) -> i32 ---
	GetEventParameter :: proc(event: rawptr, name, type: u32, out_type: ^u32, size: uint, out_size: ^uint, data: rawptr) -> i32 ---
}

HOT_KEY_SIGNATURE :: 0x64756920 // 'dui '

@(private = "file")
hot: struct {
	win:     ^Window,
	handler: rawptr,
	refs:    [dynamic]rawptr,
	keys:    [dynamic]Hot_Key,
	ctx:     runtime.Context,
}

@(private = "file")
four :: proc(code: string) -> u32 {
	return u32(code[0]) << 24 | u32(code[1]) << 16 | u32(code[2]) << 8 | u32(code[3])
}

// macOS virtual key codes of the ANSI keys, indexed by code.
MAC_KEY_CODES :: "asdfhgzxcv\x00bqweryt123465=97-80]ou[ip\x00lj'k;\\,/nm."

// The macOS virtual key code and Carbon modifiers for a dui key, or ok = false.
mac_hot_key :: proc(mods: Mods, key: Key) -> (code, modifiers: u32, ok: bool) {
	char: u8
	switch {
	case key >= .A && key <= .Z:
		char = u8('a' + int(key - .A))
	case key >= .N0 && key <= .N9:
		char = u8('0' + int(key - .N0))
	case:
		#partial switch key {
		case .Comma:
			char = ','
		case .Period:
			char = '.'
		case .Slash:
			char = '/'
		case .Minus:
			char = '-'
		case .Equals:
			char = '='
		case .Left_Bracket:
			char = '['
		case .Right_Bracket:
			char = ']'
		case .Space:
			return 49, carbon_mods(mods), true
		case .Enter:
			return 36, carbon_mods(mods), true
		case .Escape:
			return 53, carbon_mods(mods), true
		case .Tab:
			return 48, carbon_mods(mods), true
		case:
			return 0, 0, false
		}
	}
	code_idx := strings.index_byte(MAC_KEY_CODES, char)
	if code_idx < 0 do return 0, 0, false

	return u32(code_idx), carbon_mods(mods), true
}

@(private = "file")
carbon_mods :: proc(mods: Mods) -> (modifiers: u32) {
	if .Cmd in mods do modifiers |= 1 << 8
	if .Shift in mods do modifiers |= 1 << 9
	if .Alt in mods do modifiers |= 1 << 11
	if .Ctrl in mods do modifiers |= 1 << 12

	return modifiers
}

@(private = "file")
on_hot_key :: proc "c" (call_ref: rawptr, event: rawptr, user: rawptr) -> i32 {
	context = hot.ctx
	id: Event_Hot_Key_Id
	status := GetEventParameter(event, four("----"), four("hkid"), nil, size_of(id), nil, &id)
	if status != 0 || id.signature != HOT_KEY_SIGNATURE || hot.win == nil {
		return -9874 // eventNotHandledErr
	}
	key_idx := int(id.id) - 1
	if key_idx < 0 || key_idx >= len(hot.keys) {
		return -9874
	}
	hot_key_pressed(hot.win.ui, hot.keys[key_idx])
	window_wake(hot.win)
	return 0
}

// Registers the global shortcuts the app asked for with the window server, replacing the last set.
hot_keys_sync :: proc(win: ^Window) {
	shell_keys := &win.ui.shell.hot_keys
	if !shell_keys.changed do return

	shell_keys.changed = false
	hot.win = win
	hot.ctx = context
	if hot.handler == nil && len(shell_keys.keys) > 0 {
		spec := Event_Type_Spec{four("keyb"), 5} // kEventHotKeyPressed
		_ = InstallEventHandler(GetApplicationEventTarget(), on_hot_key, 1, &spec, nil, &hot.handler)
	}

	hot_keys_release()
	// Exclusive, so the system keeps another app from taking the same shortcut while dui holds it.
	HOT_KEY_EXCLUSIVE :: 1
	for key, key_idx in shell_keys.keys {
		code, modifiers, ok := mac_hot_key(key.mods, key.key)
		if !ok do continue

		ref: rawptr
		key_id := Event_Hot_Key_Id{HOT_KEY_SIGNATURE, u32(key_idx + 1)}
		target := GetApplicationEventTarget()
		status := RegisterEventHotKey(code, modifiers, key_id, target, HOT_KEY_EXCLUSIVE, &ref)
		if status == 0 {
			append(&hot.refs, ref)
		}
	}
	clear(&hot.keys)
	append(&hot.keys, ..shell_keys.keys[:])
}

// Gives the shortcuts back to the system, as when the app quits.
hot_keys_release :: proc() {
	for ref in hot.refs {
		_ = UnregisterEventHotKey(ref)
	}
	clear(&hot.refs)
}

// The registered shortcut's id, as the window server would report it when pressed.
hot_key_id :: proc(mods: Mods, key: Key) -> (u32, bool) {
	for registered, key_idx in hot.keys {
		if registered == {mods, key} {
			return u32(key_idx + 1), true
		}
	}
	return 0, false
}
