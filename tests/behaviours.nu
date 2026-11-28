#!/usr/bin/env nu
# Runs the behaviour tests in tests/behaviours/*.nu, each as its own app run driven with real SDL events.
# Filters match ID prefixes: `tests/behaviours.nu TK-00 FO`. Results land in build/behaviours.

def main [
	...filters: string
	--file: string # only this file, e.g. tk-001
	--threads: int = 8
	--verbose # print passes too
	--list # print the items without running them
	--using: string # only tests that use this step, e.g. press
	--steps # list the steps the tests use that dui/sdl_script.odin lacks, by how many tests need them
	--all-platforms # also run Windows and Linux checks, which are off while dui targets macOS
] {
	cd ($env.FILE_PWD | path join ..)
	let out = "build/behaviours"
	mkdir $"($out)/logs" $"($out)/bin"

	let files = glob tests/behaviours/*.nu | sort | where { $file == null or ($in | path parse | get stem) == $file }
	let all = $files | each {|f|
		^nu -n -c $"use '($f)' items; items | to json" | from json | each { insert file ($f | path basename) }
	} | flatten
	let dupes = $all | group-by id | items {|id, g| {id: $id, n: ($g | length)} } | where n > 1 | get id
	if ($dupes | is-not-empty) {
		print $"duplicate ids: ($dupes | str join ', ')"
		exit 2
	}
	let all = if $all_platforms { $all | reject -o later } else { $all | each {|b| mac-only $b } }
	let picked = $all | where {|b| ($filters | is-empty) or ($filters | any {|f| $b.id | str starts-with $f }) }
		| where {|b| $using == null or ($b.steps? | default "" | split row ";" | any { str trim | split row ":" | first | $in == $using }) }
	if $list {
		return ($picked | select id rule file)
	}
	if $steps {
		return (missing-steps $picked)
	}

	let later = $picked | where { $in.later? != null } | each {|b| {id: $b.id, status: "later", checks: 0, fails: [], rule: $b.rule, file: $b.file} }
	let picked = $picked | where { $in.later? == null }
	let runnable = $picked | where {|b| ($b.steps? | default "") != "" }
	let built = $runnable | get -o app | each { default "gallery" } | uniq | each {|app| {app: $app, bin: (build $out $app)} }
	let bundled = $runnable | where { $in.bundle? == true } | get -o app | each { default "gallery" } | uniq
		| each {|app| {app: $app, bin: (bundle $out $app ($built | where app == $app | get bin.0))} }

	let results = $runnable | where { $in.bundle? != true } | par-each --threads $threads {|b|
		let app = $b.app? | default "gallery"
		run-one $out $b ($built | where app == $app | get bin.0)
	}
	# A bundle's tests share its OS state, like its delivered notifications, so they run in turn.
	let results = $results | append ($runnable | where { $in.bundle? == true } | each {|b|
		let app = $b.app? | default "gallery"
		run-one $out $b ($bundled | where app == $app | get bin.0)
	})
	$bundled | each {|b| unbundle $b.bin } | ignore
	let manual = $picked | where {|b| ($b.steps? | default "") == "" } | each {|b| {id: $b.id, status: "manual", checks: 0, fails: [], rule: $b.rule, file: $b.file} }
	let results = $results | append $manual | append $later | sort-by id
	$results | to json | save -f $"($out)/results.json"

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
	} }
	print ($summary | table)
	let failed = $results | where status == "fail" | length
	print $"($results | where status == 'pass' | length) passed, ($failed) failed, ($manual | length) manual, ($later | length) later; details in ($out)/results.json"
	if $failed > 0 { exit 1 }
}

# Drops the steps that run as Windows or Linux, from a platform:windows or platform:linux step to the
# next platform:mac. A test left with no checks, or marked later, waits until dui targets those platforms.
def mac-only [b: record]: nothing -> record {
	if ($b.later? != null) or not ($b.steps? | default "" | str contains "platform:") { return $b }
	let kept = $b.steps | split row ";" | reduce -f {mac: true, out: []} {|s, acc|
		let step = $s | str trim
		if ($step | str starts-with "platform:") {
			let mac = ($step | str substring 9..) not-in [windows win linux]
			{mac: $mac, out: (if $mac { $acc.out | append $s } else { $acc.out })}
		} else if $acc.mac {
			{mac: true, out: ($acc.out | append $s)}
		} else {
			$acc
		}
	} | get out
	if not ($kept | any { str trim | $in starts-with "expect" or $in starts-with "audit:" }) {
		return ($b | insert later "Only checks Windows or Linux")
	}
	$b | update steps ($kept | str join ";")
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
	let bin = $"($out)/bin/($app)"
	if ($bin | path exists) {
		let newest = glob $"{($src),build/dist/dui}/**/*.odin" | each { ls $in | get modified.0 } | math max
		if (ls $bin | get modified.0) > $newest { return $bin }
	}
	let tmp = $"($bin).($nu.pid)"
	let res = ^odin build $src $"-out:($tmp)" -o:speed ...($env.DUI? | default "-collection:libs=build/dist" | split row " ") | complete
	if $res.exit_code != 0 {
		print $"build of ($app) failed:\n($res.stderr)"
		return ""
	}
	^mv -f $tmp $bin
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

