#!/usr/bin/env nu
# The e2e shots' approved images, in tests/shots/<os>. tests/e2e.nu compares each shot with its
# own (shots-compare); `nu tests/shots.nu [NAME...]` approves the last run's: all, or the named ones.

# Compares the shots named in out with the approved ones and prints each that differs. Returns how
# many fail the run.
export def shots-compare [apps: string, out: string, names: list<string>]: nothing -> int {
	let os = $nu.os-info.name
	let approved = $"tests/shots/($os)"
	if not ($approved | path exists) {
		print $"shots: none approved for ($os) yet \(($approved)\), so not compared"
		return 0
	}
	# CI's Mac may draw text and edges unlike the Mac that approved them: report, don't fail, for now.
	let report_only = $os == macos and ($env.CI? | default "" | is-not-empty)
	let differ = $"($out)/differ"
	rm -rf $differ
	mkdir $differ
	let kept = glob $"($approved)/*.png" | path parse | get stem
	let all_names = $names ++ $kept | uniq | sort
	mut problems = []
	mut to_compare = []
	for name in $all_names {
		let old = $"($approved)/($name).png"
		let new = $"($out)/($name).png"
		if $name not-in $names {
			$problems = ($problems | append {name: $name, why: "approved, but no shot makes it any more", files: [$old]})
		} else if not ($new | path exists) {
			$problems = ($problems | append {name: $name, why: "not taken: its part failed before the shot", files: []})
		} else if not ($old | path exists) {
			$problems = ($problems | append {name: $name, why: "no approved image", files: [$new]})
		} else {
			$to_compare = ($to_compare | append {name: $name, old: $old, new: $new, diff: $"($differ)/($name)-diff.png"})
		}
	}
	if ($to_compare | is-not-empty) {
		let list = $"($differ)/batch.tsv"
		$to_compare | each {|c| $"($c.name)\t($c.old)\t($c.new)\t($c.diff)" } | str join "\n" | save -f $list
		let res = ^$apps --compare-batch $list | complete
		rm -f $list
		if $res.exit_code != 0 {
			for c in $to_compare {
				$problems = ($problems | append {name: $c.name, why: $"can't compare: ($res.stderr | str trim)", files: [$c.old $c.new]})
			}
		} else {
			let by_name = $to_compare | reduce -f {} {|c, acc| $acc | insert $c.name $c }
			for line in ($res.stdout | lines | where $it != "") {
				let cols = $line | split row "\t"
				let name = $cols.0
				let c = $by_name | get $name
				if $cols.1 != "OK" {
					$problems = ($problems | append {name: $name, why: $cols.2, files: [$c.old $c.new]})
					continue
				}
				let found = $cols.2 | str trim | parse "{count} {old_size} {new_size}" | first
				if $found.count == "0" { continue }
				cp $c.old $"($differ)/($name)-old.png"
				cp $c.new $"($differ)/($name)-new.png"
				let size = if $found.old_size == $found.new_size { "" } else { $"size ($found.new_size), approved ($found.old_size); " }
				$problems = ($problems | append {
					name: $name
					why: $"($size)($found.count) pixels differ"
					files: [$"($differ)/($name)-old.png" $"($differ)/($name)-new.png" $c.diff]
				})
			}
		}
	}
	let problems = $problems | sort-by name
	for problem in $problems {
		print $"(if $report_only { 'differs' } else { 'FAIL' }) shot ($problem.name): ($problem.why)"
		$problem.files | each { print $"  ($in)" } | ignore
	}
	if ($problems | is-empty) {
		print $"shots: all ($names | length) match ($approved)"
		return 0
	}
	print $"shots: ($problems | length) don't match ($approved); `mise run e2e:approve [NAME...]` approves them"
	if $report_only {
		print "shots: on CI's Mac, so not failing yet"
		return 0
	}
	$problems | length
}

def shot-problem [apps: string, out: string, approved: string, differ: string, names: list<string>, name: string]: nothing -> any {
	let old = $"($approved)/($name).png"
	let new = $"($out)/($name).png"
	if $name not-in $names {
		return {name: $name, why: "approved, but no shot makes it any more", files: [$old]}
	}
	if not ($new | path exists) {
		return {name: $name, why: "not taken: its part failed before the shot", files: []}
	}
	if not ($old | path exists) {
		return {name: $name, why: "no approved image", files: [$new]}
	}
	let diff = $"($differ)/($name)-diff.png"
	let res = ^$apps --compare $old $new $diff | complete
	if $res.exit_code != 0 {
		return {name: $name, why: $"can't compare: ($res.stderr | str trim)", files: [$old $new]}
	}
	let found = $res.stdout | str trim | parse "{count} {old_size} {new_size}" | first
	if $found.count == "0" { return null }

	cp $old $"($differ)/($name)-old.png"
	cp $new $"($differ)/($name)-new.png"
	let size = if $found.old_size == $found.new_size { "" } else { $"size ($found.new_size), approved ($found.old_size); " }
	{
		name: $name
		why: $"($size)($found.count) pixels differ"
		files: [$"($differ)/($name)-old.png" $"($differ)/($name)-new.png" $diff]
	}
}

# Approves the last e2e run's shots: all of them, or the named ones.
def main [...names: string] {
	cd ($env.FILE_PWD | path join ..)
	let os = $nu.os-info.name
	let out = if $os == macos { "build/e2e" } else { $"build/($os)/e2e" }
	let list = $"($out)/shots.txt"
	if not ($list | path exists) {
		print $"no e2e run in ($out): run `mise run e2e` first"
		exit 1
	}
	let shots = open $list | lines
	let approved = $"tests/shots/($os)"
	mkdir $approved
	let stale = glob $"($approved)/*.png" | path parse | get stem | where $it not-in $shots
	let chosen = if ($names | is-empty) { $shots ++ $stale } else { $names }
	mut fails = 0
	for name in $chosen {
		let new = $"($out)/($name).png"
		let old = $"($approved)/($name).png"
		if $name in $stale {
			rm $old
			print $"removed ($old): no shot makes it any more"
		} else if ($new | path exists) {
			cp $new $old
			print $"approved ($old)"
		} else {
			$fails += 1
			print $"no shot ($name) in ($out)"
		}
	}
	if $fails > 0 { exit 1 }
}
