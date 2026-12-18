# Builds tests/apps, the program with every test app in it, when a source changed since. Returns its
# path, or "" if it doesn't build.
export def build-apps []: nothing -> string {
	let os = $nu.os-info.name
	let dir = if $os == macos { "build" } else { $"build/($os)" }
	let exe = if $os == windows { ".exe" } else { "" }
	let bin = $"($dir)/test-apps($exe)"
	# On Linux and Windows the tests build dui from the source; the dist is the Mac's.
	let libs = if $os == macos { "build/dist" } else { "." }
	if ($bin | path exists) {
		let dui = if $os == macos { "build/dist/dui" } else { "dui" }
		let sources = [tests/apps tests/behaviours/apps examples $dui] | each {|src| glob $"($src)/**/*.{odin,a,lib,txt,json}" } | flatten
		if (ls $bin | get modified.0) > (ls ...$sources | get modified | math max) { return $bin }
	}
	mkdir $dir
	let tmp = $"($dir)/test-apps.($nu.pid)($exe)"
	let flags = $env.DUI? | default $"-collection:libs=($libs)" | split row " "
	let res = ^odin build tests/apps $"-out:($tmp)" -vet -o:speed -use-separate-modules -define:DUI_TEST=true ...$flags | complete
	if $res.exit_code != 0 {
		print $"build of tests/apps failed:\n($res.stderr)"
		return ""
	}
	mv -f $tmp $bin
	$bin
}
