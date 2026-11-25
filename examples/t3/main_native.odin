#+build !js
package t3

import "core:os"
import "libs:doui"

main :: proc() {
	state: State
	state_init(&state)

	config := doui.Config {
		title       = "T3 Code",
		size        = {1400, 900},
		theme       = doui.theme_dark(),
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}

	exit_code := doui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
