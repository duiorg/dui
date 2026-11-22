#!/usr/bin/env bash
# Runs the gallery hidden and drives it with real SDL events (DOUI_DO steps).
# Prints ok/FAIL per expect; shots land in build/e2e.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/e2e
rm -rf "$out"
mkdir -p "$out"
gallery=${DOUI_GALLERY:-./build/gallery}
if [ -z "${DOUI_GALLERY:-}" ]; then
	flags=-vet
	if [ "$(uname)" = Darwin ]; then
		flags="-extra-linker-flags:-L/opt/homebrew/opt/sdl3/lib -L/opt/homebrew/opt/sdl3_ttf/lib -Wl,-rpath,/opt/homebrew/opt/sdl3/lib -Wl,-rpath,/opt/homebrew/opt/sdl3_ttf/lib"
	fi
	odin build examples/gallery -out:build/gallery -o:speed "$flags"
fi

fails=0
run() {
	local name=$1 steps=$2
	if DOUI_DO="$steps" $gallery >"$out/$name.log" 2>&1; then
		echo "pass $name ($(grep -c '^ok' "$out/$name.log") checks)"
	else
		echo "FAIL $name"
		grep -E '^FAIL' "$out/$name.log" | head -5
		fails=$((fails + 1))
	fi
}

run buttons "idle;shot:$out/buttons.png;
	click:@Primary;click:@Secondary;expect:text \"Clicked 2 times\";
	key:tab;expect:focused;key:enter;expect:text \"Clicked 3 times\";
	hover:@button:Add;wait:700;expect:tooltip \"Add an item\";shot:$out/tooltip.png;
	a11y:press|@Ghost;expect:text \"Clicked 4 times\""

run forms "idle;click:@option:Forms;idle;
	click:@textbox:Name;type:Ada Lovelace;expect:value=\"Ada Lovelace\";
	key:word+left;key:shift+end;shot:$out/field-selection.png;
	key:mod+c;key:end;key:mod+v;expect:value=\"Ada LovelaceLovelace\";
	key:mod+z;expect:value=\"Ada Lovelace\";
	compose:にほ;shot:$out/ime.png;paste:日本;expect:value=\"Ada Lovelace日本\";
	key:tab;type:ada@example.com;expect:value=\"ada@example.com\";
	click:@textarea:Bio;type:line one;key:enter;type:line two;expect:value=\"line one;expect:line two\";
	click:@I agree;expect:checkbox \"I agree to the terms\" focused checked;
	click:@switch:Email notifications;wait:300;expect:switch \"Email notifications\" focused checked;
	click:@radio:Pro;key:right;expect:radio \"Team\" focused checked;
	click:@slider:Volume;key:home;expect:value=\"0\";key:pageup;expect:value=\"10\";
	click:@combobox:Fruit;wait:100;shot:$out/select.png;key:down;key:enter;expect:combobox \"Fruit\" value=\"Banana\";
	click:@combobox:City;type:ber;wait:100;shot:$out/combobox.png;key:enter;expect:value=\"Berlin\";
	click:@Submit;expect:Submitted Ada;shot:$out/forms.png"

run overlays "idle;click:@option:Overlays;idle;
	click:@Open popover;wait:50;expect:popover \"Dimensions\";shot:$out/popover.png;
	key:esc;expect-not:popover \"Dimensions\";expect:button \"Open popover\" focused;
	click:@Open popover;click:600,700;expect-not:popover \"Dimensions\";
	click:@Edit profile;wait:50;expect:dialog \"Edit profile\" modal;expect:textbox \"Name\" focused;
	key:tab;key:tab;key:tab;key:tab;expect:textbox \"Name\" focused;shot:$out/dialog.png;
	key:esc;expect-not:dialog \"Edit profile\";expect:button \"Edit profile\" focused;
	click:@Delete account;wait:50;click:20,20;expect:dialog \"Are you absolutely sure?\";
	click:@button:Delete;expect-not:dialog \"Are you;expect:Account deleted"

