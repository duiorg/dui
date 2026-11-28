// Prints whether a global shortcut like cmd+shift+g is free: an exclusive registration fails
// while another process holds it.
package hotkey_free

import "core:fmt"
import "core:os"
import "core:strings"

foreign import carbon "system:Carbon.framework"

Hot_Key_Id :: struct {
	signature: u32,
	id:        u32,
}

@(default_calling_convention = "c")
foreign carbon {
	GetApplicationEventTarget :: proc() -> rawptr ---
	RegisterEventHotKey :: proc(code, modifiers: u32, id: Hot_Key_Id, target: rawptr, options: u32, out_ref: ^rawptr) -> i32 ---
	UnregisterEventHotKey :: proc(ref: rawptr) -> i32 ---
}

MAC_KEY_CODES :: "asdfhgzxcv\x00bqweryt123465=97-80]ou[ip\x00lj'k;\\,/nm."
HOT_KEY_EXCLUSIVE :: 1

main :: proc() {
	if len(os.args) < 2 {
		fmt.println("usage: hotkey-free cmd+shift+g")
		os.exit(2)
	}

	spec := os.args[1]
	modifiers: u32
	code := -1
	for part in strings.split(strings.to_lower(spec), "+") {
		switch part {
		case "cmd":
			modifiers |= 1 << 8
		case "shift":
			modifiers |= 1 << 9
		case "alt", "opt":
			modifiers |= 1 << 11
		case "ctrl":
			modifiers |= 1 << 12
		case:
			if len(part) == 1 {
				code = strings.index_byte(MAC_KEY_CODES, part[0])
			}
		}
	}

	step := fmt.tprintf("expect-hotkey-free:%s", spec)
	if code < 0 {
		fmt.printfln("FAIL %s, got \"unsupported key\"", step)
		return
	}

	hot_key_ref: rawptr
	status := RegisterEventHotKey(
		u32(code),
		modifiers,
		{0x64756921, 1},
		GetApplicationEventTarget(),
		HOT_KEY_EXCLUSIVE,
		&hot_key_ref,
	)
	if status == 0 {
		_ = UnregisterEventHotKey(hot_key_ref)
		fmt.printfln("ok   %s", step)
	} else {
		fmt.printfln("FAIL %s, got \"RegisterEventHotKey status %d\"", step, status)
	}
}
