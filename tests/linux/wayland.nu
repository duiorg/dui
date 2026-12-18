#!/usr/bin/env nu
# Runs inside the Linux image under sway (tests/linux/linux.nu --wayland nu tests/linux/test.nu os):
# apps as a user runs them on Wayland, checked from other Wayland clients: the clipboard and
# primary selection through wl-clipboard, closing from the compositor, and the title bar. The apps
# act through their own --dui-do steps; a virtual keyboard (wtype) gives the seat the keyboard
# focus and serials a real one would. Prints ok/FAIL per check.

const OUT = "build/linux/wayland"

def main [] {
	cd ($env.FILE_PWD | path join ../..)
	mkdir $OUT
	let gallery = build examples/gallery gallery
	let quitter = build tests/behaviours/apps/sy-336 sy-336
	let keyboard_pid = ^sh -c "wtype -s 3600000 x > /dev/null 2>&1 & echo $!" | str trim
	let results = [
		(guard clipboard {|| check-clipboard $gallery })
		(guard image {|| check-image $quitter })
		(guard close {|| check-close $gallery $quitter })
		(guard decorations {|| check-decorations $gallery })
		(guard ime {|| check-ime $gallery })
	]
		| flatten
	^sh -c $"kill ($keyboard_pid) 2>/dev/null; true"
	for result in $results {
		let status = if $result.ok {
			'ok  '
		} else {
			'FAIL'
		}
		print $"($status) ($result.what)"
	}
	let fail_count = $results
		| where not ok
		| length
	if $fail_count > 0 {
		print $"($fail_count) check\(s\) failed"
		exit 1
	}
	print "all checks passed"
}

def build [source: string, name: string]: nothing -> string {
	let exe = $"($OUT)/($name)"
	let flags = [-o:minimal -use-separate-modules -define:DUI_TEST=true -collection:libs=.]
	^odin build $source $"-out:($exe)" ...$flags

	$exe
}

def guard [name: string, body: closure]: nothing -> list {
	try {
		do $body
	} catch {|error|
		[{ok: false, what: $"($name) stopped: ($error.msg)"}]
	}
}

def check [ok: bool, what: string, got: any = null]: nothing -> record {
	let detail = if $ok or $got == null {
		$what
	} else {
		$"($what), got ($got | to nuon)"
	}
	{ok: $ok, what: $detail}
}

# Starts exe in the background, shown, on the real clock; steps "" runs it as a user would.
def launch [exe: string, name: string, steps: string = "", --env-extra: record = {}]: nothing -> record {
	let log = $"($OUT)/($name).log"
	let app_flags = if $steps == "" {
		""
	} else {
		$"--dui-show --dui-clock=real '--dui-do=($steps)'"
	}
	let pid = with-env $env_extra { ^sh -c $"($exe) ($app_flags) > ($log) 2>&1 & echo $!" | str trim }
	{pid: $pid, log: $log}
}

def alive [app: record]: nothing -> bool {
	let state = ^ps -o stat= -p $app.pid
		| complete
		| get stdout
		| str trim
	$state != "" and not ($state starts-with "Z")
}

# The app's own step results once it's done, as lines.
def finish [app: record, seconds: int = 20]: nothing -> list<string> {
	if $seconds > 0 {
		poll $seconds {|| not (alive $app) } | ignore
	}
	^sh -c $"kill ($app.pid) 2>/dev/null; true"
	open --raw $app.log | lines
}

def poll [seconds: int, test: closure]: nothing -> bool {
	for _ in 1..($seconds * 10) {
		if (do $test) { return true }

		sleep 100ms
	}
	false
}

def --wrapped paste [...flags: string]: nothing -> string {
	^wl-paste -n ...$flags
		| complete
		| get stdout
}

def passed [lines: list<string>, step: string]: nothing -> bool {
	$"ok   ($step)" in $lines
}

# The window sway shows for a title: its border is "csd" when the app draws its own.
def window [title: string]: nothing -> record {
	let tree = tree-nodes (^swaymsg -t get_tree -r | from json)
	let found = $tree
		| where {|node|
			let node_name = $node.name? | default ""
			$node.type? == "floating_con" and ($node_name | str contains $title)
		}
		| get -o 0
	let window_node = $found | default {}
	$window_node
}

