#!/usr/bin/env nu
# Installs what dui builds and tests with on Windows, once bootstrap.ps1 has put nu there: Odin as
# mise.toml pins it, Rust as deps/resvg_ffi/rust-toolchain.toml pins it, CMake, Ninja and ffmpeg,
# and for Vulkan naga and glslang (scripts/spirv.nu), the Vulkan loader and Mesa's lavapipe
# (lavapipe.nu). Rust is x64-hosted even on Arm, since Odin only targets x64 and the MSVC libraries
# it links are x64. The tools go on the user's PATH, or on GITHUB_PATH in GitHub Actions. Visual
# Studio Build Tools (C++ workload) are not installed here.

const CMAKE = {version: "4.5.1", x86_64: "bfe6eadb245dc8213e0d3feea316b520cb2aae92f5667ffd76059ba6b05c430c", aarch64: "6782f11382941bb85c406eb3bd32a702222d8956535ae9cec5ee77395be2cc78"}
const FFMPEG = {version: "9.1", sum: "b9bbbb3acece000cbeec994f856649354e52c773807841e78908374b24d658fd"}
const NINJA = {version: "1.13.2", x86_64: "07fc8261b42b20e71d1720b39068c2e14ffcee6396b76fb7a795fb460b78dc65", aarch64: "e52f0bdef9dfb1003229dbd6508a508c4073fd017247002adc66e5e806cb0391"}
const GLSLANG = {version: "16.7.0", x86_64: "33ac52645145fe2f31f4d7bd451d9b5b8843a38d43efb8945aab49cc9fe28ae1", aarch64: "501b1776d55e752cda7e30c27ee5ccb810a95808a8c437bd7f6b3f6bd760c64e"}
const MESA = {version: "26.3.1", sum: "64e84cf13d67dd354640bf443ed0445e6a83afd06a5729f0750b3744d633b3f1"}
const VULKAN = {version: "1.4.309.0", sum: "7d969f4d7b44e387667d3148f61559497c22d50cbe3d50adc9e5409afbce2df1"}

