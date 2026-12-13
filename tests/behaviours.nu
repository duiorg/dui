#!/usr/bin/env nu
# Runs each behaviour with SDL events. Eligible scripts use dummy video and the normal CPU text shaper.
# Filters match ID prefixes: `tests/behaviours.nu TK-00 FO`. Results land in build/behaviours, or
# build/linux/behaviours on Linux, where rendered batches get their own display (linux/display.nu), or
# build/windows/behaviours on Windows, run on the desktop (windows/test.nu behaviours).

use linux/display.nu with-display
use script-results.nu script-complete

def main [
	...filters: string
	--file: string # only this file, e.g. tk-001
	--threads: int = 12
	--clock: string = "virtual" # virtual: waits and animations take no real time; real: as a user sees them. An item's clock wins
	--verbose # print passes too
	--list # print the items without running them
	--build-only # build the apps the picked items need, then stop (tests/mac/vm.nu runs them in a VM)
	--using: string # only tests that use this step, e.g. press
	--steps # list the steps the tests use that dui/sdl_script.odin lacks, by how many tests need them
	--all-platforms # also run the Windows checks, and on macOS the Linux ones
	--changed # only new or edited items, those whose app binary changed, and those that didn't pass last time
	--rendered # force native windows and GPU painting, including the headless candidates
	--headless-only # select just the scripts that can run without a display or GPU
	--fresh # every test in its own process, as the reference for the served runs
	--vm # in tests/mac/vm.nu's VM: items marked not_vm count apart instead of running
	--shard: string # "2/4": the second of four equal parts, for machines that run them side by side
] {
	cd ($env.FILE_PWD | path join ..)
	let os = match $nu.os-info.name { "macos" => "mac", "windows" => "windows", _ => "linux" }
	let out = if $os == "mac" { "build/behaviours" } else { $"build/($os)/behaviours" }
	mkdir $"($out)/logs" $"($out)/bin" $"($out)/serve"

	let files = glob tests/behaviours/*.nu | sort | where { $file == null or ($in | path parse | get stem) == $file }
	let all = $files | par-each {|f|
		^nu -n -c $"use '($f)' items; items | to json" | from json | each { insert file ($f | path basename) }
	} | flatten | sort-by id
	let dupes = $all | group-by id | items {|id, g| {id: $id, n: ($g | length)} } | where n > 1 | get id
	if ($dupes | is-not-empty) {
		print $"duplicate ids: ($dupes | str join ', ')"
		exit 2
	}
	# Platform rules a run checks: macOS's everywhere, Linux's or Windows' on those too, all with
	# --all-platforms.
	let keep = if $all_platforms { [mac windows linux] } else if $os != "mac" { [mac $os] } else { [mac] }
	let all = $all | each {|b| not-os-sections $b $os }
	let all = if $all_platforms { $all | reject -o later } else { $all | each {|b| platform-sections $b $keep } }
	let picked = $all | where {|b| ($filters | is-empty) or ($filters | any {|f| $b.id | str starts-with $f }) }
		| where {|b| $using == null or ($b.steps? | default "" | split row ";" | any { str trim | split row ":" | first | $in == $using }) }
	let picked = if $shard == null { $picked } else {
		let part = $shard | split row "/" | into int
		$picked | enumerate | where {|x| $x.index mod $part.1 == $part.0 - 1 } | get item
	}
	if $list and not $headless_only {
		return ($picked | select id rule file)
	}
	if $steps {
		return (missing-steps $picked)
	}

	let later = $picked | where { $in.later? != null } | each {|b| {id: $b.id, status: "later", checks: 0, fails: [], rule: $b.rule, file: $b.file} }
	let picked = $picked | where { $in.later? == null }
	# Items about one OS's own features (only: mac, or a .app bundle) count apart on the other.
	let other = $picked | where { (item-os $in) not-in [null $os] } | each {|b| {id: $b.id, status: "other", checks: 0, fails: [], rule: $b.rule, file: $b.file} }
	let picked = $picked | where { (item-os $in) in [null $os] }
	let not_vm = if $vm { $picked | where { $in.not_vm? != null } | each {|b| {id: $b.id, status: "not-vm", checks: 0, fails: [], rule: $b.rule, file: $b.file} } } else { [] }
	let picked = if $vm { $picked | where { $in.not_vm? == null } } else { $picked }
	# Under Wayland (tests/linux/linux.nu --wayland) a client can't place its windows or learn that
	# they're minimized; items that need that count apart.
	let wayland = ($env.DUI_WAYLAND? | default "") == "1"
	let not_wayland = if $wayland { $picked | where { $in.not_wayland? != null } | each {|b| {id: $b.id, status: "not-wayland", checks: 0, fails: [], rule: $b.rule, file: $b.file} } } else { [] }
	let picked = if $wayland { $picked | where { $in.not_wayland? == null } } else { $picked }
	let runnable = $picked | where {|b| ($b.steps? | default "") != "" }
	let allowed = open --raw dui/sdl_script_no_gpu.txt | split row --regex '\s+'
	let runnable = $runnable | each {|b|
		let eligible = can-run-headless $b $clock $allowed
		if $headless_only and not $eligible { return null }
		$b | insert mode (if $eligible and not $rendered { "headless" } else { "rendered" })
	}
	if $list { return ($runnable | select id rule file) }
	if $headless_only and ($runnable | is-empty) {
		print -e "No headless behaviours matched"
		exit 1
	}
	let selected = $runnable | get id
	let built = $runnable | get -o app | each { default "gallery" } | uniq | par-each --threads $threads {|app|
		let bin = build $out $app
		{app: $app, bin: $bin, sum: (if $bin == "" { "" } else { open --raw $bin | hash md5 })}
	}
	if $build_only {
		if ($built | any { $in.bin == "" }) { exit 1 }
		return
	}
	let runnable = $runnable | each {|b| $b | insert key ([($b | reject file | to json -r) $clock ($fresh | into string) ($built | where app == ($b.app? | default "gallery") | get sum.0)] | str join | hash md5) }
	let last = if ($"($out)/results.json" | path exists) { open $"($out)/results.json" } else { [] }
	let runnable = if $changed {
		let passed = $last | where status == "pass" | each { $"($in.id) ($in.key? | default '')" }
		$runnable | where { $"($in.id) ($in.key)" not-in $passed }
	} else { $runnable }
	# Longest first, by the last run's times, so a slow one doesn't start last.
	let times = if ($"($out)/times.json" | path exists) { open $"($out)/times.json" } else { {} }
	let runnable = $runnable | sort-by -r {|b| $times | get -o $b.id | default 1000 }
	let bundled = $runnable | where { $in.bundle? == true } | get -o app | each { default "gallery" } | uniq
		| each {|app| {app: $app, bin: (bundle $out $app ($built | where app == $app | get bin.0))} }

	# Tests that show the window share the OS's front app, focus and Spaces: one in full screen moves
	# the desktop to its own Space, where others' minimise and restore get lost. So they run one at a
	# time, beside the rest. The rest run many to a process (see Serve in tests/behaviours/README.md),
	# unless --fresh.
	let free = $runnable | where { $in.bundle? != true }
	let window = $free | where { shows-window $in }
	# Windows has one clipboard for the whole session, so the tests that may use it take turns.
	let clip = if $os == "windows" { $free | where { not (shows-window $in) and (uses-clipboard $in) } } else { [] }
	let clip_ids = $clip | each { $in.id }
	let rest = $free | where { not (shows-window $in) and $in.id not-in $clip_ids }
	let plan = {|items: list, threads: int|
		if $fresh {
			$items | each {|b| {items: [$b], serve: false} }
		} else {
			let served = $items | where { servable $in }
			let alone = $items | where { not (servable $in) } | each {|b| {items: [$b], serve: false, est: ($times | get -o $b.id | default 1000)} }
			batches $served $times $threads | append $alone | sort-by -r est
		}
	}
	let lanes = [
		{threads: 1, jobs: ($window | each {|b| {items: [$b], serve: false} })}
		{threads: $threads, jobs: (do $plan $rest $threads)}
	] | append (if ($clip | is-empty) { [] } else { [{threads: 1, jobs: (do $plan $clip 1)}] })
	let results = $lanes | enumerate | par-each --threads ($lanes | length) {|lane|
		$lane.item.jobs | enumerate | par-each --threads $lane.item.threads {|j|
			let job = $j.item
			let app = $job.items.0.app? | default "gallery"
			let bin = $built | where app == $app | get bin.0
			let run = {|| if $job.serve { run-batch $out $job.items $clock $bin } else { [(run-one $out $job.items.0 $clock $bin)] } }
			if $os == "linux" and $job.items.0.mode == "rendered" { with-display (100 + $lane.index * 1000 + $j.index) $run } else { do $run }
		} | flatten
	} | flatten
	# A bundle's tests share its OS state, like its delivered notifications, so they run in turn.
	let results = $results | append ($runnable | where { $in.bundle? == true } | each {|b|
		let app = $b.app? | default "gallery"
		run-one $out $b $clock ($bundled | where app == $app | get bin.0)
	})
	# A failure gets one more run at the end with nothing beside it, and a pass there counts as flaky:
	# a busy machine still sometimes beats AppKit or a real-clock limit.
	let results = $results | each {|r|
		if $r.status != "fail" { return $r }
		let b = $runnable | where id == $r.id | first
		let app = $b.app? | default "gallery"
		let bin = if $b.bundle? == true { $bundled | where app == $app | get bin.0 } else { $built | where app == $app | get bin.0 }
		let again = run-one $out $b $clock $bin
		if $again.status == "pass" { $again | merge {flaky: $r.fails} | merge ($r | select -o served served_fails) } else { $again }
	}
	$bundled | each {|b| unbundle $b.bin } | ignore
	let manual = $picked | where {|b| ($b.steps? | default "") == "" } | each {|b| {id: $b.id, status: "manual", checks: 0, fails: [], rule: $b.rule, file: $b.file} }
	let results = $results | append $manual | append $later | append $other | append $not_vm | append $not_wayland | sort-by id
	# Items left out by --changed keep their last result.
	let results = if $changed {
		let ran = $results | get id
		$results | append ($last | where {|r| $r.id not-in $ran and $r.id in $selected }) | sort-by id
	} else { $results }
	let headless = $results | where mode? == headless | length
	print $"($headless) headless, ($results | where mode? == rendered | length) rendered"
	$results | to json | save -f $"($out)/results.json"
	let ran = $results | where ms? != null | select id ms
	if ($ran | is-not-empty) { $times | merge ($ran | transpose -r -d) | save -f $"($out)/times.json" }

	for r in ($results | where served? in ["fail" "unfinished"]) {
		print $"($r.id) failed or didn't finish in a shared process; alone it gave ($r.status)"
	}
	for r in ($results | where flaky? != null) {
		print $"($r.id) failed, then passed alone at the end: ($r.flaky | first 1 | str join)"
	}
	for r in ($results | where status == "fail") {
		print $"FAIL ($r.id) ($r.rule)"
		$r.fails | first 3 | each { print $"  ($in)" } | ignore
	}
	if $verbose {
		$results | where status == "pass" | each {|r| print $"pass ($r.id) \(($r.checks) checks\)" } | ignore
	}
	print ""
	let summary = $results | group-by { $in.id | str substring 0..1 } | items {|area, g| {
		area: $area
		pass: ($g | where status == "pass" | length)
		fail: ($g | where status == "fail" | length)
		manual: ($g | where status == "manual" | length)
		later: ($g | where status == "later" | length)
		other_os: ($g | where status == "other" | length)
		not_vm: ($g | where status == "not-vm" | length)
		not_wayland: ($g | where status == "not-wayland" | length)
		flaky: ($g | where flaky? != null | length)
	} }
	print ($summary | table)
	let failed = $results | where status == "fail" | length
	print $"($results | where status == 'pass' | length) passed, ($failed) failed, ($manual | length) manual, ($later | length) later, ($other | length) for the other OS, ($not_vm | length) not in the VM, ($not_wayland | length) not on Wayland, ($results | where flaky? != null | length) flaky; details in ($out)/results.json"
	if $failed > 0 { exit 1 }
}

# Drops the steps that run under a platform's rules the run doesn't check, from its platform: step to
# the next kept one. An item marked later runs once it has steps for a kept platform other than
# macOS; one left with no checks waits as later.
def platform-sections [b: record, keep: list<string>]: nothing -> record {
	let steps = $b.steps? | default ""
	let name = {|p| if $p == "win" { "windows" } else { $p } }
	let others = $keep | where $it != mac
	let b = if $b.later? != null and ($others | any {|p| $steps =~ $"platform:($p)\\b" }) { $b | reject later } else { $b }
	if ($b.later? != null) or not ($steps | str contains "platform:") { return $b }
	let kept = $steps | split row ";" | reduce -f {on: true, out: []} {|s, acc|
		let step = $s | str trim
		if ($step | str starts-with "platform:") {
			let on = (do $name ($step | str substring 9..)) in $keep
			{on: $on, out: (if $on { $acc.out | append $s } else { $acc.out })}
		} else if $acc.on {
			{on: true, out: ($acc.out | append $s)}
		} else {
			$acc
		}
	} | get out
	if not ($kept | any { str trim | $in starts-with "expect" or $in starts-with "audit:" }) {
		return ($b | insert later $"Only checks platforms this run leaves out \(($keep | str join ', ') kept\)")
	}
	$b | update steps ($kept | str join ";")
}

# Drops the steps from a platform:!os step to the next platform: step when the run is on that OS,
# and the marker itself everywhere: what holds on every OS but one, whose own section says what it
# does instead. The rules in force don't change.
def not-os-sections [b: record, os: string]: nothing -> record {
	let steps = $b.steps? | default ""
	if not ($steps | str contains "platform:!") { return $b }
	let kept = $steps | split row ";" | reduce -f {on: true, out: []} {|s, acc|
		let step = $s | str trim
		if ($step | str starts-with "platform:!") {
			{on: (($step | str substring 10..) != $os), out: $acc.out}
		} else if ($step | str starts-with "platform:") {
			{on: true, out: ($acc.out | append $s)}
		} else if $acc.on {
			{on: true, out: ($acc.out | append $s)}
		} else {
			$acc
		}
	} | get out
	$b | update steps ($kept | str join ";")
}

# The OS an item is about, or null for every OS.
def item-os [b: record]: nothing -> any {
	if $b.bundle? == true { "mac" } else { $b.only? }
}

# Whether the app shows its window for these steps, as script_app_shows_window in dui/sdl_script_app.odin decides.
def shows-window [b: record]: nothing -> bool {
	$b.steps =~ '(^|;)\s*(window:(?!blur|focus)|resizelive|expect-window-state|expect-window-pos|expect-window-on-screen|expect-key-window|app:|dock:|menu:|expect-menu-item|expect-ax-attr:window\|AXMain|ax-watch:AX(Focused|Main)WindowChanged)'
}

# Whether the steps may touch the clipboard: its steps, the copy and paste keys, or a Copy or Paste menu item.
def uses-clipboard [b: record]: nothing -> bool {
	# The paste: step injects an SDL text event directly.
	$b.steps =~ '(?i)clip|pasteboard|\+(c|x|v|insert|delete)\b|\b(copy|cut|paste(?!:))'
}

# Only known UI steps can skip the desktop. An app can still need painting
# (e.g. for intrinsic image sizes) even when its script never reads pixels.
def can-run-headless [b: record, clock: string, allowed: list<string>]: nothing -> bool {
	if ($b.clock? | default $clock) != "virtual" or (item-os $b) != null or not (servable $b) { return false }
	if $b.rendered? == true or (uses-clipboard $b) { return false }
	$b.steps | split row ";" | all {|step| ($step | str trim | split row ":" | first) in $allowed }
}

def missing-steps [items: list]: nothing -> table {
	let known = open --raw dui/sdl_script.odin | lines
		| skip until { $in starts-with "script_step ::" } | take until { $in == "}" }
		| where { $in starts-with "\tcase \"" } | each { parse -r '"([a-z0-9-]+)"' | get capture0 } | flatten
		| append (glob dui/sdl_script_*.odin | each { open --raw $in | lines | where { $in =~ '^\t+case "' } | each { parse -r '"([a-z0-9-]+)"' | get capture0 } | flatten } | flatten)
	$items | where { ($in.steps? | default "") != "" } | each {|b|
		$b.steps | split row ";" | each { str trim | split row ":" | first } | where { $in != "" and $in not-in $known } | uniq
		| each {|step| {step: $step, id: $b.id} }
	} | flatten | group-by step | items {|step, g| {step: $step, tests: ($g | length), ids: ($g | get id | first 6 | str join " ")} }
	| sort-by tests --reverse
}

# Builds examples/<app> or tests/behaviours/apps/<app>; returns the binary, or "" if it doesn't build.
def build [out: string, app: string]: nothing -> string {
	let src = if ($"examples/($app)" | path exists) { $"examples/($app)" } else { $"tests/behaviours/apps/($app)" }
	let exe = if $nu.os-info.name == windows { ".exe" } else { "" }
	let bin = $"($out)/bin/($app)($exe)"
	# On Linux and Windows the tests build dui from the source; the dist is the Mac's.
	let libs = if $nu.os-info.name == macos { "build/dist" } else { "." }
	if ($bin | path exists) {
		let newest = ls ...(glob $"{($src),(if $libs == "." { "dui" } else { $"($libs)/dui" })}/**/*.{odin,a,txt}") | get modified | math max
		if (ls $bin | get modified.0) > $newest { return $bin }
	}
	let tmp = $"($out)/bin/($app).($nu.pid)($exe)"
	let res = ^odin build $src $"-out:($tmp)" -o:speed -use-separate-modules -define:DUI_TEST=true ...($env.DUI? | default $"-collection:libs=($libs)" | split row " ") | complete
	if $res.exit_code != 0 {
		print $"build of ($app) failed:\n($res.stderr)"
		return ""
	}
	mv -f $tmp $bin
	$bin
}

