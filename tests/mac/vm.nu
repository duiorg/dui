#!/usr/bin/env nu
# Runs the behaviour tests in a macOS VM (Tart), so their windows, focus and pointer never touch this
# Mac's desktop. Each run boots a throwaway clone of dui-base (dui-golden with the grants and nu), so
# it starts clean; the apps build here, and the results land in build/mac-vm/behaviours. Arguments
# go to tests/behaviours.nu.
#   tests/mac/vm.nu              every behaviour (mise run e2e:behaviours:vm)
#   tests/mac/vm.nu TK-00 FO     only these ID prefixes
#   tests/mac/vm.nu --keep       leave the VM running after, to look around with tart exec
# Setup, once: brew install openai/tools/tart, then
#   tart clone ghcr.io/cirruslabs/macos-golden-gate-base:latest dui-golden
#   tests/mac/vm.nu setup        again after changing SIZE or updating macOS in dui-golden

const GOLDEN = "dui-golden"
const BASE = "dui-base"
const HOME = "/Users/admin"
const AGENT = "/opt/homebrew/bin/tart-guest-agent"
# Resuming a suspended dui-base instead of booting takes as long at 12 GB (it reads the saved memory
# back), and with less memory to resume faster the tests run slower than that saves.
const SIZE = [--cpu 8 --memory 12288 --display 1920x1200]

def --wrapped main [...args: string] {
	let keep = "--keep" in $args
	let args = $args | where $it != "--keep"
	cd ($env.FILE_PWD | path join ../..)
	if (vm-state $BASE) != "stopped" {
		print $"($BASE) isn't there or is running; run tests/mac/vm.nu setup"
		exit 1
	}
	let out = "build/mac-vm/behaviours"
	mkdir $out
	let t0 = date now

	^nu tests/behaviours.nu --build-only ...$args
	if $env.LAST_EXIT_CODE != 0 { exit 1 }
	let t_build = date now

	let vm = $"dui-run-($nu.pid)"
	^tart clone $BASE $vm
	job spawn { ^tart run $vm --no-graphics o+e>| ignore } | ignore
	let code = try {
		wait-for $vm
		let t_boot = date now
		copy-in $vm $out
		let t_copy = date now
		let quoted = $args | each { $"'($in)'" } | str join " "
		let code = try {
			^tart exec $vm sh -c $"cd ~/dui && PATH=$HOME/bin:$PATH nu tests/behaviours.nu ($quoted)"
			0
		} catch {|e| $e.exit_code? | default 1 }
		let t_run = date now
		^tart exec $vm sh -c "cd ~/dui/build/behaviours && tar -cf - results.json times.json logs" | ^tar -xf - -C $out
		let s = {|a, b| $"(($b - $a) / 1sec | math round -p 1)s" }
		print $"build (do $s $t0 $t_build), boot (do $s $t_build $t_boot), copy (do $s $t_boot $t_copy), run (do $s $t_copy $t_run), total (do $s $t0 (date now)); results in ($out)"
		$code
	} catch {|e|
		print $e.rendered
		1
	}
	if $keep {
		print $"($vm) is still running; tart stop ($vm); tart delete ($vm) when done"
	} else {
		^tart stop $vm o+e>| ignore
		^tart delete $vm
	}
	exit $code
}

# Makes dui-base from dui-golden: booted once to give it the grants and nu, then shut down.
def "main setup" [] {
	if (vm-state $BASE) != null { ^tart delete $BASE }
	^tart clone $GOLDEN $BASE
	^tart set $BASE ...$SIZE
	job spawn { ^tart run $BASE --no-graphics o+e>| ignore } | ignore
	wait-for $BASE
	grant $BASE
	install-nu $BASE
	^tart exec $BASE sync
	^tart stop $BASE
	print $"($BASE) is ready"
}

def vm-state [vm: string]: nothing -> any {
	^tart list --format json | from json | where Name == $vm | get -o State.0
}

def wait-for [vm: string] {
	for _ in 1..600 {
		if (do -i { ^tart exec $vm pgrep -x Dock } | complete).exit_code == 0 { return }
		sleep 250ms
	}
	error make {msg: $"($vm) didn't reach the desktop"}
}

# Gives the guest agent, which runs what tart exec asks, the grants the image gives sshd:
# Accessibility, screen capture, posting events and Apple events.
def grant [vm: string] {
	let db = "/Library/Application Support/com.apple.TCC/TCC.db"
	let cols = ^tart exec $vm sudo sqlite3 $db "select name from pragma_table_info('access')" | lines
	let picked = $cols | each {|c| match $c { client => $"'($AGENT)'", csreq => "NULL", _ => $c } }
	let sql = $"insert or replace into access \(($cols | str join ',')\) select ($picked | str join ',') from access where client = '/usr/libexec/sshd-keygen-wrapper'"
	^tart exec $vm sudo sqlite3 $db $sql
	^tart exec $vm sudo killall tccd
}

def install-nu [vm: string] {
	^tart exec $vm mkdir -p $"($HOME)/bin"
	^cat (which nu | get path.0) | ^tart exec -i $vm sh -c $"cat > ($HOME)/bin/nu && chmod +x ($HOME)/bin/nu"
}

# The tracked files and the built apps (newer than their sources, so they don't rebuild), plus the
# last VM run's times and results for ordering and --changed. nu again only if this Mac's changed.
def copy-in [vm: string, out: string] {
	let guest_nu = do -i { ^tart exec $vm $"($HOME)/bin/nu" --version } | complete | get stdout | str trim
	if $guest_nu != (version | get version) { install-nu $vm }
	^tart exec $vm mkdir -p $"($HOME)/dui/build/behaviours"
	let files = git ls-files | lines | append "build/behaviours/bin"
	$files | str join "\n" | with-env {COPYFILE_DISABLE: 1} { ^tar -cf - -T - } | ^tart exec -i $vm tar -xf - -C $"($HOME)/dui"
	let last = ["results.json" "times.json"] | where { $"($out)/($in)" | path exists }
	if ($last | is-not-empty) {
		^tar -cf - -C $out ...$last | ^tart exec -i $vm tar -xf - -C $"($HOME)/dui/build/behaviours"
	}
}
