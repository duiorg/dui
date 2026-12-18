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
	let bin = if $mac {
		"./build/examples"
	} else {
		$"./build/($os)/examples"
	}
	let ext = if $os == "windows" {
		".exe"
	} else {
		""
	}
	mkdir $bin
	let default_libs = if $mac {
		"-collection:libs=build/dist"
	} else {
		"-collection:libs=."
	}
	let lib_source = $env.DUI? | default $default_libs
	let libs = $lib_source | split row " "
	let names = if ($names | is-empty) {
		$EXAMPLES
	} else {
		$names
	}
	let results = $names
		| enumerate
		| par-each {|entry|
			let name = $entry.item
			let exe = $"($bin)/($name)($ext)"
			let odin_flags = [
				$"-out:($exe)"
				"-o:minimal"
				"-use-separate-modules"
				"-define:DUI_TEST=true"
				...$libs
			]
			let result = ^odin build $"examples/($name)" ...$odin_flags | complete
			if $result.exit_code != 0 {
				return {name: $name, at: $entry.index, ok: false, why: $"build failed:\n($result.stderr)"}
			}
			let run = {|| run-example $exe $bin $name $os }
			let why = if $os == "linux" {
				with-display (200 + $entry.index) $run
			} else {
				do $run
			}
			{name: $name, at: $entry.index, ok: ($why == ""), why: $why}
		}
		| sort-by at
	# Windows has one screen, so the runs a user would see take turns.
	let results = if $os != "windows" {
		$results
	} else {
		$results | each {|result|
			if not $result.ok { return $result }

			let shown_result = try {
				let screen_flags = [
					$"($bin)/($result.name)-screen.png"
					"--app"
					$"($bin)/($result.name)($ext)"
					"--wait"
					"30sec"
				]
				^$nu.current-exe tests/windows/screen.nu ...$screen_flags
				""
			} catch {|error| $"shown run: ($error.msg)" }
			$result | merge {ok: ($shown_result == ""), why: $shown_result}
		}
	}
	for result in $results {
		if $result.ok {
			print $"ok   ($result.name)"
		} else {
			print $"FAIL ($result.name): ($result.why)"
		}
	}
	print $"shots in ($bin)"
	if ($results | any { not $in.ok }) { exit 1 }
}

# Returns why it failed, or "".
def run-example [exe: string, bin: string, name: string, os: string]: nothing -> string {
	let shot = $"($bin)/($name).png"
	rm -f $shot
	let result = ^$exe $"--dui-do=idle;wait:500;shot:($shot)" | complete
	if $result.exit_code != 0 or not ($shot | path exists) {
		return $"scripted run exited ($result.exit_code), no shot:\n($result.stdout)($result.stderr)"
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
