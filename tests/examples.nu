#!/usr/bin/env nu
# Builds the examples and takes a shot of each from a hidden test run. On Linux (tests/linux) it
# also runs each as a user would, on its own X display with a window manager (a Wayland compositor
# under linux.nu --wayland), and captures the screen; on Windows (tests/windows, on the desktop)
# one at a time on the VM's screen. Shots land in build/examples, or build/linux/examples on Linux,
# build/windows/examples on Windows.
#   tests/examples.nu            every example
#   tests/examples.nu t3 menus   some

use linux/display.nu with-display

const EXAMPLES = [gallery t3 7guis canvas todo styles boxes buttons fields menus reorder layers focus a11y gpu transforms]

def main [...names: string] {
	cd ($env.FILE_PWD | path join ..)
	let os = match $nu.os-info.name { "macos" => "mac", "windows" => "windows", _ => "linux" }
	let mac = $os == "mac"
	let bin = if $mac { "./build/examples" } else { $"./build/($os)/examples" }
	let ext = if $os == "windows" { ".exe" } else { "" }
	mkdir $bin
	let libs = $env.DUI? | default (if $mac { "-collection:libs=build/dist" } else { "-collection:libs=." }) | split row " "
	let names = if ($names | is-empty) { $EXAMPLES } else { $names }
	let results = $names | enumerate | par-each {|e|
		let name = $e.item
		let exe = $"($bin)/($name)($ext)"
		let res = ^odin build $"examples/($name)" $"-out:($exe)" -o:minimal -use-separate-modules -define:DUI_TEST=true ...$libs | complete
		if $res.exit_code != 0 {
			return {name: $name, at: $e.index, ok: false, why: $"build failed:\n($res.stderr)"}
		}
		let run = {|| run-example $exe $bin $name $os }
		let why = if $os == "linux" { with-display (200 + $e.index) $run } else { do $run }
		{name: $name, at: $e.index, ok: ($why == ""), why: $why}
	} | sort-by at
	# Windows has one screen, so the runs a user would see take turns.
	let results = if $os != "windows" { $results } else {
		$results | each {|r|
			if not $r.ok { return $r }
			let shown = try {
				^$nu.current-exe tests/windows/screen.nu $"($bin)/($r.name)-screen.png" --app $"($bin)/($r.name)($ext)" --wait 30sec
				""
			} catch {|e| $"shown run: ($e.msg)" }
			$r | merge {ok: ($shown == ""), why: $shown}
		}
	}
	for r in $results {
		if $r.ok { print $"ok   ($r.name)" } else { print $"FAIL ($r.name): ($r.why)" }
	}
	print $"shots in ($bin)"
	if ($results | any { not $in.ok }) { exit 1 }
}

# Returns why it failed, or "".
def run-example [exe: string, bin: string, name: string, os: string]: nothing -> string {
	let shot = $"($bin)/($name).png"
	rm -f $shot
	let res = ^$exe $"--dui-do=idle;wait:500;shot:($shot)" | complete
	if $res.exit_code != 0 or not ($shot | path exists) {
		return $"scripted run exited ($res.exit_code), no shot:\n($res.stdout)($res.stderr)"
	}
	if $os != "linux" { return "" }

	let log = $"($bin)/($name).log"
	let pid = ^sh -c $"($exe) > ($log) 2>&1 & echo $!" | str trim
	sleep 4sec
	if (^sh -c $"kill -0 ($pid) 2>/dev/null" | complete).exit_code != 0 {
		return $"quit on its own:\n(open --raw $log)"
	}
	if "WAYLAND_DISPLAY" in $env {
		^grim $"($bin)/($name)-wayland.png"
	} else {
		^import -window root $"($bin)/($name)-x11.png"
	}
	^kill $pid
	""
}
