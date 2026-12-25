#!/usr/bin/env nu
# Whether the working tree's dui puts out exactly what an older one did: both are built with the
# current tests, and every VOPR build (tests/vopr/digest.odin) and GPU test image
# (tests/gpu/digest.odin) is compared bit for bit. The old build and its digests are kept in
# build/same/SHA, so a repeat only builds and runs the new side.
#   mise run same [REF] [--app APP] [--no-gpu]

const FLAGS = [-define:DUI_ASSERTS=true -o:minimal]
# Differences located in detail, of each kind.
const SHOW = 3
# A lock older than this was left by a run that died.
const STALE_LOCK = 15min

def fail [message: string] {
	print -e $message
	exit 2
}

# The tests, the example apps they run and the saved scenarios: the same on both sides.
def tests-copy [root: string, dir: string] {
	mkdir $"($dir)/tests"
	for part in [tests/vopr tests/gpu] {
		^cp -R $"($root)/($part)" $"($dir)/($part)"
	}
	^cp -R $"($root)/examples" $"($dir)/examples"
}

# Inputs of the build git doesn't hold, such as the prebuilt library.
def ignored-link [root: string, dir: string] {
	let ignored = ^git -C $root ls-files --others --ignored --exclude-standard dui | lines
	for file in $ignored {
		^ln -sf $"($root)/($file)" $"($dir)/($file)"
	}
}

def tests-hash [dir: string, root: string]: nothing -> string {
	let files = glob $"($dir)/{tests,examples}/**/*" --no-dir | sort
	let contents = $files | each {|file|
		$"($file | path relative-to $dir) (open --raw $file | hash sha256)"
	}
	let ignored = ^git -C $root ls-files --others --ignored --exclude-standard dui
		| lines
		| each {|file|
			let info = ls -l $"($root)/($file)" | first
			$"($file) ($info.size) ($info.modified)"
		}
	$contents
		| append $ignored
		| str join "\n"
		| hash sha256
		| str substring 0..11
}

# What failed to build, or nothing.
def build [dir: string, gpu: bool]: nothing -> string {
	let targets = [vopr] | append (if $gpu {
		[gpu]
	} else {
		[]
	})
	$targets
		| par-each {|test|
			let out = if $test == "vopr" {
				$"($dir)/vopr"
			} else {
				$"($dir)/gpu-tests"
			}
			let flags = if $test == "gpu" { $FLAGS | append "-define:DUI_TEST=true" } else { $FLAGS }
			let built = ^odin build $"($dir)/tests/($test)" $"-collection:libs=($dir)" ...$flags $"-out:($out)" | complete
			if $built.exit_code != 0 {
				$"tests/($test):\n($built.stdout)($built.stderr)"
			} else {
				""
			}
		}
		| str join ""
}

