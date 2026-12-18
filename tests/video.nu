#!/usr/bin/env nu
# The video renderer's frames, compared before lossy compression: a whole render, a range of it
# and one split between processes must agree, at every quality.
#
# `--save` also keeps this run; later runs must match it. Save before changing the renderer.

const OUT = "build/video-tests"
const BIN = "build/video-tests/scene"
const BASE = "build/video-tests/base.nuon"

def render [name: string, quality: string, jobs: int, range: string, sheet: bool]: nothing -> list<string> {
	let mp4 = $"($OUT)/($name).mp4"
	let env_vars = {
		VIDEO_QUALITY: $quality
		VIDEO_RANGE: $range
		VIDEO_JOBS: $jobs
		VIDEO_X264: "-preset ultrafast -qp 0"
		VIDEO_NO_SHEET: (if $sheet { "" } else { "1" })
	}
	with-env $env_vars {
		^$BIN $mp4
	}
	if $sheet and not ($"($OUT)/($name)-sheet.png" | path exists) { error make {msg: $"($name): no contact sheet"} }
	^ffmpeg -loglevel error -i $mp4 -f framemd5 -
		| lines
		| where not ($it starts-with "#")
		| each { split row "," | last | str trim }
}

def same [what: string, got: list<string>, want: list<string>] {
	if $got == $want { return }
	let differ = $got | zip $want | enumerate | where {|p| $p.item.0 != $p.item.1 } | get index
	error make {msg: $"($what): ($got | length) frames for ($want | length), first different one is ($differ | get -o 0)"}
}

def needs-build []: nothing -> bool {
	if not ($BIN | path exists) { return true }
	let bin_time = (ls $BIN).0.modified
	let sources = [tests/video video dui] | each {|dir| glob $"($dir)/**/*.{odin,a,lib,metal}" } | flatten
	(ls ...$sources | get modified | math max) > $bin_time
}

def main [--save] {
	cd ($env.FILE_PWD | path dirname)
	mkdir $OUT
	if (needs-build) {
		^odin build tests/video -vet -o:minimal $"-out:($BIN)"
	}

	let runs = [draft standard best] | enumerate | par-each {|entry|
		let quality = $entry.item
		let per_second = if $quality == "draft" { 15 } else { 30 }
		let want = (4 * $per_second)
		let checks = [
			{kind: whole, name: $quality, jobs: 1, range: "", sheet: ($quality == "draft")}
			{kind: range, name: $"($quality)-range", jobs: 1, range: "2:3", sheet: false}
			{kind: split, name: $"($quality)-2", jobs: 2, range: "", sheet: false}
			{kind: split, name: $"($quality)-5", jobs: 5, range: "", sheet: false}
		] | par-each {|c| $c | insert frames (render $c.name $quality $c.jobs $c.range $c.sheet) }

		let whole = $checks | where kind == whole | get 0.frames
		if ($whole | length) != $want { error make {msg: $"($quality): ($whole | length) frames, not ($want)"} }
		if ($whole | uniq | length) < ($want // 2) { error make {msg: $"($quality): the frames barely change"} }

		let part = $checks | where kind == range | get 0.frames
		same $"($quality) range" $part ($whole | skip (2 * $per_second) | first $per_second)
		for split in ($checks | where kind == split) {
			same $"($quality) in ($split.jobs) processes" $split.frames $whole
			# Each process encodes its own part, which starts with a key frame.
			let keys = ^ffprobe -v error -select_streams v -show_entries packet=flags -of csv=p=0 $"($OUT)/($split.name).mp4" | lines | where $it =~ "K" | length
			if $keys != $split.jobs { error make {msg: $"($quality): ($keys) parts, not ($split.jobs)"} }
		}
		print $"($quality): ($want) frames, range and splits agree"
		{at: $entry.index, quality: $quality, frames: $whole}
	} | sort-by at | reject at

	if $save {
		$runs | save -f $BASE
		print $"saved ($BASE)"
	} else if ($BASE | path exists) {
		for pair in ($runs | zip (open $BASE)) {
			same $"($pair.0.quality) against the saved run" $pair.0.frames $pair.1.frames
		}
		print "same frames as the saved run"
	}
}
