#!/usr/bin/env nu
# Runs each behaviour with SDL events. Eligible scripts use dummy video and the normal CPU text shaper.
# Filters match ID prefixes: `tests/behaviours.nu TK-00 FO`. Results land in build/behaviours, or
# build/linux/behaviours on Linux, where rendered batches get their own display (linux/display.nu), or
# build/windows/behaviours on Windows, run on the desktop (windows/test.nu behaviours).

use linux/display.nu with-display
use script-results.nu script-complete
use apps/build.nu build-apps

def main [
	...filters: string
	--file: string # only this file, e.g. tk-001
	--threads: int = 12
	--clock: string = "virtual" # virtual: waits and animations take no real time; real: as a user sees them. An item's clock wins
	--verbose # print passes too
	--list # print the items without running them
	--build-only # build the apps, then stop (tests/mac/vm.nu runs them in a VM)
	--using: string # only tests that use this step, e.g. press
	--steps # list the steps the tests use that dui/sdl_script.odin lacks, by how many tests need them
	--all-platforms # also run the Windows checks, and on macOS the Linux ones
	--changed # only new or edited items, those whose app or dui changed, and those that didn't pass last time
	--rendered # force native windows and GPU painting, including the headless candidates
	--headless-only # select just the scripts that can run without a display or GPU
	--fresh # every test in its own process, as the reference for the served runs
	--vm # in tests/mac/vm.nu's VM: items marked not_vm count apart instead of running
	--shard: string # "2/4": the second of four equal parts, for machines that run them side by side
] {
	cd ($env.FILE_PWD | path join ..)
	let os = match $nu.os-info.name { "macos" => "mac", "windows" => "windows", _ => "linux" }
	let out = if $os == "mac" {
		"build/behaviours"
	} else {
		$"build/($os)/behaviours"
	}
	mkdir $"($out)/logs" $"($out)/serve"

	let files = glob tests/behaviours/*.nu
		| sort
		| where {|path|
			let stem = $path
				| path parse
				| get stem
			$file == null or $stem == $file
		}
	let all = $files
		| par-each {|file|
			^nu -n -c $"use '($file)' items; items | to json"
				| from json
				| each { insert file ($file | path basename) }
		}
		| flatten
		| sort-by id
	let dupes = $all
		| group-by id
		| items {|id, group| {id: $id, count: ($group | length)} }
		| where count > 1
		| get id
	if ($dupes | is-not-empty) {
		print $"duplicate ids: ($dupes | str join ', ')"
		exit 2
	}
	# Platform rules a run checks: macOS's everywhere, Linux's or Windows' on those too, all with
	# --all-platforms.
	let keep = if $all_platforms {
		[mac windows linux]
	} else if $os != "mac" {
		[mac $os]
	} else {
		[mac]
	}
	let all = $all | each {|item| not-os-sections $item $os }
	let all = if $all_platforms {
		$all | reject -o later
	} else {
		$all | each {|item| platform-sections $item $keep }
	}
	let picked = $all
		| where {|item| ($filters | is-empty) or ($filters | any {|filter| $item.id | str starts-with $filter }) }
		| where {|item|
			let steps = $item.steps? | default ""
			let uses = $steps
				| split row ";"
				| any {|step|
					let name = $step
						| str trim
						| split row ":"
						| first
					$name == $using
				}
			$using == null or $uses
		}
	let picked = if $shard == null {
		$picked
	} else {
		let parts = $shard
			| split row "/"
			| into int
		$picked
			| enumerate
			| where {|entry| $entry.index mod $parts.1 == $parts.0 - 1 }
			| get item
	}
	if $list and not $headless_only {
		return ($picked | select id rule file)
	}

	if $steps {
		return (missing-steps $picked)
	}

	let later = $picked
		| where { $in.later? != null }
		| each {|item| {id: $item.id, status: "later", checks: 0, fails: [], rule: $item.rule, file: $item.file} }
	let picked = $picked | where { $in.later? == null }
	# Items about one OS's own features (only: mac, or a .app bundle) count apart on the other.
	let other = $picked
		| where { (item-os $in) not-in [null $os] }
		| each {|item| {id: $item.id, status: "other", checks: 0, fails: [], rule: $item.rule, file: $item.file} }
	let picked = $picked | where { (item-os $in) in [null $os] }
	let not_vm = if $vm {
		$picked
			| where { $in.not_vm? != null }
			| each {|item| {id: $item.id, status: "not-vm", checks: 0, fails: [], rule: $item.rule, file: $item.file} }
	} else {
		[]
	}
	let picked = if $vm {
		$picked | where { $in.not_vm? == null }
	} else {
		$picked
	}
	# Under Wayland (tests/linux/linux.nu --wayland) a client can't place its windows or learn that
	# they're minimized; items that need that count apart.
	let wayland_setting = $env.DUI_WAYLAND? | default ""
	let wayland = $wayland_setting == "1"
	let not_wayland = if $wayland {
		$picked
			| where { $in.not_wayland? != null }
			| each {|item| {id: $item.id, status: "not-wayland", checks: 0, fails: [], rule: $item.rule, file: $item.file} }
	} else {
		[]
	}
	let picked = if $wayland {
		$picked | where { $in.not_wayland? == null }
	} else {
		$picked
	}
	let runnable = $picked | where {|item|
		let steps = $item.steps? | default ""
		$steps != ""
	}
	let allowed = open --raw dui/sdl_script_no_gpu.txt | split row --regex '\s+'
	let runnable = $runnable | each {|item|
		let eligible = can-run-headless $item $clock $allowed
		if $headless_only and not $eligible { return null }

		let mode = if $eligible and not $rendered {
			"headless"
		} else {
			"rendered"
		}
		$item | insert mode $mode
	}
	if $list { return ($runnable | select id rule file) }

	if $headless_only and ($runnable | is-empty) {
		print -e "No headless behaviours matched"
		exit 1
	}
	let selected = $runnable | get id
	let bin = build-apps
	if $bin == "" { exit 1 }

	if $build_only { return }

	let dui_dir = if $os == "mac" {
		"build/dist/dui"
	} else {
		"dui"
	}
	let dui_sum = sources-sum $dui_dir
	let app_sums = $runnable
		| each { app-of $in }
		| uniq
		| reduce -f {} {|app, sums| $sums | insert $app (sources-sum (app-dir $app)) }
	let runnable = $runnable | each {|item|
		let item_json = $item
			| reject file
			| to json -r
		let fresh_flag = $fresh | into string
		let app_sum = $app_sums | get (app-of $item)
		let key_source = [$item_json $clock $fresh_flag $dui_sum $app_sum] | str join
		let key = $key_source | hash md5
		$item | insert key $key
	}
	let last = if ($"($out)/results.json" | path exists) {
		open $"($out)/results.json"
	} else {
		[]
	}
	let runnable = if $changed {
		let passed = $last
			| where status == "pass"
			| each {|result|
				let key = $result.key? | default ''
				$"($result.id) ($key)"
			}
		$runnable | where { $"($in.id) ($in.key)" not-in $passed }
	} else {
		$runnable
	}
	# Longest first, by the last run's times, so a slow one doesn't start last.
	let times = if ($"($out)/times.json" | path exists) {
		open $"($out)/times.json"
	} else {
		{}
	}
	let runnable = $runnable | sort-by -r {|item|
		let time = $times
			| get -o $item.id
			| default 1000
		$time
	}
	let bundled = $runnable
		| where { $in.bundle? == true }
		| each { app-of $in }
		| uniq
		| each {|app| {app: $app, bin: (bundle $out $app $bin)} }
	let named_bins = if $os == "mac" {
		$runnable
			| where { $in.bundle? != true and (needs-named $in) }
			| each { app-of $in }
			| uniq
			| reduce -f {} {|app, bins| $bins | insert $app (named $out $app $bin) }
	} else {
		{}
	}
	let bin_for = {|item|
		let app = app-of $item
		if $item.bundle? == true {
			$bundled
				| where app == $app
				| get bin.0
		} else if (needs-named $item) and ($app in $named_bins) {
			$named_bins | get $app
		} else {
			$bin
		}
	}

	# Tests that show the window share the OS's front app, focus and Spaces: one in full screen moves
	# the desktop to its own Space, where others' minimise and restore get lost. So they run one at a
	# time, beside the rest. The rest run many to a process (see Serve in tests/behaviours/README.md),
	# unless --fresh.
	let free = $runnable | where { $in.bundle? != true }
	let window = $free | where { shows-window $in }
	# Windows has one clipboard for the whole session, so the tests that may use it take turns.
	let clip = if $os == "windows" {
		$free | where { not (shows-window $in) and (uses-clipboard $in) }
	} else {
		[]
	}
	let clip_ids = $clip | each { $in.id }
	let rest = $free | where { not (shows-window $in) and $in.id not-in $clip_ids }
	let plan = {|items: list, threads: int|
		if $fresh {
			$items | each {|item| {items: [$item], serve: false} }
		} else {
			let served = $items | where { servable $in }
			let alone = $items
				| where { not (servable $in) }
				| each {|item|
					let time = $times
						| get -o $item.id
						| default 1000
					{items: [$item], serve: false, est: $time}
				}
			batches $served $times $threads
				| append $alone
				| sort-by -r est
		}
	}
	let clip_lanes = if ($clip | is-empty) {
		[]
	} else {
		[{threads: 1, jobs: (do $plan $clip 1)}]
	}
	let lanes = [
		{threads: 1, jobs: ($window | each {|item| {items: [$item], serve: false} })}
		{threads: $threads, jobs: (do $plan $rest $threads)}
	]
		| append $clip_lanes
	let results = $lanes
		| enumerate
		| par-each --threads ($lanes | length) {|lane|
			$lane.item.jobs
				| enumerate
				| par-each --threads $lane.item.threads {|entry|
					let job = $entry.item
					let run = {||
						if $job.serve {
							run-batch $out $job.items $clock $bin
						} else {
							[(run-one $out $job.items.0 $clock (do $bin_for $job.items.0))]
						}
					}
					if $os == "linux" and $job.items.0.mode == "rendered" {
						let display = 100 + $lane.index * 1000 + $entry.index
						with-display $display $run
					} else {
						do $run
					}
				}
				| flatten
		}
		| flatten
	# A bundle's tests share its OS state, like its delivered notifications, so they run in turn.
	let bundled_results = $runnable
		| where { $in.bundle? == true }
		| each {|item|
			run-one $out $item $clock (do $bin_for $item)
		}
	let results = $results | append $bundled_results
	# A failure gets one more run at the end with nothing beside it, and a pass there counts as flaky:
	# a busy machine still sometimes beats AppKit or a real-clock limit.
	let results = $results | each {|result|
		if $result.status != "fail" { return $result }

		let item = $runnable
			| where id == $result.id
			| first
		let retry = run-one $out $item $clock (do $bin_for $item)
		if $retry.status == "pass" {
			$retry
				| merge {flaky: $result.fails}
				| merge ($result | select -o served served_fails)
		} else {
			$retry
		}
	}
	$bundled
		| each {|item| unbundle $item.bin }
		| ignore
	let manual = $picked
		| where {|item|
			let steps = $item.steps? | default ""
			$steps == ""
		}
		| each {|item| {id: $item.id, status: "manual", checks: 0, fails: [], rule: $item.rule, file: $item.file} }
	let results = $results
		| append $manual
		| append $later
		| append $other
		| append $not_vm
		| append $not_wayland
		| sort-by id
	# Items left out by --changed keep their last result.
	let results = if $changed {
		let ran = $results | get id
		$results
			| append ($last | where {|result| $result.id not-in $ran and $result.id in $selected })
			| sort-by id
	} else {
		$results
	}
	let headless = $results
		| where mode? == headless
		| length
	print $"($headless) headless, ($results | where mode? == rendered | length) rendered"
	$results
		| to json
		| save -f $"($out)/results.json"
	let ran = $results
		| where ms? != null
		| select id ms
	if ($ran | is-not-empty) {
		$times
			| merge ($ran | transpose -r -d)
			| save -f $"($out)/times.json"
	}

	for result in ($results | where served? in ["fail" "unfinished"]) {
		print $"($result.id) failed or didn't finish in a shared process; alone it gave ($result.status)"
	}
	for result in ($results | where flaky? != null) {
		print $"($result.id) failed, then passed alone at the end: ($result.flaky | first 1 | str join)"
	}
	for result in ($results | where status == "fail") {
		print $"FAIL ($result.id) ($result.rule)"
		$result.fails
			| first 3
			| each { print $"  ($in)" }
			| ignore
	}
	if $verbose {
		$results
			| where status == "pass"
			| each {|result| print $"pass ($result.id) \(($result.checks) checks\)" }
			| ignore
	}
	print ""
	let summary = $results
		| group-by { $in.id | str substring 0..1 }
		| items {|area, group| {
			area: $area
			pass: ($group
				| where status == "pass"
				| length)
			fail: ($group
				| where status == "fail"
				| length)
			manual: ($group
				| where status == "manual"
				| length)
			later: ($group
				| where status == "later"
				| length)
			other_os: ($group
				| where status == "other"
				| length)
			not_vm: ($group
				| where status == "not-vm"
				| length)
			not_wayland: ($group
				| where status == "not-wayland"
				| length)
			flaky: ($group
				| where flaky? != null
				| length)
		} }
	print ($summary | table)
	let failed = $results
		| where status == "fail"
		| length
	print $"($results | where status == 'pass' | length) passed, ($failed) failed, ($manual | length) manual, ($later | length) later, ($other | length) for the other OS, ($not_vm | length) not in the VM, ($not_wayland | length) not on Wayland, ($results | where flaky? != null | length) flaky; details in ($out)/results.json"
	if $failed > 0 { exit 1 }
}

# Drops the steps that run under a platform's rules the run doesn't check, from its platform: step to
# the next kept one. An item marked later runs once it has steps for a kept platform other than
# macOS; one left with no checks waits as later.
def platform-sections [item: record, keep: list<string>]: nothing -> record {
	let steps = $item.steps? | default ""
	let platform_name = {|platform|
		if $platform == "win" {
			"windows"
		} else {
			$platform
		}
	}
	let others = $keep | where $it != mac
	let item = if $item.later? != null and ($others | any {|platform| $steps =~ $"platform:($platform)\\b" }) {
		$item | reject later
	} else {
		$item
	}
	if ($item.later? != null) or not ($steps | str contains "platform:") {
		return $item
	}

	let kept = $steps
		| split row ";"
		| reduce -f {on: true, out: []} {|step_text, state|
			let step = $step_text | str trim
			if ($step | str starts-with "platform:") {
				let on = (do $platform_name ($step | str substring 9..)) in $keep
				let out_steps = if $on {
					$state.out | append $step_text
				} else {
					$state.out
				}
				{on: $on, out: $out_steps}
			} else if $state.on {
				{on: true, out: ($state.out | append $step_text)}
			} else {
				$state
			}
		}
		| get out
	if not ($kept | any { str trim | $in starts-with "expect" or $in starts-with "audit:" }) {
		return ($item | insert later $"Only checks platforms this run leaves out \(($keep | str join ', ') kept\)")
	}
	$item | update steps ($kept | str join ";")
}

# Drops the steps from a platform:!os step to the next platform: step when the run is on that OS,
# and the marker itself everywhere: what holds on every OS but one, whose own section says what it
# does instead. The rules in force don't change.
def not-os-sections [item: record, os: string]: nothing -> record {
	let steps = $item.steps? | default ""
	if not ($steps | str contains "platform:!") { return $item }

	let kept = $steps
		| split row ";"
		| reduce -f {on: true, out: []} {|step_text, state|
			let step = $step_text | str trim
			if ($step | str starts-with "platform:!") {
				{on: (($step | str substring 10..) != $os), out: $state.out}
			} else if ($step | str starts-with "platform:") {
				{on: true, out: ($state.out | append $step_text)}
			} else if $state.on {
				{on: true, out: ($state.out | append $step_text)}
			} else {
				$state
			}
		}
		| get out
	$item | update steps ($kept | str join ";")
}

# The OS an item is about, or null for every OS.
def item-os [item: record]: nothing -> any {
	if $item.bundle? == true {
		"mac"
	} else {
		$item.only?
	}
}

# Whether the app shows its window for these steps, as script_app_shows_window in dui/sdl_script_app.odin decides.
def shows-window [item: record]: nothing -> bool {
	$item.steps =~ '(^|;)\s*(window:(?!blur|focus)|resizelive|expect-window-state|expect-window-pos|expect-window-on-screen|expect-key-window|app:|dock:|menu:|expect-menu-item|expect-ax-attr:window\|AXMain|ax-watch:AX(Focused|Main)WindowChanged)'
}

# Whether the steps may touch the clipboard: its steps, the copy and paste keys, or a Copy or Paste menu item.
def uses-clipboard [item: record]: nothing -> bool {
	# The paste: step injects an SDL text event directly.
	$item.steps =~ '(?i)clip|pasteboard|\+(c|x|v|insert|delete)\b|\b(copy|cut|paste(?!:))'
}

# Only known UI steps can skip the desktop. An app can still need painting
# (e.g. for intrinsic image sizes) even when its script never reads pixels.
def can-run-headless [item: record, clock: string, allowed: list<string>]: nothing -> bool {
	let mode = $item.clock? | default $clock
	let item_os = item-os $item
	if $mode != "virtual" or $item_os != null or not (servable $item) {
		return false
	}

	if $item.rendered? == true { return false }

	$item.steps
		| split row ";"
		| all {|step|
			let name = $step
				| str trim
				| split row ":"
				| first
			$name in $allowed
		}
}

def missing-steps [items: list]: nothing -> table {
	let known = open --raw dui/sdl_script.odin
		| lines
		| skip until { $in starts-with "script_step ::" }
		| take until { $in == "}" }
		| where { $in starts-with "\tcase \"" }
		| each { parse -r '"([a-z0-9-]+)"' | get capture0 }
		| flatten
		| append (
			glob dui/sdl_script_*.odin
				| each {|file|
					open --raw $file
						| lines
						| where { $in =~ '^\t+case "' }
						| each { parse -r '"([a-z0-9-]+)"' | get capture0 }
						| flatten
				}
				| flatten
		)
	$items
		| where {|item|
			let steps = $item.steps? | default ""
			$steps != ""
		}
		| each {|item|
			$item.steps
				| split row ";"
				| each {|part|
					$part
						| str trim
						| split row ":"
						| first
				}
				| where { $in != "" and $in not-in $known }
				| uniq
				| each {|step| {step: $step, id: $item.id} }
		}
		| flatten
		| group-by step
		| items {|step, group|
			let count = $group | length
			let ids = $group
				| get id
				| first 6
				| str join " "
			{step: $step, tests: $count, ids: $ids}
		}
		| sort-by tests --reverse
}

def app-of [item: record]: nothing -> string {
	$item.app? | default "gallery"
}

# Tests that inspect macOS's App menu (About/Hide/Quit <app>) expect the executable name to match the app.
def needs-named [item: record]: nothing -> bool {
	$item.steps =~ '(^|;)\s*(menu|expect-menu-item):App\|'
}

def named [out: string, app: string, bin: string]: nothing -> string {
	mkdir $"($out)/bin"
	let copy = $"($out)/bin/($app)"
	^cp -f $bin $copy
	$copy
}

def app-dir [app: string]: nothing -> string {
	if ($"examples/($app)" | path exists) {
		$"examples/($app)"
	} else {
		$"tests/behaviours/apps/($app)"
	}
}

def sources-sum [dir: string]: nothing -> string {
	let text = glob $"($dir)/**/*.{odin,txt,json}"
		| sort
		| each { open --raw $in | hash md5 }
	let libs = glob $"($dir)/**/*.{a,lib}"
		| sort
		| each {|file|
			let info = (ls $file).0
			$"($file):($info.size):($info.modified)"
		}
	$text ++ $libs
		| str join
		| hash md5
}

