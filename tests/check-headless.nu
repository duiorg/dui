# A small set using one app so CI only builds the gallery. The caller has
# already built the platform libraries and shaders (and the dist on macOS).
use std/assert
use windows/lavapipe.nu use-lavapipe
use script-results.nu script-complete

def main [--headless-only, --reuse-e2e] {
	cd ($env.FILE_PWD | path join ..)
	let os = $nu.os-info.name
	if $os == windows { use-lavapipe }
	let out = if $os == macos { "build/behaviours" } else { $"build/($os)/behaviours" }

	# A zero exit code alone used to pass failing or incomplete scripts.
	let done = "done: 1 ok, 0 failed, 12 frames, 2 paints"
	assert (script-complete ["ok   expect Button" $done] 1)
	assert not (script-complete ["ok   expect Button" "FAIL expect Slider" $done] 1)
	assert not (script-complete ["ok   expect Button"] 1)
	assert not (script-complete ["done: 1 ok, 1 failed, 12 frames, 2 paints"] 1)
	assert not (script-complete [$done] 1 --no-gpu)

	# Accessibility, scroll, selection, platform-specific rename, drag, tab and composition.
	let ids = [AX-002 AX-069 AX-102 AX-104 CO-101 CO-133 FO-001 SY-236]
	# E2E builds the same gallery with the same flags. Keep the timestamp so the
	# runner can still rebuild it if the sources have changed.
	if $reuse_e2e {
		let exe = if $os == windows { ".exe" } else { "" }
		let bin = $out | path dirname
		mkdir $"($out)/bin"
		cp --preserve [mode timestamps] $"($bin)/gallery-test($exe)" $"($out)/bin/gallery($exe)"
	}
	let build_start = date now
	^nu tests/behaviours.nu --headless-only --build-only ...$ids
	print $"Gallery preparation took ((date now) - $build_start)"
	# Eight simultaneous software renderers can exhaust the per-script time
	# limit on two-core runners. Give both modes the same single worker.
	let fast_start = date now
	^nu tests/behaviours.nu --threads 1 --headless-only ...$ids
	print $"Headless behaviours took ((date now) - $fast_start)"
	let fast = assertions $out $ids headless
	if $headless_only { return }
	let rendered_start = date now
	^nu tests/behaviours.nu --threads 1 --headless-only --rendered ...$ids
	print $"Rendered behaviours took ((date now) - $rendered_start)"
	assert equal $fast (assertions $out $ids rendered)
}

def assertions [out: string, ids: list<string>, mode: string] {
	let results = open $"($out)/results.json"
	assert equal ($results | get id) $ids
	$results | each {|r|
		assert equal $r.mode $mode
		assert equal $r.status "pass"
		assert equal $r.served? "pass"
		let log = open --raw $"($out)/logs/($r.id).log" | decode utf-8 | lines
		assert (script-complete $log $r.checks --no-gpu=($mode == headless))
		{id: $r.id, checks: ($log | where { $in starts-with "ok " })}
	}
}
