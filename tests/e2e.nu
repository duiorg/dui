#!/usr/bin/env nu
# Runs the gallery and a few apps hidden and drives them with real SDL events (--dui-do steps),
# the parts in parallel. Prints ok/FAIL per expect; shots land in build/e2e (build/linux/e2e in the
# Linux image, tests/linux, where each part gets its own X display; build/windows/e2e on Windows,
# tests/windows), and must match the approved ones in tests/shots (shots.nu).

use linux/display.nu with-display
use script-results.nu script-complete
use apps/build.nu build-apps
use shots.nu shots-compare

def main [
	--clock: string = "virtual" # virtual: waits and animations take no real time; real: as a user sees them
] {
	cd ($env.FILE_PWD | path join ..)
	let mac = $nu.os-info.name == macos
	let win = $nu.os-info.name == windows
	let bin = if $mac {
		"./build"
	} else {
		$"./build/($nu.os-info.name)"
	}
	let out = $"($bin)/e2e"
	rm -rf $out
	mkdir $out
	let apps = build-apps
	if $apps == "" { exit 1 }

	# Delete to the line end, then select to its start: macOS has Cmd+Delete and Emacs Ctrl+Shift+A;
	# Linux has neither, so Ctrl+Delete (the word, the same here) and Shift+Home.
	let line_keys = if $mac {
		'key:cmd+delete;expect:value="Ada ";key:ctrl+shift+a'
	} else {
		'key:ctrl+delete;expect:value="Ada ";key:shift+home'
	}
	let video = $"($out)/harness.mp4"
	let parts = [
		{name: buttons, app: gallery, steps: $'idle;shot:($out)/buttons.png;
		click:@Primary;click:@Secondary;expect:text "Clicked 2 times";
		key:tab;expect:focused;key:enter;expect:text "Clicked 3 times";
		hover:@button:Add;wait:700;expect:tooltip "Add an item";shot:($out)/tooltip.png;
		a11y:press|@Ghost;expect:text "Clicked 4 times"'}
		{name: forms, app: gallery, steps: $'idle;click:@option:Forms;idle;
		click:@textbox:Name;type:Ada Lovelace;expect:value="Ada Lovelace";
		key:word+left;key:shift+end;shot:($out)/field-selection.png;
		key:mod+c;key:end;key:mod+v;expect:value="Ada LovelaceLovelace";
		key:mod+z;expect:value="Ada Lovelace";
		compose:にほ;shot:($out)/ime.png;paste:日本;expect:value="Ada Lovelace日本";
		key:tab;type:ada@example.com;expect:value="ada@example.com";
		click:@textarea:Bio;type:line one;key:enter;type:line two;expect:value="line one;expect:line two";
		click:@I agree;expect:checkbox "I agree to the terms" focused checked;
		click:@switch:Email notifications;wait:300;expect:switch "Email notifications" focused checked;
		click:@radio:Pro;key:right;expect:radio "Team" focused checked;
		click:@slider:Volume;key:home;expect:value="0";key:pageup;expect:value="10";
		click:@combobox:Fruit;wait:100;shot:($out)/select.png;key:down;key:enter;expect:combobox "Fruit" value="Banana";
		click:@combobox:City;type:ber;wait:100;shot:($out)/combobox.png;key:enter;expect:value="Berlin";
		click:@Submit;expect:Submitted Ada;shot:($out)/forms.png'}
		{name: overlays, app: gallery, steps: $'idle;click:@option:Overlays;idle;
		click:@Open popover;wait:50;expect:popover "Dimensions";shot:($out)/popover.png;
		key:esc;expect-not:popover "Dimensions";expect:button "Open popover" focused;
		click:@Open popover;click:600,700;expect-not:popover "Dimensions";
		click:@Edit profile;wait:50;expect:dialog "Edit profile" modal;expect:textbox "Name" focused;
		key:tab;key:tab;key:tab;key:tab;expect:textbox "Name" focused;shot:($out)/dialog.png;
		key:esc;expect-not:dialog "Edit profile";expect:button "Edit profile" focused;
		click:@Delete account;wait:50;click:20,20;expect:dialog "Are you absolutely sure?";
		click:@button:Delete;expect-not:dialog "Are you;expect:Account deleted'}
		{name: menus, app: gallery, steps: $'idle;click:@option:Menus;idle;
		click:@Actions;key:down;expect:menuitem "Profile" focused;
		key:down;key:down;expect:menuitem "Invite users" focused;
		key:right;expect:menuitem "Email" focused;key:down;key:down;key:right;expect:menuitem "Link" focused;
		shot:($out)/submenu.png;key:enter;expect:Invite by link;expect:button "Actions" focused;
		click:@Actions;hover:@menuitem:Invite users;wait:250;expect:menuitem "Email";click:@menuitem:Message;expect:Invite by message;
		click:@Actions;paste:l;expect:menuitem "Log out" focused;key:esc;expect-not:menuitem "Log out";
		click:@menuitem:File;expect:menuitem "New file";hover:@menuitem:Edit;wait:50;expect:menuitem "Undo";
		key:down;key:right;expect:menuitem "Show grid" focused;key:enter;expect:Toggle grid;shot:($out)/menubar.png;
		rclick:@Right click area;wait:50;shot:($out)/context.png;click:@menuitem:Reload;expect:Last action: Reload'}
		{name: lists, app: gallery, steps: $'idle;click:@option:Lists;idle;
		click:@option:Banana;key:down;expect:option "Blueberry" focused selected;
		paste:m;expect:option "Mango" focused selected;key:end;expect:option "Strawberry" focused selected;
		click:@tab:Password;key:right;expect:tab "Team" focused selected;expect:Invite your team;
		click:@Advanced settings;expect:Enable experimental features;prefers-dark:on;wait:400;shot:($out)/lists-dark.png'}
		{name: text, app: gallery, steps: $'idle;click:@option:Text;idle;dbl:@text:Immediate mode;key:mod+c;wait:50;shot:($out)/text-select.png;
		rclick:@text:Immediate mode;wait:50;expect:menuitem "Copy";expect-not:menuitem "Paste";key:esc;
		key:shift+right;key:menu;expect:menuitem "Select All";key:esc;
		click:@option:Forms;idle;click:@textbox:Name;key:mod+v;expect:value="data";
		click:@option:Text;idle;click:@textbox:Notes;type:draft;click:@checkbox:Lock notes;
		click:@textbox:Notes;key:mod+z;expect:value="draft"'}
		{name: password, app: gallery, steps: $'idle;click:@option:Forms;idle;
		click:@password:Password;type:hunter2;expect-not:value="hunter2";shot:($out)/password.png;
		key:mod+a;key:mod+x;expect:password "Password" focused;
		rclick:@password:Password;wait:50;expect:menuitem "Cut" disabled;expect:menuitem "Copy" disabled;expect:menuitem "Paste";
		shot:($out)/password-menu.png;key:esc;expect:password "Password" focused;
		key:menu;expect:menuitem "Select All";key:esc;expect-not:menuitem "Select All"'}
		{name: layout, app: gallery, steps: $'idle;click:@option:Layout;idle;wheel:@scrollarea:Log|-300;wait:100;expect-not:text "Log line 1:";shot:($out)/layout.png;
		size:700x600;wait:200;shot:($out)/layout-narrow.png'}
		{name: todo, app: gallery, steps: $'idle;click:@option:Todo;idle;
		click:@textbox:New todo;type:Write docs;key:enter;expect:checkbox "Write docs";
		click:@checkbox:Write the spec;expect:text "3 of 5 left";
		drag:@group:Ship it>@group:Write the spec;wait:100;snapshot;shot:($out)/todo.png;
		click:@button:Remove Write docs;expect-not:Write docs;expect:text "2 of 4 left"'}
		{name: images, app: gallery, steps: $'idle;click:@option:Images;idle;wait:500;expect:heading "Images";shot:($out)/images.png'}
		{name: icons, app: gallery, steps: $'idle;click:@option:Icons;idle;wait:300;expect:image "Sunset";hover:@button:Like;wait:600;shot:($out)/icons.png'}
		{name: document, app: gallery, steps: $'idle;click:@option:Document;idle;shot:($out)/document.png;
		dbl:@text:Selection starts here^+10;key:shift+word+right;key:shift+word+right;key:mod+c;
		expect-clip:Selection starts here;expect-sel:@text:Selection starts here|0,21;
		click:@text:Selection starts here^;key:shift+down;key:shift+end;key:shift+right;key:shift+word+right;key:mod+c;
		expect-clip:Selection starts here. Drag across paragraphs to select more.\n\nAuthor\tAda;
		key:shift+bottom;wait:50;key:mod+c;expect-clip:*\n\nNote 40: a line that makes the page long enough to scroll.\n- size = 12\n+ size = 14;
		key:home;wait:50;
		tpl:@text:Line one of a paragraph~;key:mod+c;expect-clip:Line two of the same paragraph;
		dbl:@text:Ada Lovelace^+5;sclick:@text:Ada Lovelace^+45;key:mod+c;expect-clip:Ada Lovelace;
		dbl:@text:Rich text with^+100;key:mod+c;expect-clip:mixed;
		dbl:@text:Aside text^+10;expect-sel:@text:Aside text|0,5;expect-sel:@text:Rich text with|none;
		click:@heading:Field notes~+600;expect-sel:@text:Aside text|none;
		dbl:@text:Aside text^+10;click:@searchbox:Search notes;expect-sel:@text:Aside text|none;
		click:@heading:Field notes~+600;key:pagedown;expect-hidden:@heading:Field notes;
		key:home;expect-visible:@heading:Field notes;key:space;expect-hidden:@heading:Field notes;
		key:shift+space;expect-visible:@heading:Field notes;
		key:down;key:down;key:down;key:down;key:down;expect-hidden:@searchbox:Search notes;
		expect-visible:@heading:Field notes;key:up;key:up;key:up;key:up;key:up;expect-visible:@searchbox:Search notes;
		idle;click:@searchbox:Search notes;key:pagedown;key:down;expect-visible:@heading:Field notes;
		click:@heading:Field notes~+600;key:end;expect-visible:@text:Note 40;expect-hidden:@heading:Field notes;shot:($out)/document-end.png'}
		{name: editing, app: gallery, steps: $'idle;click:@option:Text;idle;
		click:@textbox:Initials;type:éñü✓;expect:value="éñü";key:mod+a;paste:A👍BC;expect:value="A👍";wait:100;shot:($out)/emoji.png;
		click:@option:Forms;idle;click:@textbox:Name;type:héllo wörld;key:mod+z;expect-not:héllo;
		clip:a\r\nb;key:mod+v;expect:value="a b";
		click:@password:Password;type:hunter two;key:word+left;expect-sel:@password:Password|0,0;
		dbl:@password:Password;expect-sel:@password:Password|0,10;
		click:@textbox:Name;key:mod+a;type:Ada Lovelace;dbl:@textbox:Name^+12;sclick:@textbox:Name^+55;
		expect-sel:@textbox:Name|0,12;key:end;
		key:word+left;($line_keys);expect-sel:@textbox:Name|0,4;
		click:@textarea:Bio;clip:one\r\ntwo;key:mod+v;expect-sel:@textarea:Bio|7,7;
		drag:@textarea:Bio^>@textarea:Bio~;expect-sel:@textarea:Bio|0,7;
		key:mod+a;paste:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa;
		key:top;key:end;wait:50;shot:($out)/wrapped-end.png;key:shift+home;expect-sel:@textarea:Bio|0,+;
		key:mod+a;clip:l1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\nl9\nl10\nl11\nl12;key:mod+v;expect-sel:@textarea:Bio|38,38;
		wait:50;shot:($out)/textarea-bar.png;drag:@textarea:Bio~-2>@textarea:Bio^;expect-sel:@textarea:Bio|38,38;
		wait:50;shot:($out)/textarea-bar-top.png;click:@textarea:Bio^;expect-sel:@textarea:Bio|0,0'}
		{name: t3, app: t3, steps: $'wait:300;expect:textarea "Message" focused;
		click:@Investigate websocket;expect:textarea "Message" focused;
		type:hi;compose:にほ;key:enter;expect-not:button "Stop";paste:日本;expect:value="hiにほ日本";key:mod+a;key:backspace;
		type:line one;key:shift+enter;type:line two;expect:value="line one;expect:line two";
		key:enter;expect:button "Stop";expect-not:value="line one;shot:($out)/t3-sent.png;
		key:mod+d;wait:300;expect:heading "Changes";key:mod+d;wait:300;expect-not:heading "Changes";
		click:@Claude Opus 5.5;wait:100;key:down;key:down;key:enter;expect:button "Claude Sonnet 5.5";
		key:mod+k;type:port;expect:button "Port sidebar to raylib";expect-not:button "Glyph atlas;
		key:esc;expect:button "Glyph atlas for HiDPI text";shot:($out)/t3.png'}

		{name: canvas, app: canvas, steps: ($'idle;dbl:100,120;expect-text-input:on;expect:group "Canvas" focused;
		type:Plan;expect:text "Plan";compose:にほ;expect:text "Planにほ";shot:($out)/canvas-ime.png;
		paste:日本;expect:text "Plan日本";dead:acute;key:e;expect:text "Plan日本é";key:backspace;expect:text "Plan日本";
		key:enter;expect-text-input:off;drop-file:examples/gallery/assets/landscape.png@window;expect:text "landscape.png"' + (
		# On Linux SDL accepts every drag itself, so the app has no say in the drop cursor.
		if $mac {
			';drag-over:file|@window;expect-drop-cursor:copy;drag-over:file|@button:Fit;expect-drop-cursor:none;drag-leave'
		} else {
			''
		}))}
		# Box.transform: clicks, typing and drags through 2D and 3D transforms.
		# Leave room for the tilted slider. Its projected centre is near 53%.
		# Start on the thumb. On Windows a track press pages once.
		{name: transforms, app: transforms, steps: $'size:1240x3800;idle;click:@button:Pressed;expect:Pressed 1 times;
		click:@textbox:Note;type:hello;expect:value="hello";click:@button:Flip card;idle;expect:Showing the back;shot:($out)/transforms-flip.png;
		click:@button:Play Copper;expect:Playing Copper;expect:spin 34°;drag:@Front>@Front~+150;expect-not:spin 34°;
		click:@button:Static;idle;expect:Static, by Radio Mast;key:left;key:left;expect:Copper, by Field Notes;
		a11y:set|@slider:Volume|53;expect-num:@slider:Volume|0,100,53;
		drag:@slider:Volume>@slider:Volume~-4;expect-num:@slider:Volume|*,*,>80;idle;shot:($out)/transforms.png'}
		# An app's own steps and targets (dui.script_extend), and a recording with its contact sheet.
		{name: harness-ext, app: harness-ext, steps: $'idle;snapshot;click:@card:Blue;expect:Selected Blue;expect-hits:Blue|1;
		expect-visible:@card:Green;expect-hidden:@card:Purple;twice:click:@card:Red;expect-hits:Red|2;
		select:Green;expect:Selected Green;load:300;await-load;load-idle:300;expect:Loaded;
		notch:@card:Red|-3;expect:Wheel -120;cmdwheel:@card:Red|30;expect:Zoomed;pan-by:0|10|200;expect:Wheel -80;
		record:($video);caption:Clicking green;click:@card:Green;wait:300;note:clicked;wait-real:100;record-stop;
		expect-hits:Green|1'}
	]
	# Windows has one clipboard for the whole session, so there the parts that use it take turns.
	let parts = $parts
		| enumerate
		| each {|part|
			let entry = $part.item
			$entry | merge {at: $part.index, clip: ($win and ($entry.steps =~ 'mod\+[cvx]|clip'))}
		}
	let single_lanes = $parts
		| where not clip
		| each { [$in] }
	let clip_lane = $parts | where clip
	let lanes = ($single_lanes ++ [$clip_lane])
		| where ($it | is-not-empty)
	let results = $lanes
		| par-each {|lane|
			$lane
				| each {|part|
					let ok = run-part $apps $part.app $out $part.name $part.steps $clock $part.at
					$part | merge {ok: $ok}
				}
		}
		| flatten
		| sort-by at
	mut fails = 0
	for result in $results {
		let log = open --raw $"($out)/($result.name).log"
			| decode utf-8
			| lines
		let checks = $log
			| where { $in starts-with "ok " }
			| length
		if $result.ok and (script-complete $log $checks) {
			print $"pass ($result.name) \(($checks) checks\)"
		} else {
			$fails += 1
			let done = $log
				| where { $in starts-with 'done:' }
				| str join
			print $"FAIL ($result.name) \(($checks) checks, ($done)\)"
			$log
				| where ($it | str starts-with FAIL)
				| first 5
				| each { print $in }
				| ignore
		}
	}
	let sheet = $video | str replace ".mp4" "-sheet.png"
	let video_log = $video | str replace ".mp4" ".log"
	let made = [$video $sheet $video_log] | all { path exists }
	if not $made {
		$fails += 1
		print "FAIL harness-ext: no video, sheet or log"
	}

	# The shot steps' images, and the recording's contact sheet.
	let shots = $parts
		| get steps
		| each { parse --regex 'shot:[^;]*/(?<name>[^/;]+)\.png' | get name }
		| flatten
		| append harness-sheet
	$shots
		| str join "\n"
		| save -f $"($out)/shots.txt"
	print ""
	let shot_fails = shots-compare $apps $out $shots

	print ""
	if $fails > 0 or $shot_fails > 0 {
		print $"($fails) part\(s\) and ($shot_fails) shot\(s\) failed"
		exit 1
	}
	print $"all parts passed; shots in ($out)"
}

def run-part [apps: string, app: string, out: string, name: string, steps: string, clock: string, at: int]: nothing -> bool {
	let log = $"($out)/($name).log"
	# Shots show what stays on screen: fades are over and the caret doesn't blink.
	let steps = $"display:caret-blink=off;($steps)"
		| str replace --all --regex 'wait:\d+;shot:' 'shot:'
		| str replace --all 'shot:' 'idle;shot:'
	let args = [$"--app=($app)" $"--dui-clock=($clock)" $"--dui-do=($steps)"]
	let run = {|| ^$apps ...$args o+e> $log }
	try {
		if $nu.os-info.name == linux {
			with-display (100 + $at) $run
		} else {
			do $run
		}
		true
	} catch { false }
}