const LSREGISTER = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

# Wraps the app in a signed .app with the app folder's Info.plist and registers it with Launch
# Services, for tests that need a real bundle (notifications, document types). Returns its binary.
def bundle [out: string, app: string, bin: string]: nothing -> string {
	if $bin == "" { return "" }
	let src = if ($"examples/($app)" | path exists) { $"examples/($app)" } else { $"tests/behaviours/apps/($app)" }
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
	let dir = $bin | path dirname | path dirname | path dirname
	^$LSREGISTER -u $dir
	rm -rf $dir
}

def script-args [b: record, state: string, clock: string]: nothing -> list<string> {
	let size = if ($b.size? | is-not-empty) { [$"--dui-size=($b.size)"] } else { [] }
	let mode = if $b.mode == headless { ["--dui-no-gpu"] } else { [] }
	[$"--dui-state=($state)" $"--dui-clock=($b.clock? | default $clock)" ...$size ...$mode]
}

def run-one [out: string, b: record, clock: string, bin: string, --served: record]: nothing -> record {
	let log = $"($out)/logs/($b.id).log"
	let base = {id: $b.id, rule: $b.rule, file: $b.file, mode: $b.mode}
	if $bin == "" {
		return ($base | merge {status: "fail", checks: 0, fails: [$"FAIL app ($b.app?) does not build"]})
	}
	let state = $"($out)/state/($b.id)"
	if $served == null {
		rm -rf $state
		mkdir $state
	}
	let persisted = $b.steps | split row ";" | each { str trim } | where { str starts-with "expect-clip-persisted:" } | each { str substring 22.. }
	let board = $"dui-($b.id)-(random chars -l 8)"
	let clip = if ($persisted | is-not-empty) { [$"--dui-pasteboard=($board)"] } else { [] }
	let started = date now
	let res = launch $bin $b.steps [...(script-args $b $state $clock) ...$clip] $served
	let ms = if $served != null { $served.ms } else { (date now) - $started | into int | $in // 1_000_000 }
	let after = clip-persisted $board $persisted
	$"($res.stdout)($res.stderr)($after | each { $in + "\n" } | str join)" | save -f $log
	let lines = $res.stdout | lines | append $after
	let checks = $lines | where ($it | str starts-with "ok") | length
	mut fails = $lines | where ($it | str starts-with "FAIL")
	if $res.exit_code != 0 and ($fails | is-empty) {
		$fails = [$"FAIL exit code ($res.exit_code)"]
	}
	if $b.mode == headless and ($fails | is-empty) and not (script-complete $lines $checks --no-gpu) {
		$fails = ["FAIL expected a complete script with zero paints"]
	}
	if $checks == 0 and ($fails | is-empty) {
		$fails = ["FAIL no checks ran"]
	}
	$base | merge {status: (if ($fails | is-empty) { "pass" } else { "fail" }), checks: $checks, fails: $fails, ms: $ms, key: $b.key}
}

# Steps about the process itself, which a shared process can't give each test: it quits, relaunches
# or is counted, or keeps OS state past the test (AX observers, panels, opened documents).
def servable [b: record]: nothing -> bool {
	$b.clock? != "real" and $b.steps !~ '(^|;)\s*(relaunch|kill|expect-app|expect-processes|expect-clip-persisted|ax-watch|open-file|open-url|system|panel|panel-pick)(:|;|$)' and $b.steps !~ "[\t\n]"
}

# Packs each app's tests into batches of about a quarter of a thread's share of the time, longest
# first, so the batches spread evenly over the threads.
def batches [items: list, times: record, threads: int]: nothing -> list {
	if ($items | is-empty) { return [] }
	let est = {|b| $times | get -o $b.id | default 1000 }
	let budget = ($items | each $est | math sum) / $threads / 4
	$items | group-by { $"($in.app? | default 'gallery')/($in.mode)" } | values | each {|group|
		$group | reduce -f [] {|b, acc|
			let ms = do $est $b
			let last = $acc | last 1
			if ($last | is-not-empty) and $last.0.est + $ms <= $budget and ($last.0.items | length) < 50 {
				$acc | drop 1 | append {items: ($last.0.items | append $b), serve: true, est: ($last.0.est + $ms)}
			} else {
				$acc | append {items: [$b], serve: true, est: $ms}
			}
		}
	} | flatten
}

# Runs the tests in one process with --dui-serve. A test that fails there, or isn't reached because
# one before it crashed or hung, runs again alone, and that result counts.
def run-batch [out: string, items: list, clock: string, bin: string]: nothing -> list {
	if $bin == "" { return ($items | each {|b| run-one $out $b $clock $bin }) }
	let dir = $"($out)/serve"
	let lines = $items | each {|b|
		let state = $"($out)/state/($b.id)"
		rm -rf $state $"($dir)/($b.id).code"
		mkdir $state
		[$"($dir)/($b.id)" ...(script-args $b $state $clock) $"--dui-do=($b.steps)"] | str join (char tab)
	}
	let batch = $"($dir)/($items.0.id).batch"
	$lines | str join (char nl) | save -f $batch
	limited (($items | length) * 60 + 60) $bin $"--dui-serve=($batch)" | ignore
	$items | each {|b|
		let base = $"($dir)/($b.id)"
		if not ($"($base).code" | path exists) {
			return (run-one $out $b $clock $bin | insert served "unfinished")
		}
		let code = open --raw $"($base).code" | decode utf-8 | str trim | split row " "
		let first = {
			stdout: (open --raw $"($base).out" | decode utf-8)
			stderr: (open --raw $"($base).err" | decode utf-8)
			exit_code: ($code.0 | into int)
			ms: ($code.1 | into int)
		}
		let r = run-one $out $b $clock $bin --served $first
		if $r.status == "pass" { $r | insert served "pass" } else { run-one $out $b $clock $bin | insert served "fail" | insert served_fails $r.fails }
	}
}

# Checks the pasteboard the app wrote to still holds the text after the app exited, then frees it.
def clip-persisted [board: string, wants: list<string>]: nothing -> list<string> {
	if ($wants | is-empty) { return [] }
	if $nu.os-info.name != macos { return ($wants | each { $"FAIL expect-clip-persisted ($in), macOS only" }) }
	let js = "ObjC.import('AppKit'); var pb = $.NSPasteboard.pasteboardWithName('" + $board + "'); var s = pb.stringForType($.NSPasteboardTypeString); pb.releaseGlobally; s.isNil() ? '' : s.js"
	let got = ^osascript -l JavaScript -e $js | str trim --right --char "\n"
	$wants | each {|want| if $got == $want { $"ok   expect-clip-persisted ($want)" } else { $"FAIL expect-clip-persisted ($want), got \"($got)\"" } }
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
		let res = if $first != null { $first } else { limited 120 $bin ...$args $"--dui-do=($todo)" }
		$first = null
		$stdout += $res.stdout
		$stderr += $res.stderr
		let next = $res.stdout | lines | where { $in =~ '^(relaunch|kill): ' } | last 1
		if ($next | is-empty) {
			let rest = $res.stdout | lines | where { $in starts-with "rest: " } | last 1
			if ($rest | is-not-empty) {
				$stdout += (after-exit ($rest.0 | str substring 6..) | each { $"($in)\n" } | str join)
			}
			return {stdout: $stdout, stderr: $stderr, exit_code: $res.exit_code}
		}
		$steps = $next.0 | str replace -r '^(relaunch|kill): ' '' | default -e "idle"
	}
}

