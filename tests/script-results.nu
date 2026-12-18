# A process may discard dui.run's exit code. Check the script's own result too,
# including the assertion count, so a truncated run can't pass.
export def script-complete [lines: list<string>, checks: int, --no-gpu]: nothing -> bool {
	if $checks == 0 or ($lines | any { $in starts-with "FAIL" }) { return false }

	let done = $lines | where { $in starts-with "done:" }
	if ($done | length) != 1 { return false }

	let paints = if $no_gpu {
		"0"
	} else {
		"[1-9][0-9]*"
	}
	$done.0 =~ $'^done: ($checks) ok, 0 failed, [1-9][0-9]* frames, ($paints) paints$'
}
