#!/usr/bin/env nu
# Runs inside the Linux image (tests/linux/test.nu os): the gallery as a user runs it on X11, driven
# with real X events (xdotool) and checked from other clients: the accessibility tree over AT-SPI,
# the clipboard and primary selection through xclip, IME through ibus, and a file drop over XDND.
# Prints ok/FAIL per check.

use display.nu with-display

const OUT = "build/linux/os"
# AtspiRole by number, as Atspi.role_get_name names them (AccessKit has no GetRoleName).
const ROLES = "invalid|accelerator label|alert|animation|arrow|calendar|canvas|check box|check menu item|color chooser|column header|combo box|date editor|desktop icon|desktop frame|dial|dialog|directory pane|drawing area|file chooser|filler|focus traversable|font chooser|frame|glass pane|html container|icon|image|internal frame|label|layered pane|list|list item|menu|menu bar|menu item|option pane|page tab|page tab list|panel|password text|popup menu|progress bar|button|radio button|radio menu item|root pane|row header|scroll bar|scroll pane|separator|slider|spin button|split pane|status bar|table|table cell|table column header|table row header|tearoff menu item|terminal|text|toggle button|tool bar|tool tip|tree|tree table|unknown|viewport|window|extended|header|footer|paragraph|ruler|application|autocomplete|editbar|embedded|entry|chart|caption|document frame|heading|page|section|redundant object|form|link|input method window|table row|tree item|document spreadsheet|document presentation|document text|document web|document email|comment|list box|grouping|image map|notification|info bar|level bar|title bar|block quote|audio|video|definition|article|landmark|log|marquee|math|rating|timer|static|math fraction|math root|subscript|superscript|description list|description term|description value|footnote|content deletion|content insertion|mark|suggestion|push button menu|switch"

def main [] {
	cd ($env.FILE_PWD | path join ../..)
	mkdir $OUT
	let exe = $"($OUT)/gallery"
	^odin build examples/gallery $"-out:($exe)" -o:minimal -use-separate-modules -define:DUI_TEST=true -collection:libs=.
	let fails = with-display 90 {|| run-checks $exe }
	if $fails > 0 {
		print $"($fails) check\(s\) failed"
		exit 1
	}
	print "all checks passed"
}

def run-checks [exe: string]: nothing -> int {
	# Where the widgets sit, from a scripted run: the window has the same size when run for real.
	let buttons = places $exe "idle;snapshot"
	let forms = places $exe "idle;click:@option:Forms;idle;snapshot"
	let text = places $exe "idle;click:@option:Text;idle;snapshot"

	enable-atspi
	let ibus = start-ibus
	let app = with-env {XMODIFIERS: "@im=ibus"} { launch $exe } | insert ibus $ibus
	let results = [
		(guard atspi {|| check-atspi $app $buttons })
		(guard clipboard {|| check-clipboard $app $buttons $forms })
		(guard primary {|| check-primary $app $forms $text })
		(guard ime {|| check-ime $app $forms })
		(guard close {|| check-close $app })
		(guard drop {|| check-drop })
	] | flatten
	^sh -c $"kill ($app.pid) 2>/dev/null; true"
	do -i { ^ibus exit } | complete | ignore
	for r in $results {
		print $"(if $r.ok { 'ok  ' } else { 'FAIL' }) ($r.what)"
	}
	$results | where not ok | length
}

# A group's checks, or one failure saying where it stopped.
def guard [name: string, body: closure]: nothing -> list {
	try { do $body } catch {|e| [{ok: false, what: $"($name) stopped: ($e.msg) ($e.debug? | default '' | str substring 0..300)"}] }
}

# role "label" -> centre, from the app's snapshot.
def places [exe: string, steps: string]: nothing -> record {
	^$exe $"--dui-do=($steps)" | lines | parse -r '^\s*(?<node>\S.*?) @(?<x>-?\d+),(?<y>-?\d+)$'
	| each {|r| {node: ($r.node | str replace -r ' (focused|selected|checked|current|hasmenu|haspopup|\d+ of \d+).*$' ''), x: ($r.x | into int), y: ($r.y | into int)} }
	| reduce -f {} {|r, acc| if $r.node in $acc { $acc } else { $acc | insert $r.node {x: $r.x, y: $r.y} } }
}

def launch [exe: string]: nothing -> record {
	let log = $"($OUT)/gallery.log"
	let pid = ^sh -c $"($exe) > ($log) 2>&1 & echo $!" | str trim
	let wid = ^xdotool search --sync --onlyvisible --name "dui gallery" | lines | first
	^xdotool windowactivate --sync $wid
	sleep 1sec
	{pid: $pid, wid: $wid}
}

def click [app: record, at: record, --button: int = 1, --count: int = 1] {
	^xdotool mousemove --window $app.wid $at.x $at.y click --repeat $count --delay 80 $button
	sleep 300ms
}

def keys [...keys: string] {
	^xdotool key --delay 60 ...$keys
	sleep 300ms
}

def xtype [text: string] {
	^xdotool type --delay 60 $text
	sleep 300ms
}

