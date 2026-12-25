# Runs in the Windows VM's desktop session (tests/windows/vm.nu starts it through desktop.nu):
# builds the deps and the SPIR-V shaders, then runs the unit, vopr, GPU and e2e tests, each even if one
# before failed. They draw with Vulkan on lavapipe (lavapipe.nu), or with --d3d12 with Direct3D 12
# on WARP 1.0.23 (warp.nu, x64 machines only), which runs tests/d3d12 and just the pixel checks of vopr.
#   nu tests/windows/test.nu behaviours [filters]   tests/behaviours.nu, in build/windows/behaviours
#   nu tests/windows/test.nu examples               tests/examples.nu, in build/windows/examples
#   nu tests/windows/test.nu os [groups]            os.nu, the OS integration checks
use lavapipe.nu use-lavapipe
use warp.nu use-warp

def main [--d3d12] {
	if $d3d12 {
		use-warp
	}
	prepare $d3d12
	# The standalone shader probe uses vendor:sdl3. It needs the DLL beside
	# build/windows/d3d12.exe even when the inbox WARP probe ran in build/.
	if $d3d12 {
		let odin_root = ^odin root | str trim
		cp ($odin_root | path join vendor sdl3 SDL3.dll) build/windows/
	}
	let tests = $env.PWD | path join build windows tests.exe
	# On Arm, Windows translates a new x64 binary while it first runs, slowly enough to fail the
	# timing tests (a decoder deadline, the scheduler's floor); so there that run only warms it up.
	let unit = if $env.PROCESSOR_ARCHITECTURE == "ARM64" {
		print "== unit, a first run to have it translated"
		rm -f $tests
		try {
			^odin test tests -vet $"-out:($tests)" o+e> build/windows/unit-first.log
		} catch { }
		[$tests]
	} else {
		[odin test tests -vet $"-out:($tests)"]
	}
	# A test build loads DUI_WARP's WARP and includes the stress renderer restart.
	let gpu = [odin run tests/gpu -vet -define:DUI_ASSERTS=true -define:DUI_TEST=true -out:build/windows/gpu-tests.exe]
	let d3d12_steps = if $d3d12 {
		[{name: d3d12, cmd: [odin run tests/d3d12 -vet -out:build/windows/d3d12.exe]}]
	} else {
		[]
	}
	# Vulkan already ran the simulation suite. Exercise solo rendering on WARP too.
	let vopr = [odin run tests/vopr -collection:libs=. -vet -define:DUI_ASSERTS=true -o:minimal -out:build/windows/vopr.exe]
	let vopr_cmd = if $d3d12 {
		$vopr | append [-define:DUI_TEST=true -- --pixels]
	} else {
		$vopr
	}
	let steps = [
		[name cmd];
		[unit $unit]
		[gpu $gpu]
		[e2e [$nu.current-exe tests/e2e.nu]]
		[vopr $vopr_cmd]
	] | append $d3d12_steps
	let results = $steps | each {|step|
		print $"== ($step.name)"
		let passed = try {
			run-external ...$step.cmd
			true
		} catch {
			false
		}
		{name: $step.name, ok: $passed}
	}
	print ""
	$results
		| each {|result|
			let status = if $result.ok {
				'pass'
			} else {
				'FAIL'
			}
			print $"($status) ($result.name)"
		}
		| ignore
	let all_passed = $results | all { $in.ok }
	if not $all_passed {
		exit 1
	}
}

def --wrapped "main behaviours" [...args: string] {
	prepare false
	^$nu.current-exe tests/behaviours.nu ...$args
}

def "main os" [...groups: string] {
	prepare false
	^$nu.current-exe tests/windows/os.nu ...$groups
}

def --wrapped "main examples" [...args: string] {
	prepare false
	^$nu.current-exe tests/examples.nu ...$args
}

def --env prepare [d3d12: bool] {
	cd ($env.FILE_PWD | path join ../..)
	^$nu.current-exe deps/build.nu
	^$nu.current-exe scripts/spirv.nu
	if not $d3d12 {
		use-lavapipe
	}
	mkdir build/windows
}