def main [--tools: string = 'C:\tools'] {
	let repo_root = $env.FILE_PWD | path join ../.. | path expand
	let is_arm = $env.PROCESSOR_ARCHITECTURE == "ARM64"
	let arch = if $is_arm {
		"aarch64"
	} else {
		"x86_64"
	}

	let odin = open ($repo_root | path join mise.toml) | get tools.odin
	install $"($tools)/odin" $odin $"https://github.com/odin-lang/Odin/releases/download/($odin)/odin-windows-amd64-($odin).zip" null
	let cmake_arch = if $is_arm {
		"arm64"
	} else {
		"x86_64"
	}
	install $"($tools)/cmake" $CMAKE.version $"https://github.com/Kitware/CMake/releases/download/v($CMAKE.version)/cmake-($CMAKE.version)-windows-($cmake_arch).zip" ($CMAKE | get $arch)
	let ninja_zip = if $is_arm {
		"ninja-winarm64.zip"
	} else {
		"ninja-win.zip"
	}
	install $"($tools)/ninja" $NINJA.version $"https://github.com/ninja-build/ninja/releases/download/v($NINJA.version)/($ninja_zip)" ($NINJA | get $arch)
	# For the harness's recordings (record steps); x64 only.
	install $"($tools)/ffmpeg" $FFMPEG.version $"https://github.com/GyanD/codexffmpeg/releases/download/($FFMPEG.version)/ffmpeg-($FFMPEG.version)-essentials_build.zip" $FFMPEG.sum
	install $"($tools)/glslang" $GLSLANG.version $"https://github.com/KhronosGroup/glslang/releases/download/($GLSLANG.version)/glslang-($GLSLANG.version)-windows-($arch)-release.zip" ($GLSLANG | get $arch)
	# Both hold builds for several architectures; dui is x64, so lavapipe.nu uses their x64 ones.
	install $"($tools)/mesa" $MESA.version $"https://github.com/pal1000/mesa-dist-win/releases/download/($MESA.version)/mesa3d-($MESA.version)-release-msvc.7z" $MESA.sum
	install $"($tools)/vulkan" $VULKAN.version $"https://sdk.lunarg.com/sdk/download/($VULKAN.version)/windows/VulkanRT-($VULKAN.version)-Components.zip" $VULKAN.sum
	# Registered rather than named in VK_DRIVER_FILES, which the loader ignores in elevated
	# processes, as SSH sessions are.
	let icd = $"($tools)\\mesa\\x64\\lvp_icd.x86_64.json"
	^reg add 'HKLM\SOFTWARE\Khronos\Vulkan\Drivers' /v $icd /t REG_DWORD /d 0 /f | ignore
	add-path [
		$"($tools)\\nu"
		$"($tools)\\odin"
		$"($tools)\\cmake\\bin"
		$"($tools)\\ninja"
		$"($tools)\\ffmpeg\\bin"
		$"($tools)\\glslang\\bin"
		$"($tools)\\naga\\bin"
	]

	let rust = open ($repo_root | path join deps/resvg_ffi/rust-toolchain.toml) | get toolchain.channel
	let host = "x86_64-pc-windows-msvc"
	if (which rustup | is-empty) {
		let init = $tools | path join rustup-init.exe
		^curl -fsSL --retry 3 -o $init $"https://static.rust-lang.org/rustup/dist/($host)/rustup-init.exe"
		^$init -y --profile minimal --default-host $host --default-toolchain $rust
	} else {
		^rustup set default-host $host
		^rustup toolchain install $rust --profile minimal
	}
	# deps/build.nu renames resvg's symbols with llvm-objcopy.
	^rustup component add llvm-tools --toolchain $"($rust)-($host)"
	let naga = open ($repo_root | path join mise.toml) | get tools | get 'cargo:naga-cli'
	let naga_stamp = $tools | path join naga .version
	let stamp_exists = $naga_stamp | path exists
	let current_naga = if $stamp_exists {
		open --raw $naga_stamp
			| decode utf-8
			| str trim
	} else {
		null
	}
	if not $stamp_exists or $current_naga != $naga {
		^cargo $"+($rust)" install --locked naga-cli --version $naga --root ($tools | path join naga)
		$naga | save -f $naga_stamp
	}
	print "toolchain ready; open a new shell to pick up PATH"
}

# Puts the zip's contents in dir, unless dir already holds this version.
def install [dir: string, version: string, url: string, checksum: any] {
	let stamp = $dir | path join .version
	if ($stamp | path exists) and (open --raw $stamp | decode utf-8 | str trim) == $version {
		return
	}

	let temp_dir = $env.TEMP | path join $"dui-setup-($nu.pid)"
	mkdir $temp_dir
	try {
		let zip = $temp_dir | path join download.zip
		print $"fetching ($url)"
		^curl -fsSL --retry 3 -o $zip $url
		if $checksum != null {
			let actual = open --raw $zip | hash sha256
			if $actual != $checksum {
				error make {msg: $"($url): sha256 ($actual), want ($checksum)"}
			}
		}
		let unpacked_dir = $temp_dir | path join unpacked
		mkdir $unpacked_dir
		^tar -xf $zip -C $unpacked_dir
		let entries = ls $unpacked_dir
		let top_dir = if ($entries | length) == 1 and ($entries.0.type == dir) {
			$entries.0.name
		} else {
			$unpacked_dir
		}
		rm -rf $dir
		mv $top_dir $dir
		$version | save -f $stamp
	} finally {
		rm -rf $temp_dir
	}
}

def add-path [dirs: list<string>] {
	if "GITHUB_PATH" in $env {
		$dirs
			| each { $"($in)\n" }
			| str join
			| save -a $env.GITHUB_PATH
		return
	}
	let user_path = ^powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path', 'User')" | str trim
	let existing = $user_path
		| split row ";"
		| where $it != ""
	let missing_dirs = $dirs | where $it not-in $existing
	if ($missing_dirs | is-empty) { return }

	let new_path = $existing
		| prepend $missing_dirs
		| str join ";"
	^powershell -NoProfile -Command $"[Environment]::SetEnvironmentVariable\('Path', '($new_path)', 'User'\)"
}
