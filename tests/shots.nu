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
	let ci = $env.CI? | default ""
	let report_only = $os == macos and ($ci | is-not-empty)
	let differ = $"($out)/differ"
	rm -rf $differ
	mkdir $differ
	let kept = glob $"($approved)/*.png"
		| path parse
		| get stem
	let all_names = ($names ++ $kept)
		| uniq
		| sort
	mut problems = []
	mut to_compare = []
	for name in $all_names {
		let old_image = $"($approved)/($name).png"
		let new_image = $"($out)/($name).png"
		if $name not-in $names {
			$problems = ($problems | append {name: $name, why: "approved, but no shot makes it any more", files: [$old_image]})
		} else if not ($new_image | path exists) {
			$problems = ($problems | append {name: $name, why: "not taken: its part failed before the shot", files: []})
		} else if not ($old_image | path exists) {
			$problems = ($problems | append {name: $name, why: "no approved image", files: [$new_image]})
		} else {
			$to_compare = ($to_compare | append {name: $name, old: $old_image, new: $new_image, diff: $"($differ)/($name)-diff.png"})
		}
	}
	if ($to_compare | is-not-empty) {
		let list = $"($differ)/batch.tsv"
		$to_compare
			| each {|item| $"($item.name)\t($item.old)\t($item.new)\t($item.diff)" }
			| str join "\n"
			| save -f $list
		let res = ^$apps --compare-batch $list | complete
		rm -f $list
		if $res.exit_code != 0 {
			for item in $to_compare {
				$problems = ($problems | append {name: $item.name, why: $"can't compare: ($res.stderr | str trim)", files: [$item.old $item.new]})
			}
		} else {
			let by_name = $to_compare
				| reduce -f {} {|item, table| $table | insert $item.name $item }
			let output = $res.stdout
				| lines
				| where $it != ""
			for line in $output {
				let columns = $line | split row "\t"
				let name = $columns.0
				let entry = $by_name | get $name
				if $columns.1 != "OK" {
					$problems = ($problems | append {name: $name, why: $columns.2, files: [$entry.old $entry.new]})
					continue
				}
				let sizes = $columns.2
					| str trim
					| parse "{count} {old_size} {new_size}"
					| first
				if $sizes.count == "0" { continue }

				cp $entry.old $"($differ)/($name)-old.png"
				cp $entry.new $"($differ)/($name)-new.png"
				let size = if $sizes.old_size == $sizes.new_size {
					""
				} else {
					$"size ($sizes.new_size), approved ($sizes.old_size); "
				}
				$problems = ($problems | append {
					name: $name
					why: $"($size)($sizes.count) pixels differ"
					files: [$"($differ)/($name)-old.png" $"($differ)/($name)-new.png" $entry.diff]
				})
			}
		}
	}
	let problems = $problems | sort-by name
	for problem in $problems {
		let status = if $report_only {
			"differs"
		} else {
			"FAIL"
		}
		print $"($status) shot ($problem.name): ($problem.why)"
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
	let old_image = $"($approved)/($name).png"
	let new_image = $"($out)/($name).png"
	if $name not-in $names {
		return {name: $name, why: "approved, but no shot makes it any more", files: [$old_image]}
	}

	if not ($new_image | path exists) {
		return {name: $name, why: "not taken: its part failed before the shot", files: []}
	}

	if not ($old_image | path exists) {
		return {name: $name, why: "no approved image", files: [$new_image]}
	}

	let diff = $"($differ)/($name)-diff.png"
	let res = ^$apps --compare $old_image $new_image $diff | complete
	if $res.exit_code != 0 {
		return {name: $name, why: $"can't compare: ($res.stderr | str trim)", files: [$old_image $new_image]}
	}

	let sizes = $res.stdout
		| str trim
		| parse "{count} {old_size} {new_size}"
		| first
	if $sizes.count == "0" { return null }

	cp $old_image $"($differ)/($name)-old.png"
	cp $new_image $"($differ)/($name)-new.png"
	let size = if $sizes.old_size == $sizes.new_size {
		""
	} else {
		$"size ($sizes.new_size), approved ($sizes.old_size); "
	}
	{
		name: $name
		why: $"($size)($sizes.count) pixels differ"
		files: [$"($differ)/($name)-old.png" $"($differ)/($name)-new.png" $diff]
	}
}

# Approves the last e2e run's shots: all of them, or the named ones.
def main [...names: string] {
	cd ($env.FILE_PWD | path join ..)
	let os = $nu.os-info.name
	let out = if $os == macos {
		"build/e2e"
	} else {
		$"build/($os)/e2e"
	}
	let list = $"($out)/shots.txt"
	if not ($list | path exists) {
		print $"no e2e run in ($out): run `mise run e2e` first"
		exit 1
	}

	let shots = open $list | lines
	let approved = $"tests/shots/($os)"
	mkdir $approved
	let stale = glob $"($approved)/*.png"
		| path parse
		| get stem
		| where $it not-in $shots
	let chosen = if ($names | is-empty) {
		$shots ++ $stale
	} else {
		$names
	}
	mut fails = 0
	for name in $chosen {
		let new_image = $"($out)/($name).png"
		let old_image = $"($approved)/($name).png"
		if $name in $stale {
			rm $old_image
			print $"removed ($old_image): no shot makes it any more"
		} else if ($new_image | path exists) {
			cp $new_image $old_image
			print $"approved ($old_image)"
		} else {
			$fails += 1
			print $"no shot ($name) in ($out)"
		}
	}
	if $fails > 0 {
		exit 1
	}
}
