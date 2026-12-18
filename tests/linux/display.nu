# Runs inside the Linux image: starts a virtual X display, a session bus and openbox, then the
# command, a JSON list in DUI_CMD (arguments to a nu script get parsed as nu). Apps running side by
# side each get their own display (with-display), since X shares the clipboard and focus across one.
# With DUI_WAYLAND=1 (linux.nu --wayland) a display is a headless sway instead, and SDL uses Wayland.
def main [] {
	let command = $env.DUI_CMD | from json
	with-display 99 { ^($command | first) ...($command | skip 1) }
}

export def with-display [display: int, body: closure] {
	let wayland_env = $env.DUI_WAYLAND? | default ""
	let use_wayland = $wayland_env == "1"
	if $use_wayland {
		with-wayland $display $body
	} else {
		with-x $display $body
	}
}

def with-x [display: int, body: closure] {
	mkdir $env.XDG_RUNTIME_DIR
	^chmod 700 $env.XDG_RUNTIME_DIR
	let xvfb_pid = ^sh -c $"Xvfb :($display) -screen 0 1920x1200x24 -nolisten tcp > /tmp/xvfb-($display).log 2>&1 & echo $!" | str trim
	$env.DISPLAY = $":($display)"
	wait-for "Xvfb" {|| (do -i { ^xdpyinfo } | complete).exit_code == 0 }
	$env.DBUS_SESSION_BUS_ADDRESS = ^dbus-daemon --session --fork --print-address --nopidfile | str trim
	# An app that maps a window while openbox is still starting never gets its first frame.
	let ready_file = $"/tmp/wm-ready-($display)"
	let wm_pid = ^sh -c $"openbox --startup 'touch ($ready_file)' > /tmp/openbox-($display).log 2>&1 & echo $!" | str trim
	wait-for "openbox" {|| $ready_file | path exists }
	try {
		do $body
	} finally {
		^kill $wm_pid $xvfb_pid
		rm -f $ready_file
	}
}

# sway on wlroots' headless backend has a seat but no input devices; wayland.nu's helpers add
# virtual ones. Each display gets its own runtime dir, so its socket and clients stay apart.
def with-wayland [display: int, body: closure] {
	$env.XDG_RUNTIME_DIR = $"/tmp/xdg-($display)"
	mkdir $env.XDG_RUNTIME_DIR
	^chmod 700 $env.XDG_RUNTIME_DIR
	$env.DBUS_SESSION_BUS_ADDRESS = ^dbus-daemon --session --fork --print-address --nopidfile | str trim
	let ready_file = $"/tmp/wm-ready-($display)"
	rm -f $ready_file
	let wm_pid = with-env {WLR_BACKENDS: headless, WLR_LIBINPUT_NO_DEVICES: "1", WLR_RENDERER: pixman, DUI_WM_READY: $ready_file} {
		^sh -c $"sway -c /dui/tests/linux/sway.conf > /tmp/sway-($display).log 2>&1 & echo $!" | str trim
	}
	wait-for "sway" {|| ($ready_file | path exists) and (open --raw $ready_file | str trim) != "" }
	$env.WAYLAND_DISPLAY = open --raw $ready_file | str trim
	$env.SWAYSOCK = glob $"($env.XDG_RUNTIME_DIR)/sway-ipc.*.sock" | first
	$env.SDL_VIDEO_DRIVER = "wayland"
	hide-env -i DISPLAY
	try {
		do $body
	} finally {
		^kill $wm_pid
		rm -f $ready_file
	}
}

def wait-for [what: string, condition: closure] {
	for _ in 1..200 {
		if (do $condition) { return }

		sleep 50ms
	}
	error make {msg: $"timed out waiting for ($what)"}
}
