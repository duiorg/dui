#!/usr/bin/env nu
# The video renderer's frames, compared before lossy compression: a whole render, a range of it
# and one split between processes must agree, at every quality.
#
# `--save` also keeps this run; later runs must match it. Save before changing the renderer.

const OUT = "build/video-tests"
const BIN = "build/video-tests/scene"
const BASE = "build/video-tests/base.nuon"

def render [name: string, quality: string, jobs: int, range: string]: nothing -> list<string> {
	let mp4 = $"($OUT)/($name).mp4"
	with-env {VIDEO_QUALITY: $quality, VIDEO_RANGE: $range, VIDEO_JOBS: $jobs, VIDEO_X264: "-preset ultrafast -qp 0"} {
		^$BIN $mp4
	}
	if not ($"($OUT)/($name)-sheet.png" | path exists) { error make {msg: $"($name): no contact sheet"} }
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

def main [--save] {
	cd ($env.FILE_PWD | path dirname)
	mkdir $OUT
	^odin build tests/video -vet -o:speed $"-out:($BIN)"

	let runs = [draft standard best] | each {|quality|
		let whole = render $quality $quality 1 ""
		# A draft has half the frame rate.
		let per_second = if $quality == "draft" { 15 } else { 30 }
		let want = (4 * $per_second)
		if ($whole | length) != $want { error make {msg: $"($quality): ($whole | length) frames, not ($want)"} }
		if ($whole | uniq | length) < ($want // 2) { error make {msg: $"($quality): the frames barely change"} }

		let part = render $"($quality)-range" $quality 1 "2:3"
		same $"($quality) range" $part ($whole | skip (2 * $per_second) | first $per_second)
		for jobs in [2 5] {
			same $"($quality) in ($jobs) processes" (render $"($quality)-($jobs)" $quality $jobs "") $whole
			# Each process encodes its own part, which starts with a key frame.
			let keys = ^ffprobe -v error -select_streams v -show_entries packet=flags -of csv=p=0 $"($OUT)/($quality)-($jobs).mp4" | lines | where $it =~ "K" | length
			if $keys != $jobs { error make {msg: $"($quality): ($keys) parts, not ($jobs)"} }
		}
		print $"($quality): ($want) frames, range and splits agree"
		{quality: $quality, frames: $whole}
	}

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
