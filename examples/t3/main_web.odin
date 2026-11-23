#+build js
package t3

import host "../../hosts/web"

state: State

main :: proc() {
	state_init(&state)

	config := host.Config {
		title       = "T3 Code",
		dark        = true,
		font        = "fonts/Inter-Regular.ttf",
		font_medium = "fonts/Inter-Medium.ttf",
		font_bold   = "fonts/Inter-SemiBold.ttf",
	}

	host.run(config, app, &state)
}
