#!/usr/bin/env nu
# Checks a dui zip the way an app uses it: unpacks it as libs/dui in a new project holding the todo
# example, importing "libs/dui", and builds that for this machine. The build needs this platform's
# library and shaders, so it fails when the zip lacks them.
#   scripts/check-zip.nu build/dui-v1.2.0.zip              in a new temporary folder
#   scripts/check-zip.nu build/dui-v1.2.0.zip --dir path   in path, replacing its libs/dui

def main [zip: string, --dir: string] {
	let zip = $zip | path expand
	let chosen = $dir | default (mktemp -d)
	let dir = $chosen | path expand
	let libs = $dir | path join libs
	rm -rf ($libs | path join dui)
	mkdir $libs
	if (which unzip | is-empty) {
		^tar -xf $zip -C $libs
	} else {
		^unzip -q $zip -d $libs
	}
	let app = $env.FILE_PWD | path join ../examples/todo/main.odin
	open --raw $app
		| decode utf-8
		| str replace '"libs:dui"' '"libs/dui"'
		| save -f ($dir | path join main.odin)
	let name = if $nu.os-info.name == windows {
		"todo.exe"
	} else {
		"todo"
	}
	let exe = $dir | path join $name
	^odin build $dir -vet -o:minimal $"-out:($exe)"
	print $"built ($exe) from ($zip | path basename)"
}
