# Runs inside the Linux image: starts a virtual X display, a session bus and openbox, then the
# command, a JSON list in DUI_CMD (arguments to a nu script get parsed as nu). Apps running side by
# side each get their own display (with-display), since X shares the clipboard and focus across one.
# With DUI_WAYLAND=1 (linux.nu --wayland) a display is a headless sway instead, and SDL uses Wayland.
def main [] {
	let cmd = $env.DUI_CMD | from json
	with-display 99 { ^($cmd | first) ...($cmd | skip 1) }
}

export def with-display [num: int, body: closure] {
	if ($env.DUI_WAYLAND? | default "") == "1" { with-wayland $num $body } else { with-x $num $body }
}

def with-x [num: int, body: closure] {
	mkdir $env.XDG_RUNTIME_DIR
	^chmod 700 $env.XDG_RUNTIME_DIR
	let xvfb = ^sh -c $"Xvfb :($num) -screen 0 1920x1200x24 -nolisten tcp > /tmp/xvfb-($num).log 2>&1 & echo $!" | str trim
	$env.DISPLAY = $":($num)"
	wait-for "Xvfb" {|| (do -i { ^xdpyinfo } | complete).exit_code == 0 }
	$env.DBUS_SESSION_BUS_ADDRESS = ^dbus-daemon --session --fork --print-address --nopidfile | str trim
	# An app that maps a window while openbox is still starting never gets its first frame.
	let ready = $"/tmp/wm-ready-($num)"
	let wm = ^sh -c $"openbox --startup 'touch ($ready)' > /tmp/openbox-($num).log 2>&1 & echo $!" | str trim
	wait-for "openbox" {|| $ready | path exists }
	try {
		do $body
	} finally {
		^kill $wm $xvfb
		rm -f $ready
	}
}

# sway on wlroots' headless backend has a seat but no input devices; wayland.nu's helpers add
# virtual ones. Each display gets its own runtime dir, so its socket and clients stay apart.
def with-wayland [num: int, body: closure] {
	$env.XDG_RUNTIME_DIR = $"/tmp/xdg-($num)"
	mkdir $env.XDG_RUNTIME_DIR
	^chmod 700 $env.XDG_RUNTIME_DIR
	$env.DBUS_SESSION_BUS_ADDRESS = ^dbus-daemon --session --fork --print-address --nopidfile | str trim
	let ready = $"/tmp/wm-ready-($num)"
	rm -f $ready
	let wm = with-env {WLR_BACKENDS: headless, WLR_LIBINPUT_NO_DEVICES: "1", WLR_RENDERER: pixman, DUI_WM_READY: $ready} {
		^sh -c $"sway -c /dui/tests/linux/sway.conf > /tmp/sway-($num).log 2>&1 & echo $!" | str trim
	}
	wait-for "sway" {|| ($ready | path exists) and (open --raw $ready | str trim) != "" }
	$env.WAYLAND_DISPLAY = open --raw $ready | str trim
	$env.SWAYSOCK = glob $"($env.XDG_RUNTIME_DIR)/sway-ipc.*.sock" | first
	$env.SDL_VIDEO_DRIVER = "wayland"
	hide-env -i DISPLAY
	try {
		do $body
	} finally {
		^kill $wm
		rm -f $ready
	}
}

def wait-for [what: string, check: closure] {
	for _ in 1..200 {
		if (do $check) { return }
		sleep 50ms
	}
	error make {msg: $"timed out waiting for ($what)"}
}
