# AX-167..AX-247: node IDs, hidden content, shortcuts, platform APIs, widget roles, automated tree checks.

const PAGES = ["Buttons" "Forms" "Overlays" "Menus" "Lists" "Text" "Layout" "Todo" "Motion" "Document" "Images" "Icons"]

# Visits every gallery page and runs one check on each.
def each_page [check: string]: nothing -> string {
	$PAGES
		| each {|page| $"click:@option:($page);idle;($check)" }
		| str join ";"
}

export def items [] {
	[
		{
			id: "AX-167"
			rule: "Node IDs are stable across frames for the same logical element; two frames of identical UI produce an identical tree"
			steps: 'idle;click:@option:Forms;idle;tree-mark:forms;expect-tree:forms;expect-tree:forms'
		}
		{
			id: "AX-168"
			rule: "Node IDs are unique within a frame, on every gallery page"
			steps: (each_page 'expect-ax:unique-ids')
		}
		{
			id: "AX-169"
			rule: "Repeated elements built in a loop by a helper fn get IDs from their item identity, and all IDs are distinct"
			app: "ax-167"
			steps: 'idle;expect-ax:unique-ids;expect:checkbox "Row 1";expect:checkbox "Row 4"'
		}
		{
			id: "AX-170"
			rule: "Keyed list items keep their ID when reordered; reorder does not read as remove plus add"
			steps: 'idle;click:@option:Todo;idle;id-mark:@checkbox:Ship it|ship;drag:@group:Ship it>@group:Write the spec;wait:100;idle;expect-id:@checkbox:Ship it|ship'
		}
		{
			id: "AX-171"
			rule: "An unkeyed ancestor keeps its ID when a sibling is inserted before it"
			app: "ax-167"
			steps: 'idle;id-mark:@group:Card|card;click:@button:Show banner;idle;expect:text "Banner";expect-id:@group:Card|card'
		}
		{
			id: "AX-172"
			rule: "Across two frames of the same logical UI the harness sees no ID churn; after a round trip the tree is equal"
			app: "ax-167"
			steps: 'idle;tree-mark:a;click:@button:Toggle details;idle;click:@button:Toggle details;idle;expect-tree:a'
		}
		{
			id: "AX-173"
			rule: "A text node whose content changes keeps its ID; only its value changes"
			steps: 'idle;click:@option:Buttons;idle;id-mark:@text:Clicked 0 times|c;click:@button:Primary;idle;expect:text "Clicked 1 times";expect-id:@text:Clicked 1 times|c'
		}
		{
			id: "AX-174"
			rule: "A node recreated with the same ID is an update and does not re-announce its name or role"
			app: "ax-167"
			steps: 'idle;click:@button:Toggle details;idle;expect:text "Details shown";click:@button:Toggle details;idle;click:@button:Toggle details;idle;expect:text "Details shown";expect-announce:none'
		}
		{
			id: "AX-175"
			rule: "A focused node dropped for one frame and restored keeps AT focus"
			app: "ax-167"
			steps: 'idle;a11y:focus|@button:Target;idle;expect:button "Target" focused;key:enter;idle;expect:button "Target" focused'
		}
		{
			id: "AX-176"
			rule: "The tree is described only when AT is attached and costs nothing otherwise; while AT is idle only changed nodes are pushed"
			manual: "Run the gallery with VoiceOver off, let it idle for 10 s and check in the profiler that the A11y zone does not run per frame. Turn VoiceOver on, change one label and check that only that node is pushed."
		}
		{
			id: "AX-177"
			rule: "Content hidden from AT is removed with its descendants and cannot be pressed, focused or edited by AT, while still painting"
			needs: "dui has no public option to hide painted content from AT; the test checks the modal background, which is painted"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;idle;expect:dialog "Edit profile" modal;expect-not:button "Delete account";expect-not:button "Open popover"'
		}
		{
			id: "AX-178"
			rule: "Painted content that is hidden from AT (outgoing page of a transition) does not contribute to names, live regions or reading order"
			steps: 'idle;click:@option:Motion;idle;click:@button:Save;idle;expect:text "Saved";click:@button:Undo;wait:50;expect-not:text "Saved";idle;expect:button "Save"'
		}
		{
			id: "AX-179"
			rule: "Invisible and display-none content (closed popover, closed dialog, tooltip) is not in the tree"
			steps: 'idle;click:@option:Overlays;idle;expect-not:popover "Dimensions";expect-not:dialog "Edit profile";expect-not:dialog "Are you absolutely sure?";expect-not:Dimensions'
		}
		{
			id: "AX-180"
			rule: "Inert content is hidden from AT and cannot take focus while a modal is open"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;idle;key:tab;key:tab;key:tab;key:tab;key:tab;expect-not:button "Delete account" focused;expect-not:button "Delete account"'
		}
		{
			id: "AX-181"
			rule: "A modal dialog makes the background hidden from AT; the background cannot be navigated into"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;idle;expect:dialog "Edit profile" modal;expect-not:option "Menus";expect-not:button "Open popover";expect-not:button "Delete account"'
		}
		{
			id: "AX-182"
			rule: "A non-modal popover leaves the background reachable, and focus returns to the trigger on dismissal"
			steps: 'idle;click:@option:Overlays;idle;click:@Open popover;wait:50;expect:popover "Dimensions";expect:button "Delete account";key:esc;expect-not:popover "Dimensions";expect:button "Open popover" focused'
		}
		{
			id: "AX-183"
			rule: "Elements that show again after being hidden come back with the same node ID"
			app: "ax-167"
			steps: 'idle;click:@button:Toggle details;idle;id-mark:@text:Details shown|d;click:@button:Toggle details;idle;expect-not:text "Details shown";click:@button:Toggle details;idle;expect-id:@text:Details shown|d'
		}
		{
			id: "AX-184"
			rule: "Decorative icons next to a text label are hidden from AT; an informative image has a name"
			rendered: true
			steps: 'idle;click:@option:Buttons;idle;expect:button "Add";expect-not:image;click:@option:Images;idle;expect:image "Portrait, Cover"'
		}
		{
			id: "AX-185"
			rule: "An icon plus text button is named once by its text; the icon is not read separately"
			steps: 'idle;click:@option:Buttons;idle;expect:button "Add";expect-not:text "Add"'
		}
		{
			id: "AX-186"
			rule: "An informative image exposes the image role, a text alternative and a description"
			rendered: true
			steps: 'idle;click:@option:Images;idle;expect:image "Portrait, Cover";expect-desc:@image:Portrait, Cover|*'
		}
		{
			id: "AX-187"
			rule: "A custom-drawn canvas exposes a text summary or a child tree; an opaque canvas is flagged"
			rendered: true
			app: "canvas"
			steps: 'idle;expect:group "Canvas"'
		}
		{
			id: "AX-188"
			rule: "Rows in a list expose their true place in the set, and the tree does not claim more children than exist"
			steps: 'idle;click:@option:Lists;idle;expect-set:@option:Strawberry|12/12;expect-set:@option:Apple|1/12'
		}
		{
			id: "AX-189"
			rule: "Bounds are the visible box clipped by scroll containers; a fully clipped node reports zero size"
			steps: 'idle;click:@option:Layout;idle;wheel:@scrollarea:Log|-100;idle;expect-size:@text:Log line 1:|=0,0'
		}
		{
			id: "AX-190"
			rule: "Bounds update when the window moves, resizes or scrolls, so the VoiceOver cursor never reads a stale frame"
			manual: "Turn on VoiceOver, move the cursor onto a button in the Layout log, then scroll the log and resize the window with the mouse. The cursor highlight must follow the button each time, with no stale frame."
		}
		{
			id: "AX-191"
			rule: "Keyboard shortcuts are exposed with platform glyphs: ⌘C on macOS, Ctrl+C on Windows and Linux"
			steps: 'platform:mac;idle;click:@option:Forms;idle;click:@textbox:Name;rclick:@textbox:Name;wait:50;expect-shortcut:@menuitem:Copy|⌘C;key:esc;platform:windows;rclick:@textbox:Name;wait:50;expect-shortcut:@menuitem:Copy|Ctrl+C;key:esc;platform:linux;rclick:@textbox:Name;wait:50;expect-shortcut:@menuitem:Copy|Ctrl+C;key:esc'
		}
		{
			id: "AX-192"
			rule: "Native menu bar items expose their shortcuts as the native menu does; the menu bar is reachable via VO-M"
			manual: "Turn on VoiceOver, press VO-M to reach the menu bar, then move to File and then Edit. Each item must announce its shortcut as the native menus do (for example Command N for New file)."
		}
		{
			id: "AX-193"
			only: "mac"
			rule: "The window title reflects the current page and updates when it changes"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:window|AXTitle=*Forms*;click:@option:Text;idle;expect-ax-attr:window|AXTitle=*Text*'
		}
		{
			id: "AX-194"
			only: "mac"
			rule: "Window attributes AXMinimized, AXMain and AXFullScreen are accurate"
			steps: 'idle;expect-ax-attr:window|AXMinimized=false;expect-ax-attr:window|AXMain=true;expect-ax-attr:window|AXFullScreen=false'
		}
		{
			id: "AX-195"
			only: "mac"
			rule: "The application element has the AXApplication role, the app name and the menu bar"
			steps: 'idle;expect-ax-attr:app|AXRole=AXApplication;expect-ax-attr:app|AXTitle=gallery;expect-ax-attr:app|AXMenuBar=*'
		}
		{
			id: "AX-196"
			only: "mac"
			rule: "Window title bar buttons (close, minimize, zoom) are exposed with names and roles"
			steps: 'idle;expect-ax-attr:window|AXCloseButton=*;expect-ax-attr:window|AXMinimizeButton=*;expect-ax-attr:window|AXZoomButton=*'
		}
		{
			id: "AX-197"
			rule: "Reading order (child order) follows visual order from top to bottom"
			steps: 'idle;click:@option:Forms;idle;expect-order:@heading:Forms|@textbox:Name;expect-order:@textbox:Name|@textbox:Email;expect-order:@textbox:Email|@password:Password;expect-order:@password:Password|@textarea:Bio;expect-order:@textarea:Bio|@checkbox:I agree'
		}
		{
			id: "AX-198"
			rule: "An embedded web view is exposed as the web page's own accessibility subtree under the hosting node"
			manual: "dui has no embedded web view, by decision. If one is added, check VoiceOver reads the page as its own subtree under the hosting node."
		}
		{
			id: "AX-199"
			rule: "The VoiceOver rotor lists landmarks, headings, links, form controls, tables, lists and buttons with correct counts"
			manual: "Turn on VoiceOver, open the rotor (VO-U) on the Forms page and check each category (Landmarks, Headings, Links, Form Controls, Lists, Buttons) lists the controls on screen, with the counts matching the page."
		}
		{
			id: "AX-200"
			rule: "Custom rotors exist for app-specific navigation (for example errors or comments) where useful"
			manual: "Turn on VoiceOver and open the rotor on the Fields example with an invalid email. Check whether a custom rotor offers the invalid fields. It is required only where the app has such items."
		}
		{
			id: "AX-201"
			rule: "The macOS Zoom and VoiceOver cursor follow keyboard focus and the caret, with bounds on focus and selection changes"
			manual: "Turn on Zoom (fit to window or zoom to a region) and VoiceOver, then Tab through the Forms page and type in the Name field. The magnifier must follow the focus ring and the caret with no lag or jump to another part of the window."
		}
		{
			id: "AX-202"
			rule: "Voice Control can show numbers and names for every actionable element, so each one has bounds and a press action"
			steps: (each_page 'expect-ax:actionable')
		}
		{
			id: "AX-203"
			rule: "Voice Control commands work with visible label text: pressing a node by its visible name activates it"
			steps: 'idle;click:@option:Buttons;idle;a11y:press|@Primary;idle;expect:text "Clicked 1 times";a11y:press|@Secondary;idle;expect:text "Clicked 2 times"'
		}
		{
			id: "AX-204"
			rule: "Switch Control scanning visits every actionable control in logical order and can activate each one without drag, hover or multi-finger gestures"
			steps: 'idle;click:@option:Buttons;idle;key:tab;expect:button "Primary" focused;key:space;expect:text "Clicked 1 times";key:tab;expect:button "Secondary" focused;key:space;expect:text "Clicked 2 times";key:tab;expect:button "Outline" focused;key:space;expect:text "Clicked 3 times"'
		}
		{
			id: "AX-205"
			rule: "Full Keyboard Access reaches all controls, including custom widgets such as switch, radio group, slider and combobox"
			steps: 'idle;click:@option:Forms;idle;click:@textbox:Name;key:tab;expect:textbox "Email" focused;key:tab;expect:password "Password" focused;key:tab;expect:textarea "Bio" focused;key:tab;expect:checkbox "I agree to the terms" focused;key:tab;expect:switch "Email notifications" focused;key:tab;expect:radio "Free" focused;key:tab;expect:slider "Volume" value="40" focused;key:tab;expect:combobox "Fruit" value="Pick a fruit" focused;key:tab;expect:combobox "City" focused haspopup'
		}
		{
			id: "AX-206"
			rule: "Increase Contrast, Reduce Motion, Reduce Transparency and larger text are read from the system (the API read, not the visuals)"
			steps: 'display:contrast=more;expect-display:contrast=more;display:motion=reduce;expect-display:motion=reduce;display:transparency=reduce;expect-display:transparency=reduce;display:text-scale=2;expect-display:text-scale=2'
		}
		{
			id: "AX-207"
			rule: "Default theme text has contrast of at least 4.5:1 (3:1 for large text) in all states, light and dark"
			steps: ('idle;' + (each_page 'expect-contrast:text|4.5') + ';prefers-dark:on;wait:300;' + (each_page 'expect-contrast:text|4.5'))
		}
		{
			id: "AX-208"
			rule: "Component boundaries, icons, focus rings and state indicators have at least 3:1 against adjacent colours, light and dark"
			steps: ('idle;' + (each_page 'expect-contrast:ui|3') + ';prefers-dark:on;wait:300;' + (each_page 'expect-contrast:ui|3'))
		}
		{
			id: "AX-209"
			rule: "Disabled controls are exempt from contrast minimums but stay legible at 3:1 or more"
			steps: 'idle;click:@option:Buttons;idle;expect:button "Disabled" disabled;expect-contrast:@button:Disabled|3;click:@option:Forms;idle;expect:button "Submit" disabled;expect-contrast:@button:Submit|3'
		}
		{
			id: "AX-210"
			rule: "Placeholder text meets 4.5:1 contrast"
			app: "fields"
			steps: 'idle;expect-contrast:placeholder|4.5'
		}
		{
			id: "AX-211"
			rule: "An invalid field is not shown by colour alone: the state, a text message and the border all change"
			app: "fields"
			steps: 'idle;click:@textbox:Email;type:nope;key:tab;idle;expect:textbox "Email" value="nope" hasmenu invalid;expect:An email needs an @'
		}
		{
			id: "AX-212"
			rule: "Selected, checked and current states are visible by more than colour"
			steps: 'idle;click:@option:Forms;idle;expect-state-shape:@radio:Free;click:@option:Lists;idle;expect-state-shape:@tab:Account'
		}
		{
			id: "AX-213"
			rule: "Pointer targets are at least 24x24 CSS px (or have spacing) by default; actionable nodes below that are flagged"
			steps: (each_page 'expect-ax:targets')
		}
		{
			id: "AX-214"
			rule: "Primary touch and pointer targets in the default theme are 44x44"
			manual: "Conflicts with macOS HIG control sizes (push buttons are 22-32 pt; 44 pt is the touch size, see WP-039). dui follows the mac sizes with 24x24 minimum targets (AX-213). On a touch build, check primary buttons are at least 44x44."
		}
		{
			id: "AX-215"
			rule: "The keyboard focus indicator is always visible: at least 2px, 3:1 against its surroundings, and not covered"
			steps: 'idle;click:@option:Buttons;idle;key:tab;expect:button "Primary" focused;expect-focus-ring:2|3'
		}
		{
			id: "AX-216"
			rule: "A focused element scrolled out of view is scrolled into the unobscured area"
			steps: 'idle;click:@option:Forms;idle;wheel:@scrollarea:Content|-600;idle;a11y:focus|@textbox:Name;idle;expect-visible:@textbox:Name'
		}
		{
			id: "AX-217"
			rule: "Text can be resized to 200% without loss of content or function"
			steps: 'idle;click:@option:Forms;idle;display:text-scale=2;idle;expect:textbox "Name";expect:radio "Team";expect:combobox "City";expect:slider "Volume"'
		}
		{
			id: "AX-218"
			rule: "Content reflows at a narrow window width without losing information"
			steps: 'idle;click:@option:Forms;idle;size:320x600;idle;expect:textbox "Name";expect:radio "Team";expect:combobox "City";expect-ax:bounds'
		}
		{
			id: "AX-219"
			rule: "Moving or auto-updating content longer than 5 s has pause or stop, and caret blink respects the system setting"
			steps: 'idle;click:@option:Motion;idle;expect:button "Pause";display:caret-blink=off;expect-display:caret-blink=off'
		}
		{
			id: "AX-220"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win: every node has a UIA ControlType and LocalizedControlType, and patterns match the role"
			manual: "Needs Windows. Run the gallery, open Buttons and inspect it with Accessibility Insights: button Primary has ControlType Button, LocalizedControlType button and the Invoke pattern; slider Progress has the RangeValue pattern."
		}
		{
			id: "AX-221"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win: aria-only properties without a UIA field (haspopup, current, sort, autocomplete) are delivered via AriaProperties"
			manual: "Needs Windows. Run the gallery, open Forms and inspect combobox City with Accessibility Insights: AriaProperties contains haspopup."
		}
		{
			id: "AX-222"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win: a UIA text pattern supports ranges by character, word, line, paragraph and document, with attribute queries"
			manual: "Needs Windows. Run the gallery, open Document and inspect the text Selection starts here with Accessibility Insights: its TextPattern supports character, word, line, paragraph and document units, and attribute queries return font, weight and color."
		}
		{
			id: "AX-223"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: AT-SPI exposes rowcount, posinset, setsize and labelled-by relations"
			manual: "Needs Linux. Run the gallery, open Lists and inspect it with Accerciser: listbox Fruits has rowcount 12 and a labelled-by relation to Fruit; option Strawberry has posinset 12 and setsize 12."
		}
		{
			id: "AX-224"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: Orca reads text attributes (bold, italic, colour) from run attributes"
			manual: "Needs Linux. Run the gallery, open Document and inspect the text Rich text with in Accerciser: its run text attributes include bold and italic."
		}
		{
			id: "AX-225"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win and linux: focus events fire with the focused node, once per change"
			steps: 'idle;click:@option:Forms;idle;platform:windows;click:@textbox:Name;expect-focus-log:gained textbox "Name";platform:linux;click:@textbox:Email;expect-focus-log:gained textbox "Email"'
		}
		{
			id: "AX-226"
			rule: "Every node with an actionable role or press action has a non-empty accessible name, on every gallery page"
			steps: (each_page 'expect-ax:named')
		}
		{
			id: "AX-227"
			rule: "No two nodes in a frame share an ID; the parent indices form a single rooted tree with no cycles or orphans"
			steps: (each_page 'expect-ax:unique-ids;expect-ax:tree')
		}
		{
			id: "AX-228"
			rule: "Every focusable node is reachable by Tab and is reachable from the root in the tree"
			steps: (each_page 'expect-ax:tab-reachable')
		}
		{
			id: "AX-229"
			rule: "Every role is a known role and every state is legal for its role"
			steps: (each_page 'expect-ax:roles')
		}
		{
			id: "AX-230"
			rule: "Every relation target (labelled-by, described-by, controls, error-message, active-descendant) exists in the same frame"
			steps: (each_page 'expect-ax:relations')
		}
		{
			id: "AX-231"
			rule: "Required-children and required-parent roles hold (list items in a list, options in a listbox, tabs in a tablist)"
			steps: (each_page 'expect-ax:required-context')
		}
		{
			id: "AX-232"
			rule: "Range controls satisfy min <= value <= max; a progress with unknown value is indeterminate"
			steps: (each_page 'expect-ax:ranges')
		}
		{
			id: "AX-233"
			rule: "Set size, position in set, levels and counts are positive integers with position <= size"
			steps: (each_page 'expect-ax:sets')
		}
		{
			id: "AX-234"
			rule: "Position-in-set values for a set are consecutive and unique among siblings"
			steps: (each_page 'expect-ax:set-consecutive')
		}
		{
			id: "AX-235"
			rule: "At most one focused node exists per window, and it is in the tree and not hidden, disabled or inert"
			steps: (each_page 'expect-ax:one-focus')
		}
		{
			id: "AX-236"
			rule: "Exactly one radio in a group is checked (or none), and exactly one tab is selected per tab list"
			steps: (each_page 'expect-ax:radio-tab')
		}
		{
			id: "AX-237"
			rule: "At most one main, banner and contentinfo landmark; same-role landmarks have unique names"
			steps: (each_page 'expect-ax:landmarks')
		}
		{
			id: "AX-238"
			rule: "A dialog has a name, and while a modal is open its background is not reachable"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;idle;expect:dialog "Edit profile" modal;expect-ax:dialogs'
		}
		{
			id: "AX-239"
			rule: "Heading levels are present and between 1 and 6, with no skipped level"
			steps: (each_page 'expect-ax:headings')
		}
		{
			id: "AX-240"
			rule: "Node bounds are finite with non-negative size, inside the window unless flagged offscreen; actionable nodes are at least 24x24 or flagged"
			steps: (each_page 'expect-ax:bounds')
		}
		{
			id: "AX-241"
			rule: "Nodes with visible text have names that contain that visible text"
			steps: (each_page 'expect-ax:label-in-name')
		}
		{
			id: "AX-242"
			rule: "Text contrast: every static text, button and field label is at least 4.5:1 (3:1 large); non-text boundaries at least 3:1"
			steps: (each_page 'expect-contrast:text|4.5;expect-contrast:ui|3')
		}
		{
			id: "AX-243"
			rule: "Disabled nodes are not in the Tab order and accept no AT press"
			steps: (each_page 'expect-ax:disabled-tab')
		}
		{
			id: "AX-244"
			rule: "Nodes hidden from AT have no descendants in the emitted tree"
			steps: (each_page 'expect-ax:hidden-subtree')
		}
		{
			id: "AX-245"
			rule: "Two consecutive frames of unchanged UI produce identical trees and no announcements"
			steps: 'idle;click:@option:Forms;idle;tree-mark:a;expect-tree:a;expect-announce:none'
		}
		{
			id: "AX-246"
			rule: "A scripted AT action on every node that advertises it has an effect without panic, and unadvertised actions are refused"
			steps: (each_page 'expect-ax:actions')
		}
		{
			id: "AX-247"
			rule: "The focus indicator is visible for the focused node and not clipped by its scroll parent"
			steps: 'idle;click:@option:Forms;idle;wheel:@scrollarea:Content|-600;idle;a11y:focus|@textbox:Name;idle;expect-focus-ring:1|1'
		}
	]
}
