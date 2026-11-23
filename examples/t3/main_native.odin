#+build !js
package t3

import host "../../hosts/sdl3"
import "core:os"

main :: proc() {
	state: State
	state_init(&state)

	config := host.Config {
		title       = "T3 Code",
		size        = {1400, 900},
		dark        = true,
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}

	exit_code := host.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
