# WP-194..WP-288: menu buttons, menus, menubars, context menus, tabs, disclosure and accordion.

export def items [] {
	[
		{
			id: "WP-194"
			rule: "Enter, Space, Down open the menu and focus the first item; Up opens and focuses the last"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;expect:menuitem "Copy" focused;key:esc;a11y:focus|@button:Edit;key:space;expect:menuitem "Copy" focused;key:esc;a11y:focus|@button:Edit;key:down;expect:menuitem "Copy" focused;key:esc;a11y:focus|@button:Edit;key:up;expect:menuitem "Delete" focused'
		}
		{
			id: "WP-195"
			rule: "Pressing the menu button again while open closes it"
			app: "menus"
			steps: 'idle;click:@button:Edit;expect:menuitem "Copy";click:@button:Edit;expect-not:menuitem "Copy"'
		}
		{
			id: "WP-196"
			rule: "On close focus returns to the button; Escape, Tab and choosing an item close the menu; Tab moves focus onward"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:esc;expect:button "Edit" focused;key:enter;key:enter;expect-not:menuitem "Copy";expect:button "Edit" focused;key:enter;key:tab;expect-not:menuitem "Copy";expect:button "Color: Blue" focused'
		}
		{
			id: "WP-197"
			rule: "The menu button shows the expanded look while the menu is open, even when the pointer is elsewhere"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;move:@heading:Menus;expect-state:@button:Edit|expanded'
		}
		{
			id: "WP-198"
			rule: "The menu anchors below the button and flips above it when there is no room below"
			app: "menus"
			steps: 'size:900x330;idle;a11y:focus|@button:Edit;key:enter;expect-visible:@menuitem:Copy;expect-visible:@menuitem:Delete'
		}
		{
			id: "WP-199"
			rule: "A disabled menu button does not open; an unavailable button is focusable and shows its tip only"
			app: "wp-194-menu"
			steps: 'idle;click:@button:Sync;wait:100;expect-not:menuitem "Push";a11y:focus|@button:Publish;expect:button "Publish" focused;click:@button:Publish;wait:100;expect-not:menuitem "Web";hover:@button:Publish;wait:700;expect:tooltip "Publish needs a login"'
		}
		{
			id: "WP-200"
			rule: "Choosing a menu item fires its action after the menu closes; macOS blinks the item about twice first"
			manual: "Open the Edit menu in examples/menus with the mouse and choose Copy. The item should blink about twice before the menu closes, and the action should run after the blink."
		}
		{
			id: "WP-201"
			rule: "Down and Up move among enabled items, skipping separators and disabled items, and wrap at the ends"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;expect:menuitem "Copy" focused;key:down;expect:menuitem "Share" focused;key:down;expect:menuitem "Delete" focused;key:down;expect:menuitem "Copy" focused;key:up;expect:menuitem "Delete" focused'
		}
		{
			id: "WP-202"
			rule: "Home and End go to the first and last enabled item"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:end;expect:menuitem "Delete" focused;key:home;expect:menuitem "Copy" focused'
		}
		{
			id: "WP-203"
			rule: "Enter or Space chooses the item; Enter on a submenu parent opens its submenu and focuses its first item"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:down;key:enter;expect:Last action: Share;a11y:focus|@button:Edit;key:enter;key:space;expect:Last action: Copy;a11y:focus|@menuitem:File;key:enter;key:down;key:down;key:enter;expect:menuitem "PNG" focused'
		}
		{
			id: "WP-204"
			rule: "Right on a submenu parent opens the submenu and focuses its first item; Left closes it and returns to the parent"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:enter;key:down;key:down;key:right;expect:menuitem "PNG" focused;key:left;expect-not:menuitem "PNG";expect:menuitem "Export" focused'
		}
		{
			id: "WP-205"
			rule: "Left on a top-level context menu does nothing; in a menubar it moves to the previous top-level menu"
			app: "wp-194-menu"
			steps: 'idle;rclick:@Outer^+10;key:down;expect:menuitem "Outer action" focused;key:left;expect:menuitem "Outer action" focused;key:esc;a11y:focus|@menuitem:Edit;key:enter;key:left;expect:menuitem "Open" focused'
		}
		{
			id: "WP-206"
			rule: "Escape closes the current submenu only and returns focus to its parent item; at top level it closes the whole menu"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:enter;key:down;key:down;key:enter;expect:menuitem "PNG" focused;key:esc;expect-not:menuitem "PNG";expect:menuitem "New";expect:menuitem "Export" focused;key:esc;expect-not:menuitem "New"'
		}
		{
			id: "WP-207"
			rule: "Typing characters moves the highlight to the next item whose label starts with the typed text; the buffer resets after about one second"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;type:s;expect:menuitem "Share" focused;wait:1200;type:d;expect:menuitem "Delete" focused'
		}
		{
			id: "WP-208"
			rule: "Typeahead ignores disabled items on macOS, matches the label prefix case-insensitively"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;type:pa;expect:menuitem "Copy" focused;wait:1200;type:DEL;expect:menuitem "Delete" focused'
		}
		{
			id: "WP-209"
			rule: "Space is typeahead continuation, not choose, while a typeahead buffer is active"
			steps: 'idle;click:@option:Menus;idle;a11y:focus|@button:Actions;key:enter;type:log;expect:menuitem "Log out" focused;key:space;expect:menuitem "Log out" focused;expect-not:Last action: Log out'
		}
		{
			id: "WP-210"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Windows: an underlined letter in an open menu chooses its item; a unique mnemonic activates immediately"
			app: "wp-194-menu"
			steps: 'platform:windows;idle;a11y:focus|@button:Files;key:enter;key:s;expect:Last action: Save'
		}
		{
			id: "WP-211"
			rule: "Hovering an item highlights it at once and opens its submenu after about 200 ms"
			app: "menus"
			steps: 'idle;click:@menuitem:File;hover:@menuitem:Export;expect-state:@menuitem:Export|hovered;wait:50;expect-not:menuitem "PNG";wait:700;expect:menuitem "PNG"'
		}
		{
			id: "WP-212"
			rule: "Hovering a sibling while a submenu is open closes that submenu after a delay, not at once"
			app: "menus"
			steps: 'idle;click:@menuitem:File;hover:@menuitem:Export;wait:700;expect:menuitem "PNG";hover:@menuitem:New;wait:50;expect:menuitem "PNG";wait:700;expect-not:menuitem "PNG"'
		}
		{
			id: "WP-213"
			rule: "Safe triangle: pointer moves toward an open submenu keep it open without switching the highlight"
			manual: "Open File > Export in examples/menus with the mouse. Move the pointer slowly and diagonally toward the PNG submenu, not in a straight line. The submenu stays open and the highlight does not jump to the items the pointer crosses."
		}
		{
			id: "WP-214"
			rule: "Moving the pointer out of the safe area highlights the item under the pointer and closes the old submenu"
			app: "menus"
			steps: 'idle;click:@menuitem:File;hover:@menuitem:Export;wait:700;expect:menuitem "PNG";hover:@menuitem:New;wait:700;expect-state:@menuitem:New|hovered;expect-not:menuitem "PNG"'
		}
		{
			id: "WP-215"
			rule: "Clicking a submenu parent does not close the menu; it opens the submenu immediately"
			app: "menus"
			steps: 'idle;click:@menuitem:File;click:@menuitem:Export;expect:menuitem "PNG";expect:menuitem "New"'
		}
		{
			id: "WP-216"
			rule: "Disabled items are dimmed, get no hover highlight, ignore clicks and do not close the menu"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;click:@menuitem:Paste;expect:menuitem "Copy";expect:menuitem "Paste" disabled;expect-state:@menuitem:Paste|dimmed;expect-not-state:@menuitem:Paste|hovered;expect-not:Last action: Paste'
		}
		{
			id: "WP-217"
			rule: "A disabled submenu parent cannot open its submenu by hover, click or Right arrow"
			app: "wp-194-menu"
			steps: 'idle;click:@menuitem:Edit;expect:menuitem "Share";hover:@menuitem:Share;wait:700;expect-not:menuitem "Email";click:@menuitem:Share;wait:100;expect-not:menuitem "Email";a11y:focus|@menuitem:Share;key:right;expect-not:menuitem "Email"'
		}
		{
			id: "WP-218"
			rule: "An unavailable item is reachable by arrows, reads as disabled, shows its tooltip, and activation does nothing"
			app: "wp-194-menu"
			steps: 'idle;a11y:focus|@menuitem:Edit;key:enter;key:down;expect:menuitem "Paste" focused;expect-state:@menuitem:Paste|disabled;hover:@menuitem:Paste;wait:700;expect:tooltip "Nothing to paste";key:enter;expect-not:Last action: Paste'
		}
		{
			id: "WP-219"
			rule: "Separators are not focusable and have role separator; leading, trailing and consecutive separators collapse"
			app: "wp-194-menu"
			steps: 'idle;a11y:focus|@menuitem:File;key:enter;expect:menuitem "Open" focused;key:down;expect:menuitem "Export" focused;expect-count:separator|1'
		}
		{
			id: "WP-220"
			rule: "Checkable items show a check, expose checked, and choosing one toggles it and closes the menu"
			app: "menus"
			steps: 'idle;click:@button:View options;expect:menuitem "Grid" checked;click:@menuitem:Grid;expect-not:menuitem "Grid";click:@button:View options;expect-not:menuitem "Grid" checked'
		}
		{
			id: "WP-221"
			rule: "Radio items in a menu: choosing one unchecks its siblings in the group"
			app: "menus"
			steps: 'idle;click:@button:Color;click:@menuitemradio:Green;click:@button:Color;expect-state:@menuitemradio:Green|checked;expect-not-state:@menuitemradio:Blue|checked'
		}
		{
			id: "WP-222"
			rule: "Keep-open items toggle without closing the menu on click"
			app: "menus"
			steps: 'idle;click:@button:View options;click:@menuitem:Rulers;expect-state:@menuitem:Rulers|checked;expect:menuitem "Grid"'
		}
		{
			id: "WP-223"
			rule: "Shortcuts show right-aligned in macOS glyph order (Ctrl Opt Shift Cmd, then key); win/linux read Ctrl+Shift+K"
			manual: "Open a menu with an item whose shortcut uses ctrl, option, shift and cmd (for example ^⌥⇧⌘K). Check the glyphs read in that order, right-aligned. Switch to win or linux and check it reads Ctrl+Shift+K."
		}
		{
			id: "WP-224"
			rule: "The shortcut column lines up across all items in one menu, and submenu chevrons sit in the same column"
			manual: "Open a menu with some items that have shortcuts and a submenu item. Check the shortcut texts line up in one column and the submenu chevron sits in that same column."
		}
		{
			id: "WP-225"
			rule: "Showing a shortcut on an item does not register it; the app handler does and works with the menu closed"
			app: "menus"
			steps: 'idle;key:mod+c;expect-not:Last action: Copy;key:mod+.;expect:menu_open: true'
		}
		{
			id: "WP-226"
			rule: "Pressing a displayed shortcut while the menu is open activates that item and closes the menu (macOS)"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:mod+c;expect:Last action: Copy;expect-not:menuitem "Copy"'
		}
		{
			id: "WP-227"
			rule: "Holding Option changes alternate items live (for example Close becomes Close All)"
			manual: "Open a menu that has an alternate item, such as Close with Close All behind Option. Hold Option while the menu is open: the item changes live. Release Option: it changes back."
		}
		{
			id: "WP-228"
			rule: "Press, drag and release over an item picks it; a quick click on the button leaves the menu open"
			app: "menus"
			steps: 'idle;click:@button:Edit;expect:menuitem "Copy";key:esc;press:@button:Edit;expect:menuitem "Share";move:@menuitem:Share;release;expect:Last action: Share'
		}
		{
			id: "WP-229"
			rule: "A mouse-up within about 150 ms of opening, over the item under the pointer, is ignored so the menu stays open"
			app: "menus"
			manual: "Conflicts with WP-221, which makes the same click-open-then-click-item gesture and expects the pick, as macOS does. In examples/menus right click near an item's spot so the menu opens with an item under the pointer, then release within 150 ms without moving: the menu stays open and nothing runs."
		}
		{
			id: "WP-230"
			rule: "Clicking outside closes the menu and the click is consumed"
			app: "menus"
			steps: 'idle;click:@button:Edit;expect:menuitem "Copy";click:@heading:Menus;expect-not:menuitem "Copy";click:@button:Edit;click:@button:More;wait:100;expect-not:menuitem "Copy";expect:menu_open: false'
		}
		{
			id: "WP-231"
			rule: "The menu closes when the window loses focus, resizes, or its anchor scrolls out of view"
			app: "menus"
			steps: 'idle;click:@button:Edit;expect:menuitem "Copy";size:900x600;expect-not:menuitem "Copy";size:900x760;idle;click:@button:Edit;expect:menuitem "Copy";window:blur;expect-not:menuitem "Copy";window:focus;idle;click:@button:Edit;expect:menuitem "Copy";wheel:@heading:Menus|-600;wait:100;expect-not:menuitem "Copy"'
		}
		{
			id: "WP-232"
			rule: "A wheel over a menu taller than the screen scrolls it"
			app: "wp-194-menu"
			steps: 'idle;click:@button:Long;wheel:@menuitem:Item 1|-600;wait:200;expect-hidden:@menuitem:Item 1;expect-visible:@menuitem:Item 30'
			needs: "the hover over the top or bottom scroll arrow that auto-scrolls is not scripted"
		}
		{
			id: "WP-233"
			rule: "After hovering, arrows continue from the hovered item; hovering after arrows takes over the highlight"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;expect:menuitem "Copy" focused;hover:@menuitem:Delete;wait:50;expect-state:@menuitem:Delete|hovered;key:up;expect:menuitem "Share" focused;hover:@menuitem:Copy;wait:50;key:down;expect:menuitem "Share" focused'
		}
		{
			id: "WP-234"
			rule: "Tab in an open menu closes it and moves focus onward; it never cycles menu items"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:tab;expect-not:menuitem "Copy";expect:button "Color: Blue" focused'
		}
		{
			id: "WP-235"
			rule: "The whole menu row is the hit target, including padding and the check column"
			app: "menus"
			steps: 'idle;click:@button:Edit;click:@menuitem:Copy^+120;expect:Last action: Copy'
			needs: "a minimum item height (22 to 24 pt) is not measured; only the row width is checked"
		}
		{
			id: "WP-236"
			rule: "Opened by keyboard focuses the first item; opened by pointer highlights no item until the pointer moves or keys are pressed"
			app: "menus"
			steps: 'idle;click:@button:Edit;expect-not:menuitem "Copy" focused;key:esc;a11y:focus|@button:Edit;key:enter;expect:menuitem "Copy" focused'
		}
		{
			id: "WP-237"
			rule: "A submenu sits right of its parent, aligned with its first item; near the right edge it opens to the left"
			app: "menus"
			steps: 'idle;click:@menuitem:File;hover:@menuitem:Export;wait:700;expect-pos:@menuitem:PNG|@menuitem:Export|right;click:@heading:Menus;size:900x1040;idle;rclick:@group:Canvas~-10;hover:@menuitem:Color;wait:700;expect-pos:@menuitem:Red|@menuitem:Color|left'
		}
		{
			id: "WP-238"
			rule: "A closing delay lets the pointer cross the gap from a submenu parent to its submenu without closing it"
			manual: "Open File > Export in examples/menus. Move the pointer across the gap between Export and the PNG submenu, slowly. The submenu must stay open while the pointer crosses."
		}
		{
			id: "WP-239"
			rule: "A shortcut key for another item, typed while the menu is open, is not read as typeahead"
			manual: "Open a menu that has shortcuts. With the menu open, press a shortcut for another item. It should run the shortcut, not move the highlight by typeahead."
		}
		{
			id: "WP-240"
			rule: "Menu items in a drawn menu take focus from the previous control and give it back on close, keeping its text selection"
			steps: 'idle;click:@option:Forms;idle;click:@textbox:Name;key:mod+a;type:Ada Lovelace;key:shift+home;expect-sel:@textbox:Name|0,12;key:menu;expect:menuitem "Copy";key:esc;expect:textbox "Name" value="Ada Lovelace" focused;expect-sel:@textbox:Name|0,12'
		}
		{
			id: "WP-241"
			rule: "The menubar is one Tab stop; Left and Right move among top-level items; Down, Enter and Space open the menu"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:right;expect:menuitem "View" focused;key:left;expect:menuitem "File" focused;key:tab;expect-not:menuitem "View" focused;expect:button "Edit" focused'
		}
		{
			id: "WP-242"
			rule: "With a menu open, Left and Right move to the adjacent top-level menu and open it; Right on the last menu wraps to the first"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:enter;key:right;expect:menuitem "Grid" focused;key:right;expect:menuitem "New" focused'
		}
		{
			id: "WP-243"
			rule: "Down or Up on a closed menubar item opens its menu with the first or last item"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:down;expect:menuitem "New" focused;key:esc;a11y:focus|@menuitem:File;key:up;expect:menuitem "Export" focused'
		}
		{
			id: "WP-244"
			rule: "Home and End in the menubar go to the first and last top-level item; typing jumps to a matching title"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:end;expect:menuitem "View" focused;key:home;expect:menuitem "File" focused;type:v;expect:menuitem "View" focused'
		}
		{
			id: "WP-245"
			rule: "Once a menu is open, hovering another top-level title switches menus immediately"
			app: "menus"
			steps: 'idle;a11y:focus|@menuitem:File;key:enter;hover:@menuitem:View;wait:50;expect:menuitem "Grid";expect-not:menuitem "New";expect-state:@menuitem:View|hovered'
		}
		{
			id: "WP-246"
			rule: "macOS: Ctrl+F2 focuses the menu bar; Cmd+Shift+? opens Help search"
			manual: "On macOS press Ctrl+F2 (or Fn+Ctrl+F2). The system menu bar should take focus. Then press Cmd+Shift+? and check the Help search opens."
		}
		{
			id: "WP-247"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Windows: Alt alone focuses the menubar; F10 also activates it; Escape returns focus to where it was"
			app: "wp-194-menu"
			steps: 'platform:windows;idle;a11y:focus|@button:Files;tap:alt;expect:menuitem "File" focused;key:esc;expect:button "Files" focused;key:f10;expect:menuitem "File" focused'
			needs: "tap:alt is proposed; menubar Alt+letter mnemonics are not in dui"
		}
		{
			id: "WP-248"
			rule: "Escape closes an open top-level menu: Windows keeps menubar focus, macOS returns focus to the content"
			app: "wp-194-menu"
			steps: 'platform:windows;idle;a11y:focus|@button:Files;key:f10;key:enter;expect:menuitem "Open" focused;key:esc;expect-not:menuitem "Open";expect:menuitem "File" focused;platform:mac;idle;a11y:focus|@button:Files;a11y:focus|@menuitem:File;key:enter;key:esc;expect-not:menuitem "Open";expect:button "Files" focused'
		}
		{
			id: "WP-249"
			rule: "A disabled top-level menu title is dimmed and skipped by arrows"
			app: "wp-194-menu"
			steps: 'idle;a11y:focus|@menuitem:Edit;key:right;expect:menuitem "File" focused;expect:menuitem "Help" disabled;expect-state:@menuitem:Help|dimmed'
		}
		{
			id: "WP-250"
			rule: "On macOS the app menus live in the system menu bar, with About, Quit, Hide and Settings (Cmd+,) present and wired"
			manual: "On macOS check the system menu bar has the app menus. It should include About, Settings (Cmd+,), Hide and Quit, and each should work."
		}
		{
			id: "WP-251"
			rule: "Menu titles update enabled and checked state just before opening, not from the last frame"
			app: "menus"
			steps: 'idle;click:@menuitem:View;expect:menuitem "Grid";expect-not:menuitem "Snap to grid" disabled;click:@menuitem:Grid;click:@menuitem:View;expect:menuitem "Snap to grid" disabled'
		}
		{
			id: "WP-252"
			rule: "The Window and Help menus contain the standard items (Minimize Cmd+M, Zoom, Bring All to Front, Help search)"
			manual: "On macOS open the Window menu and check Minimize (Cmd+M), Zoom and Bring All to Front. Open the Help menu and check it has a search field."
		}
		{
			id: "WP-253"
			rule: "Right-click (and Ctrl+click on macOS) opens the context menu at the pointer"
			app: "wp-194-menu"
			steps: 'idle;rclick:@Row;expect:menuitem "Row action";key:esc;platform:mac;hold:ctrl;click:@Row;hold:;expect:menuitem "Row action"'
		}
		{
			id: "WP-254"
			rule: "The menu key or Shift+F10 opens the context menu for the focused element; Ctrl+Return on macOS too"
			app: "wp-194-menu"
			steps: 'idle;a11y:focus|@group:Outer;key:menu;expect:menuitem "Outer action" focused;key:esc;a11y:focus|@group:Outer;key:shift+f10;expect:menuitem "Outer action" focused;key:esc;platform:mac;a11y:focus|@group:Outer;key:ctrl+enter;expect:menuitem "Outer action" focused'
		}
		{
			id: "WP-255"
			rule: "The innermost element with a context menu wins; right-click on a nested row shows the row's menu"
			app: "wp-194-menu"
			steps: 'idle;rclick:@Row;expect:menuitem "Row action";expect-not:menuitem "Outer action"'
		}
		{
			id: "WP-256"
			rule: "Right-click selects the item under the pointer first, so the menu acts on it"
			steps: 'idle;click:@option:Lists;idle;rclick:@option:Cherry;expect-state:@option:Cherry|selected'
			needs: "the gallery listbox has no context menu and no multi-select; only the selection part is checked"
		}
		{
			id: "WP-257"
			rule: "Right-click while a menu is open closes it and reopens at the new location if on another menu target"
			app: "wp-194-menu"
			steps: 'idle;rclick:@Outer^+10;expect:menuitem "Outer action";rclick:@Row;expect-not:menuitem "Outer action";expect:menuitem "Row action"'
		}
		{
			id: "WP-258"
			rule: "A menu stays on screen: it flips left or up as needed"
			app: "menus"
			steps: 'idle;rclick:@Canvas~-4;expect-visible:@menuitem:Grid;expect-visible:@menuitem:Circle here'
		}
		{
			id: "WP-259"
			rule: "Text field context menu has Cut, Copy, Paste and Select All, enabled to match the selection and clipboard"
			steps: 'idle;click:@option:Forms;idle;click:@textbox:Name;type:Ada;rclick:@textbox:Name;expect:menuitem "Cut" disabled;expect:menuitem "Copy" disabled;key:esc;key:mod+a;rclick:@textbox:Name;expect-not:menuitem "Cut" disabled;expect-not:menuitem "Copy" disabled;key:esc;clip:xyz;key:mod+a;rclick:@textbox:Name;expect-not:menuitem "Paste" disabled'
		}
		{
			id: "WP-260"
			rule: "Choosing a menu item leaves the menu closed and focus on the element that opened it"
			app: "menus"
			steps: 'idle;a11y:focus|@button:Edit;key:enter;key:enter;expect-not:menuitem "Copy";expect:button "Edit" focused'
		}
		{
			id: "WP-261"
			rule: "Context menu actions also exist in a menu or toolbar, so a context menu is never the only way to reach them"
			app: "menus"
			steps: 'idle;rclick:@Canvas;expect:menuitem "Grid";key:esc;a11y:focus|@menuitem:View;key:enter;expect:menuitem "Grid"'
		}
		{
			id: "WP-262"
			rule: "Long-press on touch and a two-finger click on a trackpad open the context menu"
			manual: "On a touch device long-press the Note area in examples/menus and check the context menu opens. On a Mac trackpad, two-finger click the same area and check it opens."
		}
		{
			id: "WP-263"
			rule: "The tab list is one Tab stop: Tab moves into the selected tab, then onward to the tab panel"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@option:Apple;key:tab;expect:tab "Account" focused;key:tab;expect:textbox "Account name" focused'
		}
		{
			id: "WP-264"
			rule: "Left and Right move focus between tabs and wrap; Home and End go to the first and last; vertical tabs use Up and Down"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Account;key:right;expect:tab "Password" focused;key:right;key:right;expect:tab "Account" focused;key:end;expect:tab "Team" focused;key:home;expect:tab "Account" focused'
			needs: "vertical tabs (Up and Down) are not in dui; only horizontal is checked"
		}
		{
			id: "WP-265"
			rule: "Automatic activation: arrows also select the tab and show its panel"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Account;key:right;expect-state:@tab:Password|selected;expect:tabpanel "Password"'
			needs: "dui has no manual activation option; only automatic is checked"
		}
		{
			id: "WP-266"
			rule: "Use manual activation when panels load slowly; automatic is the default when content shows instantly"
			manual: "Read the tabs API in dui. Automatic activation should be the default, and a manual mode should exist for panels that load slowly (arrows move focus, Space or Enter selects)."
		}
		{
			id: "WP-267"
			rule: "Disabled tabs are skipped by arrows and Home and End, and cannot be clicked"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Password;key:right;expect-state:@tab:Team|selected;click:@tab:Billing;expect-not-state:@tab:Billing|selected'
		}
		{
			id: "WP-268"
			rule: "Click selects a tab on pointer down, in a tab strip"
			steps: 'idle;click:@option:Lists;idle;press:@tab:Password;expect-state:@tab:Password|selected;release'
		}
		{
			id: "WP-269"
			rule: "Delete or Cmd+W on a focused closable tab closes it, and selection moves to the next tab, else the previous"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Account;key:end;expect-state:@tab:Team|selected;key:mod+w;expect-not:tab "Team";expect-state:@tab:Password|selected'
			needs: "dui tabs cannot be closed"
		}
		{
			id: "WP-270"
			rule: "A tab's close button shows on hover; clicking it closes the tab without selecting it first; middle-click closes it"
			steps: 'idle;click:@option:Lists;idle;mclick:@tab:Team;expect-not:tab "Team";expect-state:@tab:Account|selected;click:@button:Close Password;expect-not:tab "Password";expect-state:@tab:Account|selected'
			needs: "dui tabs cannot be closed; the close button label is assumed to be Close Password"
		}
		{
			id: "WP-271"
			rule: "Closing the selected tab selects its neighbour; closing a background tab keeps the current selection"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Account;key:right;mclick:@tab:Team;expect-not:tab "Team";expect-state:@tab:Password|selected;a11y:focus|@tab:Password;key:mod+w;expect-not:tab "Password";expect-state:@tab:Account|selected'
			needs: "dui tabs cannot be closed"
		}
		{
			id: "WP-272"
			rule: "Repeated clicks on close buttons keep tab widths fixed until the pointer leaves the strip"
			manual: "Close several tabs by clicking their X buttons one after another, without moving the pointer. The tab widths should stay fixed, so each next X stays under the pointer."
		}
		{
			id: "WP-273"
			rule: "Dragging a tab past its neighbours reorders them; Escape cancels the drag"
			steps: 'idle;click:@option:Lists;idle;drag:@tab:Team>@tab:Account;expect-pos:@tab:Team|@tab:Account|left;dragesc:@tab:Password>@tab:Team;expect-pos:@tab:Account|@tab:Password|left'
		}
		{
			id: "WP-274"
			rule: "Dragging a tab off the strip past a threshold may detach it into a new window, if supported"
			manual: "Drag a tab far off the tab strip, below it. If the app supports detaching, a new window with that tab should open."
		}
		{
			id: "WP-275"
			rule: "Ctrl+PageUp and Ctrl+PageDown switch tabs"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@tab:Account;key:ctrl+pagedown;expect-state:@tab:Password|selected;key:ctrl+pageup;expect-state:@tab:Account|selected'
		}
		{
			id: "WP-276"
			rule: "Ctrl+Tab, Ctrl+Shift+Tab, and Cmd+Shift+[ or ] cycle tabs regardless of focus"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@option:Apple;key:ctrl+tab;expect-state:@tab:Password|selected;key:ctrl+shift+tab;expect-state:@tab:Account|selected;platform:mac;key:cmd+shift+];expect-state:@tab:Password|selected;key:cmd+shift+[;expect-state:@tab:Account|selected'
		}
		{
			id: "WP-277"
			rule: "Cmd+1 to Cmd+9 jump to tab n, and Cmd+9 goes to the last tab"
			steps: 'idle;click:@option:Lists;idle;platform:mac;key:cmd+2;expect-state:@tab:Password|selected;key:cmd+9;expect-state:@tab:Team|selected;platform:linux;key:alt+1;expect-state:@tab:Account|selected;key:alt+2;expect-state:@tab:Password|selected;key:alt+9;expect-state:@tab:Team|selected'
		}
		{
			id: "WP-278"
			rule: "An overflowing tab strip scrolls or shows an overflow menu; choosing a hidden tab scrolls it into view"
			manual: "Make the window narrow so the Lists page tab strip overflows. The strip should scroll or show an overflow menu, and choosing a hidden tab should bring it into view."
		}
		{
			id: "WP-279"
			rule: "The tab panel is labelled by its tab, the tab controls the panel, and the selected tab is aria-selected"
			steps: 'idle;click:@option:Lists;idle;expect-state:@tab:Account|selected;expect:tabpanel "Account"'
			needs: "the a11y dump does not show aria-labelledby or aria-controls links; only selection and the panel label are checked"
		}
		{
			id: "WP-280"
			rule: "Pressing and holding a non-selected tab shows the pressed look; releasing off the tab does not select it"
			manual: "Conflicts with WP-268: dui tabs select on pointer down, as macOS tab bars do, so a press always selects. In the gallery Lists page press Team, drag off and release: Team is selected."
		}
		{
			id: "WP-281"
			rule: "Enter or Space on a disclosure header toggles it; click toggles it too"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@button:Advanced settings;key:enter;expect-state:@button:Advanced settings|expanded;key:space;expect-state:@button:Advanced settings|collapsed;click:@button:Advanced settings;expect-state:@button:Advanced settings|expanded'
		}
		{
			id: "WP-282"
			rule: "A disclosure button exposes aria-expanded, and aria-controls points at its panel"
			steps: 'idle;click:@option:Lists;idle;expect-state:@button:Advanced settings|collapsed;click:@button:Advanced settings;expect-state:@button:Advanced settings|expanded;expect:Enable experimental features'
			needs: "the a11y dump does not show aria-controls; only expanded state and panel content are checked"
		}
		{
			id: "WP-283"
			rule: "Accordion headers: Down and Up move to the next or previous header; Home and End go to the first and last"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@button:Personal details;key:down;expect:button "Payment" focused;key:end;expect:button "Review" focused;key:home;expect:button "Personal details" focused'
			needs: "dui has no accordion widget"
		}
		{
			id: "WP-284"
			rule: "Accordion single-open mode: opening a panel closes the others"
			steps: 'idle;click:@option:Lists;idle;click:@button:Personal details;click:@button:Payment;expect-state:@button:Payment|expanded;expect-not-state:@button:Personal details|expanded'
			needs: "dui has no accordion widget"
		}
		{
			id: "WP-285"
			rule: "Disabled accordion headers are skipped by arrows and cannot toggle"
			steps: 'idle;click:@option:Lists;idle;a11y:focus|@button:Payment;key:down;expect:button "Review" focused;key:up;expect:button "Payment" focused;click:@button:Billing;expect-not-state:@button:Billing|expanded'
			needs: "dui has no accordion widget"
		}
		{
			id: "WP-286"
			rule: "Tab moves through accordion headers and the focusable controls inside open panels"
			steps: 'idle;click:@option:Lists;idle;click:@button:Personal details;a11y:focus|@button:Personal details;key:tab;expect:textbox "Full name" focused;key:tab;expect:button "Payment" focused'
			needs: "dui has no accordion widget"
		}
		{
			id: "WP-287"
			rule: "The disclosure arrow rotates and the content animates its height; the animation does not block interaction"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;click:@checkbox:Enable experimental features;expect-state:@checkbox:Enable experimental features|checked'
		}
		{
			id: "WP-288"
			rule: "Clicking the label of a disclosure triangle toggles it too"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;expect-state:@button:Advanced settings|expanded;click:@button:Advanced settings;expect-state:@button:Advanced settings|collapsed'
		}
	]
}