def shot [name: string] {
	^import -window root $"($OUT)/($name).png"
}

def check [ok: bool, what: string, got: any = null]: nothing -> record {
	{ok: $ok, what: (if $ok or $got == null { $what } else { $"($what), got ($got | to nuon)" })}
}

def clip-get [selection: string = "clipboard"]: nothing -> string {
	^xclip -o -selection $selection | complete | get stdout
}

# Hands the selection to xclip, which serves it as another X client until something else takes it.
def clip-set [text: string, selection: string = "clipboard"] {
	$text | ^xclip -selection $selection -loops 0
	sleep 200ms
}

def check-clipboard [app: record, buttons: record, forms: record]: nothing -> list {
	click $app ($buttons | get 'option "Forms"')
	click $app ($forms | get 'textbox "Name"')
	clip-set "from xclip"
	keys ctrl+a ctrl+v
	xtype "!"
	keys ctrl+a ctrl+c
	[(check ((clip-get) == "from xclip!") "paste from another X client, copy back to it" (clip-get))]
}

def check-primary [app: record, forms: record, text: record]: nothing -> list {
	# The Name field still has its text selected from check-clipboard.
	let selected = check ((clip-get primary) == "from xclip!") "a field's selection becomes the primary selection" (clip-get primary)
	clip-set "middle" primary
	click $app ($forms | get 'textbox "Email"')
	click $app ($forms | get 'textbox "Email"') --button 2
	keys ctrl+a ctrl+c
	let pasted = check ((clip-get) == "middle") "middle click pastes the primary selection" (clip-get)

	click $app ($forms | get 'option "Text"')
	let para = $text | columns | where { $in starts-with 'text "Immediate mode' } | first
	click $app ($text | get $para) --count 2
	shot primary-word
	let got = clip-get primary
	let word = check ($got =~ '^\w+$' and ($para | str contains $got)) "a double-clicked word in text becomes the primary selection" $got
	[$selected $pasted $word]
}

# Openbox's Alt+F4 asks the window to close (WM_DELETE_WINDOW); closing the last window quits.
# Nothing reaps the app here, so it ends as a zombie.
def check-close [app: record]: nothing -> list {
	keys alt+F4
	sleep 1sec
	let state = ^ps -o stat= -p $app.pid | complete | get stdout | str trim
	[(check ($state == "" or ($state starts-with "Z")) "closing the window from the window manager quits the app" $state)]
}

# A file dragged from another app (xdnd.py, over XDND) onto the canvas example, whose drop region
# adds a card named after the file. The app waits, shown, then checks its own tree.
def check-drop []: nothing -> list {
	let exe = $"($OUT)/canvas"
	^odin build examples/canvas $"-out:($exe)" -o:minimal -use-separate-modules -define:DUI_TEST=true -collection:libs=.
	let ready = $"($OUT)/drop-ready"
	rm -f $ready
	let log = $"($OUT)/canvas.log"
	let steps = $'idle;file-write:($ready)|1;wait-real:4000;expect:text "landscape.png"'
	let pid = ^sh -c $"($exe) --dui-show --dui-clock=real '--dui-do=($steps)' > ($log) 2>&1 & echo $!" | str trim
	for _ in 1..100 {
		if ($ready | path exists) { break }
		sleep 100ms
	}
	let wid = ^xdotool search --sync --onlyvisible --name "^Canvas$" | lines | first
	let geo = ^xdotool getwindowgeometry --shell $wid | lines | parse "{k}={v}" | transpose -r -d
	let x = ($geo.X | into int) + ($geo.WIDTH | into int) // 2
	let y = ($geo.Y | into int) + ($geo.HEIGHT | into int) // 2
	let drag = ^python3 tests/linux/xdnd.py $wid $x $y /dui/examples/gallery/assets/landscape.png | complete
	for _ in 1..60 {
		if (^sh -c $"kill -0 ($pid) 2>/dev/null" | complete).exit_code != 0 { break }
		sleep 100ms
	}
	let lines = open --raw $log | lines
	[(check ($drag.exit_code == 0 and ('ok   expect text "landscape.png"' in $lines)) "a file dropped from another X client lands in the drop region" {xdnd: ($drag.stdout | str trim), app: ($lines | where { $in =~ '^(ok|FAIL)' })})]
}

# The ibus daemon with its XIM server: SDL on X11 talks to input methods over XIM (XMODIFIERS).
# Anthy starts in Latin mode, which passes keys through; 0 is Hiragana.
def start-ibus []: nothing -> string {
	^gsettings set org.freedesktop.ibus.engine.anthy.common input-mode 0
	^ibus-daemon --daemonize --replace --panel=disable --xim
	# The XIM server too, as a desktop has it before apps start.
	for _ in 1..100 {
		let address = do -i { ^ibus address } | complete | get stdout | str trim
		let xim = ^xprop -root XIM_SERVERS | complete | get stdout
		if ($address starts-with "unix:") and ($xim =~ "ibus") { return $address }
		sleep 100ms
	}
	""
}

