# Builds tests/apps, the program with every test app in it, when a source changed since. Returns its
# path, or "" if it doesn't build.
export def build-apps []: nothing -> string {
	let os = $nu.os-info.name
	let dir = if $os == macos {
		"build"
	} else {
		$"build/($os)"
	}
	let exe = if $os == windows {
		".exe"
	} else {
		""
	}
	let bin = $"($dir)/test-apps($exe)"
	# On Linux and Windows the tests build dui from the source; the dist is the Mac's.
	let libs = if $os == macos {
		"build/dist"
	} else {
		"."
	}
	if ($bin | path exists) {
		let dui = if $os == macos {
			"build/dist/dui"
		} else {
			"dui"
		}
		let sources = [tests/apps tests/behaviours/apps examples $dui]
			| each {|source| glob $"($source)/**/*.{odin,a,lib,txt,json}" }
			| flatten
		if (ls $bin | get modified.0) > (ls ...$sources | get modified | math max) {
			return $bin
		}
	}
	mkdir $dir
	let temp_bin = $"($dir)/test-apps.($nu.pid)($exe)"
	let dui_flags = $env.DUI? | default $"-collection:libs=($libs)"
	let flags = $dui_flags | split row " "
	let odin_flags = [
		$"-out:($temp_bin)"
		"-vet"
		"-o:speed"
		"-use-separate-modules"
		"-define:DUI_TEST=true"
		...$flags
	]
	let result = ^odin build tests/apps ...$odin_flags | complete
	if $result.exit_code != 0 {
		print $"build of tests/apps failed:\n($result.stderr)"
		return ""
	}
	mv -f $temp_bin $bin
	$bin
}
