# Runs inside the Linux image: starts a virtual X display, a session bus and openbox, then the
# command, a JSON list in DUI_CMD (arguments to a nu script get parsed as nu). Apps running side by
# side each get their own display (with-display), since X shares the clipboard and focus across one.
def main [] {
	let cmd = $env.DUI_CMD | from json
	with-display 99 { ^($cmd | first) ...($cmd | skip 1) }
}

export def with-display [num: int, body: closure] {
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

def wait-for [what: string, check: closure] {
	for _ in 1..200 {
		if (do $check) { return }
		sleep 50ms
	}
	error make {msg: $"timed out waiting for ($what)"}
}