def run-one [out: string, b: record, bin: string]: nothing -> record {
	let log = $"($out)/logs/($b.id).log"
	let base = {id: $b.id, rule: $b.rule, file: $b.file}
	if $bin == "" {
		return ($base | merge {status: "fail", checks: 0, fails: [$"FAIL app ($b.app?) does not build"]})
	}
	let state = $"($out)/state/($b.id)"
	rm -rf $state
	mkdir $state
	let size = if ($b.size? | is-not-empty) { {DUI_SIZE: $b.size} } else { {} }
	let persisted = $b.steps | split row ";" | each { str trim } | where { str starts-with "expect-clip-persisted:" } | each { str substring 22.. }
	let board = $"dui-($b.id)-(random chars -l 8)"
	let clip = if ($persisted | is-not-empty) { {DUI_PASTEBOARD: $board} } else { {} }
	let res = launch $bin $b.steps ({DUI_STATE: $state} | merge $size | merge $clip)
	let after = clip-persisted $board $persisted
	$"($res.stdout)($res.stderr)($after | each { $in + "\n" } | str join)" | save -f $log
	let lines = $res.stdout | lines | append $after
	let checks = $lines | where ($it | str starts-with "ok") | length
	mut fails = $lines | where ($it | str starts-with "FAIL")
	if $res.exit_code != 0 and ($fails | is-empty) {
		$fails = [$"FAIL exit code ($res.exit_code)"]
	}
	if $checks == 0 and ($fails | is-empty) {
		$fails = ["FAIL no checks ran"]
	}
	$base | merge {status: (if ($fails | is-empty) { "pass" } else { "fail" }), checks: $checks, fails: $fails}
}

# Checks the pasteboard the app wrote to still holds the text after the app exited, then frees it.
def clip-persisted [board: string, wants: list<string>]: nothing -> list<string> {
	if ($wants | is-empty) { return [] }
	let js = "ObjC.import('AppKit'); var pb = $.NSPasteboard.pasteboardWithName('" + $board + "'); var s = pb.stringForType($.NSPasteboardTypeString); pb.releaseGlobally; s.isNil() ? '' : s.js"
	let got = ^osascript -l JavaScript -e $js | str trim --right --char "\n"
	$wants | each {|want| if $got == $want { $"ok   expect-clip-persisted ($want)" } else { $"FAIL expect-clip-persisted ($want), got \"($got)\"" } }
}

# Runs the app, again for each relaunch or kill step with the steps after it. When the app quits by
# itself it prints the steps it didn't run, and the ones about the quit are checked here.
def launch [bin: string, steps: string, env_vars: record] {
	mut steps = $steps
	mut stdout = ""
	mut stderr = ""
	loop {
		let todo = $steps
		let res = with-env ($env_vars | merge {DUI_DO: $todo}) { ^perl -e 'alarm shift; exec @ARGV' 60 $bin | complete }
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

# Asks the system whether another process may take the global shortcut now that the app quit.
def hotkey-free [spec: string]: nothing -> string {
	let bin = "build/behaviours/bin/hotkey-free"
	if not ($bin | path exists) {
		^odin build tests/behaviours/tools/hotkey-free $"-out:($bin).($nu.pid)"
		^mv -f $"($bin).($nu.pid)" $bin
	}
	^$bin $spec | str trim
}

def after-exit [rest: string]: nothing -> list<string> {
	$rest | split row ";" | each { str trim } | where { $in != "" } | each {|step|
		let command = $step | split row ":" | first
		let arg = $step | str replace -r '^[^:]*:?' ''
		match $command {
			"wait" | "idle" | "expect-clip-persisted" => null
			"expect-app" => (if $arg == "quit" { $"ok   ($step)" } else { $"FAIL ($step), got \"quit\"" })
			"expect-processes" => (if $arg == "0" { $"ok   ($step)" } else { $"FAIL ($step), got \"0\"" })
			"expect-hotkey-free" => (hotkey-free $arg)
			_ => $"FAIL ($step), got \"the app had quit\""
		}
	} | compact
}