const LSREGISTER = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

# Wraps the app in a signed .app with the app folder's Info.plist and registers it with Launch
# Services, for tests that need a real bundle (notifications, document types). Returns its binary.
def bundle [out: string, app: string, bin: string]: nothing -> string {
	let src = app-dir $app
	let dir = $"($out)/apps/($app).app" | path expand
	rm -rf $dir
	mkdir $"($dir)/Contents/MacOS"
	# Odin stamps the binary with a minimum macOS newer than this one, which Launch Services refuses.
	^vtool -set-build-version macos 13.0 13.0 -replace -output $"($dir)/Contents/MacOS/($app)" $bin
	let plist = $"($src)/Info.plist"
	if ($plist | path exists) {
		cp $plist $"($dir)/Contents/Info.plist"
	} else {
		$'<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.dui.behaviours.($app)</string>
<key>CFBundleExecutable</key><string>($app)</string>
<key>CFBundleName</key><string>($app)</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
' | save -f $"($dir)/Contents/Info.plist"
	}
	let signed = ^codesign -s - --force $dir | complete
	if $signed.exit_code != 0 {
		print $"signing ($app).app failed:\n($signed.stderr)"
		return ""
	}
	^$LSREGISTER -f $dir
	$"($dir)/Contents/MacOS/($app)"
}