run menus "idle;click:@option:Menus;idle;
	click:@Actions;key:down;expect:menuitem \"Profile\" focused;
	key:down;key:down;expect:menuitem \"Invite users\" focused;
	key:right;expect:menuitem \"Email\" focused;key:down;key:down;key:right;expect:menuitem \"Link\" focused;
	shot:$out/submenu.png;key:enter;expect:Invite by link;expect:button \"Actions\" focused;
	click:@Actions;hover:@menuitem:Invite users;wait:50;expect:menuitem \"Email\";click:@menuitem:Message;expect:Invite by message;
	click:@Actions;paste:l;expect:menuitem \"Log out\" focused;key:esc;expect-not:menuitem \"Log out\";
	click:@menuitem:File;expect:menuitem \"New file\";hover:@menuitem:Edit;wait:50;expect:menuitem \"Undo\";
	key:down;key:right;expect:menuitem \"Show grid\" focused;key:enter;expect:Toggle grid;shot:$out/menubar.png;
	rclick:@Right click area;wait:50;shot:$out/context.png;click:@menuitem:Reload;expect:Last action: Reload"

run lists "idle;click:@option:Lists;idle;
	click:@option:Banana;key:down;expect:option \"Blueberry\" focused selected;
	paste:m;expect:option \"Mango\" focused selected;key:end;expect:option \"Strawberry\" focused selected;
	click:@tab:Password;key:right;expect:tab \"Team\" focused selected;expect:Invite your team;
	click:@Advanced settings;expect:Enable experimental features;theme:dark;wait:50;shot:$out/lists-dark.png"

run text "idle;click:@option:Text;idle;dbl:@text:Immediate mode;key:mod+c;wait:50;shot:$out/text-select.png;
	rclick:@text:Immediate mode;wait:50;expect:menuitem \"Copy\";expect-not:menuitem \"Paste\";key:esc;
	key:shift+right;key:menu;expect:menuitem \"Select All\";key:esc;
	click:@option:Forms;idle;click:@textbox:Name;key:mod+v;expect:value=\"data\";
	click:@option:Text;idle;click:@textbox:Notes;type:draft;click:@checkbox:Lock notes;
	click:@textbox:Notes;key:mod+z;expect:value=\"draft\""

run password "idle;click:@option:Forms;idle;
	click:@password:Password;type:hunter2;expect-not:value=\"hunter2\";shot:$out/password.png;
	key:mod+a;key:mod+x;expect:password \"Password\" focused;
	rclick:@password:Password;wait:50;expect:menuitem \"Cut\" disabled;expect:menuitem \"Copy\" disabled;expect:menuitem \"Paste\";
	shot:$out/password-menu.png;key:esc;expect:password \"Password\" focused;
	key:menu;expect:menuitem \"Select All\";key:esc;expect-not:menuitem \"Select All\""

run layout "idle;click:@option:Layout;idle;wheel:@scrollarea:Log|-300;wait:100;expect-not:text \"Log line 1:\";shot:$out/layout.png;
	size:700x600;wait:200;shot:$out/layout-narrow.png"

run todo "idle;click:@option:Todo;idle;
	click:@textbox:New todo;type:Write docs;key:enter;expect:checkbox \"Write docs\";
	click:@checkbox:Write the spec;expect:text \"3 of 5 left\";
	drag:@group:Ship it>@group:Write the spec;wait:100;snapshot;shot:$out/todo.png;
	click:@button:Remove Write docs;expect-not:Write docs;expect:text \"2 of 4 left\""

run document "idle;click:@option:Document;idle;shot:$out/document.png;
	dbl:@text:Selection starts here^+10;key:shift+word+right;key:shift+word+right;key:mod+c;
	expect-clip:Selection starts here;expect-sel:@text:Selection starts here|0,21;
	click:@text:Selection starts here^;key:shift+down;key:shift+end;key:shift+right;key:shift+word+right;key:mod+c;
	expect-clip:Selection starts here. Drag across paragraphs to select more.\n\nAuthor\tAda;
	key:shift+bottom;wait:50;key:mod+c;expect-clip:*\n\nNote 40: a line that makes the page long enough to scroll.;
	key:home;wait:50;
	tpl:@text:Line one of a paragraph~;key:mod+c;expect-clip:Line two of the same paragraph;
	dbl:@text:Ada Lovelace^+5;sclick:@text:Ada Lovelace^+45;key:mod+c;expect-clip:Ada Lovelace;
	dbl:@text:Rich text with^+100;key:mod+c;expect-clip:mixed;
	dbl:@text:Aside text^+10;expect-sel:@text:Aside text|0,5;expect-sel:@text:Rich text with|none;
	click:@heading:Field notes~+600;expect-sel:@text:Aside text|none;
	dbl:@text:Aside text^+10;click:@textbox:Search notes;expect-sel:@text:Aside text|none;
	click:@heading:Field notes~+600;key:pagedown;expect-hidden:@heading:Field notes;
	key:home;expect-visible:@heading:Field notes;key:space;expect-hidden:@heading:Field notes;
	key:shift+space;expect-visible:@heading:Field notes;
	key:down;key:down;key:down;key:down;key:down;expect-hidden:@textbox:Search notes;
	expect-visible:@heading:Field notes;key:up;key:up;key:up;key:up;key:up;expect-visible:@textbox:Search notes;
	click:@textbox:Search notes;key:pagedown;key:down;expect-visible:@heading:Field notes;
	click:@heading:Field notes~+600;key:end;expect-visible:@text:Note 40;expect-hidden:@heading:Field notes;shot:$out/document-end.png"

