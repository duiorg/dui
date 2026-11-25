#+build !js
package sevenguis

import "core:os"
import "libs:doui"

main :: proc() {
	state: State
	state_init(&state)

	config := doui.Config {
		title       = "7GUIs",
		size        = {1000, 680},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
		theme       = doui.theme_light(),
	}

	exit_code := doui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