# `ibus engine NAME` switches but exits 1 without a panel, so its status says nothing.
def engine [name: string] {
	^ibus engine $name | complete | ignore
	sleep 500ms
}

# Japanese through ibus-anthy: romaji is composed in the field, Enter commits the kana. The
# composed text isn't in the field's value, so the check is that the field's pixels change.
def check-ime [app: record, forms: record]: nothing -> list {
	if $app.ibus == "" { return [(check false "ibus starts")] }
	let field = $forms | get 'textbox "Name"'
	click $app ($forms | get 'option "Forms"')
	click $app $field
	keys ctrl+a BackSpace
	engine anthy
	if (^ibus engine | str trim) != "anthy" { return [(check false "ibus switches to anthy")] }
	# Composed text shows in the field and goes on Escape; typed text would stay.
	field-shot $app $field ime-empty
	xtype "niho"
	field-shot $app $field ime-composing
	keys Escape
	field-shot $app $field ime-cancelled
	let shown = pixels-differ ime-empty ime-composing
	let gone = pixels-differ ime-empty ime-cancelled
	let composed = check ($shown > 100 and $gone < 60) "the text being composed shows in the field until cancelled" {shown: $shown, after_escape: $gone}
	xtype "nihon"
	keys Return
	engine xkb:us::eng
	keys ctrl+a ctrl+c
	[$composed (check ((clip-get) == "にほん") "ibus-anthy composes and commits にほん" (clip-get))]
}

def field-shot [app: record, at: record, name: string] {
	^import -window $app.wid -crop $"400x30+($at.x - 200)+($at.y - 15)" $"($OUT)/($name).png"
}

def pixels-differ [a: string, b: string]: nothing -> float {
	^magick compare -metric AE $"($OUT)/($a).png" $"($OUT)/($b).png" null: | complete | get stderr | split row " " | first | into float
}

# AT-SPI over D-Bus with gdbus: the a11y bus, then the registry's children.
def enable-atspi [] {
	^gdbus call --session --dest org.a11y.Bus --object-path /org/a11y/bus --method org.freedesktop.DBus.Properties.Set org.a11y.Status IsEnabled "<true>" | ignore
}

def atspi-bus []: nothing -> string {
	^gdbus call --session --dest org.a11y.Bus --object-path /org/a11y/bus --method org.a11y.Bus.GetAddress | parse -r "\\('(?<a>[^']*)'" | get a.0
}

def atspi [bus: string, ref: record, method: string, ...args: string]: nothing -> string {
	let res = with-env {LC_ALL: C.UTF-8} { ^gdbus call --address $bus --dest $ref.dest --object-path $ref.path --method $method ...$args | complete }
	if $res.exit_code != 0 { print -e $"($ref.dest) ($ref.path) ($method): ($res.stderr | str trim)"; return "" }
	$res.stdout | str trim
}

def atspi-children [bus: string, ref: record]: nothing -> list {
	atspi $bus $ref org.a11y.atspi.Accessible.GetChildren | parse -r "\\('(?<dest>[^']+)', (?:objectpath )?'(?<path>[^']+)'\\)"
}

def atspi-node [bus: string, ref: record]: nothing -> record {
	let n = atspi $bus $ref org.a11y.atspi.Accessible.GetRole | parse -r '(?<n>\d+),\)$' | get -o n.0 | default "-1" | into int
	let role = $ROLES | split row "|" | get -o $n | default "?"
	let name = atspi $bus $ref org.freedesktop.DBus.Properties.Get org.a11y.atspi.Accessible Name | parse -r "^\\(<['\"](?<n>.*)['\"]>,\\)$" | get -o n.0 | default ""
	{role: $role, name: $name}
}

# The app's tree as lines: role "name", indented by depth.
def atspi-tree [bus: string, ref: record, depth: int = 0]: nothing -> list<string> {
	if $depth > 30 { return [] }
	let node = atspi-node $bus $ref
	let line = $"('' | fill -w ($depth * 2))($node.role) \"($node.name)\""
	[$line] ++ (atspi-children $bus $ref | each {|c| atspi-tree $bus $c ($depth + 1) } | flatten)
}

def check-atspi [app: record, buttons: record]: nothing -> list {
	click $app ($buttons | get 'button "Primary"')
	let bus = atspi-bus
	let root = {dest: "org.a11y.atspi.Registry", path: "/org/a11y/atspi/accessible/root"}
	let apps = atspi-children $bus $root
	let tree = $apps | each {|a| atspi-tree $bus $a } | flatten
	$tree | str join "\n" | save -f $"($OUT)/atspi.txt"
	let has = {|want| $tree | any { str trim | $in == $want } }
	let wants = [
		'frame "Buttons — dui gallery"'
		'button "Primary"'
		'list box "Pages"'
		'list item "Forms"'
		'radio button "Light"'
		'label "Clicked 1 times"'
	]
	let found = $wants | each {|w| check (do $has $w) $"AT-SPI has ($w)" }
	[(check (($tree | length) > 20) "AT-SPI lists the gallery's tree" ($tree | length))] ++ $found
}
