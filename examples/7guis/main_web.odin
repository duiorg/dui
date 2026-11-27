#+build js
package sevenguis

import "libs:dui"

state: State

main :: proc() {
	state_init(&state)

	config := dui.Config {
		title       = "7GUIs",
		font        = "fonts/Inter-Regular.ttf",
		font_medium = "fonts/Inter-Medium.ttf",
		font_bold   = "fonts/Inter-SemiBold.ttf",
	}

	dui.run(config, app, &state)
}
