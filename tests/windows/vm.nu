#!/usr/bin/env nu
# Runs the unit, GPU and e2e tests in a Windows VM (UTM, named doui-win): copies this checkout into
# C:\dui there, then runs tests/windows/test.nu on the VM's desktop (desktop.nu), where the e2e
# windows can show, and brings the log and the e2e shots back to build/windows.
#   tests/windows/vm.nu                       every test (mise run test:windows)
#   tests/windows/vm.nu nu tests/windows/test.nu --d3d12
#                                             any command, run in C:\dui on the desktop; this one
#                                             tests with Direct3D 12 (WARP) instead of lavapipe
#   tests/windows/vm.nu nu tests/windows/test.nu behaviours    tests/behaviours.nu (or examples)
#   tests/windows/vm.nu screenshot            the gallery on the VM's screen, build/windows/screen.png
#   tests/windows/vm.nu setup                 install the toolchain (bootstrap.ps1, setup.nu)
# The VM needs: Windows 11 with OpenSSH Server, the key ~/.ssh/doui_win authorised for the user
# doui, that user signed in on the console (auto-logon), and Visual Studio Build Tools with the C++
# workload. Odin only targets x64, so on an Arm VM everything runs under emulation.

const VM = "doui-win"
const KEY = "~/.ssh/doui_win"
const UTMCTL = "/Applications/UTM.app/Contents/MacOS/utmctl"
const OUT = "build/windows"

def --wrapped main [...input_args: string] {
	cd ($env.FILE_PWD | path join ../..)
	let host = start-vm
	mkdir $OUT
	sync $host
	let command = if ($input_args | is-empty) {
		[nu tests/windows/test.nu]
	} else {
		$input_args
	}
	let quoted_command = $command
		| each { $"'($in | str replace --all "'" "''")'" }
		| str join " "
	# UTM's guest agent shares the clipboard with the Mac: it reads every copy at once and writes
	# the Mac's copies in, so it is paused while tests use the clipboard.
	remote $host "Stop-Service vdservice -ErrorAction SilentlyContinue"
	let exit_code = try {
		remote $host $"Set-Location C:\\dui; nu tests/windows/desktop.nu ($OUT)/run.log ($quoted_command); exit $LASTEXITCODE"
		0
	} catch {|error|
		let fallback = $error.exit_code? | default 1
		$fallback
	}
	remote $host "Start-Service vdservice -ErrorAction SilentlyContinue"
	fetch $host
	print $"results in ($OUT)"
	exit $exit_code
}

def "main setup" [] {
	cd ($env.FILE_PWD | path join ../..)
	let host = start-vm
	sync $host
	remote $host 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\dui\tests\windows\bootstrap.ps1; exit $LASTEXITCODE'
}

# The gallery on the VM's screen: a capture of the whole screen as the signed-in user sees it.
# --scale 150: at that display scale, into screen-150.png.
def "main screenshot" [--scale: int] {
	cd ($env.FILE_PWD | path join ../..)
	let host = start-vm
	mkdir $OUT
	sync $host
	let png = if $scale == null {
		"screen.png"
	} else {
		$"screen-($scale).png"
	}
	let scale_flag = if $scale == null {
		""
	} else {
		$" --scale ($scale)"
	}
	let build = $"nu deps/build.nu; nu scripts/spirv.nu; odin build examples/gallery -o:speed -collection:libs=. -out:($OUT)/gallery.exe; if \($LASTEXITCODE\) { exit 1 }"
	let show = $"nu tests/windows/desktop.nu ($OUT)/screen.log nu tests/windows/screen.nu ($OUT)/($png) --app ($OUT)/gallery.exe($scale_flag)"
	remote $host $"Set-Location C:\\dui; ($build); ($show); exit $LASTEXITCODE"
	^scp -q -i ($KEY | path expand) $"($host):C:/dui/($OUT)/($png)" $"($OUT)/($png)"
	print $"($OUT)/($png)"
}

def start-vm [] {
	if (^$UTMCTL status $VM | str trim) != "started" {
		^$UTMCTL start $VM
	}
	for _ in 1..300 {
		let ip = do -i { ^$UTMCTL ip-address $VM }
			| complete
			| get stdout
			| lines
			| where ($it =~ '^\d+\.\d+\.\d+\.\d+$')
			| get -o 0
		if $ip != null {
			let host = $"doui@($ip)"
			let probe = do -i { ^ssh ...(ssh-args) $host "exit 0" } | complete
			if $probe.exit_code == 0 {
				return $host
			}
		}

		sleep 2sec
	}
	error make {msg: $"($VM) didn't come up over SSH"}
}

def ssh-args [] {
	[-i ($KEY | path expand) -o BatchMode=yes -o ConnectTimeout=5]
}

def remote [host: string, command: string] {
	^ssh ...(ssh-args) $host $command
}

# The tracked and new files, replacing what an earlier copy left; build\ and the dependency caches
# stay, so builds there are incremental.
def sync [host: string] {
	let files = ^git ls-files -co --exclude-standard
		| lines
		| where { path exists }
	let clean = 'if (Test-Path C:\dui) { Get-ChildItem -Force C:\dui -Exclude build,deps | Remove-Item -Recurse -Force; Get-ChildItem -Force C:\dui\deps -Exclude .cache | Remove-Item -Recurse -Force }; New-Item -ItemType Directory -Force C:\dui | Out-Null'
	remote $host $clean
	$files
		| str join "\n"
		| with-env {COPYFILE_DISABLE: 1} { ^tar -cf - -T - }
		| ^ssh ...(ssh-args) $host 'tar -xf - -C C:\dui'
}

# The log and what the run left of the e2e shots, the behaviours' results and logs, and the
# examples' shots; each only if the run made it.
def fetch [host: string] {
	rm -rf $"($OUT)/e2e" $"($OUT)/behaviours/logs" $"($OUT)/examples" $"($OUT)/os"
	mkdir $"($OUT)/behaviours"
	let get = {|from_path: string, to_path: string|
		do -i { ^scp -q -r -i ($KEY | path expand) $"($host):C:/dui/($OUT)/($from_path)" $"($OUT)/($to_path)" }
			| complete
			| ignore
	}
	do $get run.log ""
	do $get e2e ""
	do $get behaviours/results.json behaviours
	do $get behaviours/logs behaviours
	do $get examples ""
	do $get os ""
}
