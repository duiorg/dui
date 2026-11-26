#+build js
package t3

import "libs:doui"

state: State

main :: proc() {
	state_init(&state)

	config := doui.Config {
		title       = "T3 Code",
		styles      = t3_styles(),
		font        = "fonts/Inter-Regular.ttf",
		font_medium = "fonts/Inter-Medium.ttf",
		font_bold   = "fonts/Inter-SemiBold.ttf",
	}

	doui.run(config, app, &state)
}