run editing "idle;click:@option:Text;idle;
	click:@textbox:Initials;type:éñü✓;expect:value=\"éñü\";key:mod+a;paste:A👍🏽BC;expect:value=\"A👍🏽B\";
	click:@option:Forms;idle;click:@textbox:Name;type:héllo wörld;key:mod+z;expect-not:héllo;
	clip:a\r\nb;key:mod+v;expect:value=\"a b\";
	click:@password:Password;type:hunter two;key:word+left;expect-sel:@password:Password|0,0;
	dbl:@password:Password;expect-sel:@password:Password|0,10;
	click:@textbox:Name;key:mod+a;type:Ada Lovelace;dbl:@textbox:Name^+12;sclick:@textbox:Name^+55;
	expect-sel:@textbox:Name|0,12;key:end;
	platform:mac;key:word+left;key:cmd+delete;expect:value=\"Ada \";key:ctrl+shift+a;expect-sel:@textbox:Name|0,4;
	platform:notmac;key:shift+word+left;key:ctrl+insert;expect-clip:Lovelace;key:shift+delete;expect:value=\"Ada \";
	key:shift+insert;expect:value=\"Ada Lovelace\";platform:any;
	click:@textarea:Bio;clip:one\r\ntwo;key:mod+v;expect-sel:@textarea:Bio|7,7;
	drag:@textarea:Bio^>@textarea:Bio~;expect-sel:@textarea:Bio|0,7;
	key:mod+a;paste:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa;
	key:top;key:end;wait:50;shot:$out/wrapped-end.png;key:shift+home;expect-sel:@textarea:Bio|0,+;
	key:mod+a;clip:l1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\nl9\nl10\nl11\nl12;key:mod+v;expect-sel:@textarea:Bio|38,38;
	wait:50;shot:$out/textarea-bar.png;drag:@textarea:Bio~-2>@textarea:Bio^;expect-sel:@textarea:Bio|38,38;
	wait:50;shot:$out/textarea-bar-top.png;click:@textarea:Bio^;expect-sel:@textarea:Bio|0,0"

if [ -z "${DOUI_GALLERY:-}" ]; then
	odin build examples/t3 -out:build/t3 -o:speed "$flags"
	gallery=./build/t3 run t3 "wait:300;expect:textarea \"Message\" focused;
		click:@Investigate websocket;expect:textarea \"Message\" focused;
		type:hi;compose:にほ;key:enter;expect-not:button \"Stop\";paste:日本;expect:value=\"hi日本\";key:mod+a;key:backspace;
		type:line one;key:shift+enter;type:line two;expect:value=\"line one;expect:line two\";
		key:enter;expect:button \"Stop\";expect-not:value=\"line one;shot:$out/t3-sent.png;
		key:mod+d;wait:300;expect:heading \"Changes\";key:mod+d;wait:300;expect-not:heading \"Changes\";
		click:@Claude Opus 5.5;wait:100;key:down;key:down;key:enter;expect:button \"Claude Sonnet 5.5\";
		key:mod+k;type:port;expect:button \"Port sidebar to raylib\";expect-not:button \"Glyph atlas;
		key:esc;expect:button \"Glyph atlas for HiDPI text\";shot:$out/t3.png"
fi

echo
if [ "$fails" -gt 0 ]; then
	echo "$fails part(s) failed"
	exit 1
fi
echo "all parts passed; shots in $out"
