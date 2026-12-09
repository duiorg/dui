# CO-086..CO-170: tree, sidebar, inline rename, row context menus, list and drag selection, drag and drop.

export def items [] {
	[
		{
			id: "CO-086"
			app: "co-086-tree"
			rule: "Expanding keeps the focused row stable when rows come above it; the cursor follows the keyed item"
			needs: "dui has no tree widget (no treeitem role)"
			steps: 'idle;click:@treeitem:Music;a11y:expand|@treeitem:Projects;expect:treeitem "Projects" expanded;expect:treeitem "Music" focused'
		}
		{
			id: "CO-087"
			app: "co-086-tree"
			rule: "Each tree row exposes level, position-in-set, set size, and expanded/collapsed state to assistive technology"
			needs: "dui has no tree widget; a11y dump has no level/posinset/setsize, format assumed: treeitem Name level=N posinset=N setsize=N"
			steps: 'idle;a11y:expand|@treeitem:Projects;expect:treeitem "Projects" expanded;expect:treeitem "Alpha" level=2 posinset=1 setsize=2;expect-attr:@treeitem:Projects|level=1;expect-attr:@treeitem:Projects|posinset=1;expect-attr:@treeitem:Projects|setsize=3;expect-attr:@treeitem:Music|level=1;expect-attr:@treeitem:Music|posinset=2;expect-attr:@treeitem:Music|setsize=3'
		}
		{
			id: "CO-088"
			app: "co-086-tree"
			rule: "Assistive technology expand/collapse actions toggle the branch exactly as the keys do"
			needs: "dui has no tree widget; a11y:expand and a11y:collapse are proposed steps"
			steps: 'idle;click:@treeitem:Projects;key:right;expect-state:@treeitem:Projects|expanded;a11y:collapse|@treeitem:Projects;expect-state:@treeitem:Projects|collapsed;a11y:expand|@treeitem:Projects;expect-state:@treeitem:Projects|expanded;key:left;expect-state:@treeitem:Projects|collapsed'
		}
		{
			id: "CO-089"
			rule: "Indentation increases by a fixed step per depth, and the disclosure arrow is vertically centered and has a hit target of at least row height"
			manual: "Open a tree with three depths. Each level indents by the same amount, the disclosure arrow sits at the row's vertical centre, and a click within a row-height square around the arrow toggles it."
		}
		{
			id: "CO-090"
			app: "co-086-tree"
			rule: "Expanded state persists by item key across rebuilds, sort and filter"
			needs: "dui has no tree widget; sort and filter controls are placeholders"
			steps: 'idle;a11y:expand|@treeitem:Projects;click:@button:Sort by name;expect:treeitem "Projects" expanded;expect:treeitem "Alpha";click:@textbox:Filter;type:al;expect:treeitem "Projects" expanded;expect:treeitem "Alpha"'
		}
		{
			id: "CO-091"
			rule: "Expanding a branch with lazy children shows a loading row and keeps the cursor stable when children arrive"
			manual: "Expand a branch whose children load late (add a delay in the app). A loading row shows while they load, and the cursor stays on the same item when they arrive."
		}
		{
			id: "CO-092"
			app: "co-086-tree"
			rule: "Selecting a parent in a multi-select tree does not implicitly select its descendants (unless the widget is a checkbox tree)"
			needs: "dui has no tree widget"
			steps: 'idle;a11y:expand|@treeitem:Projects;hold:mod;click:@treeitem:Projects;hold:;expect-state:@treeitem:Projects|selected;expect-not:treeitem "Alpha" selected;expect-not:treeitem "Bravo" selected'
		}
		{
			id: "CO-093"
			app: "co-086-tree"
			rule: "Shift+click range in a tree spans visible rows only"
			needs: "dui has no tree widget"
			steps: 'idle;a11y:expand|@treeitem:Projects;click:@treeitem:Bravo;sclick:@treeitem:Photos;expect:treeitem "Bravo" selected;expect:treeitem "Music" selected;expect-state:@treeitem:Photos|selected;expect-not:treeitem "Jazz" selected'
		}
		{
			id: "CO-094"
			app: "co-086-tree"
			rule: "An outline builds only rows in view while keeping expansion, focus and selection for all rows"
			needs: "dui has no tree widget; root Library holds 1000 children Track 1..Track 1000"
			steps: 'idle;click:@treeitem:Library;key:right;key:end;expect:treeitem "Track 1000" focused;expect-not:treeitem "Track 500";key:home;expect:treeitem "Library" focused'
		}
		{
			id: "CO-095"
			rule: "A layers-panel row supports drag handle/visibility/lock icons that click without selecting the row"
			needs: "no layers panel with visibility buttons in the examples"
			app: "co-086-rows"
			steps: 'display:full-keyboard-access=on;idle;click:@option:Circle 1;click:@button:Hide Rectangle 1;expect:option "Circle 1" selected;expect-not:option "Rectangle 1" selected'
		}
		{
			id: "CO-096"
			rule: "Sidebar is one tab stop; Up/Down/Home/End and type-select choose items; Tab leaves"
			steps: 'idle;click:@option:Forms;key:tab;expect-not:option "Forms" focused;key:shift+tab;expect:option "Forms" focused;key:down;expect:option "Overlays" focused selected;key:end;expect:option "Icons" focused selected;key:home;expect:option "Buttons" focused selected;type:to;expect:option "Todo" focused selected'
		}
		{
			id: "CO-097"
			rule: "Sidebar section header click toggles the section; its arrow shows only while the pointer is over the header"
			needs: "no sidebar sections; the gallery Advanced settings disclosure stands in; the hover-only arrow is not checked"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;idle;expect:button "Advanced settings" focused expanded;click:@button:Advanced settings;idle;expect:button "Advanced settings" focused collapsed'
		}
		{
			id: "CO-098"
			rule: "Selected sidebar item shows accent while focused and gray when the sidebar is unfocused"
			manual: "Select a sidebar item and focus the sidebar: the item has the accent fill. Click into the content: the item turns gray."
		}
		{
			id: "CO-099"
			rule: "Sidebar selection is single and cannot be emptied by clicking empty space"
			steps: 'idle;click:@option:Forms;click:@listbox:Pages~;wait:100;expect-state:@option:Forms|selected;expect-not-state:@option:Buttons|selected'
		}
		{
			id: "CO-100"
			rule: "Collapsed section state persists across launches; selecting an item in a collapsed section (programmatically) expands it"
			manual: "Collapse a sidebar section, quit and relaunch: it is still collapsed. Then select an item inside it from code: the section expands."
		}
		{
			id: "CO-101"
			rule: "Enter on a single selected row starts rename (macOS); win/linux: F2 starts rename and Enter opens"
			needs: "no inline rename in dui; win Enter-opens has no observable effect in the gallery"
			steps: 'platform:mac;idle;click:@option:Lists;idle;click:@option:Banana;key:enter;expect-state:@textbox:Banana|focused;key:esc;expect-not:textbox "Banana";platform:windows;click:@option:Banana;key:f2;expect-state:@textbox:Banana|focused;key:esc;platform:linux;click:@option:Banana;key:f2;expect-state:@textbox:Banana|focused;key:esc'
		}
		{
			id: "CO-102"
			rule: "Rename with multiple rows selected does nothing"
			needs: "no inline rename and no multi-select listbox in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Apple;sclick:@option:Cherry;expect:option "Apple" selected;expect:option "Cherry" focused selected;key:enter;expect-not:textbox "Apple";expect-not:textbox "Cherry"'
		}
		{
			id: "CO-103"
			rule: "Click on an already-selected row (single selection, list focused) starts rename after a delay of about the double-click interval; a double click opens instead and cancels the pending rename"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;wait:800;click:@option:Banana;wait:800;expect-state:@textbox:Banana|focused;click:@option:Cherry;wait:800;dbl:@option:Cherry;wait:800;expect-not:textbox "Cherry"'
		}
		{
			id: "CO-104"
			rule: "Click on a selected row in an unfocused window or list first focuses and does not rename"
			needs: "no inline rename in dui; the unfocused-list case is scripted, the unfocused-window case is not"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;click:@textbox:Account name;wait:800;click:@option:Banana;wait:800;expect:option "Banana" focused selected;expect-not:textbox "Banana";click:@option:Banana;wait:800;expect-state:@textbox:Banana|focused'
		}
		{
			id: "CO-105"
			rule: "The rename field opens with the name selected, excluding the file extension if the app treats names that way"
			manual: "Start a rename on a file name with an extension, such as report.pdf. The editor opens with only report selected."
		}
		{
			id: "CO-106"
			rule: "Enter commits the rename and returns focus to the row, which stays selected"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;expect-state:@textbox:Banana|focused;type:Berry;key:enter;expect-not:textbox "Banana";expect:option "Berry" focused selected'
		}
		{
			id: "CO-107"
			rule: "Escape cancels the rename, restores the old name and returns focus to the row"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;expect-state:@textbox:Banana|focused;type:Berry;key:esc;expect-not:textbox "Banana";expect:option "Banana" focused selected'
		}
		{
			id: "CO-108"
			rule: "Blur (click elsewhere) commits the rename; Tab commits and does not move to the next row"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;expect-state:@textbox:Banana|focused;type:Berry;click:@textbox:Account name;wait:200;expect-not:textbox "Banana";click:@option:Mango;key:rename;expect-state:@textbox:Mango|focused;type:Kiwi;key:tab;expect-not:textbox "Mango";expect-not:option "Orange" focused'
		}
		{
			id: "CO-109"
			rule: "An empty or invalid name on commit keeps the editor open (or reverts) and does not clear the row"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;expect-state:@textbox:Banana|focused;key:backspace;key:backspace;key:backspace;key:backspace;key:backspace;key:backspace;key:enter;expect:Banana'
		}
		{
			id: "CO-110"
			rule: "While renaming, list keys (arrows, type-select, Delete) go to the text field, not the list"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;expect-state:@textbox:Banana|focused;key:down;expect-state:@textbox:Banana|focused;expect-not:option "Blueberry" focused'
		}
		{
			id: "CO-111"
			rule: "A rename that changes sort order moves the row and keeps it selected and scrolled into view"
			needs: "no inline rename in dui; the gallery Fruits list is not sorted"
			steps: 'idle;click:@option:Lists;idle;click:@option:Apple;key:rename;expect-state:@textbox:Apple|focused;type:Zoo;key:enter;expect:option "Zoo" focused selected;expect-visible:@option:Zoo'
		}
		{
			id: "CO-112"
			rule: "Right-click on a rename field shows the text-edit menu, not the row menu"
			needs: "no inline rename in dui"
			steps: 'idle;click:@option:Lists;idle;click:@option:Banana;key:rename;rclick:@textbox:Banana;wait:50;expect:menuitem "Paste";expect:menuitem "Select All"'
		}
		{
			id: "CO-113"
			rule: "Right-click (or Ctrl+click) on an unselected row selects only that row, then opens its menu for that row"
			app: "co-086-rows"
			steps: 'idle;click:@option:Notes.txt;rclick:@option:Budget.xlsx;wait:50;expect:option "Budget.xlsx" selected;expect-not:option "Notes.txt" selected;expect:menuitem "Open";click:@menuitem:Open;wait:50;expect:text "Opened Budget.xlsx"'
		}
		{
			id: "CO-114"
			rule: "Right-click on a row inside a multi-selection keeps the selection and the menu acts on all selected rows"
			app: "co-086-rows"
			needs: "listbox is single-select; no multi-selection in dui"
			steps: 'idle;click:@option:Notes.txt;sclick:@option:Budget.xlsx;rclick:@option:Notes.txt;wait:50;expect:option "Notes.txt" selected;expect:option "Budget.xlsx" selected;expect:menuitem "Open";click:@menuitem:Open;wait:50;expect:text "Opened Notes.txt"'
		}
		{
			id: "CO-115"
			rule: "Right-click on empty space deselects (Finder) and opens the list's background menu"
			app: "co-086-rows"
			steps: 'idle;click:@option:Notes.txt;rclick:@listbox:Files~;wait:50;expect-not:option "Notes.txt" selected;expect:menuitem "New file";click:@menuitem:New file;wait:50;expect:text "New file"'
		}
		{
			id: "CO-116"
			rule: "A right-click chooses its row by the rows at the time of the next build; rows gone since the last frame open no menu and select nothing"
			manual: "Remove a row in the same frame as a right-click on its old position. No menu opens and no row is selected."
		}
		{
			id: "CO-117"
			rule: "A right-click that selects reports selection change like a click"
			app: "co-086-rows"
			steps: 'idle;rclick:@option:Budget.xlsx;wait:100;expect:text "Selected Budget.xlsx"'
		}
		{
			id: "CO-118"
			rule: "The Menu key and Shift+F10 open the menu of the selected/cursor row, anchored below the row, not at the pointer"
			app: "co-086-rows"
			needs: "the anchor position is not in the a11y dump, so only the menu opening is checked"
			steps: 'idle;click:@option:Budget.xlsx;key:menu;wait:50;expect:menuitem "Open";expect:menuitem "Rename";expect:menuitem "Delete"'
		}
		{
			id: "CO-119"
			rule: "The Menu key with no row chosen opens the list's own menu"
			app: "co-086-rows"
			needs: "dui listbox has no focusable container, so the list cannot take focus without a row"
			steps: 'idle;click:@listbox:Files~;key:menu;wait:50;expect-not:option "Notes.txt" selected;expect:menuitem "Refresh";expect:menuitem "Select all"'
		}
		{
			id: "CO-120"
			rule: "Single-choice lists (selection by index) may leave selection unchanged on right-click while the menu targets the clicked row; document which is used"
			app: "co-086-rows"
			steps: 'idle;click:@option:Notes.txt;rclick:@option:Budget.xlsx;wait:50;click:@menuitem:Open;wait:50;expect:text "Opened Budget.xlsx"'
		}
		{
			id: "CO-121"
			rule: "Menu opened on a row highlights that row (a context ring) while the menu is open if the row is not selected"
			manual: "Right-click a row that is not selected. While the menu is open the row shows a context ring (outline), which goes away when the menu closes."
		}
		{
			id: "CO-122"
			app: "co-086-table"
			rule: "In a table the cell menu covers the whole cell including padding and knows row and column"
			needs: "dui has no table widget (no cell role)"
			steps: 'idle;rclick:@cell:Budget.xlsx Size;wait:50;expect:menuitem "Cell Budget.xlsx Size"'
		}
		{
			id: "CO-123"
			rule: "Double click on a row reports first click as a click and second as a double click; the selection is the clicked row"
			app: "co-086-rows"
			steps: 'idle;dbl:@option:Photos;wait:50;expect:option "Photos" focused selected;expect:text "Double Photos"'
		}
		{
			id: "CO-124"
			rule: "Double click on empty space does nothing"
			app: "co-086-rows"
			steps: 'idle;click:@option:Notes.txt;wait:50;dbl:@group:Empty area;wait:50;expect:text "Selected Notes.txt";expect-not:text "Double"'
		}
		{
			id: "CO-125"
			rule: "Double click inside a multi-selection opens all selected rows (Finder) or only the clicked one; document which"
			manual: "Select several rows and double-click one of them. Check whether all selected rows open or only the clicked one, and that the app documents which."
		}
		{
			id: "CO-126"
			rule: "Cmd+Down opens the selected item(s) in Finder-style lists; Cmd+Up goes to the parent"
			app: "co-086-rows"
			needs: "listbox has no open action for Cmd+Down; the fixture does not handle it"
			steps: 'idle;click:@option:Photos;key:mod+down;wait:50;expect:option "Photos" focused selected;expect:text "Opened Photos"'
		}
		{
			id: "CO-127"
			rule: "Delete (Backspace on macOS keyboards) or Cmd+Backspace removes the selected rows when the app enables it; a no-selection press does nothing"
			app: "co-086-rows"
			needs: "dui listbox has no delete option; the fixture does not enable it"
			steps: 'idle;key:delete;wait:50;expect:option "Notes.txt";click:@option:Budget.xlsx;key:delete;wait:50;expect-not:option "Budget.xlsx"'
		}
		{
			id: "CO-128"
			rule: "After deleting selected rows, the selection moves to the row that took the place of the first deleted row (next); if it was last, to the previous row"
			app: "co-086-rows"
			needs: "dui listbox has no delete option; the fixture does not enable it"
			steps: 'idle;click:@option:Budget.xlsx;key:delete;wait:50;expect-not:option "Budget.xlsx";expect:option "Photos" focused selected;click:@option:Music;key:delete;wait:50;expect-not:option "Music";expect:option "Draft.doc" focused selected'
		}
		{
			id: "CO-129"
			rule: "After deleting, focus stays in the list on the new cursor row; it is not lost to the window"
			app: "co-086-rows"
			needs: "dui listbox has no delete option; the fixture does not enable it"
			steps: 'idle;click:@option:Budget.xlsx;key:delete;wait:50;expect-not:option "Budget.xlsx";expect:option "Photos" focused;key:down;expect:option "Archive.zip" focused selected'
		}
		{
			id: "CO-130"
			rule: "After deleting the last remaining row the list shows its empty state and focus moves to a sensible target"
			manual: "Delete the last remaining row of a list. The list shows its empty state, and focus moves to a sensible target such as the window's own button."
		}
		{
			id: "CO-131"
			rule: "Delete with several non-contiguous selections picks the row after the last deleted for new selection"
			manual: "Select two non-adjacent rows and delete them. The new selection is the row after the last deleted one."
		}
		{
			id: "CO-132"
			rule: "Cmd+Z undoes the delete and restores rows, order, and selection"
			app: "co-086-rows"
			needs: "dui listbox has no delete or undo; the fixture does not handle them"
			steps: 'idle;click:@option:Budget.xlsx;key:delete;wait:50;expect-not:option "Budget.xlsx";key:mod+z;wait:50;expect:option "Budget.xlsx" selected'
		}
		{
			id: "CO-133"
			rule: "Press on a row and drag over other rows selects the rows between, and release keeps them selected even if the pointer returns to the first row"
			needs: "listbox is single-select and has no drag-select"
			steps: 'idle;click:@option:Lists;idle;drag:@option:Apple>@option:Cherry;move:@option:Apple;wait:100;expect:option "Banana" selected;expect:option "Cherry" selected'
		}
		{
			id: "CO-134"
			rule: "Drag selection computed from the pointer position at release even if moves and release arrive between frames"
			needs: "listbox is single-select and has no drag-select"
			steps: 'idle;click:@option:Lists;idle;press:@option:Apple;move:@option:Grape;release;wait:100;expect:option "Apple" focused selected;expect:option "Grape" selected'
		}
		{
			id: "CO-135"
			rule: "Cmd+drag adds rows from the pressed row to the pointer row to the selection, and going back removes only what the drag added"
			needs: "listbox is single-select and has no drag-select"
			steps: 'idle;click:@option:Lists;idle;click:@option:Blueberry;hold:mod;press:@option:Apple;move:@option:Cherry;wait:100;expect:option "Blueberry" selected;expect:option "Cherry" selected;move:@option:Apple;wait:100;release;hold:;wait:100;expect:option "Blueberry" selected;expect-not:option "Cherry" selected'
		}
		{
			id: "CO-136"
			rule: "Shift+press extends the selection and a drag from it goes on extending from the original anchor, not from the pressed row"
			needs: "listbox is single-select and has no range selection"
			steps: 'idle;click:@option:Lists;idle;click:@option:Apple;hold:shift;press:@option:Cherry;move:@option:Grape;release;hold:;wait:100;expect:option "Banana" selected;expect:option "Grape" selected'
		}
		{
			id: "CO-137"
			rule: "Dragging past the bottom or top edge auto-scrolls the list and keeps selecting, even when the pressed row scrolls out of view"
			needs: "listbox is single-select and has no drag-select"
			steps: 'idle;click:@option:Lists;idle;press:@option:Apple;move:@listbox:Fruits~;wait:800;expect-visible:@option:Strawberry;release;wait:100;expect:option "Strawberry" selected'
		}
		{
			id: "CO-138"
			rule: "Auto-scroll speed increases as the pointer goes farther beyond the edge and stops when the pointer returns or is released"
			manual: "Drag-select past the bottom edge of a long list and hold. Scroll speed rises the farther the pointer is beyond the edge, and it stops when the pointer returns or is released."
		}
		{
			id: "CO-139"
			rule: "Short lists (shorter than their edges) scroll toward the pointer: held below the middle scrolls down, above scrolls up"
			manual: "In a list shorter than its box, drag-select below the middle of the list: it scrolls down. Above the middle: it scrolls up."
		}
		{
			id: "CO-140"
			rule: "Drag-select works under a transformed (scaled/translated) container using the rows as drawn"
			manual: "Scale or translate a container that holds a list, then drag-select rows. The selection follows the rows as drawn."
		}
		{
			id: "CO-141"
			rule: "The app can tell a drag-select is in progress so it defers heavy work until release"
			manual: "Check in code: dui needs a public way for the app to ask whether a drag-select is in progress, and the app uses it to defer heavy work until release."
		}
		{
			id: "CO-142"
			rule: "Press on an already-selected row starts a drag of the selection (move/drop) rather than a marquee; press on an unselected row or empty space starts a marquee"
			app: "co-086-rows"
			needs: "no marquee in dui list; the second part needs drag-select"
			steps: 'idle;click:@option:Notes.txt;press:@option:Notes.txt;move:@group:Folder;release;wait:100;expect:text "Dropped Notes.txt into Folder";press:@option:Photos;move:@option:Music;release;wait:100;expect:option "Photos" focused selected;expect:option "Music" selected'
		}
		{
			id: "CO-143"
			rule: "Press on empty space in a grid/icon view starts a rubber-band rectangle; rectangle selects every item it intersects and updates live"
			manual: "In an icon or grid view, press on empty space and drag. A rubber-band rectangle appears, and it selects every item it touches, live."
		}
		{
			id: "CO-144"
			rule: "Rubber-band with Shift/Cmd toggles intersected items relative to the selection at press time"
			manual: "Rubber-band with Shift or Cmd held. Intersected items toggle relative to the selection at press time."
		}
		{
			id: "CO-145"
			rule: "Rubber-band that starts on empty space and stays empty deselects all on release (plain)"
			manual: "Rubber-band from empty space over no items, then release. All items deselect."
		}
		{
			id: "CO-146"
			app: "co-086-table"
			rule: "Drag-select in a table over cells selects a rectangular block of rows and columns"
			needs: "dui has no table widget (no cell role)"
			steps: 'idle;press:@cell:Budget.xlsx Size;move:@cell:Music Date;release;wait:100;expect:cell "Budget.xlsx Size" selected;expect:cell "Photos Date" selected'
		}
		{
			id: "CO-147"
			rule: "A list configured with row-drag (DragRows) or reorder does not marquee-select; mixing both is a configuration error"
			app: "co-086-rows"
			steps: 'idle;press:@option:Notes.txt;move:@group:Folder;release;wait:100;expect:text "Dropped Notes.txt into Folder";expect-not:option "Photos" selected'
		}
		{
			id: "CO-148"
			rule: "A drag starts after the pointer moves past a small threshold (about 3-5 px); under the threshold the press is a click"
			app: "co-086-rows"
			steps: 'idle;press:@option:Notes.txt^;move:@option:Notes.txt^+2;release;wait:100;expect:option "Notes.txt" focused selected;expect-not:text "Dropped Notes.txt into Folder";press:@option:Notes.txt^;move:@group:Folder;release;wait:100;expect:text "Dropped Notes.txt into Folder"'
		}
		{
			id: "CO-149"
			rule: "Dragging a selected row drags all selected rows, with a badge showing the count when more than one"
			app: "co-086-rows"
			needs: "listbox is single-select; dui has no multi-row drag"
			steps: 'idle;click:@option:Notes.txt;hold:mod;click:@option:Logo.png;hold:;press:@option:Notes.txt;move:@group:Folder;release;wait:100;expect:text "Dropped 2 items into Folder"'
		}
		{
			id: "CO-150"
			rule: "Dragging an unselected row selects it first (replacing selection) and drags only it"
			app: "co-086-rows"
			steps: 'idle;click:@option:Notes.txt;press:@option:Budget.xlsx;move:@group:Folder;release;wait:100;expect:option "Budget.xlsx" focused selected;expect-not:option "Notes.txt" selected;expect:text "Dropped Budget.xlsx into Folder"'
		}
		{
			id: "CO-151"
			rule: "A drop indicator (insertion line between rows) shows at the nearest gap while the pointer moves between rows"
			app: "reorder"
			needs: "the insertion line is not in the a11y dump; the example status text stands in for the gap"
			steps: 'idle;press:@group:Write the release notes;move:@group:Tag v0.4^;wait:100;expect:would land at 3;move:@group:Fix the flaky test^;wait:100;expect:would land at 0;release'
		}
		{
			id: "CO-152"
			rule: "In a list, dropping in the upper half of a row inserts before it and in the lower half after it"
			app: "reorder"
			steps: 'idle;press:@group:Write the release notes;move:@group:Review the menu PR^;wait:100;expect:would land at 1;move:@group:Review the menu PR~;wait:100;expect:would land at 2;release'
		}
		{
			id: "CO-153"
			rule: "Dropping where the rows already are does nothing and fires no move"
			app: "reorder"
			steps: 'idle;press:@group:Fix the flaky test;move:@group:Fix the flaky test^;wait:100;expect:would land at 1;release;wait:100;expect-not:List: moved'
		}
		{
			id: "CO-154"
			rule: "Dropping several selected rows moves them together in their original relative order"
			app: "reorder"
			needs: "reorder has no multi-selection"
			steps: 'idle;click:@group:Fix the flaky test;sclick:@group:Review the menu PR;expect:group "Fix the flaky test" selected;expect:group "Review the menu PR" selected;press:@group:Fix the flaky test;move:@group:Tag v0.4^;release;wait:100;expect:List: moved'
		}
		{
			id: "CO-155"
			rule: "The drop target is computed from the pointer position at release even if it moved before the next frame"
			app: "reorder"
			steps: 'idle;press:@group:Write the release notes;move:@group:Tag v0.4~;release;wait:100;expect:List: moved 0 to 4'
		}
		{
			id: "CO-156"
			rule: "In a tree, hovering the middle of a branch row shows a drop into highlight (outlined row); hovering the top/bottom edge shows an insertion line between"
			manual: "Drag over the middle of a tree branch: the row shows an outlined drop-into highlight. Over its top or bottom edge: an insertion line shows between rows."
		}
		{
			id: "CO-157"
			rule: "Tree insertion lines are indented to the depth the drop would land at; hovering near the left changes the depth"
			manual: "Drag over a tree. The insertion line starts at the depth the drop would land at, and moving left changes that depth."
		}
		{
			id: "CO-158"
			app: "co-086-tree"
			rule: "Dragging an item onto itself or into its own descendants is rejected, with no indicator shown"
			needs: "dui has no tree widget"
			steps: 'idle;a11y:expand|@treeitem:Projects;press:@treeitem:Projects;move:@treeitem:Alpha;release;wait:100;expect:treeitem "Alpha" level=2 posinset=1 setsize=2;expect-attr:@treeitem:Projects|level=1;expect-attr:@treeitem:Projects|posinset=1;expect-attr:@treeitem:Projects|setsize=3'
		}
		{
			id: "CO-159"
			app: "co-086-tree"
			rule: "Spring-loaded expand: hovering a collapsed branch for about 0.5-1 s during a drag expands it; leaving cancels; the app collapses what it auto-expanded on drop/cancel"
			needs: "dui has no tree widget"
			steps: 'idle;press:@treeitem:Photos;move:@treeitem:Music;wait:1200;expect:treeitem "Jazz";expect:treeitem "Music" expanded;release;wait:100;expect:treeitem "Music" collapsed'
		}
		{
			id: "CO-160"
			rule: "Auto-scroll when the drag nears the top or bottom edge of the container, faster nearer to the edge, and the drop indicator updates as it scrolls"
			app: "reorder"
			steps: 'size:760x420;idle;expect-hidden:@group:Queue;press:@group:Write the release notes;move:@group:Fix the flaky test;move:380,415;wait:1000;expect-visible:@group:Queue;release'
		}
		{
			id: "CO-161"
			rule: "Escape during a drag cancels it, restores the original order, and does not fire a drop; the source reports escaped, not missed"
			app: "reorder"
			needs: "dui has no drag-end report, so escaped versus missed cannot be told apart"
			steps: 'idle;dragesc:@group:Write the release notes>@group:Review the menu PR;wait:100;expect-not:List: moved'
		}
		{
			id: "CO-162"
			rule: "Letting go outside any target reports the drag as missed once, with position; Escape does not"
			app: "co-086-rows"
			needs: "dui has no drag-missed report to the app"
			steps: 'idle;press:@option:Notes.txt;move:@group:Folder;move:700,600;release;wait:100;expect:text "Missed Notes.txt";dragesc:@option:Budget.xlsx>@group:Folder;wait:100;expect-not:text "Missed Budget.xlsx"'
		}
		{
			id: "CO-163"
			rule: "Option held at drop copies instead of moves on macOS (cursor shows plus badge); win/linux: Ctrl copies, Shift moves"
			app: "co-086-rows"
			needs: "dui has no drop operation (copy or move) for the app to read"
			steps: 'platform:mac;idle;hold:opt;press:@option:Notes.txt;move:@group:Folder;release;hold:;wait:100;expect:text "Copied Notes.txt into Folder";platform:windows;hold:ctrl;press:@option:Budget.xlsx;move:@group:Folder;release;hold:;wait:100;expect:text "Copied Budget.xlsx into Folder"'
		}
		{
			id: "CO-164"
			rule: "Cmd held requests move (macOS) and the cursor reflects the operation live as modifiers change mid-drag"
			manual: "Drag a row and hold Cmd: the cursor shows a move. Press and release Cmd mid-drag: the cursor changes live."
		}
		{
			id: "CO-165"
			rule: "The dragged source is dimmed in place while dragging"
			manual: "Drag a row. The source row is dimmed in place while the preview follows the pointer."
		}
		{
			id: "CO-166"
			rule: "The drag preview is a copy of the row(s) or a label beside the pointer, which near a window edge moves to the other side so it does not leave the window"
			manual: "Drag a row toward the right window edge. The drag preview flips to the other side of the pointer so it stays inside the window."
		}
		{
			id: "CO-167"
			rule: "The drag label in RTL scripts draws inside its box"
			manual: "Run in an RTL locale and drag a row. The drag label draws inside its box."
		}
		{
			id: "CO-168"
			rule: "A drag whose source row is removed/rebuilt mid-drag continues and drops where released"
			app: "co-086-rows"
			steps: 'idle;press:@option:Notes.txt;move:@group:Folder;key:x;wait:100;release;wait:100;expect:text "Dropped Notes.txt into Folder";expect-not:option "Notes.txt"'
		}
		{
			id: "CO-169"
			rule: "A drop target built under a stationary pointer (view just appeared) counts as the one hovered and receives the drop"
			app: "co-086-rows"
			steps: 'idle;press:@option:Budget.xlsx;move:@group:Empty area;key:z;wait:100;release;wait:100;expect:text "Dropped Budget.xlsx into Empty area"'
		}
		{
			id: "CO-170"
			rule: "A press on a button inside a draggable row drags the row once the pointer moves, and is no click; without movement it clicks the button"
			app: "co-086-rows"
			steps: 'idle;press:@button:Star;move:@group:Folder;release;wait:100;expect:text "Dropped Alpha into Folder";click:@button:Star;wait:100;expect:text "Starred Alpha"'
		}
	]
}