# Unregisters and removes a bundle, so its document types don't linger in Open With.
def unbundle [bin: string] {
	if $bin == "" { return }

	let dir = $bin
		| path dirname
		| path dirname
		| path dirname
	^$LSREGISTER -u $dir
	rm -rf $dir
}

def script-args [item: record, state: string, clock: string]: nothing -> list<string> {
	let size = if ($item.size? | is-not-empty) {
		[$"--dui-size=($item.size)"]
	} else {
		[]
	}
	let mode = if $item.mode == headless {
		["--dui-no-gpu"]
	} else {
		[]
	}
	let item_clock = $item.clock? | default $clock
	[$"--app=(app-of $item)" $"--dui-state=($state)" $"--dui-clock=($item_clock)" ...$size ...$mode]
}

def run-one [out: string, item: record, clock: string, bin: string, --served: record]: nothing -> record {
	let log = $"($out)/logs/($item.id).log"
	let base = {id: $item.id, rule: $item.rule, file: $item.file, mode: $item.mode}
	if $bin == "" {
		return ($base | merge {status: "fail", checks: 0, fails: ["FAIL the app's bundle couldn't be signed"]})
	}
	let state = $"($out)/state/($item.id)"
	if $served == null {
		rm -rf $state
		mkdir $state
	}
	let persisted = $item.steps
		| split row ";"
		| each { str trim }
		| where { str starts-with "expect-clip-persisted:" }
		| each { str substring 22.. }
	let board = $"dui-($item.id)-(random chars -l 8)"
	let clip = if ($persisted | is-not-empty) {
		[$"--dui-pasteboard=($board)"]
	} else {
		[]
	}
	let started = date now
	let result = launch $bin $item.steps [...(script-args $item $state $clock) ...$clip] $served
	let ms = if $served != null {
		$served.ms
	} else {
		(date now) - $started
			| into int
			| $in // 1_000_000
	}
	let after = clip-persisted $board $persisted
	$"($result.stdout)($result.stderr)($after | each { $in + "\n" } | str join)" | save -f $log
	let lines = $result.stdout
		| lines
		| append $after
	let checks = $lines
		| where ($it | str starts-with "ok")
		| length
	mut fails = $lines | where ($it | str starts-with "FAIL")
	if $result.exit_code != 0 and ($fails | is-empty) {
		$fails = [$"FAIL exit code ($result.exit_code)"]
	}
	if $item.mode == headless and ($fails | is-empty) and not (script-complete $lines $checks --no-gpu) {
		$fails = ["FAIL expected a complete script with zero paints"]
	}
	if $checks == 0 and ($fails | is-empty) {
		$fails = ["FAIL no checks ran"]
	}
	let status = if ($fails | is-empty) {
		"pass"
	} else {
		"fail"
	}
	$base | merge {status: $status, checks: $checks, fails: $fails, ms: $ms, key: $item.key}
}