# Runs the binary to completion, killed after the seconds. Windows has no perl, so there the run is
# a job the runner kills; its result comes through a file, as job recv would make parallel runs wait
# on each other.
def limited [seconds: int, bin: string, ...args: string]: nothing -> record {
	if $nu.os-info.name != windows {
		return (^perl -e 'alarm shift; exec @ARGV' $seconds $bin ...$args | complete)
	}
	let res = $env.TEMP | path join $"dui-run-(random uuid).nuon"
	let job = job spawn { ^$bin ...$args | complete | to nuon | save -f $res }
	let deadline = (date now) + ($seconds * 1sec)
	while ($job in (job list | get id)) and (date now) < $deadline { sleep 50ms }
	if ($job in (job list | get id)) {
		job kill $job
		return {stdout: "", stderr: $"killed after ($seconds) seconds\n", exit_code: 124}
	}
	let r = open $res
	rm -f $res
	$r
}

def after-exit [rest: string]: nothing -> list<string> {
	$rest | split row ";" | each { str trim } | where { $in != "" } | each {|step|
		let command = $step | split row ":" | first
		let arg = $step | str replace -r '^[^:]*:?' ''
		match $command {
			"wait" | "idle" | "expect-clip-persisted" => null
			"expect-app" => (if $arg == "quit" { $"ok   ($step)" } else { $"FAIL ($step), got \"quit\"" })
			"expect-processes" => (if $arg == "0" { $"ok   ($step)" } else { $"FAIL ($step), got \"0\"" })
			_ => $"FAIL ($step), got \"the app had quit\""
		}
	} | compact
}
