#+build !js
package t3

import "core:os"
import "libs:dui"

main :: proc() {
	state: State
	state_init(&state)

	config := dui.Config {
		title       = "T3 Code",
		size        = {1400, 900},
		styles      = t3_styles(),
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}

	exit_code := dui.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
