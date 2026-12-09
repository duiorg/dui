#!/usr/bin/env nu
# Runs a command in the signed-in user's desktop session and waits for it, for windows that must
# be on screen: SSH sessions have no desktop. The command's output lands in the log, which this
# follows; exits with the command's code. The user must be signed in (auto-logon in the VM).
#   nu tests/windows/desktop.nu build/windows/test.log nu tests/windows/test.nu

def --wrapped main [log: string, ...cmd: string] {
	let log = $log | path expand
	let dir = $log | path dirname
	mkdir $dir
	let name = $"dui-($log | path parse | get stem)"
	let done = $"($log).exit"
	let job = $"($log).cmd"
	rm -f $log $done
	# Quoted when cmd would read part of it: a space, or a pipe, redirect or escape character.
	let line = $cmd | each {|a| if ($a =~ '[ &|<>^()]') { $'"($a)"' } else { $a } } | str join " "
	# cmd, since a task runs one command line; it writes the exit code once the command ends.
	[
		"@echo off"
		$"cd /d \"($env.PWD)\""
		$"($line) > \"($log)\" 2>&1"
		$"echo %ERRORLEVEL% > \"($done)\""
	] | str join "\r\n" | save -f $job
	# As XML for the priority: by default a task runs below normal, which slows the tests down and
	# breaks the timing ones.
	let task = $"($log).xml"
	# No XML declaration: schtasks refuses one that says UTF-8.
	[
		'<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">'
		$"<Principals><Principal id=\"user\"><UserId>($env.USERNAME)</UserId><LogonType>InteractiveToken</LogonType></Principal></Principals>"
		'<Settings><Priority>4</Priority><ExecutionTimeLimit>PT0S</ExecutionTimeLimit><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries></Settings>'
		$"<Actions Context=\"user\"><Exec><Command>cmd</Command><Arguments>/c \"($job)\"</Arguments></Exec></Actions>"
		'</Task>'
	] | str join "\r\n" | save -f $task
	for args in [[/create /tn $name /xml $task /f] [/run /tn $name]] {
		let r = ^schtasks ...$args | complete
		if $r.exit_code != 0 { error make {msg: $"schtasks: ($r.stderr | str trim)"} }
	}
	mut shown = 0
	loop {
		let finished = $done | path exists
		if ($log | path exists) {
			let text = open --raw $log | decode utf-8
			let lines = $text | lines
			let lines = if $finished or ($text | str ends-with "\n") { $lines } else { $lines | drop 1 }
			$lines | skip $shown | each { print $in } | ignore
			$shown = $lines | length
		}
		if $finished { break }
		sleep 500ms
	}
	^schtasks /delete /tn $name /f | ignore
	exit (open --raw $done | decode utf-8 | str trim | into int)
}
