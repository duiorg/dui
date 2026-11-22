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
	key:alt+left;key:shift+cmd+right;shot:$out/field-selection.png;
	key:cmd+c;key:cmd+right;key:cmd+v;expect:value=\"Ada LovelaceLovelace\";
	key:cmd+z;expect:value=\"Ada Lovelace\";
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

run text "idle;click:@option:Text;idle;dbl:@text:Immediate mode;key:cmd+c;wait:50;shot:$out/text-select.png;
	rclick:@text:Immediate mode;wait:50;expect:menuitem \"Copy\";expect-not:menuitem \"Paste\";key:esc;
	key:shift+right;key:menu;expect:menuitem \"Select All\";key:esc;
	click:@option:Forms;idle;click:@textbox:Name;key:cmd+v;expect:value=\"data\""

run password "idle;click:@option:Forms;idle;
	click:@password:Password;type:hunter2;expect-not:value=\"hunter2\";shot:$out/password.png;
	key:cmd+a;key:cmd+x;expect:password \"Password\" focused;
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

echo
if [ "$fails" -gt 0 ]; then
	echo "$fails part(s) failed"
	exit 1
fi
echo "all parts passed; shots in $out"