# Steps about the process itself, which a shared process can't give each test: it quits, relaunches
# or is counted, or keeps OS state past the test (AX observers, panels, opened documents).
def servable [item: record]: nothing -> bool {
	(
		$item.clock? != "real"
		and $item.steps !~ '(^|;)\s*(relaunch|kill|expect-app|expect-processes|expect-clip-persisted|ax-watch|open-file|open-url|system|panel|panel-pick)(:|;|$)'
		and $item.steps !~ "[\t\n]"
	)
}

# Packs servable tests by mode into balanced cross-app batches so each worker process loads
# system fonts and shaders once instead of once per app.
def batches [items: list, times: record, threads: int]: nothing -> list {
	if ($items | is-empty) { return [] }

	let estimate = {|item|
		let time = $times
			| get -o $item.id
			| default 20
		$time
	}
	$items
		| group-by { $in.mode }
		| values
		| each {|group|
			let bucket_count = [($group | length) ([$threads 1] | math max)] | math min
			mut buckets = 0..<$bucket_count | each { {items: [], serve: true, est: 0} }
			for item in ($group | sort-by -r $estimate) {
				let ms = do $estimate $item
				let index = $buckets
					| enumerate
					| sort-by { $in.item.est }
					| get 0.index
				let current = $buckets | get $index
				$buckets = $buckets | update $index {
					items: ($current.items | append $item)
					serve: true
					est: ($current.est + $ms)
				}
			}
			# Group same-app tests together inside each bucket so font configs stay warm.
			$buckets
				| where { ($in.items | is-not-empty) }
				| each {|bucket|
					$bucket | update items ($bucket.items | sort-by { app-of $in })
				}
		}
		| flatten
}

