#!/usr/bin/env nu

def main [] {
	cd $env.FILE_PWD
	let version = "0.23.2"
	let sha = "c7fa84f8f34fca909f662375737a54f98b17cf9eae51fffd94ab3d9f662e3681"
	let dir = ".cache/accesskit"
	if ($"($dir)/.version" | path exists) and (open --raw $"($dir)/.version" | decode utf-8 | str trim) == $version {
		return
	}
	let tmp = mktemp -d
	try {
		let zip = $"($tmp)/accesskit.zip"
		^curl -fsSL -o $zip $"https://github.com/AccessKit/accesskit-c/releases/download/($version)/accesskit-c-($version).zip"
		let got = open --raw $zip | hash sha256
		if $got != $sha {
			error make {msg: $"($zip): sha256 ($got), want ($sha)"}
		}
		let lib = $"accesskit-c-($version)/lib/macos/arm64/static/libaccesskit.a"
		^unzip -q $zip $lib -d $tmp
		mkdir $dir
		mv -f $"($tmp)/($lib)" $"($dir)/libaccesskit.a"
		$version | save -f $"($dir)/.version"
	} finally {
		rm -rf $tmp
	}
}
