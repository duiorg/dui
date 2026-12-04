# Runs inside the Linux image: builds the deps, then the unit, GPU and e2e tests, or with `behaviours`
# the behaviour tests (arguments go to tests/behaviours.nu).
def main [] {
	prepare
	^odin test tests -vet -out:build/linux/tests
	^odin run tests/gpu -vet -out:build/linux/gpu-tests
	^nu tests/e2e.nu
}

def "main behaviours" [...args: string] {
	prepare
	^nu tests/behaviours.nu ...$args
}

def --env prepare [] {
	cd ($env.FILE_PWD | path join ../..)
	^nu deps/build.nu
	mkdir build/linux
	^nu scripts/spirv.nu
}