# Runs the tests in one process with --dui-serve. A test that fails there, or isn't reached because
# one before it crashed or hung, runs again alone, and that result counts.
def run-batch [out: string, items: list, clock: string, bin: string]: nothing -> list {
	let dir = $"($out)/serve"
	let lines = $items | each {|item|
		let state = $"($out)/state/($item.id)"
		rm -rf $state $"($dir)/($item.id).code"
		mkdir $state
		[$"($dir)/($item.id)" ...(script-args $item $state $clock) $"--dui-do=($item.steps)"] | str join (char tab)
	}
	let batch = $"($dir)/($items.0.id).batch"
	$lines
		| str join (char nl)
		| save -f $batch
	let timeout = ($items | length) * 60 + 60
	limited $timeout $bin $"--app=(app-of $items.0)" $"--dui-serve=($batch)" | ignore
	$items | each {|item|
		let base = $"($dir)/($item.id)"
		if not ($"($base).code" | path exists) {
			return (run-one $out $item $clock $bin | insert served "unfinished")
		}
		let code = open --raw $"($base).code"
			| decode utf-8
			| str trim
			| split row " "
		let first = {
			stdout: (open --raw $"($base).out" | decode utf-8)
			stderr: (open --raw $"($base).err" | decode utf-8)
			exit_code: ($code.0 | into int)
			ms: ($code.1 | into int)
		}
		let result = run-one $out $item $clock $bin --served $first
		if $result.status == "pass" {
			$result | insert served "pass"
		} else {
			run-one $out $item $clock $bin
				| insert served "fail"
				| insert served_fails $result.fails
		}
	}
}

