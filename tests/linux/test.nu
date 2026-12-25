# Runs inside the Linux image: builds the deps, then the unit, vopr, GPU and e2e tests; with `behaviours`
# the behaviour tests (arguments go to tests/behaviours.nu); with `os` the OS integration checks
# (os.nu on X11, wayland.nu under linux.nu --wayland); with `examples` a shot of every example.
def main [] {
	prepare
	^odin test tests -vet -out:build/linux/tests
	^odin run tests/vopr -collection:libs=. -vet -define:DUI_ASSERTS=true -o:minimal -out:build/linux/vopr
	^odin run tests/gpu -vet -define:DUI_TEST=true -define:DUI_ASSERTS=true -out:build/linux/gpu-tests
	^nu tests/e2e.nu
}

def --wrapped "main behaviours" [...args: string] {
	prepare
	^nu tests/behaviours.nu ...$args
}

def "main os" [] {
	prepare
	^nu (if ($env.DUI_WAYLAND? | default "") == "1" { "tests/linux/wayland.nu" } else { "tests/linux/os.nu" })
}

def "main examples" [...names: string] {
	prepare
	^nu tests/examples.nu ...$names
}

def --env prepare [] {
	cd ($env.FILE_PWD | path join ../..)
	^nu deps/build.nu
	mkdir build/linux
	^nu scripts/spirv.nu
}
