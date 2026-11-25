#+build js
package canvas

import "libs:doui"

state: State

main :: proc() {
	state_init(&state)

	config := doui.Config {
		title       = "Canvas",
		font        = "fonts/Inter-Regular.ttf",
		font_medium = "fonts/Inter-Medium.ttf",
		font_bold   = "fonts/Inter-SemiBold.ttf",
		theme       = doui.theme_light(),
	}

	doui.run(config, app, &state)
}
