# CO-171..CO-255: drag and drop, keyboard reorder, tables and grids, lists.

const TODO = "idle;click:@option:Todo;idle;"
const TABLE = "idle;"

def alt_up [n: int] {
	1..$n
		| each { "key:alt+up" }
		| str join ";"
}

export def items [] {
	[
		{
			id: "CO-171"
			rule: "Rows not draggable leave button clicks intact even if the press wiggles"
			steps: $"($TODO)click:@textbox:New todo;paste:Buy milk;drag:680,146>683,147;idle;expect:checkbox \"Buy milk\""
		}
		{
			id: "CO-172"
			rule: "A reorderable list also accepts other dropped values (files, other lists)"
			app: "co-171"
			steps: "idle;drag:@button:Chip>@group:Tasks;idle;expect:text \"Tasks: added Chip\";expect:group \"Chip\""
		}
		{
			id: "CO-173"
			rule: "A reorderable grid reorders in 2D: the drop lands on the nearest item in the flow"
			app: "reorder"
			steps: "idle;drag:@group:A>@group:H;idle;expect:text \"Grid: moved 0 to;expect-order:@group:G|@group:A"
		}
		{
			id: "CO-174"
			rule: "Rows animate into place on reorder (about 200 ms); rows that do not change stay still"
			clock: "real"
			app: "reorder"
			steps: "idle;press:@group:Write the release notes;move:@group:Update the screenshots;wait:50;expect-moving:@group:Fix the flaky test;expect-still:@group:Tag v0.4;release;idle;expect-still:@group:Fix the flaky test;expect-still:@group:Tag v0.4"
		}
		{
			id: "CO-175"
			rule: "Dragging an item to another list transfers it, and the target accepts only its own types"
			app: "co-171"
			steps: "idle;drag:@group:Beta>@group:Done;idle;expect:text \"Done: got Beta\";expect-not:group \"Beta\";drag:@button:Chip>@group:Done;idle;expect-not:text \"Chip\""
		}
		{
			id: "CO-176"
			rule: "Dragging a file from another app onto a list highlights the list or row as the drop target"
			manual: "Drag a file from Finder over a list in the drag app and check the list or row gets a drop highlight; move off and it clears."
		}
		{
			id: "CO-177"
			rule: "Disabled drop targets show no indicator and reject drops"
			app: "co-171"
			steps: "idle;drag:@group:Beta>@group:Locked;idle;expect-not:text \"Locked: dropped\";expect:group \"Beta\""
		}
		{
			id: "CO-178"
			rule: "Drag begin and end are announced to screen readers; keyboard drag is provided"
			manual: "Turn on VoiceOver, start a drag from a list row and drop it. Check that the start and end are spoken. Then check that Alt+Up and Alt+Down move the focused row."
		}
		{
			id: "CO-179"
			rule: "Alt+Up/Down moves the focused row one place and keeps focus on it"
			steps: $"($TODO)a11y:focus|@checkbox:Build the core;key:alt+up;idle;expect-order:@checkbox:Build the core|@checkbox:Write the spec;expect:checkbox \"Build the core\" focused"
		}
		{
			id: "CO-180"
			rule: "Keyboard move at the first or last row does nothing, with no wrap"
			steps: $"($TODO)a11y:focus|@checkbox:Build the core;key:alt+up;idle;expect-order:@checkbox:Build the core|@checkbox:Write the spec;a11y:focus|@checkbox:Build the core;key:alt+up;idle;expect-order:@checkbox:Build the core|@checkbox:Write the spec;a11y:focus|@checkbox:Ship it;key:alt+down;idle;expect-order:@checkbox:Test with VoiceOver|@checkbox:Ship it"
		}
		{
			id: "CO-181"
			rule: "Keyboard move of several selected rows keeps their order and moves non-contiguous groups together"
			manual: "In the Todo page select three rows, two of them with a gap between them, then press Alt+Up. Check the selected rows keep their order and move as one group past the unselected row above."
		}
		{
			id: "CO-182"
			rule: "Keyboard reorder scrolls the moved row into view and animates it"
			app: "co-171"
			steps: $"idle;a11y:focus|@checkbox:Row 30;(alt_up 29);idle;expect-visible:@checkbox:Row 30"
		}
		{
			id: "CO-183"
			app: "co-171-outline"
			rule: "In a tree, Option+Left/Right indents and outdents the row and keeps its selection"
			needs: "dui has no tree widget"
			steps: "idle;click:@treeitem:Notes;key:alt+right;idle;expect-attr:@treeitem:Notes|aria-level=2;expect-state:@treeitem:Notes|selected"
		}
		{
			id: "CO-184"
			app: "co-171-table"
			rule: "Click on a sortable header sorts ascending; a second click reverses"
			needs: "dui has no table widget"
			steps: "idle;click:@columnheader:Name;expect-attr:@columnheader:Name|aria-sort=ascending;click:@columnheader:Name;expect-attr:@columnheader:Name|aria-sort=descending"
		}
		{
			id: "CO-185"
			app: "co-171-table"
			rule: "Sorting is exposed as aria-sort on the header; only one column has it"
			needs: "dui has no table widget"
			steps: "idle;click:@columnheader:Name;expect-attr:@columnheader:Name|aria-sort=ascending;expect-attr:@columnheader:Size|aria-sort=none"
		}
		{
			id: "CO-186"
			app: "co-171-table"
			rule: "Cmd+click (Ctrl on win/linux) adds a secondary sort; again reverses it, a third removes it; a plain click returns to one column"
			needs: "dui has no table widget"
			steps: "idle;click:@columnheader:Name;hold:mod;click:@columnheader:Size;hold:;expect-attr:@columnheader:Size|aria-sort=ascending;hold:mod;click:@columnheader:Size;hold:;expect-attr:@columnheader:Size|aria-sort=descending;hold:mod;click:@columnheader:Size;hold:;expect-attr:@columnheader:Size|aria-sort=none;click:@columnheader:Size;expect-attr:@columnheader:Name|aria-sort=none"
		}
		{
			id: "CO-187"
			app: "co-171-table"
			rule: "Headers with several sort columns show their sort priority number"
			needs: "dui has no table widget"
			steps: "idle;click:@columnheader:Name;hold:mod;click:@columnheader:Size;hold:;expect:columnheader \"Name\" value=\"1\";expect:columnheader \"Size\" value=\"2\""
		}
		{
			id: "CO-188"
			app: "co-171-table"
			rule: "A sortable header is reached with Tab and sorted with Enter or Space; a mouse click leaves focus on the table"
			needs: "dui has no table widget"
			steps: "idle;click:@table:Files;key:tab;expect:columnheader \"Name\" focused;key:enter;expect-attr:@columnheader:Name|aria-sort=ascending;click:@columnheader:Size;expect:table \"Files\" focused"
		}
		{
			id: "CO-189"
			app: "co-171-table"
			rule: "Selection stays on the same rows after a sort, and the first selected row stays visible"
			needs: "dui has no table widget"
			steps: "idle;click:@row:Ada;click:@columnheader:Name;idle;expect-state:@row:Ada|selected;expect-visible:@row:Ada"
		}
		{
			id: "CO-190"
			app: "co-171-table"
			rule: "Selection stays after a filter if its rows still match"
			needs: "dui has no table or list filter"
			steps: "idle;click:@row:Ada;click:@textbox:Filter;type:a;idle;expect-state:@row:Ada|selected"
		}
		{
			id: "CO-191"
			app: "co-171-table"
			rule: "Scroll position stays stable when a sort reorders rows; the selected row stays in view"
			needs: "dui has no table widget"
			steps: "idle;click:@row:Ada;click:@columnheader:Name;idle;expect-visible:@row:Ada"
		}
		{
			id: "CO-192"
			app: "co-171-table"
			rule: "Dragging a column header edge resizes the column; the minimum width is enforced"
			needs: "dui has no table widget"
			steps: "idle;drag:@columnheader:Name~-2>@columnheader:Name~+80;idle;expect-size:@columnheader:Name|180,0;drag:@columnheader:Name~-2>@columnheader:Name~-400;idle;expect-size:@columnheader:Name|40,0"
		}
		{
			id: "CO-193"
			app: "co-171-table"
			rule: "Double-click on a column edge fits the column to its content"
			needs: "dui has no table widget"
			steps: "idle;dbl:@columnheader:Name~-2;idle;expect-size:@columnheader:Name|100,0"
		}
		{
			id: "CO-194"
			app: "co-171-table"
			rule: "Dragging a column header past a threshold reorders columns, even across several columns"
			needs: "dui has no table widget"
			steps: "idle;drag:@columnheader:Name>@columnheader:Size~+20;idle;expect-order:@columnheader:Size|@columnheader:Name;drag:@columnheader:Size>@columnheader:Pinned~+20;idle;expect-order:@columnheader:Pinned|@columnheader:Size"
		}
		{
			id: "CO-195"
			app: "co-171-table"
			rule: "A column resize or move reports one change per gesture on release"
			needs: "dui has no column-changed callback and no example shows a save count"
			steps: "idle;drag:@columnheader:Name~-2>@columnheader:Name~+80;idle;expect:text \"Layout saves: 1\""
		}
		{
			id: "CO-196"
			app: "co-171-table"
			rule: "Fixed columns cannot be moved or resized; pinned columns stay in place while others scroll"
			needs: "dui has no table widget"
			steps: "idle;drag:@columnheader:Fixed>@columnheader:Name;idle;expect-order:@columnheader:Fixed|@columnheader:Name;wheel:@table:Files|-300;idle;expect-visible:@columnheader:Fixed"
		}
		{
			id: "CO-197"
			rule: "Pinned cells are opaque so scrolled cells do not show through"
			manual: "Scroll a table with a translucent row selection colour and a pinned column. Check that scrolled cells do not show through the pinned cells."
		}
		{
			id: "CO-198"
			app: "co-171-table"
			rule: "The header stays pinned at the top while rows scroll and scrolls sideways with the columns"
			needs: "dui has no table widget"
			steps: "idle;wheel:@table:Files|-400;idle;expect-visible:@columnheader:Name"
		}
		{
			id: "CO-199"
			app: "co-171-table"
			rule: "Right-click on the header opens the header menu for the clicked column"
			needs: "dui has no table widget"
			steps: "idle;rclick:@columnheader:Size;idle;expect:menu \"Size\""
		}
		{
			id: "CO-200"
			app: "co-171-table"
			rule: "Row selection: click anywhere on the row selects it; cell content is not selected separately"
			needs: "dui has no table widget"
			steps: "idle;click:@text:Ada;expect-state:@row:Ada|selected;expect-sel:@text:Ada|none"
		}
		{
			id: "CO-201"
			app: "co-171-grid"
			rule: "Grid cell selection: arrows move the cell cursor; Home/End go to the row ends; Ctrl+Home goes to the grid's first cell"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:B2;key:right;expect:gridcell \"C2\" focused;key:down;expect:gridcell \"C3\" focused;key:home;expect:gridcell \"A3\" focused;key:ctrl+home;expect:gridcell \"A1\" focused"
		}
		{
			id: "CO-202"
			app: "co-171-grid"
			rule: "Grid Page Up/Down moves the cell cursor by a page in the same column"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;key:pagedown;expect:gridcell \"A21\" focused"
		}
		{
			id: "CO-203"
			app: "co-171-grid"
			rule: "Grid Left at the first cell and Right at the last cell do nothing"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;key:left;expect:gridcell \"A1\" focused;click:@gridcell:C3;key:right;expect:gridcell \"C3\" focused"
		}
		{
			id: "CO-204"
			app: "co-171-grid"
			rule: "Grid Tab moves out of the grid (one tab stop), not through cells"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;key:tab;expect-not:gridcell \"B1\" focused;expect:button \"After grid\" focused"
		}
		{
			id: "CO-205"
			app: "co-171-grid"
			rule: "Spreadsheet style: Shift+click and Shift+arrow extend a block; Cmd+A selects all cells"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;sclick:@gridcell:B2;expect-state:@gridcell:B2|selected;key:mod+a;expect-state:@gridcell:C3|selected"
		}
		{
			id: "CO-206"
			app: "co-171-grid"
			rule: "In cell-selection mode Left/Right leave a single cell and keep the block's column"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:B2;sclick:@gridcell:C3;key:left;idle;expect-state:@gridcell:B2|selected;expect-not-state:@gridcell:C3|selected"
		}
		{
			id: "CO-207"
			app: "co-171-grid"
			rule: "Clicking a row header selects the row; the corner header selects all and does not sort"
			needs: "dui has no grid widget"
			steps: "idle;click:@rowheader:2;expect-state:@rowheader:2|selected;click:@corner:Select all;expect-state:@gridcell:C3|selected;expect-attr:@columnheader:Name|aria-sort=none"
		}
		{
			id: "CO-208"
			app: "co-171-grid"
			rule: "A whole selected row shows its row header as selected; a partial block does not"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A2;sclick:@gridcell:B3;expect-not-state:@rowheader:2|selected;click:@rowheader:4;expect-state:@rowheader:4|selected"
		}
		{
			id: "CO-209"
			app: "co-171-sheet"
			rule: "Dragging over cells past the right edge scrolls sideways and keeps extending the block"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;drag:@gridcell:A1>@gridcell:A1~+300;idle;expect-visible:@columnheader:Col 9"
		}
		{
			id: "CO-210"
			app: "co-171-grid"
			rule: "Right-click outside the block selects only that cell; inside the block keeps the block"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;sclick:@gridcell:B2;rclick:@gridcell:B2;expect-state:@gridcell:A1|selected;expect-state:@gridcell:B2|selected;rclick:@gridcell:C3;expect-state:@gridcell:C3|selected;expect-not-state:@gridcell:A1|selected"
		}
		{
			id: "CO-211"
			app: "co-171-rtl"
			rule: "RTL tables: Left/Right swap and pinned columns go to the right"
			steps: "idle;rtl:on;idle;expect-pos:@columnheader:Pinned|@columnheader:Name|right;expect-pos:@gridcell:A1|@gridcell:B1|right;click:@gridcell:B1;key:right;expect:gridcell \"A1\" focused;key:left;expect:gridcell \"B1\" focused;key:left;expect:gridcell \"C1\" focused"
		}
		{
			id: "CO-212"
			app: "co-171-grid"
			rule: "Treegrid: Right expands a row when the cursor is on its first cell; otherwise Right moves between cells"
			needs: "dui has no treegrid widget"
			steps: "idle;click:@gridcell:Parent;key:right;expect-state:@row:Parent|expanded;key:right;expect:gridcell \"Parent 2\" focused"
		}
		{
			id: "CO-213"
			app: "co-171-grid"
			rule: "Selected cells expose a selected state to assistive tech"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;sclick:@gridcell:B2;expect-state:@gridcell:A1|selected;expect-state:@gridcell:B2|selected"
		}
		{
			id: "CO-214"
			app: "co-171-sheet"
			rule: "Virtual columns build only the visible columns plus the focused one, and keep the focused column built"
			needs: "dui has no grid widget"
			steps: "idle;expect-not:columnheader \"Col 30\";click:@gridcell:A1;key:end;idle;expect:columnheader \"Col 40\""
		}
		{
			id: "CO-215"
			app: "co-171-sheet"
			rule: "Rows and columns expose their index to assistive tech even when virtualized"
			needs: "dui has no grid widget"
			steps: "idle;click:@gridcell:A1;key:ctrl+end;idle;expect-attr:@row:Row 50|aria-rowindex=51;expect-attr:@columnheader:Col 40|aria-colindex=41"
		}
		{
			id: "CO-216"
			rule: "Striped rows alternate, and the selection colour paints over the stripes"
			manual: "Open a table with striped rows, select a row and check that the selection colour replaces the stripe colour on that row."
		}
		{
			id: "CO-217"
			app: "co-171-grid"
			rule: "Editable cell: F2 starts the edit; Enter commits and moves down; Escape cancels; Tab commits and moves right"
			steps: "idle;click:@gridcell:A1;key:f2;paste:Zed;key:enter;idle;expect:gridcell \"A2\" focused;expect:text \"Item 1Zed\";click:@gridcell:A2;key:f2;paste:Nope;key:esc;idle;expect-not:text \"Nope\";click:@gridcell:B2;key:f2;paste:Tab;key:tab;idle;expect:gridcell \"C2\" focused"
		}
		{
			id: "CO-218"
			app: "co-171-table"
			rule: "The header's context-menu hit area and tooltip do not intercept resize drags"
			needs: "dui has no table widget"
			steps: "idle;drag:@columnheader:Name~-2>@columnheader:Name~+60;idle;expect-size:@columnheader:Name|150,0"
		}
		{
			id: "CO-219"
			rule: "The focused row stays built and keeps focus when scrolled out of view, and is released once focus leaves"
			app: "co-171-list"
			steps: "idle;click:@option:Row 001;wheel:@listbox:Long|-3000;idle;expect:option \"Row 001\" focused;key:tab;idle;expect-not:option \"Row 001\""
		}
		{
			id: "CO-220"
			rule: "Selection is kept by item key, not by index, when rows are inserted"
			app: "co-171-list"
			steps: "idle;click:@option:K3;click:@button:Insert top;idle;expect-state:@option:K3|selected"
		}
		{
			id: "CO-221"
			rule: "Rows inserted above the cursor row move the cursor with the item, and the viewport stays on the same item"
			app: "co-171-list"
			steps: "idle;click:@option:K3;key:=;idle;expect-state:@option:K3|selected"
		}
		{
			id: "CO-222"
			rule: "A selected item that disappears leaves no selection, not a neighbour"
			app: "co-171-list"
			steps: "idle;click:@option:K3;click:@button:Remove selected;idle;expect-not-state:@option:K4|selected"
		}
		{
			id: "CO-223"
			rule: "The app selecting a different item at the same index is not treated as rows moving"
			app: "co-171-list"
			steps: "idle;click:@button:Insert top;click:@button:Pick third;idle;expect-state:@option:K2|selected;expect-not-state:@option:K3|selected"
		}
		{
			id: "CO-224"
			rule: "Without keys, selection stays at its index across rebuilds"
			app: "co-171-list"
			steps: "idle;click:@option:P2;click:@button:Insert top;idle;expect-state:@option:P1|selected"
		}
		{
			id: "CO-225"
			rule: "The cursor row of a list follows its item as rows come above it"
			app: "co-171-list"
			steps: "idle;a11y:focus|@option:K2;key:=;idle;expect:option \"K2\" focused"
		}
		{
			id: "CO-226"
			rule: "Keys scroll the target row into view; End reveals the last row of a long list"
			app: "co-171-list"
			steps: "idle;click:@option:Row 001;key:end;idle;expect-view:@option:Row 500|visible"
		}
		{
			id: "CO-227"
			rule: "Tab into a list reveals the row that takes the focus"
			app: "co-171-list"
			steps: "idle;click:@option:Row 001;key:end;wheel:@listbox:Long|3000;idle;click:@button:Before;key:tab;idle;expect-view:@option:Row 500|visible"
		}
		{
			id: "CO-228"
			rule: "The scrollbar thumb drag tracks the pointer even when estimated row heights change"
			manual: "Drag the scrollbar thumb of the Long list slowly while the rows are measured. Check the thumb stays under the pointer and the list does not jump."
		}
		{
			id: "CO-229"
			rule: "Wheel scroll is pixel-smooth and scrolling back returns to the same place"
			app: "co-171-list"
			steps: "idle;wheel:@listbox:Long|-120;wheel:@listbox:Long|120;idle;expect-view:@option:Row 001|visible"
		}
		{
			id: "CO-230"
			rule: "Lists with a million rows scroll at frame rate and keep memory proportional to visible rows"
			manual: "Make a list of a million rows, scroll it with the wheel and a scrollbar drag, and watch the frame rate and memory in Activity Monitor."
		}
		{
			id: "CO-231"
			rule: "Scroll position persists across resizes and rebuilds, but a new list state starts at the top"
			app: "co-171-list"
			steps: "idle;wheel:@listbox:Long|-1500;size:800x700;idle;expect-view:@option:Row 001|hidden;click:@button:Reset;idle;expect-view:@option:Row 001|visible"
		}
		{
			id: "CO-232"
			rule: "A follow-end list sticks to the bottom as rows arrive"
			app: "co-171-list"
			steps: "idle;wheel:@scrollarea:Chat|-3000;click:@button:Send;idle;expect-visible:@text:Message 41"
		}
		{
			id: "CO-233"
			rule: "The near-end callback fires once when scrolling nears the end, and again after loading more"
			needs: "dui has no near-end callback for scroll"
			app: "co-171-list"
			steps: "idle;wheel:@listbox:Long|-20000;idle;expect:text \"Near end: 1\""
		}
		{
			id: "CO-234"
			rule: "Sticky section headers pin at the top while their rows scroll under"
			app: "co-171-list"
			steps: "idle;wheel:@listbox:Long|-600;idle;expect-view:@text:Section 1|visible"
		}
		{
			id: "CO-235"
			rule: "The list reports itself as a listbox with its row count and each row's position"
			app: "co-171-list"
			steps: "idle;expect:listbox \"Long\";expect-set:@option:Row 002|2/500"
		}
		{
			id: "CO-236"
			rule: "Selection is exposed as aria-selected; a multi-select container has aria-multiselectable"
			app: "co-171-list"
			steps: "idle;click:@option:Cherry;expect-state:@option:Cherry|selected;hold:mod;click:@option:Elder;hold:;expect-attr:@listbox:Fruits|aria-multiselectable=true"
		}
		{
			id: "CO-237"
			rule: "List state survives moving to another window, but two lists sharing one state in one window is an error"
			manual: "Tear a tab with a list out into a second window and check the scroll position and selection survive. Then check that two lists sharing one state in one window report an error."
		}
		{
			id: "CO-238"
			rule: "Rows that overflow horizontally make the list scroll sideways"
			app: "co-171-list"
			steps: "idle;hwheel:@listbox:Wide|300;idle;expect-visible:@option:Wide option 1 with a label much longer than the list is wide"
		}
		{
			id: "CO-239"
			rule: "An empty list shows its empty-state message, takes focus without error, and arrow keys do nothing"
			app: "co-171-list"
			steps: "idle;a11y:focus|@listbox:Empty;key:down;idle;expect:listbox \"Empty\" focused;expect:text \"No items\""
		}
		{
			id: "CO-240"
			rule: "An empty collection is keyboard reachable only if it has actions; otherwise Tab skips it"
			manual: "Put an empty list between two buttons in the list app and press Tab from the first button. Check Tab skips the empty list, and check that an empty list with an action button stays reachable."
		}
		{
			id: "CO-241"
			rule: "Disabled rows are skipped by arrow keys, cannot be selected by click, and show a dimmed style"
			app: "co-171-list"
			steps: "idle;click:@option:Banana;expect-not-state:@option:Banana|selected;expect-state:@option:Banana|disabled;click:@option:Apple;key:down;expect-state:@option:Cherry|selected"
		}
		{
			id: "CO-242"
			rule: "Disabled rows still count in position and set size, and are exposed as disabled"
			app: "co-171-list"
			steps: "idle;expect-set:@option:Cherry|3/5;expect-state:@option:Banana|disabled"
		}
		{
			id: "CO-243"
			rule: "Shift+click range across a disabled row skips it but selects the others"
			app: "co-171-list"
			needs: "the Fruits list is single-select; no range selection"
			steps: "idle;click:@option:Apple;sclick:@option:Elder;expect-state:@option:Cherry|selected;expect-state:@option:Elder|selected;expect-not-state:@option:Banana|selected"
		}
		{
			id: "CO-244"
			rule: "Cmd+A skips disabled rows"
			app: "co-171-list"
			needs: "the Fruits list is single-select; no select-all"
			steps: "idle;click:@option:Apple;key:mod+a;expect-state:@option:Cherry|selected;expect-not-state:@option:Banana|selected"
		}
		{
			id: "CO-245"
			rule: "A disabled row cannot be dragged or dropped on unless the app allows it"
			manual: "In the drag app, try to drag a row over a disabled row and check the drop is refused and no indicator shows. Then check the app can allow the drag."
		}
		{
			id: "CO-246"
			rule: "Hover, press and focus state survive a list rebuild when the keys stay the same"
			app: "co-171-list"
			steps: "idle;click:@option:K2;size:880x780;idle;expect:option \"K2\" focused"
		}
		{
			id: "CO-247"
			rule: "After a new list state is made, right-click, drag-select and assistive actions still work"
			app: "co-171-list"
			steps: "idle;a11y:press|@button:Reset;idle;click:@option:Row 003;expect-state:@option:Row 003|selected"
		}
		{
			id: "CO-248"
			rule: "A programmatic selection scrolls into view only when asked, never while the user is scrolling"
			manual: "Scroll the Long list away from the selected row, then wheel it slowly. Check it does not jump back. Then press the app's Reveal button and check it scrolls to the selection."
		}
		{
			id: "CO-249"
			rule: "Lists inside transformed or scaled containers hit-test rows as drawn"
			manual: "Find a list inside a scaled or rotated container and click each visible row. Check the row under the pointer is the one that gets selected."
		}
		{
			id: "CO-250"
			rule: "Window deactivation keeps the selection but shows it in the inactive colour; returning restores it"
			manual: "Select a row, switch to another app, and check the selection turns the inactive colour. Switch back and check it returns to the active colour."
		}
		{
			id: "CO-251"
			rule: "Selection mode none: clicks do not select but still report a row click"
			app: "co-171-list"
			needs: "dui listboxes have no selection mode none"
			steps: "idle;click:@option:Open;expect:text \"Clicked: Open\";expect-not-state:@option:Open|selected"
		}
		{
			id: "CO-252"
			rule: "A plain click replaces the selection; a checkbox column toggles without modifier keys"
			app: "co-171-list"
			steps: "idle;click:@option:Cherry;click:@option:Elder;expect-not-state:@option:Cherry|selected;expect-state:@option:Elder|selected"
		}
		{
			id: "CO-253"
			app: "co-171-table"
			rule: "The select-all checkbox in a table header shows checked, unchecked and mixed states"
			needs: "dui has no table widget"
			steps: "idle;click:@row:Ada;expect-state:@checkbox:Select all|mixed;click:@checkbox:Select all;expect-state:@checkbox:Select all|checked"
		}
		{
			id: "CO-254"
			rule: "Enter on a row with a default action while rows are multi-selected opens all of them"
			manual: "Select three files in a Finder-style list, press Enter, and check that all three open."
		}
		{
			id: "CO-255"
			rule: "Selection changes are announced to screen readers (e.g. 3 of 20 selected)"
			manual: "Turn on VoiceOver, select three rows out of twenty in the list and check it says 3 of 20 selected."
		}
	]
}