def tree-nodes [node: record]: nothing -> list<record> {
	let children = $node.nodes? | default []
	let floating = $node.floating_nodes? | default []
	let kids = $children ++ $floating
	let descendants = $kids
		| each {|child| tree-nodes $child }
		| flatten
	[($node | reject -o nodes floating_nodes)] ++ $descendants
}

def check-clipboard [exe: string]: nothing -> list {
	"from wl-copy" | ^wl-copy
	let steps = [
		'idle;wait-real:500;click:@option:Forms;idle;click:@textbox:Name'
		'key:mod+v;expect:value="from wl-copy";type:!;key:mod+a;key:mod+c;wait-real:3000'
		'click:@textbox:Email;mclick:@textbox:Email;expect:value="middle";wait-real:300'
	]
		| str join ";"
	let app = launch $exe clipboard $steps
	let copied = poll 10 {|| (paste) == "from wl-copy!" }
	let primary = paste --primary
	"middle" | ^wl-copy --primary
	let lines = finish $app
	[
		(check (passed $lines 'expect value="from wl-copy"') "pastes what another Wayland client copied" ($lines | where { $in =~ 'expect' }))
		(check $copied "a copy reaches another Wayland client" (paste))
		(check ($primary == "from wl-copy!") "a field's selection becomes the primary selection" $primary)
		(check (passed $lines 'expect value="middle"') "middle click pastes another client's primary selection" ($lines | where { $in =~ 'middle' }))
	]
}

def check-image [exe: string]: nothing -> list {
	let app = launch $exe image 'idle;wait-real:500;click:@button:Copy image;wait-real:2000'
	let offered = poll 10 {|| (^wl-paste -l | complete | get stdout | lines) has "image/png" }
	let bytes = ^wl-paste -t image/png
		| complete
		| get stdout
		| into binary
		| bytes at 1..3
		| decode
	finish $app | ignore
	[(check ($offered and $bytes == "PNG") "an image copy reaches another Wayland client as image/png" $bytes)]
}

# sway's kill asks the window to close (xdg_toplevel.close), as a title bar's close button does.
def check-close [gallery: string, quitter: string]: nothing -> list {
	let watched = launch $quitter close-watched 'idle;wait-real:3000;expect:Asked to quit: 1;wait-real:300'
	sleep 1500ms
	^swaymsg '[title="^sy-336$"]' kill
		| complete
		| ignore
	sleep 500ms
	let stayed = alive $watched
	let lines = finish $watched
	let plain = launch $gallery close-plain
	poll 10 {|| (window "dui gallery") != {} } | ignore
	^swaymsg '[title="dui gallery"]' kill
		| complete
		| ignore
	let quit = poll 5 {|| not (alive $plain) }
	finish $plain | ignore
	[
		(check ($stayed and (passed $lines "expect Asked to quit: 1")) "closing from the compositor asks an app that watches quit" $lines)
		(check $quit "closing the window from the compositor quits an app that doesn't watch")
	]
}

# sway offers server-side title bars (xdg-decoration), which SDL takes. GNOME offers none, and
# SDL draws its own through libdecor there: SDL_VIDEO_WAYLAND_PREFER_LIBDECOR takes that path here,
# and LIBDECOR_FORCE_CSD has libdecor draw rather than ask sway.
def check-decorations [gallery: string]: nothing -> list {
	let server = launch $gallery decor-server
	poll 10 {|| (window "dui gallery") != {} } | ignore
	sleep 1sec
	let ssd_border = window "dui gallery" | get -o border
	let ssd = $ssd_border | default ""
	^grim $"($OUT)/decor-server.png"
	finish $server 0 | ignore
	poll 5 {|| (window "dui gallery") == {} } | ignore
	let client = launch $gallery decor-libdecor --env-extra {SDL_VIDEO_WAYLAND_PREFER_LIBDECOR: "1", LIBDECOR_FORCE_CSD: "1"}
	poll 10 {|| (window "dui gallery") != {} } | ignore
	sleep 1sec
	let csd_border = window "dui gallery" | get -o border
	let csd = $csd_border | default ""
	^grim $"($OUT)/decor-libdecor.png"
	let log = finish $client 0
	[
		(check ($ssd == "normal") "the compositor draws the title bar when it offers to" $ssd)
		(check ($csd == "csd" and not ($log | any { $in =~ 'No plugins found' })) "libdecor draws the title bar where the compositor doesn't" {border: $csd, log: $log})
	]
}

