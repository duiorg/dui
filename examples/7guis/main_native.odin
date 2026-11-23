#+build !js
package sevenguis

import host "../../hosts/sdl3"
import "core:os"

main :: proc() {
	state: State
	state_init(&state)

	config := host.Config {
		title       = "7GUIs",
		size        = {1000, 680},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
	}

	exit_code := host.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
