package settings_probe

import "core:fmt"
import "core:os"
import "core:strings"
import "libs:dui"

// Prints the OS settings dui sees, again each time they change, for tests/windows/os.nu to change
// them in Windows and read them back.

State :: struct {
	last: string,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	s := ui.system
	line := fmt.tprintf(
		"settings dark=%v reduced_motion=%v accent=%s forced_colors=%v reduce_transparency=%v caret_blink=%.3f double_click=%.3f scrollbars_auto_hide=%v",
		ui.prefers_dark,
		ui.prefers_reduced_motion,
		dui.ACCENT_NAMES[s.accent],
		s.forced_colors,
		s.reduce_transparency,
		s.caret_blink,
		s.double_click,
		s.scrollbars_auto_hide,
	)
	if line != state.last {
		fmt.println(line)
		delete(state.last)
		state.last = strings.clone(line)
	}
	dui.text(ui, line)
}

main :: proc() {
	state: State
	os.exit(dui.run({title = "settings probe", size = {900, 120}}, app, &state))
}
