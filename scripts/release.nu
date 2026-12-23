#!/usr/bin/env nu
# Cuts a release from a Mac: tests macOS here, takes the Linux and Windows libraries from the CI run
# of this commit, zips them all, then tags and publishes. See RELEASING.md.
#   scripts/release.nu v1.2.0
#   scripts/release.nu v1.2.0 --dry-run   stop once the zip is built and checked

const FROM_CI = [libdui_linux_amd64.a libdui_linux_arm64.a libdui_windows_amd64.lib gpu.vert.spv gpu.frag.spv]

def main [tag: string, --dry-run] {
	cd ($env.FILE_PWD | path join ..)
	if $nu.os-info.name != macos {
		error make {msg: "a release is cut on a Mac, which builds and tests the macOS library"}
	}

	let changed = ^git status --porcelain | str trim
	if $changed != "" {
		error make {msg: $"there are uncommitted changes:\n($changed)"}
	}
	^git fetch --quiet --tags origin main
	let commit = ^git rev-parse HEAD | str trim
	if $commit != (^git rev-parse origin/main | str trim) {
		error make {msg: "this commit is not the last one of origin/main"}
	}
	if (^git tag --list $tag | str trim) != "" {
		error make {msg: $"there is a tag ($tag) already"}
	}

	let runs = ^gh run list --workflow ci.yml --commit $commit --status success --json databaseId
		| from json
	if ($runs | is-empty) {
		error make {msg: $"CI has no green run for ($commit | str substring 0..6)"}
	}

	^mise run test
	^mise run e2e
	^mise run e2e:behaviours:fast

	# dui/ may hold older ones, so each has to come from CI.
	let from_ci = "build/release-libs"
	rm -rf $from_ci
	^gh run download ($runs | first | get databaseId) --pattern "lib-*" --dir $from_ci
	for name in $FROM_CI {
		let found = glob $"($from_ci)/**/($name)"
		if ($found | is-empty) {
			error make {msg: $"the CI run has no ($name)"}
		}
		cp ($found | first) $"dui/($name)"
		# Newer than gpu.wgsl, by which dist.nu tells the shaders are current.
		touch $"dui/($name)"
	}

	^scripts/dist.nu --version $tag --all
	let zip = $"build/dui-($tag).zip"
	^scripts/check-zip.nu $zip
	if $dry_run {
		print $"not published: ($zip)"
		return
	}

	let libs = [libdui_darwin_arm64.a ...$FROM_CI]
		| where $it =~ '^libdui_'
		| each { $"dui/($in)" }
	^git tag $tag
	^git push origin $tag
	^gh release create $tag $zip ...$libs --verify-tag --title $tag --generate-notes
}
