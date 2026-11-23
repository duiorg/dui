#+build js
package sevenguis

import host "../../hosts/web"

state: State

main :: proc() {
	state_init(&state)

	config := host.Config {
		title       = "7GUIs",
		font        = "fonts/Inter-Regular.ttf",
		font_medium = "fonts/Inter-Medium.ttf",
		font_bold   = "fonts/Inter-SemiBold.ttf",
	}

	host.run(config, app, &state)
}