# Checks the pasteboard the app wrote to still holds the text after the app exited, then frees it.
def clip-persisted [board: string, wants: list<string>]: nothing -> list<string> {
	if ($wants | is-empty) { return [] }

	if $nu.os-info.name != macos {
		return ($wants | each { $"FAIL expect-clip-persisted ($in), macOS only" })
	}
	let js = "ObjC.import('AppKit'); var pb = $.NSPasteboard.pasteboardWithName('" + $board + "'); var s = pb.stringForType($.NSPasteboardTypeString); pb.releaseGlobally; s.isNil() ? '' : s.js"
	let got = ^osascript -l JavaScript -e $js | str trim --right --char "\n"
	$wants | each {|want|
		if $got == $want {
			$"ok   expect-clip-persisted ($want)"
		} else {
			$"FAIL expect-clip-persisted ($want), got \"($got)\""
		}
	}
}

# Runs the app, again for each relaunch or kill step with the steps after it. When the app quits by
# itself it prints the steps it didn't run, and the ones about the quit are checked here.
def launch [bin: string, steps: string, args: list<string>, first?: record] {
	mut steps = $steps
	mut stdout = ""
	mut stderr = ""
	# A served run is the first launch.
	mut first = $first
	loop {
		let todo = $steps
		# Long enough for two software-rendered windows on a busy CI machine.
		let result = if $first != null {
			$first
		} else {
			limited 120 $bin ...$args $"--dui-do=($todo)"
		}
		$first = null
		$stdout += $result.stdout
		$stderr += $result.stderr
		let next = $result.stdout
			| lines
			| where { $in =~ '^(relaunch|kill): ' }
			| last 1
		if ($next | is-empty) {
			let rest = $result.stdout
				| lines
				| where { $in starts-with "rest: " }
				| last 1
			if ($rest | is-not-empty) {
				let rest_output = after-exit ($rest.0 | str substring 6..)
					| each { $"($in)\n" }
					| str join
				$stdout += $rest_output
			}
			return {stdout: $stdout, stderr: $stderr, exit_code: $result.exit_code}
		}
		let resumed = $next.0 | str replace -r '^(relaunch|kill): ' ''
		let next_steps = $resumed | default -e "idle"
		$steps = $next_steps
	}
}

