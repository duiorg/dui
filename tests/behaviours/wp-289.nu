# WP-289..WP-381: disclosure, tooltip, toolbar, segmented, colour, date, progress, breadcrumb, splitter, panels.

export def items [] {
	[
		{
			id: "WP-289"
			rule: "Option+click on a disclosure triangle expands or collapses all its descendants"
			app: "wp-289"
			steps: 'idle;aclick:@treeitem:Sources^+8;idle;expect:treeitem "dui" expanded;expect:treeitem "libs" expanded;aclick:@treeitem:Sources^+8;idle;expect-state:@treeitem:Sources|collapsed;expect-not:treeitem "dui"'
		}
		{
			id: "WP-290"
			rule: "Collapsed disclosure content is removed from the tab order and the a11y tree"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;idle;expect:Enable experimental features;click:@button:Advanced settings;idle;expect-not:Enable experimental features;key:tab;expect-not:checkbox "Enable experimental features" focused'
		}
		{
			id: "WP-291"
			rule: "Opening and closing a panel keeps its child state: caret and text in a field"
			app: "wp-289"
			steps: 'idle;click:@button:Details;idle;click:@textbox:Notes;type:abc;key:left;expect-sel:@textbox:Notes|2,2;click:@button:Details;idle;click:@button:Details;idle;expect:textbox "Notes" value="abc";expect-sel:@textbox:Notes|2,2'
		}
		{
			id: "WP-292"
			rule: "Focus stays on the disclosure header when the panel toggles; a panel closing with focus inside moves focus to its header"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;idle;expect:button "Advanced settings" focused expanded;key:enter;idle;expect:button "Advanced settings" focused collapsed;key:enter;idle;key:tab;expect:checkbox "Enable experimental features" focused;a11y:press|@button:Advanced settings;idle;expect:button "Advanced settings" focused collapsed'
		}
		{
			id: "WP-293"
			rule: "Tooltip appears after the pointer rests about 500-1000 ms, and at once while another tooltip was shown within about 300 ms"
			steps: 'idle;click:@option:Buttons;idle;hover:@button:Add;wait:300;expect-not:tooltip "Add an item";wait:900;expect:tooltip "Add an item";hover:@button:More;wait:150;expect:tooltip "More actions"'
		}
		{
			id: "WP-294"
			rule: "Tooltip appears at once on keyboard focus, not when a mouse click focuses the element"
			steps: 'idle;click:@option:Buttons;idle;click:@button:Add;wait:100;expect-not:tooltip "Add an item";click:@button:Medium;key:tab;key:tab;wait:100;expect:tooltip "Add an item"'
		}
		{
			id: "WP-295"
			rule: "Escape dismisses the tooltip without moving focus"
			steps: 'idle;click:@option:Buttons;idle;click:@button:Medium;key:tab;key:tab;wait:100;expect:tooltip "Add an item";key:esc;wait:100;expect-not:tooltip "Add an item";expect:button "Add" focused'
		}
		{
			id: "WP-296"
			rule: "A press or click on the element hides its tooltip, and it stays hidden until the pointer leaves and re-enters"
			steps: 'idle;click:@option:Buttons;idle;hover:@button:Add;wait:900;expect:tooltip "Add an item";click:@button:Add;wait:100;expect-not:tooltip "Add an item";wait:900;expect-not:tooltip "Add an item";move:20,20;wait:100;hover:@button:Add;wait:900;expect:tooltip "Add an item"'
		}
		{
			id: "WP-297"
			rule: "Tooltip is hoverable: moving the pointer onto it keeps it visible"
			steps: 'idle;click:@option:Buttons;idle;hover:@button:Add;wait:900;expect:tooltip "Add an item";hover:@tooltip:Add an item;wait:900;expect:tooltip "Add an item"'
		}
		{
			id: "WP-298"
			rule: "Tooltip stays while the pointer rests on the element, and hides shortly after the pointer leaves"
			steps: 'idle;click:@option:Buttons;idle;hover:@button:Add;wait:900;expect:tooltip "Add an item";wait:2000;expect:tooltip "Add an item";move:20,20;wait:1000;expect-not:tooltip "Add an item"'
		}
		{
			id: "WP-299"
			rule: "Tooltip is placed above and centred, flips below when there is no room above, and is clamped inside the window"
			app: "wp-289"
			steps: 'hover:@button:Middle;wait:900;expect-pos:@tooltip:Centre tip|@button:Middle|above;hover:@button:Top;wait:900;expect-below:@tooltip:Top tooltip|@button:Top;hover:@button:Edge;wait:900;expect-pos:@tooltip:Edge tooltip|window|inside'
		}
		{
			id: "WP-300"
			rule: "The tooltip never covers the element it describes or the pointer"
			app: "wp-289"
			steps: 'hover:@button:Middle;wait:900;expect-pos:@tooltip:Centre tip|@button:Middle|apart;hover:@button:Top;wait:900;expect-pos:@tooltip:Top tooltip|@button:Top|apart'
		}
		{
			id: "WP-301"
			rule: "Disabled elements show no tooltip"
			app: "wp-289"
			manual: "Conflicts with FO-201 (disabled controls still show tooltips), which is what macOS does with help tags, so dui shows them. Hover Locked in tests/behaviours/apps/wp-289 and decide the policy."
		}
		{
			id: "WP-302"
			rule: "Tooltip hides when a menu opens from its element, and when the content scrolls"
			app: "wp-289"
			steps: 'hover:@button:Actions;wait:900;expect:tooltip "Actions tip";click:@button:Actions;wait:100;expect:menuitem "Copy";expect-not:tooltip "Actions tip";key:esc;idle;hover:@button:Scroll tip;wait:900;expect:tooltip "Scroll tip";wheel:@button:Scroll tip|-200;wait:100;expect-not:tooltip "Scroll tip"'
		}
		{
			id: "WP-303"
			rule: "Menu item tooltips show for the keyboard-highlighted item and for the hovered item"
			app: "wp-289"
			steps: 'click:@button:Actions;wait:100;key:down;wait:900;expect:tooltip "Copy the selection";key:down;wait:900;expect:tooltip "Paste the clipboard";expect-not:tooltip "Copy the selection";hover:@menuitem:Copy;wait:900;expect:tooltip "Copy the selection"'
		}
		{
			id: "WP-304"
			rule: "The innermost element with a tooltip wins when tooltips are nested"
			app: "wp-289"
			steps: 'hover:@button:Inner;wait:900;expect:tooltip "Inner tip";expect-not:tooltip "Outer tip"'
		}
		{
			id: "WP-305"
			rule: "Tooltip does not take the wheel: a scroll over the tooltip reaches the content beneath"
			app: "wp-289"
			steps: 'hover:@button:Scroll tip;wait:900;expect:tooltip "Scroll tip";wheel:@tooltip:Scroll tip|-400;wait:200;expect-not:text "Line 1"'
		}
		{
			id: "WP-306"
			rule: "Tooltip has role tooltip, is linked to its element with aria-describedby, and holds only text"
			needs: "the a11y dump has no aria-describedby"
			steps: 'idle;click:@option:Buttons;idle;hover:@button:Add;wait:900;expect:tooltip "Add an item";expect-not:tooltip "Add an item" focused'
		}
		{
			id: "WP-307"
			rule: "Tooltip hides on touch and pen input, or shows only after a long press"
			manual: "On a touch screen or with a pen, tap a button that has a tooltip. The tooltip must not stay up after the tap; a long press may show it."
		}
		{
			id: "WP-308"
			rule: "The tooltip shows the keyboard shortcut for the action where there is one"
			manual: "Hover Bold in a toolbar or any action with a shortcut. The tooltip reads the shortcut, for example Bold (Cmd+B)."
		}
		{
			id: "WP-309"
			rule: "A toolbar is one Tab stop: Left/Right move between its controls, Home/End go to the first and last, and Tab leaves it"
			needs: "no toolbar widget; fixture: toolbar Formatting on the Text page with Bold, Italic, Strike (disabled), Underline, a separator, Link and textbox Size, plus vertical toolbar Tools with Pen and Eraser"
			steps: 'idle;click:@option:Text;idle;expect:toolbar "Formatting";a11y:focus|@button:Bold;expect:button "Bold" focused;key:right;expect:button "Italic" focused;key:end;expect:button "Link" focused;key:home;expect:button "Bold" focused;key:tab;expect-not:button "Bold" focused;expect-not:button "Italic" focused'
		}
		{
			id: "WP-310"
			rule: "Tab back into a toolbar focuses the control that last had focus"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@button:Italic;key:tab;expect-not:button "Italic" focused;key:shift+tab;expect:button "Italic" focused'
		}
		{
			id: "WP-311"
			rule: "Arrows wrap at the ends of a toolbar, and do so the same way at both ends"
			needs: "no toolbar widget; fixture as in WP-309; takes wrapping as the policy"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@button:Bold;key:left;expect:button "Link" focused;key:right;expect:button "Bold" focused'
		}
		{
			id: "WP-312"
			rule: "In a vertical toolbar, Up/Down move between controls and Left/Right do not"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@button:Pen;key:down;expect:button "Eraser" focused;key:right;expect:button "Eraser" focused;key:up;expect:button "Pen" focused'
		}
		{
			id: "WP-313"
			rule: "A text field in a toolbar keeps Left/Right for its caret, and Tab is the way out"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@textbox:Size;key:left;expect:textbox "Size" focused;key:right;expect:textbox "Size" focused;key:tab;expect-not:textbox "Size" focused'
		}
		{
			id: "WP-314"
			rule: "Items that do not fit collapse into a » overflow menu in order, with their state kept"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;click:@button:Bold;size:340x600;wait:300;expect-not:button "Bold";click:@button:»;expect:menuitem "Bold" checked;expect:menuitem "Italic"'
		}
		{
			id: "WP-315"
			rule: "A disabled toolbar button is skipped by arrow keys"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@button:Italic;key:right;expect:button "Underline" focused;expect-not:button "Strike" focused'
		}
		{
			id: "WP-316"
			rule: "macOS toolbar: right-click offers Customize Toolbar and Icon and Text options; Cmd+drag reorders items"
			manual: "On macOS, right-click the window toolbar: the menu offers Customize Toolbar and the Icon and Text options. Cmd+drag an item to reorder it."
		}
		{
			id: "WP-317"
			rule: "Separators in a toolbar are not focusable"
			needs: "no toolbar widget; fixture as in WP-309"
			steps: 'idle;click:@option:Text;idle;a11y:focus|@button:Underline;key:right;expect:button "Link" focused'
		}
		{
			id: "WP-318"
			rule: "Clicking a segment selects it and deselects the previous one"
			needs: "no segmented control; fixture on the Forms page: radio group View (Day, Week, Month), Chart (Line, Bar disabled, Pie), Range (Day, Week, Quarterly review), checkboxes Photos and Videos in group Filters"
			steps: 'idle;click:@option:Forms;idle;click:@radio:Week;expect-state:@radio:Week|checked;expect-not-state:@radio:Day|checked;click:@radio:Month;expect-state:@radio:Month|checked;expect-not-state:@radio:Week|checked'
		}
		{
			id: "WP-319"
			rule: "Arrows move between segments and choose them; Home and End go to the first and last; the control is one Tab stop"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;click:@radio:Day;key:right;expect:radio "Week" focused checked;key:end;expect:radio "Month" focused checked;key:home;expect:radio "Day" focused checked;key:tab;expect-not:radio "Day" focused'
		}
		{
			id: "WP-320"
			rule: "Disabled segments are skipped by arrows and cannot be clicked"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;click:@radio:Line;key:right;expect:radio "Pie" focused checked;click:@radio:Bar;expect-not:radio "Bar" checked'
		}
		{
			id: "WP-321"
			rule: "Dragging across segments and releasing selects the segment under the pointer"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;drag:@radio:Day>@radio:Month;expect:radio "Month" checked;expect-not:radio "Day" checked'
		}
		{
			id: "WP-322"
			rule: "In multi-select mode each segment toggles on its own with a click or Space"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;click:@checkbox:Photos;expect-state:@checkbox:Photos|checked;click:@checkbox:Videos;expect-state:@checkbox:Videos|checked;expect-state:@checkbox:Photos|checked;key:space;expect-not-state:@checkbox:Videos|checked;expect-state:@checkbox:Photos|checked'
		}
		{
			id: "WP-323"
			rule: "With equal width, all segments are the same width and a long label shows its full text in a tooltip"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;expect-pos:@radio:Day|@radio:Quarterly review|same-width;hover:@radio:Quarterly review;wait:900;expect:tooltip "Quarterly review"'
		}
		{
			id: "WP-324"
			rule: "The selected segment is exposed as checked (radio-like) or selected (tab-like)"
			needs: "no segmented control; fixture as in WP-318"
			steps: 'idle;click:@option:Forms;idle;click:@radio:Week;expect-state:@radio:Week|checked;expect-not-state:@radio:Day|checked'
		}
		{
			id: "WP-325"
			rule: "A segmented control in an inactive window draws its selected segment grey"
			manual: "Select a segment in a segmented control, then click another app so this window is inactive. The selected segment turns grey, not the accent colour."
		}
		{
			id: "WP-326"
			rule: "Clicking a colour well opens its colour panel; Space or Enter on the focused well opens it too"
			needs: "no colour well in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;expect:popover "Accent color";key:esc;wait:100;expect-not:popover "Accent color";key:space;wait:100;expect:popover "Accent color"'
		}
		{
			id: "WP-327"
			rule: "The colour area moves 1% with arrows, 10% with Shift+arrows, and Page Up/Down and Home/End set the second channel"
			needs: "no colour area in dui; the well starts at #3366FF"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;click:@slider:Saturation;key:home;expect:slider "Saturation" value="0%";key:right;expect:slider "Saturation" value="1%";key:shift+right;expect:slider "Saturation" value="11%";key:pagedown;expect:slider "Brightness" value="90%";key:end;expect:slider "Brightness" value="100%";key:home;expect:slider "Brightness" value="0%"'
		}
		{
			id: "WP-328"
			rule: "Hue and alpha sliders take the normal slider keys and show the value in a tooltip"
			needs: "no colour sliders in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;click:@slider:Alpha;key:end;expect:slider "Alpha" value="100%";key:left;key:left;expect:slider "Alpha" value="98%";expect:tooltip "98%";click:@slider:Hue;key:home;expect:slider "Hue" value="0°"'
		}
		{
			id: "WP-329"
			rule: "A drag in the saturation and brightness area tracks past the edges and clamps to them"
			needs: "no colour area in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;drag:@slider:Saturation>1,1;expect:slider "Saturation" value="0%";expect:slider "Brightness" value="100%"'
		}
		{
			id: "WP-330"
			rule: "The hex field accepts #RGB, #RRGGBB and #RRGGBBAA, with or without #; it commits on Enter or blur, and an invalid value reverts"
			needs: "no colour field in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;click:@textbox:Hex;key:mod+a;paste:#001100;key:enter;expect:textbox "Hex" value="#001100";key:mod+a;paste:123;key:enter;expect:textbox "Hex" value="#112233";key:mod+a;paste:#12345678;key:enter;expect:textbox "Hex" value="#12345678";key:mod+a;paste:#445566;key:tab;expect:textbox "Hex" value="#445566";click:@textbox:Hex;key:mod+a;paste:zz;key:enter;expect:textbox "Hex" value="#445566"'
		}
		{
			id: "WP-331"
			rule: "The eyedropper samples any screen pixel, and Escape cancels it without a change"
			manual: "Click a colour well and choose the eyedropper. Hover over pixels in another window: the colour follows. Press Escape: the well keeps its colour."
		}
		{
			id: "WP-332"
			rule: "Colour changes show live during a drag and commit once on release or Close"
			needs: "no colour area in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;drag:@slider:Saturation>1,1;click:@button:Close;wait:100;expect-not:button "Accent color" value="#3366FF"'
		}
		{
			id: "WP-333"
			rule: "Dragging a colour onto a well sets it, and dragging from a well offers a colour"
			manual: "Drag a colour swatch from another app onto a colour well: the well takes the colour. Drag from the well to Finder or another app: a colour is offered."
		}
		{
			id: "WP-334"
			rule: "A swatch list is a listbox: arrows move, Space or Enter selects, and the selected swatch is marked"
			needs: "no colour swatch list in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Accent color;wait:100;click:@option:Red;key:right;expect:option "Orange" focused;key:space;expect:option "Orange" focused selected'
		}
		{
			id: "WP-335"
			rule: "The colour value is announced by name or channel values"
			needs: "no colour well in dui"
			steps: 'idle;click:@option:Forms;idle;expect:button "Accent color" value="#3366FF"'
		}
		{
			id: "WP-336"
			rule: "Calendar arrows move by day and week; Home and End go to the start and end of the week; PageUp and PageDown move by month, Shift by year"
			needs: "no date picker in dui; the picker opens on Wed 18 March 2026"
			steps: 'idle;click:@option:Forms;idle;click:@button:Pick a date;wait:100;expect:gridcell "18" focused;key:right;expect:gridcell "19" focused;key:down;expect:gridcell "26" focused;key:up;expect:gridcell "19" focused;key:home;expect:gridcell "15" focused;key:end;expect:gridcell "21" focused;key:pagedown;expect:grid "April 2026";key:shift+pagedown;expect:grid "April 2027"'
		}
		{
			id: "WP-337"
			rule: "Enter or Space picks the focused day; Escape closes the picker without a change and focus returns to the trigger"
			needs: "no date picker in dui"
			steps: 'display:full-keyboard-access=on;idle;click:@option:Forms;idle;click:@button:Pick a date;wait:100;key:right;key:enter;wait:100;expect-not:dialog "Choose a date";click:@button:Pick a date;wait:100;expect-state:@gridcell:19|selected;key:right;key:esc;wait:100;expect-not:dialog "Choose a date";expect:button "Pick a date" focused;click:@button:Pick a date;wait:100;expect-state:@gridcell:19|selected'
		}
		{
			id: "WP-338"
			rule: "Disabled dates cannot be selected, by pointer or keyboard"
			needs: "no date picker in dui; 20 March 2026 is disabled"
			steps: 'idle;click:@option:Forms;idle;click:@button:Pick a date;wait:100;expect:gridcell "20" disabled;click:@gridcell:20;wait:100;expect:dialog "Choose a date";key:right;key:right;key:enter;wait:100;expect-not:gridcell "20" selected'
		}
		{
			id: "WP-339"
			rule: "Month navigation buttons repeat while held, and a Today shortcut exists"
			manual: "Open a date picker and press and hold the next-month button: months keep advancing. Press Today: the picker jumps to the current month and day."
		}
		{
			id: "WP-340"
			rule: "Each date segment takes focus: Left/Right move between them, Up/Down change the value with wrap, and a complete digit entry advances"
			needs: "no date field in dui"
			steps: 'idle;click:@option:Forms;idle;locale:en-GB;click:@spinbutton:Day;key:right;expect-state:@spinbutton:Month|focused;key:left;expect-state:@spinbutton:Day|focused;key:up;expect:spinbutton "Day" value="19";key:down;key:down;expect:spinbutton "Day" value="17";type:5;expect-state:@spinbutton:Month|focused'
		}
		{
			id: "WP-341"
			rule: "Backspace clears the focused segment; an invalid day in a month clamps to the last valid day"
			needs: "no date field in dui"
			steps: 'idle;click:@option:Forms;idle;click:@spinbutton:Day;key:backspace;expect-attr:@spinbutton:Day|value=;expect:spinbutton "Day" focused;click:@spinbutton:Month;type:2;click:@spinbutton:Day;type:31;expect:spinbutton "Day" value="28"'
		}
		{
			id: "WP-342"
			rule: "Range selection: the first click sets the start, the second the end, and Escape cancels a pending start"
			needs: "no range calendar in dui"
			steps: 'idle;click:@option:Forms;idle;click:@button:Pick a range;wait:100;click:@gridcell:10;click:@gridcell:14;expect:gridcell "12" selected;click:@gridcell:20;key:esc;expect-not:gridcell "20" selected;expect:gridcell "12" selected'
		}
		{
			id: "WP-343"
			rule: "The week starts on the locale's first day, and the header and Home/End follow it"
			needs: "no date picker in dui; a locale step"
			steps: 'idle;click:@option:Forms;idle;locale:de-DE;click:@button:Pick a date;wait:100;expect:columnheader "Mo";key:home;expect:gridcell "16" focused;key:end;expect:gridcell "22" focused'
		}
		{
			id: "WP-344"
			rule: "Tabbing out of a date field after a partial entry commits a valid value or flags it invalid"
			manual: "Click the Day segment of a date field, type 3 and press Tab. The field either commits a valid day or shows invalid. It must not stay half-entered."
		}
		{
			id: "WP-345"
			rule: "A progress bar is not focusable and does nothing on click"
			steps: 'idle;click:@option:Buttons;idle;click:@Progress;wait:100;expect-not:"Progress" focused'
		}
		{
			id: "WP-346"
			rule: "Determinate progress exposes min, max and value; indeterminate progress has no value"
			needs: "dui exposes progress as slider, not progressbar; no indeterminate progress on the Buttons page"
			steps: 'idle;click:@option:Buttons;idle;expect:progressbar "Progress";expect-num:@progressbar:Progress|0,1,0;expect-num:@progressbar:Loading|*,*,none'
		}
		{
			id: "WP-347"
			rule: "Indeterminate progress animates only while visible and is static with Reduce Motion"
			manual: "Turn on Reduce Motion in System Settings, Accessibility, Display. An indeterminate progress bar shows a static look. Hide the window: it stops animating."
		}
		{
			id: "WP-348"
			rule: "Progress value changes are announced at most every few seconds, not every percent"
			manual: "Turn on VoiceOver and change a progress value quickly. It announces at most every few seconds, not on every percent."
		}
		{
			id: "WP-349"
			rule: "A meter has role meter with its min, max and value"
			needs: "no meter widget; a meter Disk usage at 72 of 0-100 on the Buttons page; low, high and optimum are not in the a11y dump"
			steps: 'idle;click:@option:Buttons;idle;expect:meter "Disk usage";expect-num:@meter:Disk usage|0,100,72'
		}
		{
			id: "WP-350"
			rule: "Progress in an inactive window keeps its colour on macOS and disables only when truly disabled"
			manual: "Make the window inactive while a progress bar is visible. On macOS the bar keeps its colour. It greys only when the control is disabled."
		}
		{
			id: "WP-351"
			rule: "Each ancestor in a breadcrumb is a link; Tab moves through the links and Enter activates one"
			needs: "no breadcrumb widget in dui"
			steps: 'idle;click:@option:Layout;idle;expect:navigation "Breadcrumb";expect:link "Home";expect:link "Projects";a11y:focus|@link:Home;key:tab;expect:link "Projects" focused;key:enter;idle;expect:heading "Projects"'
		}
		{
			id: "WP-352"
			rule: "The current page is not a link and has aria-current=page"
			needs: "no breadcrumb widget in dui; the a11y dump has no aria-current"
			steps: 'idle;click:@option:Layout;idle;expect:navigation "Breadcrumb";expect:text "Settings" current;expect-not:link "Settings"'
		}
		{
			id: "WP-353"
			rule: "Breadcrumb separators are hidden from the accessibility tree and are not hit targets"
			needs: "no breadcrumb widget in dui"
			steps: 'idle;click:@option:Layout;idle;expect:navigation "Breadcrumb";expect-attr:@navigation:Breadcrumb|count=3;expect-not:text "/"'
		}
		{
			id: "WP-354"
			rule: "An overflowing trail collapses its middle items into a menu, keeps the first and last, and Escape closes the menu"
			needs: "no breadcrumb widget in dui"
			steps: 'idle;click:@option:Layout;idle;expect:navigation "Breadcrumb";size:320x600;wait:300;expect:link "Home";expect:text "Settings";expect-not:link "Projects";click:@button:Show hidden levels;wait:100;expect:menuitem "Projects";key:esc;wait:100;expect-not:menuitem "Projects"'
		}
		{
			id: "WP-355"
			rule: "The breadcrumb is a navigation landmark labelled Breadcrumb"
			needs: "no breadcrumb widget in dui"
			steps: 'idle;click:@option:Layout;idle;expect:navigation "Breadcrumb"'
		}
		{
			id: "WP-356"
			rule: "The divider is focusable with role separator and exposes its value, min and max"
			needs: "no split view; fixture on the Layout page: divider Resize sidebar (200 px, min 120, max 400) between pane Sidebar and the content, divider Resize inspector for a right pane, divider Resize percent at 30%"
			steps: 'idle;click:@option:Layout;idle;key:tab;expect:separator "Resize sidebar" focused;expect-num:@separator:Resize sidebar|120,400,200'
		}
		{
			id: "WP-357"
			rule: "Arrows move the divider by a step, and Shift moves it further"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;a11y:focus|@separator:Resize sidebar;expect-num:@separator:Resize sidebar|120,400,200;key:right;expect-num:@separator:Resize sidebar|120,400,201..230;key:shift+right;expect-num:@separator:Resize sidebar|120,400,>240'
		}
		{
			id: "WP-358"
			rule: "Enter collapses the primary pane and restores its size; Home and End move the divider to min and max"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;a11y:focus|@separator:Resize sidebar;key:home;expect-num:@separator:Resize sidebar|120,400,120;key:end;expect-num:@separator:Resize sidebar|120,400,400;key:enter;idle;expect-hidden:@group:Sidebar;key:enter;idle;expect-num:@separator:Resize sidebar|120,400,400'
		}
		{
			id: "WP-359"
			rule: "Double-clicking the divider resets it to the default size"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;a11y:focus|@separator:Resize sidebar;key:end;expect-num:@separator:Resize sidebar|120,400,400;dbl:@separator:Resize sidebar;idle;expect-num:@separator:Resize sidebar|120,400,200'
		}
		{
			id: "WP-360"
			rule: "The resize cursor shows over the divider and during a drag, even when the pointer leaves the divider"
			manual: "Hover the divider between two panes: the pointer becomes a resize arrow. Start a drag and move well away from the divider: the arrow stays."
		}
		{
			id: "WP-361"
			rule: "The divider grab area is wider than its 1 px line and reaches into both panes"
			manual: "Zoom in on a divider. The line is 1 px, but pressing 3 to 5 px to either side of it still grabs it."
		}
		{
			id: "WP-362"
			rule: "Dragging beyond a min or max clamps the divider there"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;drag:@separator:Resize sidebar>1000,300;idle;expect-num:@separator:Resize sidebar|120,400,400;drag:@separator:Resize inspector>1000,300;idle;expect-num:@separator:Resize inspector|120,400,120'
		}
		{
			id: "WP-363"
			rule: "Dragging far past the minimum of a collapsible pane collapses it, and dragging back re-expands it"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;drag:@separator:Resize sidebar>20,300;idle;expect-hidden:@group:Sidebar;drag:@separator:Resize sidebar>300,300;idle;expect-visible:@group:Sidebar'
		}
		{
			id: "WP-364"
			rule: "Resizing the window keeps a fixed-size pane at its size and gives the extra space to the flexible one"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;size:800x600;wait:200;expect-num:@separator:Resize sidebar|120,400,200;size:500x600;wait:200;expect-num:@separator:Resize sidebar|120,400,200'
		}
		{
			id: "WP-365"
			rule: "A percentage-based divider stays at its percentage after the window resizes, and a pixel-based one stays in pixels"
			needs: "no split view in dui; a percent split on the Layout page"
			steps: 'idle;click:@option:Layout;idle;expect-num:@separator:Resize percent|0,100,30;size:1000x600;wait:200;expect-num:@separator:Resize percent|0,100,30'
		}
		{
			id: "WP-366"
			rule: "The divider position persists across launches and is clamped when the window is smaller"
			manual: "Move a divider, quit and relaunch: it stays where it was. Shrink the window before relaunching: the divider is clamped so both panes fit."
		}
		{
			id: "WP-367"
			rule: "Cmd+/ toggles sidebar collapse, and showing it again restores the previous width"
			needs: "no collapsible sidebar in dui"
			steps: 'idle;click:@option:Layout;idle;expect-visible:@group:Sidebar;key:mod+/;wait:500;expect-hidden:@group:Sidebar;key:mod+/;wait:500;expect-visible:@group:Sidebar;expect-num:@separator:Resize sidebar|120,400,200'
		}
		{
			id: "WP-368"
			rule: "Escape during a drag restores the size from before the drag"
			needs: "no split view in dui; a dragesc step"
			steps: 'idle;click:@option:Layout;idle;dragesc:@separator:Resize sidebar>400,300;idle;expect-num:@separator:Resize sidebar|120,400,200'
		}
		{
			id: "WP-369"
			rule: "During a drag, text under the pointer is not selected"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;drag:@separator:Resize sidebar>700,84;expect-sel:@text:Flex rows and columns|none'
		}
		{
			id: "WP-370"
			rule: "When the two panes' minimum sizes do not fit the window, they degrade without overlapping"
			needs: "no split view; fixture as in WP-356"
			steps: 'idle;click:@option:Layout;idle;size:300x500;wait:200;expect-pos:@group:Sidebar|@scrollarea:Editor|apart'
		}
		{
			id: "WP-371"
			rule: "For a secondary pane, the divider value is the pane size, and arrows and drag move it in the right direction"
			needs: "no split view in dui; a secondary pane divider named Resize inspector"
			steps: 'idle;click:@option:Layout;idle;a11y:focus|@separator:Resize inspector;expect-num:@separator:Resize inspector|120,400,200;key:left;expect-num:@separator:Resize inspector|120,400,>200;key:right;key:right;expect-num:@separator:Resize inspector|120,400,<200'
		}
		{
			id: "WP-372"
			rule: "A floating panel can be dragged by its title bar, and the title bar stays on screen"
			needs: "no floating panel in dui"
			steps: 'idle;click:@option:Layout;idle;expect:dialog "Inspector";drag:@heading:Inspector>5000,5000;idle;expect-visible:@heading:Inspector;drag:@heading:Inspector>-5000,-5000;idle;expect-visible:@heading:Inspector'
		}
		{
			id: "WP-373"
			rule: "Resizing a panel from any edge or corner shows the matching cursor and respects min and max size"
			manual: "Drag each edge and corner of a floating panel. The pointer shows the matching resize cursor. Drag past the minimum and maximum: the panel stops at them."
		}
		{
			id: "WP-374"
			rule: "Clicking a non-activating panel raises it without taking key focus"
			manual: "Open a non-activating panel over the main window and type in the main window. Click the panel: it rises above other panels, and the main window keeps keyboard focus."
		}
		{
			id: "WP-375"
			rule: "Escape closes a transient panel or popover, and focus returns to what opened it"
			steps: 'display:full-keyboard-access=on;idle;click:@option:Overlays;idle;click:@button:Open popover;wait:100;expect:popover "Dimensions";key:esc;wait:100;expect-not:popover "Dimensions";expect:button "Open popover" focused'
		}
		{
			id: "WP-376"
			rule: "A popover closes on an outside click"
			steps: 'idle;click:@option:Overlays;idle;click:@button:Open popover;wait:100;expect:popover "Dimensions";click:600,700;wait:100;expect-not:popover "Dimensions"'
		}
		{
			id: "WP-377"
			rule: "A popover follows its anchor when the content scrolls and repositions when it would leave the window"
			steps: 'idle;click:@option:Overlays;idle;click:@button:Open popover;wait:100;wheel:@scrollarea:Content|-120;wait:200;expect-pos:@popover:Dimensions|@button:Open popover|near;size:380x520;wait:300;expect-pos:@popover:Dimensions|window|inside'
		}
		{
			id: "WP-378"
			rule: "Double-clicking the panel title bar collapses it or zooms it, per the user's preference"
			manual: "Double-click the title bar of a panel. It collapses to the title bar or zooms, as set in System Settings."
		}
		{
			id: "WP-379"
			rule: "Close, minimise and zoom buttons show their glyphs when the group is hovered and dim when the window is inactive"
			manual: "Hover the close, minimise and zoom buttons of a panel: the glyphs appear. Make the window inactive: the buttons dim."
		}
		{
			id: "WP-380"
			rule: "A title-bar drag keeps going when the pointer moves fast over other windows or web views"
			manual: "Drag a panel by its title bar quickly across another window or a web view, then back. The panel keeps following the pointer and drops on release."
		}
		{
			id: "WP-381"
			rule: "A panel remembers its position and size across launches, and comes back on a visible screen when its monitor is gone"
			manual: "Move and resize a panel, quit and relaunch: it returns to the same place and size. Unplug the monitor it was on, then relaunch: it appears on a visible screen."
		}
	]
}
