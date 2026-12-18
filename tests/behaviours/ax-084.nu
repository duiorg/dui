# AX-084..AX-166: group roles, collections, text field accessibility, actions, focus and live regions.

const FORMS = 'idle;click:@option:Forms;idle;'
const TODO = 'idle;click:@option:Todo;idle;'
const OVERLAYS = 'idle;click:@option:Overlays;idle;'
const LISTS = 'idle;click:@option:Lists;idle;'
const DOC = 'idle;click:@option:Document;idle;'

export def items [] {
	let family = (char -u 1F468) + (char -u 200D) + (char -u 1F469) + (char -u 200D) + (char -u 1F467)
	let typed = 1..40
		| each {|n| $"type:line ($n);key:enter" }
		| str join ";"

	[
		{
			id: "AX-084"
			rule: "Radio groups and toolbars use group roles with a name so members are read with the group name"
			app: "ax-084"
			steps: 'idle;expect:radiogroup "Plan";expect:radio "Pro";expect:toolbar "Formatting";expect:button "Bold"'
		}
		{
			id: "AX-085"
			rule: "Separators are exposed as separators, not as empty groups or unnamed elements"
			steps: 'idle;click:@option:Text;idle;expect:separator'
		}
		{
			id: "AX-086"
			rule: "Articles (feed posts, comments) are exposed with a name and can be stepped through"
			steps: ($DOC + 'expect:article "Article"')
			needs: "dui has no article role; the Document page's Article is a plain labelled group"
		}
		{
			id: "AX-087"
			rule: "Deletion and insertion content is exposed as such (diff lines, struck prices)"
			steps: 'idle;click:@option:Text;idle;expect:deletion;expect:insertion'
		}
		{
			id: "AX-088"
			rule: "A paragraph of styled runs is one static text node, so VoiceOver reads a sentence"
			steps: ($DOC + 'expect:text "Rich text with mixed styles stays selectable too."')
		}
		{
			id: "AX-089"
			rule: "Lists expose role list with the item count even when only part of the list is built"
			app: "ax-084-list"
			steps: 'idle;expect:listbox "Items";expect-attr:@listbox:Items|Count=500'
		}
		{
			id: "AX-090"
			rule: "Each list item exposes position in set and set size"
			app: "ax-084-list"
			steps: 'idle;expect-attr:@option:Item 3|PosInSet=3;expect-attr:@option:Item 3|SetSize=500'
		}
		{
			id: "AX-091"
			rule: "Position in set is 1-based"
			app: "ax-084-list"
			steps: 'idle;expect-attr:@option:Item 1|PosInSet=1'
		}
		{
			id: "AX-092"
			rule: "Tree items expose level (1-based), expanded state and position in set among siblings"
			steps: ($LISTS + 'expect:tree "Files";expect-attr:@treeitem:src|Level=1;expect-attr:@treeitem:src|PosInSet=1;expect-attr:@treeitem:src|Expanded=false')
			needs: "dui has no tree or treeitem role"
		}
		{
			id: "AX-093"
			rule: "Tree items with children are expandable even while collapsed; leaves are not"
			steps: ($LISTS + 'expect-attr:@treeitem:src|Expandable=true;expect-attr:@treeitem:main.odin|Expandable=false')
			needs: "dui has no tree or treeitem role"
		}
		{
			id: "AX-094"
			only: "mac"
			rule: "Tables expose row and column count including header rows; cells expose 1-based indices"
			steps: ($LISTS + 'expect:table "Users";expect-ax-attr:@table:Users|AXRowCount=4;expect-ax-attr:@table:Users|AXColumnCount=3;expect-attr:@cell:Ada|RowIndex=2')
			needs: "dui has no table or cell role"
		}
		{
			id: "AX-095"
			rule: "Cells spanning rows or columns expose row-span and col-span; the next cell after a spanning one is in the following column"
			steps: ($LISTS + 'expect-attr:@cell:Notes|RowSpan=2;expect-attr:@cell:Notes|ColumnIndex=2;expect-attr:@cell:Total|ColumnIndex=3')
			needs: "dui has no table or cell role"
		}
		{
			id: "AX-096"
			rule: "Column and row headers use the header role and are associated with their cells"
			steps: ($LISTS + 'expect:columnheader "Name";expect:rowheader "Ada";expect-attr:@cell:Ada|ColumnHeader=Name')
			needs: "dui has no table, grid or header roles"
		}
		{
			id: "AX-097"
			rule: "In a grid, rows contain cells directly, with no unroled wrapper between them"
			steps: ($LISTS + 'expect-attr:@cell:Ada|Parent=row')
			needs: "dui has no grid, row or cell roles"
		}
		{
			id: "AX-098"
			rule: "Cells in a focusable grid are focusable and move with the arrow keys"
			steps: ($LISTS + 'expect:grid "Users";a11y:focus|@cell:Ada;expect:cell "Ada" focused;key:right;expect:cell "Grace" focused')
			needs: "dui has no grid or cell roles"
		}
		{
			id: "AX-099"
			rule: "A table without headers, or a header without a name, is flagged"
			steps: ($LISTS + 'expect-attr-cmp:@table:Plain|Flags~no-headers;expect-attr-cmp:@table:Named|Flags!~no-headers')
			needs: "dui has no table role; Flags is a proposed audit attribute"
		}
		{
			id: "AX-100"
			rule: "A tree grid exposes level, expanded state and row and column indices"
			steps: ($LISTS + 'expect:treegrid "Files";expect-attr:@row:src|Level=1;expect-attr:@row:src|Expanded=true;expect-attr:@row:src|RowIndex=1')
			needs: "dui has no tree grid role"
		}
		{
			id: "AX-101"
			rule: "Tab lists expose the tab count and the selected tab; tab panels expose their name"
			steps: ($LISTS + 'expect:tablist "Settings";expect-attr:@tablist:Settings|Count=4;expect:tab "Account" selected;expect:tabpanel "Account"')
		}
		{
			id: "AX-102"
			rule: "Scroll areas expose their position so VoiceOver can report a percentage"
			steps: 'idle;click:@option:Layout;idle;expect:scrollarea "Log";expect-attr:@scrollarea:Log|Value=0;wheel:@scrollarea:Log|-300;wait:100;expect-attr-cmp:@scrollarea:Log|Value>0'
		}
		{
			id: "AX-103"
			rule: "Split views expose a splitter with value and orientation; increment moves it"
			steps: 'idle;click:@option:Layout;idle;expect:separator "Resize sidebar";expect-attr:@separator:Resize sidebar|Orientation=vertical;a11y:inc|@separator:Resize sidebar;expect-attr-cmp:@separator:Resize sidebar|Value>0'
			needs: "dui has no split view"
		}
		{
			id: "AX-104"
			rule: "A text field exposes its value, selected range and insertion point"
			steps: ($FORMS + 'click:@textbox:Name;paste:Ada;expect:textbox "Name" value="Ada" focused;expect-sel:@textbox:Name|3,3')
		}
		{
			id: "AX-105"
			only: "mac"
			rule: "Selection offsets are UTF-16 units and convert for emoji and combining characters"
			steps: ($FORMS + 'click:@textbox:Name;paste:a😀é;expect-ax-attr:@textbox:Name|AXSelectedTextRange=4,0;key:left;expect-ax-attr:@textbox:Name|AXSelectedTextRange=3,0;key:left;expect-ax-attr:@textbox:Name|AXSelectedTextRange=1,0')
		}
		{
			id: "AX-106"
			only: "mac"
			rule: "Range for line, line for index and string for range work, including a trailing empty line after a final line feed"
			steps: ($FORMS + 'click:@textarea:Bio;type:line one;key:enter;type:line two;key:enter;expect-attr-cmp:@textarea:Bio|LineForIndex(18)=2;expect-attr-cmp:@textarea:Bio|RangeForLine(2)=18,0;expect-attr-cmp:@textarea:Bio|RangeForLine(1)=9,9;expect-attr-cmp:@textarea:Bio|StringForRange(0,8)=line one')
		}
		{
			id: "AX-107"
			only: "mac"
			rule: "Bounds for a range cover all its lines, wrapped lines included"
			steps: ($FORMS + 'click:@textarea:Bio;type:line one;key:enter;type:line two;key:enter;expect-attr-cmp:@textarea:Bio|BoundsForRange(0,18).h>30;expect-attr-cmp:@textarea:Bio|BoundsForRange(0,8).h>0')
		}
		{
			id: "AX-108"
			only: "mac"
			rule: "Bounds for a collapsed range are the caret rectangle, not the field rectangle"
			steps: ($FORMS + 'click:@textbox:Name;paste:abc;expect-attr-cmp:@textbox:Name|BoundsForRange(3,0).w<3;expect-attr-cmp:@textbox:Name|BoundsForRange(3,0).h>0')
		}
		{
			id: "AX-109"
			only: "mac"
			rule: "Range bounds fall back to the field bounds where the field gives no line boxes, never zero"
			steps: ($FORMS + 'click:@textarea:Bio;' + $typed + ';expect-attr-cmp:@textarea:Bio|BoundsForRange(0,4).h>0;expect-attr-cmp:@textarea:Bio|BoundsForRange(0,4).w>0')
		}
		{
			id: "AX-110"
			rule: "Collapsed regions (folded code, unchanged-lines separator) map every contained line to one box"
			steps: ($DOC + 'wheel:@scrollarea:Content|-5000;idle;expect:button "Show 40 unchanged lines" collapsed')
		}
		{
			id: "AX-111"
			only: "mac"
			rule: "Composed character and word ranges follow Unicode segmentation, so a ZWJ emoji is one unit"
			steps: ($FORMS + 'click:@textbox:Name;paste:a' + $family + 'b;expect-attr-cmp:@textbox:Name|ComposedRange(1)=1,8;expect-attr-cmp:@textbox:Name|ComposedRange(0)=0,1')
		}
		{
			id: "AX-112"
			only: "mac"
			rule: "Caret moves post selection-changed with change type and granularity"
			steps: ($FORMS + 'ax-watch:AXSelectedTextChanged;at:on;click:@textbox:Name;paste:abc;expect-ax-count:AXSelectedTextChanged|*;key:left;expect-ax-count:AXSelectedTextChanged/move/character|1')
		}
		{
			id: "AX-113"
			only: "mac"
			rule: "Shift-extended selection posts extend; collapsing to a caret posts move; a click posts discontiguous with unknown granularity"
			steps: ($FORMS + 'ax-watch:AXSelectedTextChanged;at:on;click:@textbox:Name;paste:abc;expect-ax-count:AXSelectedTextChanged|*;key:shift+left;expect-ax-count:AXSelectedTextChanged/extend|1;key:right;expect-ax-count:AXSelectedTextChanged/move|1;click:@textbox:Name;expect-ax-count:AXSelectedTextChanged/discontiguous/unknown|1')
		}
		{
			id: "AX-114"
			only: "mac"
			rule: "Home and End post line-boundary moves; Cmd-Up and Cmd-Down post document-boundary moves"
			steps: ($FORMS + 'ax-watch:AXSelectedTextChanged;at:on;click:@textbox:Name;paste:abc;expect-ax-count:AXSelectedTextChanged|*;key:top;expect-ax-count:AXSelectedTextChanged/move/document|1;key:end;expect-ax-count:AXSelectedTextChanged/move/line|1')
		}
		{
			id: "AX-115"
			rule: "Rich text exposes attributed runs (weight, size, colour and so on)"
			steps: ($DOC + 'expect-attr-cmp:@text:Rich text with|Runs=3;expect-attr-cmp:@text:Rich text with|Run(1).weight=bold;expect-attr-cmp:@text:Rich text with|Run(0).weight=regular')
		}
		{
			id: "AX-116"
			rule: "Plain text fields expose no runs"
			steps: ($FORMS + 'click:@textbox:Name;expect-attr:@textbox:Name|Runs=0')
		}
		{
			id: "AX-117"
			rule: "AT can set the selection and the toolkit moves its real selection, focusing the field"
			steps: ($FORMS + 'click:@textbox:Name;paste:hello;click:@textbox:Email;a11y:select|@textbox:Name|1,3;expect:textbox "Name" value="hello" focused;expect-sel:@textbox:Name|1,3')
		}
		{
			id: "AX-118"
			rule: "AT insertion replaces the selection as typing does, and undo treats it as one edit"
			steps: ($FORMS + 'click:@textbox:Name;paste:hello;a11y:select|@textbox:Name|1,3;a11y:insert|@textbox:Name|X;expect:textbox "Name" value="hXlo";key:mod+z;expect:textbox "Name" value="hello"')
		}
		{
			id: "AX-119"
			rule: "AT set-value replaces the whole value, moves the caret to the end and focuses; refused when read-only"
			steps: ($FORMS + 'a11y:set|@textbox:Name|hello world;expect:textbox "Name" value="hello world" focused;expect-sel:@textbox:Name|11,11;click:@option:Buttons;idle;a11y:set|@progressbar:Progress|5;expect-not:progressbar "Progress" value="5"')
		}
		{
			id: "AX-120"
			rule: "A custom text input client can expose and accept AT edits through the same interface"
			steps: ($FORMS + 'expect:custom text input "Canvas notes";a11y:set|@custom text input:Canvas notes|hi;expect:custom text input "Canvas notes" value="hi"')
			needs: "dui has no custom text input client in the gallery, and no public API in the test app to build one"
		}
		{
			id: "AX-121"
			only: "mac"
			rule: "During IME composition the marked text is exposed and preedit is not announced as typed"
			steps: ($FORMS + 'ax-watch:AXValueChanged;at:on;click:@textbox:Name;expect-ax-count:AXValueChanged|*;compose:にほ;expect-attr:@textbox:Name|MarkedRange=0,2;expect-ax-count:AXValueChanged|0;paste:日本;expect:textbox "Name" value="日本"')
		}
		{
			id: "AX-122"
			only: "mac"
			rule: "Typing in a secure field announces nothing readable"
			steps: ($FORMS + 'ax-watch:AXValueChanged;at:on;click:@password:Password;expect-ax-count:AXValueChanged|*;type:hunter2;expect-ax-count:AXValueChanged|0;expect-not:value="hunter2"')
		}
		{
			id: "AX-123"
			only: "mac"
			rule: "Character count and visible character range are exposed for text areas"
			steps: ($FORMS + 'click:@textarea:Bio;type:line one;expect-ax-attr:@textarea:Bio|AXNumberOfCharacters=8;expect-ax-attr:@textarea:Bio|AXVisibleCharacterRange=0,8')
		}
		{
			id: "AX-125"
			rule: "Press clicks the element as the pointer would, and focuses it only if it is focusable"
			app: "buttons"
			steps: 'idle;a11y:press|@button:Italic;expect:Bold true, italic true;expect-not:button "Italic" focused'
		}
		{
			id: "AX-126"
			rule: "Focus action moves keyboard focus to the element"
			steps: ($FORMS + 'a11y:focus|@textbox:Email;expect:textbox "Email" focused;expect-not:textbox "Name" focused')
		}
		{
			id: "AX-127"
			only: "mac"
			rule: "Increment and decrement are offered on sliders and move one step"
			steps: ($FORMS + 'a11y:inc|@slider:Volume;expect:slider "Volume" value="41";a11y:dec|@slider:Volume;a11y:dec|@slider:Volume;expect:slider "Volume" value="39";expect-attr-cmp:@button:Submit|Actions!~Increment')
		}
		{
			id: "AX-128"
			only: "mac"
			rule: "Set-value is offered on text fields and sliders, never on buttons"
			steps: ($FORMS + 'expect-attr-cmp:@textbox:Name|Actions~SetValue;expect-attr-cmp:@slider:Volume|Actions~SetValue;expect-attr-cmp:@button:Submit|Actions!~SetValue')
		}
		{
			id: "AX-129"
			rule: "Scroll into view scrolls every ancestor scroll area to reveal the node"
			steps: 'idle;click:@option:Layout;idle;a11y:scroll|@scrollarea:Log;idle;expect-hidden:@text:Log line 19: something happened;a11y:scroll|@text:Log line 19: something happened;idle;expect-visible:@text:Log line 19: something happened'
		}
		{
			id: "AX-130"
			only: "mac"
			rule: "Expand and collapse are offered on disclosure triggers and act on them"
			steps: 'idle;click:@option:Motion;idle;expect-attr-cmp:@button:Disclosure|Actions~Expand;a11y:expand|@button:Disclosure;expect:button "Disclosure" expanded;a11y:collapse|@button:Disclosure;expect:button "Disclosure" collapsed'
		}
		{
			id: "AX-131"
			only: "mac"
			rule: "Show-menu opens a popup button's menu"
			steps: 'idle;click:@option:Menus;idle;expect-attr-cmp:@button:Actions|Actions~ShowMenu;a11y:menu|@button:Actions;expect:menuitem "Profile"'
		}
		{
			id: "AX-132"
			rule: "Context menu is reachable via show-menu on any element that has one"
			steps: 'idle;click:@option:Menus;idle;a11y:menu|@group:Right click area;expect:menuitem "Reload"'
		}
		{
			id: "AX-133"
			rule: "Cancel dismisses a dialog and confirm accepts it"
			steps: ($OVERLAYS + 'click:@Edit profile;idle;a11y:cancel|@dialog:Edit profile;expect-not:dialog "Edit profile";click:@Delete account;idle;a11y:confirm|@dialog:Are you absolutely sure?;expect:Account deleted')
		}
		{
			id: "AX-134"
			only: "mac"
			rule: "Actions are listed per node accurately: no phantom press on a text node"
			steps: 'idle;click:@option:Buttons;idle;expect-attr-cmp:@button:Primary|Actions~Press;expect-attr-cmp:@text:Clicked 0 times|Actions!~Press'
		}
		{
			id: "AX-135"
			rule: "An action against a node AT cannot see is refused"
			steps: ($OVERLAYS + 'click:@Edit profile;idle;a11y:press|@button:Delete account;expect-not:dialog "Are you absolutely sure?"')
		}
		{
			id: "AX-136"
			only: "mac"
			rule: "Custom named actions are exposed on rows and run the same code as the visible control"
			steps: ($TODO + 'expect-attr-cmp:@group:Write the spec|Actions~Remove;a11y:custom|@group:Write the spec|Remove;expect-not:group "Write the spec"')
		}
		{
			id: "AX-137"
			rule: "Hover-only controls stay in the tree and can be pressed without hovering"
			steps: ($TODO + 'expect:button "Remove Write the spec";a11y:press|@button:Remove Write the spec;idle;expect-not:checkbox "Write the spec"')
		}
		{
			id: "AX-138"
			rule: "AT focus cannot reach inert subtrees under a modal"
			steps: ($OVERLAYS + 'click:@Edit profile;idle;a11y:focus|@button:Open popover;expect-not:button "Open popover" focused')
		}
		{
			id: "AX-139"
			only: "mac"
			rule: "Drag and drop has an AT alternative: move up and move down actions"
			steps: ($TODO + 'expect-attr-cmp:@group:Build the core|Actions~Move up;expect-attr-cmp:@group:Build the core|Actions~Move down;a11y:custom|@group:Build the core|Move up')
		}
		{
			id: "AX-140"
			rule: "AT focus equals keyboard focus and changes in the same frame"
			steps: ($FORMS + 'click:@textbox:Name;expect:textbox "Name" focused;key:tab;expect:textbox "Email" focused;expect-not:textbox "Name" focused')
		}
		{
			id: "AX-141"
			only: "mac"
			rule: "A focus change posts the focus notification exactly once"
			steps: ($FORMS + 'ax-watch:AXFocusedUIElementChanged;at:on;click:@textbox:Name;expect-ax-count:AXFocusedUIElementChanged|*;key:tab;idle;expect-ax-count:AXFocusedUIElementChanged|1')
		}
		{
			id: "AX-142"
			only: "mac"
			rule: "When the window regains focus, AT focus is the element that had keyboard focus and a window-focus notification is posted"
			steps: ($FORMS + 'ax-watch:AXFocusedWindowChanged;at:on;click:@textbox:Name;expect-ax-count:AXFocusedUIElementChanged|*;window:blur;window:focus;idle;expect-ax-count:AXFocusedWindowChanged|1;expect:textbox "Name" focused')
		}
		{
			id: "AX-143"
			rule: "A modal moves focus into it, and on close returns focus to the invoking control"
			steps: ($OVERLAYS + 'click:@Edit profile;idle;expect:dialog "Edit profile" modal;expect:textbox "Name" focused;key:esc;idle;expect:button "Edit profile" focused')
		}
		{
			id: "AX-144"
			rule: "Removing the focused element moves focus to a live node, never a dead one"
			steps: ($TODO + 'a11y:focus|@button:Remove Write the spec;a11y:press|@button:Remove Write the spec;idle;expect-not:group "Write the spec";expect:focused')
		}
		{
			id: "AX-145"
			only: "mac"
			rule: "Programmatic focus changes are reflected in AT focus and announced"
			steps: ($OVERLAYS + 'ax-watch:AXFocusedUIElementChanged;at:on;expect-ax-count:AXFocusedUIElementChanged|*;click:@Edit profile;idle;expect-ax-count:AXFocusedUIElementChanged/Name|1;expect:textbox "Name" focused')
		}
		{
			id: "AX-146"
			rule: "Focus in a list that scrolls the focused row out of view stays on that logical item"
			steps: ($LISTS + 'click:@option:Banana;wheel:@listbox:Fruits|-600;wait:100;expect:option "Banana" focused selected')
		}
		{
			id: "AX-147"
			only: "mac"
			rule: "A list that selects on focus gives AT focus to the selected row; arrows are read as they move the selection"
			steps: ($LISTS + 'ax-watch:AXFocusedUIElementChanged;at:on;click:@option:Banana;idle;expect-ax-count:AXFocusedUIElementChanged|*;key:down;expect:option "Blueberry" focused selected;expect-ax-count:AXFocusedUIElementChanged/Blueberry|1')
		}
		{
			id: "AX-148"
			rule: "AT focus on an offscreen node carries the offscreen flag"
			steps: ($DOC + 'expect-attr:@text:Note 25:|Offscreen=true')
		}
		{
			id: "AX-149"
			rule: "A programmatic announce is read once, politely"
			app: "a11y"
			steps: 'idle;click:@Add to cart;wait:300;expect-announced:Added Desk lamp'
		}
		{
			id: "AX-150"
			rule: "An announcement made in a frame is spoken once, not repeated while the UI keeps drawing"
			app: "a11y"
			steps: 'idle;click:@Add to cart;wait:800;expect-announced-count:Added Desk lamp|1'
		}
		{
			id: "AX-151"
			rule: "Reading the tree between frames neither swallows nor repeats a queued announcement"
			app: "a11y"
			steps: 'idle;click:@Add to cart;snapshot;idle;snapshot;expect-announced-count:Added Desk lamp|1'
		}
		{
			id: "AX-152"
			only: "mac"
			rule: "Announcements queued before AT attached are not replayed once it attaches"
			app: "a11y"
			steps: 'ax-watch:AXAnnouncementRequested;idle;click:@Add to cart;wait:300;at:on;wait:300;expect-ax-count:AXAnnouncementRequested|0'
			needs: "proposed step at:on attaches the accessibility adapter, as VoiceOver does"
		}
		{
			id: "AX-153"
			rule: "Without a screen reader, announcements are returned without describing frames"
			app: "a11y"
			steps: 'idle;expect-described:0;click:@Add to cart;wait:300;expect-announced-count:Added Desk lamp|1;expect-described:0'
		}
		{
			id: "AX-154"
			only: "mac"
			rule: "A status region reads its whole text once when it changes, and nothing when it first appears"
			app: "a11y"
			steps: 'ax-watch:AXAnnouncementRequested;idle;at:on;wait:300;expect-ax-count:AXAnnouncementRequested|0;click:@checkbox:Announce changes;click:@Add to cart;wait:300;expect-ax-count:AXAnnouncementRequested/1 item|1'
		}
		{
			id: "AX-155"
			only: "mac"
			rule: "A log region reads only newly added items, once it has been shown"
			steps: 'ax-watch:AXAnnouncementRequested;idle;click:@option:Layout;idle;at:on;expect:log "Log";expect-ax-count:AXAnnouncementRequested|0'
			needs: "dui has no log role; Layout's Log is a plain scroll area"
		}
		{
			id: "AX-156"
			only: "mac"
			rule: "Log rows are told apart by stable keys so reordering does not re-announce old rows"
			steps: 'ax-watch:AXAnnouncementRequested;idle;click:@option:Layout;idle;at:on;expect:log "Log";expect-ax-count:AXAnnouncementRequested|0;wheel:@scrollarea:Log|-300;expect-ax-count:AXAnnouncementRequested|0'
			needs: "dui has no log role and no way to add keyed log rows"
		}
		{
			id: "AX-157"
			only: "mac"
			rule: "An alert reads its text at once, interrupting, when it appears or changes, and not again if unchanged"
			steps: ($FORMS + 'at:on;expect:alert "Email is invalid";expect-attr:@alert:Email is invalid|Live=assertive')
			needs: "dui has no alert role and no validation message on the Email field"
		}
		{
			id: "AX-158"
			only: "mac"
			rule: "A timer region is not announced by itself but is readable on demand"
			steps: ($TODO + 'ax-watch:AXAnnouncementRequested;at:on;expect:timer "Focus timer";expect-ax-count:AXAnnouncementRequested|0')
		}
		{
			id: "AX-159"
			only: "mac"
			rule: "A live region nested in another live region is read as part of the outer one, not twice"
			steps: ($FORMS + 'ax-watch:AXAnnouncementRequested;at:on;a11y:press|@button:Save draft;idle;expect:status "Saving";expect:alert "Save failed";expect-ax-count:AXAnnouncementRequested/Save failed|1;expect-ax-count:AXAnnouncementRequested/Saving|0')
		}
		{
			id: "AX-160"
			only: "mac"
			rule: "A live region that appears with its content does not announce that content"
			steps: ($TODO + 'ax-watch:AXAnnouncementRequested;at:on;expect:status "3 of 4 left";expect-ax-count:AXAnnouncementRequested|0')
			needs: "dui has no status region around the counter"
		}
		{
			id: "AX-161"
			only: "mac"
			rule: "A live region keeps its identity when elements are inserted before it, so it is not re-read"
			app: "a11y"
			steps: 'ax-watch:AXAnnouncementRequested;idle;at:on;click:@checkbox:Announce changes;wait:300;expect-ax-count:AXAnnouncementRequested|0;expect:status "Your cart is empty"'
		}
		{
			id: "AX-162"
			rule: "Toasts announce their text without taking focus"
			app: "a11y"
			steps: 'idle;click:@Add to cart;wait:300;expect:status "Added Desk lamp";expect-announced:Added Desk lamp;expect:button "Add to cart" focused'
			needs: "dui has no toast role or component"
		}
		{
			id: "AX-163"
			only: "mac"
			rule: "Live-region updates are rate limited: a value that changes every frame never announces per frame"
			steps: ($FORMS + 'ax-watch:AXAnnouncementRequested;click:@option:Buttons;idle;at:on;expect:progressbar "Progress";wait:1500;expect-ax-count:AXAnnouncementRequested|0')
			needs: "dui has no progressbar role; Buttons' Progress is a readonly slider"
		}
		{
			id: "AX-164"
			only: "mac"
			rule: "A page change announces the new title while focus stays outside the changed area"
			steps: ($FORMS + 'ax-watch:AXFocusedUIElementChanged;ax-watch:AXAnnouncementRequested;at:on;expect-ax-count:AXFocusedUIElementChanged|*;key:mod+k;idle;expect-ax-count:AXAnnouncementRequested/Overlays|1;expect-ax-count:AXFocusedUIElementChanged|0')
		}
		{
			id: "AX-165"
			only: "mac"
			rule: "While a live region is busy, partial updates are not announced; the final content is announced once"
			steps: ($FORMS + 'ax-watch:AXAnnouncementRequested;at:on;expect:status "Saving";expect-attr:@status:Saving|Busy=true;expect-ax-count:AXAnnouncementRequested|0')
			needs: "dui has no status role and no busy state"
		}
		{
			id: "AX-166"
			rule: "Live region politeness is off, polite or assertive; assertive is reserved for errors"
			app: "a11y"
			steps: 'idle;expect-attr:@status:Your cart is empty|Live=polite;expect-attr-cmp:@status:Your cart is empty|Live!=assertive'
		}
	]
}