# Japanese through fcitx5-anthy, an input method on sway's input-method-v2 that reaches SDL over
# text-input-v3, as on GNOME and KDE. The app writes a file once its field has focus; the composed
# text isn't in the field's value, so the check is that the field's pixels change and change back.
def check-ime [exe: string]: nothing -> list {
	let conf = $env.HOME | path join .config/fcitx5
	mkdir $conf
	[
		"[Groups/0]" "Name=Default" "Default Layout=us" "DefaultIM=anthy"
		"[Groups/0/Items/0]" "Name=keyboard-us" "[Groups/0/Items/1]" "Name=anthy"
		"[GroupOrder]" "0=Default"
	]
		| str join "\n"
		| save -f $"($conf)/profile"
	"[Behavior]\nActiveByDefault=True\n" | save -f $"($conf)/config"
	let ime_pid = ^sh -c $"fcitx5 > ($OUT)/fcitx5.log 2>&1 & echo $!" | str trim
	let gdbus_args = [
		call
		--session
		--dest org.freedesktop.DBus
		--object-path /org/freedesktop/DBus
		--method org.freedesktop.DBus.NameHasOwner
		org.fcitx.Fcitx5
	]
	let up = poll 10 {|| (^gdbus ...$gdbus_args | complete | get stdout) =~ "true" }
	if not $up { return [(check false "fcitx5 starts")] }

	sleep 1sec
	let ready_file = $"($OUT)/ime-ready"
	rm -f $ready_file
	let app = launch $exe ime $'idle;click:@option:Forms;idle;click:@textbox:Name;file-write:($ready_file)|1;wait-real:6000;snapshot'
	if not (poll 15 {|| $ready_file | path exists }) {
		return [(check false "the app focuses its field" (finish $app 0))]
	}

	sleep 300ms
	let field = field-rect $exe "dui gallery"
	field-shot $field ime-empty
	^wtype -d 100 niho
	sleep 500ms
	field-shot $field ime-composing
	^wtype -k Escape
	sleep 500ms
	field-shot $field ime-cancelled
	^wtype -d 100 nihon -k Return
	let lines = finish $app
	^sh -c $"kill ($ime_pid) 2>/dev/null; true"
	let shown = pixels-differ ime-empty ime-composing
	let gone = pixels-differ ime-empty ime-cancelled
	[
		(check ($shown > 100 and $gone < 60) "the text being composed shows in the field until cancelled" {shown: $shown, after_escape: $gone})
		(check ($lines | any { $in =~ 'textbox "Name" value="にほん"' }) "fcitx5-anthy composes and commits にほん" ($lines | where { $in =~ 'textbox "Name"' }))
	]
}

# The Name field's left part on screen: the window's content origin plus where a scripted run of
# the same size puts the field's centre.
def field-rect [exe: string, title: string]: nothing -> record {
	let at = ^$exe "--dui-do=idle;click:@option:Forms;idle;snapshot"
		| lines
		| parse -r '^\s*textbox "Name".* @(?<x>\d+),(?<y>\d+)$'
		| first
	let found = window $title
	let field_half_width = 200
	let field_half_height = 15
	let field_x = $found.rect.x + $found.window_rect.x + ($at.x | into int) - $field_half_width
	let field_y = $found.rect.y + $found.window_rect.y + ($at.y | into int) - $field_half_height
	{x: $field_x, y: $field_y}
}

def field-shot [at: record, name: string] {
	let field_width = 400
	let field_height = 30
	^grim -g $"($at.x),($at.y) ($field_width)x($field_height)" $"($OUT)/($name).png"
}

def pixels-differ [before: string, after: string]: nothing -> float {
	^magick compare -metric AE $"($OUT)/($before).png" $"($OUT)/($after).png" null:
		| complete
		| get stderr
		| split row " "
		| first
		| into float
}