# The digests of one side, run where its tests and assets are; cached where `cache` is true.
def digests [dir: string, app: string, gpu: bool, cache: bool]: nothing -> record {
	let vopr_out = $"($dir)/vopr-($app | default -e all).digest"
	let gpu_out = $"($dir)/gpu.digest"
	let jobs = [vopr] | append (if $gpu {
		[gpu]
	} else {
		[]
	})
	let half_cores = ([((sys cpu | length) // 2) 1] | math max)
	let workers = $env.VOPR_WORKERS? | default ($half_cores | into string)
	$jobs
		| par-each {|job|
			let out = if $job == "vopr" {
				$vopr_out
			} else {
				$gpu_out
			}
			let cached = $cache and ($out | path exists)
			if not $cached {
				let temp = $"($out).(random uuid)"
				let args = if $job == "vopr" {
					[digest $temp] | append ($app | default -e [])
				} else {
					[digest $temp]
				}
				let bin = if $job == "vopr" {
					"./vopr"
				} else {
					"./gpu-tests"
				}
				let ran = do {
					cd $dir
					with-env { VOPR_WORKERS: $workers } { ^$bin ...$args }
				}
					| complete
				if $ran.exit_code != 0 or not ($temp | path exists) {
					error make {msg: $"($dir): ($job) digest failed:\n($ran.stdout)($ran.stderr)"}
				}
				^mv -f $temp $out
			}
		}
	let vopr_digests = open --raw $vopr_out | lines
	let gpu_digests = if $gpu {
		open --raw $gpu_out | lines
	} else {
		[]
	}
	{vopr: $vopr_digests, gpu: $gpu_digests}
}

def lock-take [lock: string] {
	loop {
		if (^mkdir $lock | complete).exit_code == 0 { return }

		let held = ls -D $lock | get -o 0.modified
		let now = date now
		if $held != null and ($now - $held) > $STALE_LOCK {
			^rm -rf $lock
			continue
		}
		sleep 200ms
	}
}

# The old dui from git with the current tests, built and run once per ref and tests.
def old-side [root: string, sha: string, new_dir: string, app: string, gpu: bool]: nothing -> record {
	let tests = tests-hash $new_dir $root
	let base = $"($root)/build/same/($sha)"
	let dir = $"($base)/($tests)"
	mkdir $base
	let lock = $"($base)/lock"
	lock-take $lock
	let result = try {
		let marker = if $gpu {
			"built-gpu"
		} else {
			"built-vopr"
		}
		if not ($"($dir)/($marker)" | path exists) {
			if not ($"($dir)/dui" | path exists) {
				mkdir $dir
				^git -C $root archive $sha dui | ^tar -x -C $dir
				ignored-link $root $dir
				tests-copy $new_dir $dir
			}

			let failed = build $dir $gpu
			if $failed != "" {
				^rm -rf $lock
				fail $"The current tests don't compile against the old dui \(($sha | str substring 0..9)\): ($failed)"
			}
			touch $"($dir)/($marker)"
		}
		digests $dir $app $gpu true
	} catch {|err|
		^rm -rf $lock
		fail $"old side: ($err.msg)"
	}
	^rm -rf $lock
	$result | insert dir $dir
}

def new-side [root: string, dir: string, app: string, gpu: bool]: nothing -> record {
	let failed = build $dir $gpu
	if $failed != "" {
		fail $"can't build the new side: ($failed)"
	}

	digests $dir $app $gpu false | insert dir $dir
}

# The working tree as it is now, so edits made meanwhile don't land half way through a build.
def new-snapshot [root: string, dir: string] {
	mkdir $dir
	let files = ^git -C $root ls-files --cached --others --exclude-standard dui
		| lines
		| where {|file| ($"($root)/($file)" | path exists) }
	$files
		| str join "\n"
		| ^rsync -a --files-from=- $"($root)/" $"($dir)/"
	ignored-link $root $dir
	tests-copy $root $dir
}

def run-in [dir: string, bin: string, args: list<string>]: nothing -> list<string> {
	do {
		cd $dir
		^$"./($bin)" ...$args
	}
		| complete
		| get stdout
		| lines
}

def digest-table [lines: list<string>, words: int]: nothing -> record {
	$lines | reduce -f {} {|line, table|
		let parts = $line | split row " "
		$table | insert ($parts | first $words | str join " ") ($parts | skip $words | str join " ")
	}
}

# Where a VOPR run first differs: the build, then the field.
def vopr-locate [old_dir: string, new_dir: string, run: string, old: string, new: string] {
	let parts = $run | split row " "
	let args = if $parts.0 == "saved" {
		[$"tests/vopr/saved/($parts.1)"]
	} else {
		$parts
	}
	let title = if $parts.0 == "saved" {
		$"saved ($parts.1)"
	} else {
		$"($parts.0) seed ($parts.1)"
	}
	let digest_args = ["--digest-builds"] | append $args
	let old_builds = run-in $old_dir vopr $digest_args
		| where ($it starts-with "build ")
	let new_builds = run-in $new_dir vopr $digest_args
		| where ($it starts-with "build ")
	let count = [($old_builds | length) ($new_builds | length)] | math max
	let at = 0..<$count
		| where {|index| ($old_builds | get -o $index) != ($new_builds | get -o $index) }
		| get -o 0
	if $at == null {
		print $"($title): every build is the same, but the run isn't: ($old) -> ($new)"
		return
	}
	# The default is worked out first, so it must not fail where only the old side has the build.
	let source = $old_builds | get -o $at | default ($new_builds | get -o $at)
	let line = $source | split row " "
	let copy = $line.1
	let build_number = $line.2
	let copy_name = if $copy == "0" {
		"fast"
	} else {
		"slow"
	}
	let text_args = ["--digest-text" $copy $build_number] | append $args
	let old_text = run-in $old_dir vopr $text_args
	let new_text = run-in $new_dir vopr $text_args
	let step_line = $new_text | where ($it starts-with "# step") | get -o 0 | default "# step ?"
	let step = $step_line | str substring 2..
	let old_fields = $old_text | where {|it| not ($it starts-with "#") and ($it | str contains " = ") }
	let new_fields = $new_text | where {|it| not ($it starts-with "#") and ($it | str contains " = ") }
	print $"($title), ($step), ($copy_name) copy, build ($build_number):"
	if ($old_text | any {|it| $it == "# no such build" }) {
		print $"  the old side has no build ($build_number): it ran fewer"
	}
	if ($new_text | any {|it| $it == "# no such build" }) {
		print $"  the new side has no build ($build_number): it ran fewer"
	}
	let field_count = [($old_fields | length) ($new_fields | length)] | math max
	let field_at = 0..<$field_count
		| where {|index| ($old_fields | get -o $index) != ($new_fields | get -o $index) }
		| get -o 0
	if $field_at == null {
		print "  the fields written out are the same; only their hash differs"
		return
	}
	let old_field = $old_fields | get -o $field_at | default "(nothing)"
	let new_field = $new_fields | get -o $field_at | default "(nothing)"
	let path = $old_field | split row " = " | first
	let new_path = $new_field | split row " = " | first
	if $path == $new_path {
		let old_value = $old_field | split row " = " | skip 1 | str join " = "
		let new_value = $new_field | split row " = " | skip 1 | str join " = "
		print $"  ($path): ($old_value) -> ($new_value)"
	} else {
		print $"  old: ($old_field)\n  new: ($new_field)"
	}
}

def gpu-locate [old_dir: string, new_dir: string, name: string, old: string, new: string] {
	let file = $name
		| split row " "
		| str join "-"
	let saves = [[dir save]; [$old_dir $"($new_dir)/old-images"] [$new_dir $"($new_dir)/new-images"]]
	for side in $saves {
		run-in $side.dir gpu-tests [digest $"($side.save)/digest.txt" --save $side.save $name] | ignore
	}
	let where = run-in $new_dir gpu-tests [digest-diff $"($saves.0.save)/($file).rgba" $"($saves.1.save)/($file).rgba"]
	print $"($name): ($where | str join ' ')"
	print $"  ($saves.0.save)/($file).png\n  ($saves.1.save)/($file).png"
}

def main [ref: string = "refs/wip/base", --app: string = "", --no-gpu] {
	let root = ^git -C $env.FILE_PWD rev-parse --show-toplevel | str trim
	let resolved = ^git -C $root rev-parse --verify --quiet $"($ref)^{commit}" | complete
	if $resolved.exit_code != 0 {
		fail $"no such ref: ($ref)"
	}

	let sha = $resolved.stdout | str trim
	let gpu = not $no_gpu
	let started = date now

	# What earlier runs that differed left to look at.
	let old_new = glob $"($root)/build/same/new-*" --no-file
		| where {|dir| ((date now) - (ls -D $dir | first | get modified)) > 1hr }
	for dir in $old_new { ^rm -rf $dir }
	let new_dir = $"($root)/build/same/new-(random uuid)"
	new-snapshot $root $new_dir
	let sides = [old new] | par-each {|side|
		if $side == "old" {
			{side: old, result: (old-side $root $sha $new_dir $app $gpu)}
		} else {
			{side: new, result: (new-side $root $new_dir $app $gpu)}
		}
	}
	let old = $sides | where side == old | first | get result
	let new = $sides | where side == new | first | get result

	let old_runs = digest-table $old.vopr 2
	let new_runs = digest-table $new.vopr 2
	let runs_differ = $new_runs
		| columns
		| where {|run| ($old_runs | get -o $run) != ($new_runs | get $run) }
	let old_gpu = $old.gpu
		| reduce -f {} {|line, table|
			let key = $line | split row " " | drop 2 | str join " "
			$table | insert $key $line
		}
	let new_gpu = $new.gpu
		| reduce -f {} {|line, table|
			let key = $line | split row " " | drop 2 | str join " "
			$table | insert $key $line
		}
	let images_differ = $new_gpu
		| columns
		| where {|name| ($old_gpu | get -o $name) != ($new_gpu | get $name) }
	let builds = $new.vopr
		| each {|line|
			let parts = $line | split row " "
			let has_counts = ($parts | length) >= 6 and $parts.2 != "crash"
			if $has_counts {
				($parts.3 | into int) + ($parts.5 | into int)
			} else {
				0
			}
		}
		| math sum
	let seconds = ((date now) - $started) | format duration sec

	let no_diffs = ($runs_differ | is-empty) and ($images_differ | is-empty)
	if $no_diffs {
		^rm -rf $new_dir
		print $"same: ($new.vopr | length) runs, ($builds) builds, ($new.gpu | length) screens \(($seconds)\)"
		return
	}
	print $"DIFFERENT from ($ref): ($runs_differ | length) of ($new.vopr | length) runs, ($images_differ | length) of ($new.gpu | length) images"
	for run in ($runs_differ | first $SHOW) {
		let old_run = $old_runs | get -o $run | default ""
		vopr-locate $old.dir $new_dir $run $old_run ($new_runs | get $run)
	}
	if ($runs_differ | length) > $SHOW {
		let more = $runs_differ | skip $SHOW | first 20 | str join ", "
		print $"  and runs: ($more)"
	}
	for name in ($images_differ | first $SHOW) {
		let old_image = $old_gpu | get -o $name | default ""
		gpu-locate $old.dir $new_dir $name $old_image ($new_gpu | get $name)
	}
	if ($images_differ | length) > $SHOW {
		let more = $images_differ | skip $SHOW | first 20 | str join ", "
		print $"  and images: ($more)"
	}
	print $"\(the new side is kept in ($new_dir))"
	exit 1
}