# Runs the binary to completion, killed after the seconds. Windows has no perl, so there the run is
# a job the runner kills; its result comes through a file, as job recv would make parallel runs wait
# on each other.
def limited [seconds: int, bin: string, ...args: string]: nothing -> record {
	if $nu.os-info.name != windows {
		return (^perl -e 'alarm shift; exec @ARGV' $seconds $bin ...$args | complete)
	}
	let result_path = $env.TEMP | path join $"dui-run-(random uuid).nuon"
	let job = job spawn {
		^$bin ...$args
			| complete
			| to nuon
			| save -f $result_path
	}
	let deadline = (date now) + ($seconds * 1sec)
	while ($job in (job list | get id)) and (date now) < $deadline {
		sleep 50ms
	}
	if ($job in (job list | get id)) {
		job kill $job
		return {stdout: "", stderr: $"killed after ($seconds) seconds\n", exit_code: 124}
	}
	let result = open $result_path
	rm -f $result_path
	$result
}

def after-exit [rest: string]: nothing -> list<string> {
	$rest
		| split row ";"
		| each { str trim }
		| where { $in != "" }
		| each {|step|
			let command = $step
				| split row ":"
				| first
			let arg = $step | str replace -r '^[^:]*:?' ''
			match $command {
				"wait" | "idle" | "expect-clip-persisted" => null
				"expect-app" => (if $arg == "quit" {
					$"ok   ($step)"
				} else {
					$"FAIL ($step), got \"quit\""
				})
				"expect-processes" => (if $arg == "0" {
					$"ok   ($step)"
				} else {
					$"FAIL ($step), got \"0\""
				})
				_ => $"FAIL ($step), got \"the app had quit\""
			}
		}
		| compact
}
