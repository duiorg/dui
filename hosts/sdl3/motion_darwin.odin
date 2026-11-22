#+build darwin
package doui_sdl3

import AK "vendor:darwin/AppKit"

system_reduce_motion :: proc() -> bool {
	workspace := AK.Workspace.sharedWorkspace()
	if workspace == nil {
		return false
	}
	return workspace->accessibilityDisplayShouldReduceMotion()
}
