# PT-222..PT-332: scroll positions and bars, zoom and gestures, pointer changes, tooltips, system scroll settings.

const ROWS = 'idle;click:@option:Rows;idle;'
const BARS = 'idle;click:@option:Bars;idle;'
const OVERLAYS = 'idle;click:@option:Overlays;idle;'
const ZOOM = 'idle;click:@option:Zoom;idle;'
const TIPS = 'idle;click:@option:Tips;idle;'
const SHIFT = 'idle;click:@option:Shift;idle;'

export def items [] {
	let rights = 1..100
		| each { "key:right" }
		| str join ";"

	[
		{
			id: "PT-222"
			rule: "List virtualisation preserves the scroll position when rows above are measured after building"
			app: "pt-222"
			needs: "dui has no virtualised list; the rows above change size as late measurement would, so this needs scroll anchoring"
			steps: ('idle;click:@option:Rows;idle;wheel:@scrollarea:Rows|-4000;idle;remember:@text:Row 120;' + 'click:@button:Expand rows above;idle;expect-still:@text:Row 120|2')
		}
		{
			id: "PT-223"
			rule: "Position sticky: sticky headers hold at the edge, are pushed out by the next, and are hit-tested where they show"
			app: "pt-222"
			steps: ('idle;click:@option:Sections;idle;wheel:@scrollarea:Contacts|-200;idle;' + 'expect-top:@heading:Section B|0;expect-visible:@text:Contact B3;' + 'wheel:@scrollarea:Contacts|-150;idle;expect-hidden:@heading:Section B;expect-top:@heading:Section C|0')
		}
		{
			id: "PT-224"
			rule: "Scrollable regions are keyboard reachable (focusable when they overflow and have no focusable children) so keyboard-only users can scroll"
			steps: 'idle;click:@option:Layout;idle;key:tab;key:tab;key:tab;key:tab;key:tab;key:tab;expect:scrollarea "Log" focused;key:pagedown;expect-hidden:@text:Log line 1: something happened'
		}
		{
			id: "PT-225"
			rule: "Anchor/fragment links and find-in-page scroll the match into view, centred when far and nearest when close"
			app: "pt-222"
			steps: 'idle;click:@option:Sections;idle;click:@link:Jump to Section D;idle;expect-visible:@heading:Section D;key:mod+f;type:Contact D6;expect-visible:@text:Contact D6'
		}
		{
			id: "PT-226"
			rule: "Scroll position clamps when the content shrinks, with no leftover blank space beyond the end"
			app: "pt-222"
			steps: 'idle;click:@option:Shrink;idle;wheel:@scrollarea:List|-3000;idle;click:@button:Keep 20;idle;expect-visible:@text:Item 20;expect-visible:@text:Item 14'
		}
		{
			id: "PT-227"
			rule: "Programmatic scroll interrupts a user scroll's glide and vice versa: the user scrolling stops an animated ScrollTo"
			app: "pt-222"
			needs: "dui has no public ScrollTo, so the animated programmatic scroll cannot start"
			steps: 'idle;click:@option:Rows;idle;click:@button:Scroll to end;wait:50;wheel:@scrollarea:Rows|2000;idle;expect-visible:@text:Row 1'
		}
		{
			id: "PT-230"
			rule: "Scrollbar style follows the system setting 'Show scroll bars': overlay bars with a trackpad, legacy always-visible with a mouse; reacts to the setting and to device changes live"
			app: "pt-222"
			needs: "Only the system setting is scripted; trackpad versus mouse detection and live device changes need a person"
			steps: ($BARS + 'platform:mac;display:scrollbars=always;idle;expect-bar:@scrollarea:Bars|shown;display:scrollbars=when-scrolling;idle;expect-bar:@scrollarea:Bars|hidden')
		}
		{
			id: "PT-231"
			rule: "Overlay bars fade in on scroll, on hover over the bar zone (thickening on pointer near), and fade out after ~0.5-1 s; they stay while dragged"
			app: "pt-222"
			needs: "Thickening near the pointer and staying while dragged are not in the dump"
			steps: ($BARS + 'platform:mac;wheel:@scrollarea:Bars|-40;wait:100;expect-bar:@scrollarea:Bars|shown;move:5,5;wait:2500;expect-bar:@scrollarea:Bars|hidden;platform:linux;display:auto-hide-scrollbars=on;idle;expect-bar:@scrollarea:Bars|hidden;wheel:@scrollarea:Bars|40;wait:100;expect-bar:@scrollarea:Bars|shown;move:5,5;wait:2500;expect-bar:@scrollarea:Bars|hidden')
		}
		{
			id: "PT-232"
			rule: "Legacy (always) bars take layout space, and the content width shrinks by the bar's width; overlay bars take no space and draw over the content"
			app: "pt-222"
			needs: "Content width is not in the dump; only the bar presence is checked"
			steps: ($BARS + 'display:scrollbars=always;idle;expect-bar:@scrollarea:Bars|shown')
		}
		{
			id: "PT-233"
			rule: "Bars are shown only while the content overflows; no bar and no track for fits. KeepScrollbars shows them with the pointer away; Scrollbars(false) hides them"
			app: "pt-222"
			needs: "No keep-bars policy in dui (the Kept area should show its bar with the pointer away)"
			steps: ($BARS + 'move:5,5;wheel:@scrollarea:Fits|-40;idle;expect-bar:@scrollarea:Fits|hidden;wheel:@scrollarea:Bars|-40;idle;expect-bar:@scrollarea:Bars|shown;move:5,5;idle;expect-bar:@scrollarea:Kept|shown')
		}
		{
			id: "PT-234"
			rule: "A hidden bar takes no press: a press on its track before the pointer showed it goes to the content under it; once the bar shows, a press pages"
			app: "pt-222"
			needs: "The click moves onto the row first, and that hover shows the bar before the press, so a press on a hidden bar cannot be scripted yet"
			steps: ($BARS + 'move:5,5;idle;click:@button:Row 1~-2;expect:Clicked row 1')
		}
		{
			id: "PT-235"
			rule: "Hiding bars preserves scrolling, content input, keyboard and accessibility reveal; the hidden bar's active drag is cancelled with no content click"
			app: "pt-222"
			needs: "Keyboard, accessibility reveal and cancelled-drag parts are not scripted"
			steps: ($BARS + 'display:scrollbars=when-scrolling;idle;wheel:@scrollarea:Bars|-300;idle;expect-visible:@button:Row 12;click:@button:Row 12;expect:Clicked row 12')
		}
		{
			id: "PT-236"
			rule: "Scrollbar policy does not inherit to or hide neighbours; leaving it out reverts to default without relayout"
			app: "pt-222"
			needs: "No scrollbar policy in dui, so the Quiet area that hides its bar cannot be built"
			steps: ($BARS + 'display:scrollbars=always;idle;expect-bar:@scrollarea:Neighbour|shown;expect-bar:@scrollarea:Quiet|hidden')
		}
		{
			id: "PT-237"
			rule: "Style changes (colours, thumb widths) only change indicator pixels, not layout"
			app: "pt-222"
			needs: "Thumb width and colour are pixels only; the step checks that layout holds across dark mode"
			steps: ($BARS + 'remember:@button:Row 4;prefers-dark:on;idle;expect-still:@button:Row 4|0;prefers-dark:off')
		}
		{
			id: "PT-238"
			rule: "Click on the track: 'Jump to the next page' (default) scrolls one page toward the click and repeats while held; 'Jump to the spot that's clicked' sets the thumb's centre at the click. The setting is read from the system (AppleScrollerPagingBehavior)"
			app: "pt-222"
			steps: ($BARS + 'display:paging=page;idle;wheel:@scrollarea:Bars|-40;idle;platform:mac;click:@scrollarea:Bars~-2;idle;expect-hidden:@button:Row 3;expect-hidden:@button:Row 40;platform:linux;wheel:@scrollarea:Bars|4000;idle;wheel:@scrollarea:Bars|-40;idle;click:@scrollarea:Bars~-2;idle;expect-hidden:@button:Row 3;expect-hidden:@button:Row 40;platform:windows;wheel:@scrollarea:Bars|4000;idle;wheel:@scrollarea:Bars|-40;idle;click:@scrollarea:Bars~-2-8;idle;expect-hidden:@button:Row 3;expect-hidden:@button:Row 40')
		}
		{
			id: "PT-239"
			rule: "Option+click on the track inverts the setting (page vs jump to spot)"
			app: "pt-222"
			steps: ($BARS + 'display:paging=page;idle;platform:mac;wheel:@scrollarea:Bars|-40;idle;aclick:@scrollarea:Bars~-2;idle;expect-visible:@button:Row 40;platform:linux;wheel:@scrollarea:Bars|4000;idle;wheel:@scrollarea:Bars|-40;idle;hold:shift;click:@scrollarea:Bars~-2;hold:;idle;expect-visible:@button:Row 40')
		}
		{
			id: "PT-240"
			rule: "Holding on the track repeats paging until the thumb reaches the pointer, then stops; the page step is ~viewport minus overlap"
			app: "pt-222"
			steps: ($BARS + 'display:paging=page;idle;wheel:@scrollarea:Bars|-40;idle;platform:mac;press:@scrollarea:Bars~-2;wait:2500;release;idle;expect-visible:@button:Row 40;platform:linux;wheel:@scrollarea:Bars|4000;idle;wheel:@scrollarea:Bars|-40;idle;press:@scrollarea:Bars~-2;wait:2500;release;idle;expect-visible:@button:Row 40;platform:windows;wheel:@scrollarea:Bars|4000;idle;wheel:@scrollarea:Bars|-40;idle;press:@scrollarea:Bars~-2-8;wait:2500;release;idle;expect-visible:@button:Row 40')
		}
		{
			id: "PT-241"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Arrow buttons (when shown, win/linux) scroll by a line and repeat while held after a delay (~400-500 ms then ~50 ms)"
			app: "pt-222"
			steps: ($BARS + 'platform:windows;idle;press:@button:Scroll down;wait:1000;release;idle;expect-visible:@button:Row 12')
		}
		{
			id: "PT-242"
			rule: "Thumb drag follows the pointer proportionally; the pointer may stray perpendicular far away without losing the drag (win: snaps back if beyond ~200 px, manual); the thumb does not jump on press"
			clock: "real"
			app: "pt-222"
			needs: "The perpendicular stray on Windows and the no-jump on press are visual checks"
			steps: ($BARS + 'wheel:@scrollarea:Bars|-40;idle;sweep:@scrollarea:Bars|1|2;idle;expect-visible:@button:Row 40;expect-hidden:@button:Row 1')
		}
		{
			id: "PT-243"
			rule: "Minimum thumb length (~20-30 DIPs; Chromium 28 px) even for huge content; the thumb range stays consistent when it is clamped (offset-to-thumb mapping uses the reduced track)"
			manual: "Make a list of about 20000 rows. The thumb must stay about 20 to 30 px long, and dragging it to the bottom must reach the last row."
		}
		{
			id: "PT-244"
			rule: "Thumb size is proportional to viewport/content; it updates as content grows without jumping the offset"
			app: "pt-222"
			needs: "Thumb size is a pixel check; the step checks that the offset holds when content grows"
			steps: ($BARS + 'wheel:@scrollarea:Bars|-100;idle;remember:@button:Row 6;click:@button:Add rows;idle;expect-still:@button:Row 6|1')
		}
		{
			id: "PT-245"
			rule: "Bars of nested containers are independently hit-testable and do not steal events from each other at corners; the corner (both bars) draws a corner piece"
			app: "pt-222"
			needs: "The corner hit and corner piece need a pointer on the corner; checked by hand"
			steps: 'idle;click:@option:Nested;idle;wheel:@scrollarea:Inner|-300;idle;expect-visible:@text:Inner 20;expect-visible:@heading:Nested top'
		}
		{
			id: "PT-246"
			rule: "Horizontal bar shows and works in ScrollBoth containers; axes appear and disappear as content fits without layout loops"
			app: "pt-222"
			needs: "The horizontal bar is not separately checked; only the key scroll and its bar presence are"
			steps: ('idle;click:@option:Wide;idle;click:@scrollarea:Wide;' + $rights + ';idle;expect-visible:@text:Column 40;expect-hidden:@text:Column 1;expect-bar:@scrollarea:Wide|shown')
		}
		{
			id: "PT-247"
			rule: "Scrollbar axes are stable during a drag: the axis being dragged does not vanish if the content changes; changes finish after"
			manual: "Press and hold on the Bars thumb and make the content change while holding (for example a row added from another input). The axis being dragged must stay until the release."
		}
		{
			id: "PT-248"
			rule: "A scrollbar press counts as no element for click counting and does not move focus"
			app: "pt-222"
			steps: ($BARS + 'click:@textbox:Filter;wheel:@scrollarea:Bars|-40;idle;click:@scrollarea:Bars~-2;idle;expect:textbox "Filter" focused')
		}
		{
			id: "PT-249"
			rule: "Scrollbars in RTL layouts sit at the left on RTL for vertical bars, and horizontal scroll starts at the right, with 0 as the start"
			manual: "Switch the window to a right-to-left layout. The vertical bar must sit on the left, and the horizontal bar of the Wide area must start at the right end (offset 0)."
		}
		{
			id: "PT-250"
			rule: "Scrollbar thumb colours differ for hover and active; square thumbs fill their bar's corners; a bar-width thumb changes colour instead of growing"
			manual: "Hover the Bars thumb, then press it. The active colour differs from the hover colour. Square thumbs fill the corners and a bar-width thumb changes colour, not width."
		}
		{
			id: "PT-251"
			rule: "Scroll bars show on hover only where the pointer is on the container (not the whole window), and VoiceOver/accessibility exposes them as scroll bars with values"
			app: "pt-222"
			steps: ($BARS + 'platform:mac;move:5,5;idle;expect-bar:@scrollarea:Bars|hidden;hover:@button:Row 2;idle;expect-bar:@scrollarea:Bars|shown;move:5,5;idle;expect-bar:@scrollarea:Bars|hidden;expect:scrollbar;platform:linux;display:auto-hide-scrollbars=on;move:5,5;idle;expect-bar:@scrollarea:Bars|hidden;hover:@button:Row 2;idle;expect-bar:@scrollarea:Bars|shown;move:5,5;idle;expect-bar:@scrollarea:Bars|hidden;expect:scrollbar')
		}
		{
			id: "PT-252"
			rule: "Scrollbars are drawn in a cached layer without going stale as content moves"
			manual: "Scroll the Bars area and watch the thumb. It must follow the content with no stale thumb left behind in the old place."
		}
		{
			id: "PT-253"
			rule: "Live resize and sheet transitions keep the bars at the right place with no flash"
			manual: "Resize the window by dragging its edge while a bar is visible, then open the Edit profile dialog on the Overlays page. The bars stay in place with no flash."
		}
		{
			id: "PT-260"
			rule: "Pinch (magnify event) zooms the element under the pointer about the pointer position, with the pointer point fixed"
			app: "pt-222"
			steps: ($ZOOM + 'move:@group:Map;idle;expect:World 150,100;zoom:@group:Map|1.5;idle;expect:Zoom 150%;expect:World 150,100')
		}
		{
			id: "PT-261"
			rule: "Pinch is delivered to the element that takes it; if none takes it, it is left to the container (a pinch that zooms by 1 comes to no element)"
			app: "pt-222"
			needs: "dui regions have no children, so a nested taker inside the zoomable container cannot be built"
			steps: ($ZOOM + 'move:@group:Map;zoom:@text:Note 3|1;idle;expect:Zoom 100%;zoom:@group:Map|1.5;idle;expect:Zoom 150%')
		}
		{
			id: "PT-262"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Ctrl+wheel on win/linux (browsers) delivers the same zoom event as the mac pinch (ctrlKey wheel), with a smooth factor"
			app: "pt-222"
			steps: ('platform:windows;' + $ZOOM + 'ctrlwheel:@group:Map|-120;idle;expect-not:Zoom 100%')
		}
		{
			id: "PT-263"
			rule: "Cmd/Ctrl+plus/minus/0 zoom whole-window content where the app supports it; hit testing, IME positions, accessibility frames and menus use the zoomed coordinates"
			needs: "Window zoom is optional per app and neither the gallery nor the test app opts in; dui has no window zoom API"
			steps: 'idle;click:@option:Buttons;idle;remember:@button:Primary;key:mod+=;idle;expect-moved:@button:Primary|2;key:mod+0;idle;expect-still:@button:Primary|1'
		}
		{
			id: "PT-264"
			rule: "Zoomed content is rendered at screen resolution times the zoom (sharp text), not by scaling a bitmap"
			manual: "Pinch in on the Zoom page's map. Text must stay sharp at each zoom level and must not look like a scaled bitmap."
		}
		{
			id: "PT-265"
			rule: "Zoom is clamped to a min/max, and the pinch has no rubber-band beyond it unless the app implements it"
			app: "pt-222"
			needs: "The clamp is app code in the test app, since dui hands the raw pinch factor to the app; the rubber-band part is a visual check"
			steps: ($ZOOM + 'move:@group:Map;zoom:@group:Map|10;idle;expect:Zoom 400%;zoom:@group:Map|0.01;idle;expect:Zoom 50%')
		}
		{
			id: "PT-266"
			rule: "Smart zoom (two-finger double tap) toggles between fit and the content's natural size under the pointer, animated; it is delivered as a distinct event (NSEvent.smartMagnify)"
			manual: "On a trackpad, double tap with two fingers on the map. It must toggle between fit and natural size with an animation under the pointer."
		}
		{
			id: "PT-267"
			rule: "Rotate gesture (rotation delta in degrees) is delivered with a position where the app implements it, with cumulative angle over the gesture and optional snap at 0/90 degrees"
			manual: "On a trackpad, rotate with two fingers over the map. The angle must build up over the gesture, and snap at 0 and 90 degrees if the app asks for it."
		}
		{
			id: "PT-268"
			only: "mac"
			rule: "Gesture phases (began, changed, ended, cancelled) are delivered, and a cancelled gesture restores the state before it"
			app: "pt-222"
			needs: "dui exposes no gesture phases on the region, so the app cannot tell a cancel from a change"
			steps: ($ZOOM + 'move:@group:Map;pinch-begin:@group:Map;zoom:@group:Map|1.5;pinch-cancel:@group:Map;idle;expect:Zoom 100%;pinch-begin:@group:Map;zoom:@group:Map|2;pinch-end:@group:Map;idle;expect:Zoom 200%')
		}
		{
			id: "PT-269"
			rule: "Pinch and rotate can run together (simultaneous) when the app wants"
			manual: "On a trackpad, pinch and rotate over the map at the same time. Both must apply together when the app asks for both."
		}
		{
			id: "PT-270"
			rule: "A pinch over a chart or map does not also scroll the page or zoom the browser's page; a touchpad's scroll pans it"
			app: "pt-222"
			needs: "The map does not pan with the wheel in the test app, so the touchpad pan is only checked by hand"
			steps: ($ZOOM + 'remember:@heading:Top of page;move:@group:Map;zoom:@group:Map|1.5;idle;expect-still:@heading:Top of page|2;expect:Zoom 150%')
		}
		{
			id: "PT-271"
			rule: "Three-finger swipes, Mission Control, App Exposé, Launchpad and edge swipes are not intercepted"
			manual: "On a trackpad, do a three-finger swipe, then open Mission Control, App Exposé and Launchpad. Each must still work, and the app must not take the gesture."
		}
		{
			id: "PT-272"
			rule: "Three-finger drag (accessibility) behaves as a normal mouse drag"
			manual: "Turn on System Settings > Accessibility > Pointer Control > Three-finger drag. A three-finger drag over the Bars rows must act as a normal mouse drag."
		}
		{
			id: "PT-273"
			rule: "Standard gestures are never the only way: pinch, rotate, swipe each have buttons/menus/keys"
			app: "pt-222"
			needs: "The Zoom page has zoom buttons; it has no rotate or swipe buttons, and dui has no rotate gesture"
			steps: ($ZOOM + 'click:@button:Zoom in;expect:Zoom 125%;click:@button:Rotate left;click:@button:Previous page')
		}
		{
			id: "PT-280"
			rule: "On layout change, the hover and press targets update to what is now under the pointer (and the press still belongs to the original element)"
			app: "pt-222"
			steps: ($SHIFT + 'click:@textbox:Note;move:@button:Target;wait:800;expect:tooltip "Target tip";type:x;idle;expect-state:@button:Replacement|hovered;wait:800;expect:tooltip "Replacement tip";expect-not:tooltip "Target tip"')
		}
		{
			id: "PT-281"
			rule: "A click that moves another element under the pointer does not make the next click a double click"
			app: "pt-222"
			steps: ($SHIFT + 'click:@button:Target;wait:50;click:@button:Replacement;expect:Last: Replacement;expect:Doubles: 0')
		}
		{
			id: "PT-282"
			rule: "Layout shift under the pointer: a button that moves between mouse-down and mouse-up (late loaded content) is clicked only if the press and release hit it; no accidental click on the replacement"
			app: "pt-222"
			steps: ($SHIFT + 'move:@button:Target;press:@button:Target;wait:100;release;idle;expect-not:Last: Target;expect-not:Last: Replacement;expect:Doubles: 0')
		}
		{
			id: "PT-283"
			rule: "Programmatic scroll or window resize keeps the position of the pointer fixed on screen; the toolkit does not warp it"
			manual: "Rest the pointer on the Bars area and scroll it with the wheel, then resize the window. The pointer must not jump, because the toolkit must not warp it."
		}
		{
			id: "PT-284"
			rule: "The pointer's position is known on window show, before the first move (queried from the system), so hover and cursor are right at once"
			manual: "Leave the pointer over a button, then quit and start the app again with the pointer already on that spot. The button must show hover and the cursor at once, before any move."
		}
		{
			id: "PT-285"
			rule: "Pointer lock / raw delta mode for sliders or canvases (infinite drag): hide cursor, report deltas, restore position after"
			manual: "Drag a slider or canvas past the screen edge. The cursor must hide, the drag must keep going, and the cursor must come back where the drag started."
		}
		{
			id: "PT-286"
			rule: "Mouse positions are not clamped at the window edge in a drag so deltas continue beyond it"
			manual: "Drag a slider from the middle past the window's right edge, then back. The deltas must keep going past the edge, which needs a real pointer with OS capture."
		}
		{
			id: "PT-290"
			rule: "A tooltip shows after the pointer rests on the element for the delay (default 0.6 s); moving within the element does not restart the delay beyond a small tolerance"
			steps: 'idle;hover:@button:Add;wait:300;expect-not:tooltip "Add an item";wait:800;expect:tooltip "Add an item"'
		}
		{
			id: "PT-291"
			rule: "Delay is theme-configurable; negative shows at once; 0 means default"
			app: "pt-222"
			needs: "No theme-wide delay option in dui; a negative per-tip delay is not supported"
			steps: ($TIPS + 'hover:@button:Instant;wait:100;expect:tooltip "Instant tip";move:5,5;wait:200;hover:@button:Slow;wait:1000;expect-not:tooltip "Slow tip";wait:1600;expect:tooltip "Slow tip"')
		}
		{
			id: "PT-292"
			rule: "Warm-up: within the warm window (two thirds of the delay, 0.4 s by default) after a tip hid, the next tip shows at once; beyond that the normal delay"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";move:@button:Other;wait:100;expect:tooltip "Other tip"')
		}
		{
			id: "PT-293"
			rule: "Cool-down: after the warm window passes with no tip, the delay is back to the full delay"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";move:5,5;wait:700;hover:@button:Other;wait:200;expect-not:tooltip "Other tip";wait:900;expect:tooltip "Other tip"')
		}
		{
			id: "PT-294"
			rule: "Keyboard focus coming from the keyboard (not from the pointer) shows the tip at once; focus given by a click does not"
			app: "pt-222"
			steps: ($TIPS + 'key:tab;key:tab;wait:50;expect:tooltip "Enabled tip";move:5,5;wait:50;click:@button:Other;wait:50;expect-not:tooltip "Other tip"')
		}
		{
			id: "PT-295"
			rule: "A tip hides on pointer leave, press, click, Escape, scroll, window deactivate and keypress; after press/click it does not return until the pointer leaves and comes back or the focus does"
			app: "pt-222"
			needs: "Hiding on scroll is not checked; the test app has no scroll area under the tips"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";key:esc;wait:50;expect-not:tooltip "Enabled tip";move:5,5;hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";window:blur;wait:50;expect-not:tooltip "Enabled tip"')
		}
		{
			id: "PT-296"
			rule: "The tip stays while the pointer is over the tip itself (hoverable) when the tip is interactive; plain tips take no pointer and are not hoverable"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;hover:@link:Details;wait:1500;expect:tooltip "Enabled tip"')
		}
		{
			id: "PT-297"
			rule: "The tip is persistent: it stays until dismissed, hover or focus is removed, or it is no longer valid (WCAG 1.4.13)"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";wait:4000;expect:tooltip "Enabled tip"')
		}
		{
			id: "PT-298"
			rule: "The tip positions by the element, not the pointer: above and centred, flipping below when there is no room above, shifted to stay inside the window horizontally; it never covers the element"
			app: "pt-222"
			needs: "Only the flip below is scripted; the centring and horizontal shift are not"
			steps: ($TIPS + 'hover:@button:Edge;wait:800;expect:tooltip "Edge tip";expect-below:@tooltip:Edge tip|@button:Edge;expect-clear:@tooltip:Edge tip|@button:Edge')
		}
		{
			id: "PT-299"
			rule: "Only one tip shows at a time; for nested elements the innermost with a tip wins"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Inner;wait:800;expect:tooltip "Inner tip";expect-not:tooltip "Card tip"')
		}
		{
			id: "PT-300"
			rule: "A tip hides as a menu or popover its button opens opens (however it opens), stays hidden while it shows and after it closes until pointer and focus leave"
			steps: 'idle;click:@option:Overlays;idle;hover:@button:Edit profile;wait:800;expect:tooltip "Opens a modal dialog";click:@button:Edit profile;wait:100;expect:dialog "Edit profile" modal;expect-not:tooltip "Opens a modal dialog";key:esc;wait:100;expect-not:dialog "Edit profile";expect-not:tooltip "Opens a modal dialog"'
		}
		{
			id: "PT-301"
			rule: "Menu item tooltips: native menus use the system's; a drawn menu shows it as the pointer or key highlight rests on the item"
			steps: 'idle;click:@option:Menus;idle;click:@Actions;key:down;wait:800;expect:tooltip "Profile tip";hover:@menuitem:Settings;wait:800;expect:tooltip "Settings tip"'
		}
		{
			id: "PT-302"
			rule: "A pointer taking over from keys in a menu moves the focus to the pointer's item and stops showing the former item's tip"
			steps: 'idle;click:@option:Menus;idle;click:@Actions;key:down;wait:800;expect:tooltip "Profile tip";hover:@menuitem:Invite users;wait:100;expect-not:tooltip "Profile tip";expect:menuitem "Invite users" focused'
		}
		{
			id: "PT-303"
			rule: "Disabled elements show no tip by default; elements that explain unavailability keep their tip when pressed or clicked"
			manual: "Conflicts with FO-201, which wins: as AppKit does, disabled controls show their tip on hover. On a platform that hides them, hover a disabled button (no tip), then press it: its tip shows."
		}
		{
			id: "PT-304"
			rule: "Tips of truncated text show only while it is truncated"
			app: "pt-222"
			steps: ($TIPS + 'hover:@text:Long label that is truncated to fit the box;wait:800;expect:tooltip "Long label that is truncated to fit the box";hover:@text:Drag source;wait:800;expect-not:tooltip "Drag source"')
		}
		{
			id: "PT-305"
			rule: "Tips are exposed to assistive technology as the description of their element (not announced twice for label-equal text)"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:tooltip "Enabled tip";expect-desc:@button:Enabled|Enabled tip')
		}
		{
			id: "PT-306"
			rule: "Tips do not show during a drag, scroll, or while another button is held"
			app: "pt-222"
			steps: ($TIPS + 'press:@text:Drag source;move:@button:Enabled;wait:800;expect-not:tooltip "Enabled tip";release;wait:800;expect:tooltip "Enabled tip"')
		}
		{
			id: "PT-307"
			rule: "Hover intent for flyouts uses a short open delay and a longer close delay, with a safe-triangle; hover cards use ~0.5-0.7 s open and ~0.3 s close"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:300;expect-not:popover "Enabled card";wait:800;expect:popover "Enabled card"')
		}
		{
			id: "PT-308"
			rule: "Hover-open content closes on Escape without moving the pointer, and returns only after the pointer leaves and reenters"
			app: "pt-222"
			steps: ($TIPS + 'hover:@button:Enabled;wait:800;expect:popover "Enabled card";key:esc;wait:50;expect-not:popover "Enabled card";move:@button:Enabled;wait:50;expect-not:popover "Enabled card";move:5,5;hover:@button:Enabled;wait:800;expect:popover "Enabled card"')
		}
		{
			id: "PT-320"
			rule: "Respect 'Reduce motion' for scroll glides, momentum and spring-loading animations"
			app: "pt-222"
			needs: "Spring-loading is not in dui; the step checks the scroll glide only"
			steps: ($ROWS + 'display:motion=reduce;idle;remember:@text:Row 10;wheel:@scrollarea:Rows|-300;wait:30;expect-moved:@text:Row 10|300;display:motion=full')
		}
		{
			id: "PT-321"
			rule: "Respect Accessibility > Pointer Control: spring-loading delay, click-and-drag with trackpad, and the double-click speed"
			manual: "In System Settings > Accessibility > Pointer Control, change the spring-loading delay and turn on click-and-drag. Dragging over a target must follow the new delay, and drag-lock must apply."
		}
		{
			id: "PT-322"
			rule: "Respect the system 'Double-click speed' and 'Spring-loading delay' slider changes live (without restart)"
			manual: "Change Double-click speed and Spring-loading delay in System Settings while the app runs. The new values must apply with no restart."
		}
		{
			id: "PT-323"
			rule: "Increase-contrast and larger cursor settings do not break hit areas"
			manual: "Turn on Increase contrast and a larger cursor. Each control must still be hit at its visible size, with no dead zones."
		}
		{
			id: "PT-324"
			rule: "VoiceOver: scroll areas expose the scroll bars and respond to VoiceOver scroll gestures (VO+Shift+arrows), and the focused element scrolls into view"
			manual: "Turn on VoiceOver. On the Sections page, use VO+Shift+arrows on Contacts: the scroll bars must be announced with values, and the focused contact must scroll into view."
		}
		{
			id: "PT-325"
			rule: "Switch Control and Voice Control click targets are actionable with the system's synthetic clicks and press at the centre of the element's visible region"
			manual: "Turn on Voice Control and say 'click Add' on the Buttons page. The click must land at the centre of the visible part of the button."
		}
		{
			id: "PT-326"
			rule: "The automation Click with a rejected hit (element not visible, covered) sends no input and reports the miss"
			steps: ($OVERLAYS + 'click:@button:Edit profile;wait:50;autoclick:@button:Delete account;wait:100;expect-not:dialog "Are you absolutely sure?"')
		}
		{
			id: "PT-327"
			rule: "Synthetic click on an element reaches the same element the real click at its centre reaches (including right click menus)"
			needs: "The right-click menu half is not scripted"
			steps: 'idle;click:@option:Buttons;idle;autoclick:@button:Primary;expect:Clicked 1 times;click:@button:Secondary;expect:Clicked 2 times'
		}
		{
			id: "PT-328"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Wheel scroll lines per notch follow the system setting (SPI_GETWHEELSCROLLLINES, default 3; GTK), and WM_MOUSEHWHEEL gives horizontal wheels"
			app: "pt-222"
			needs: "dui reads no GTK setting; on Windows the characters per tilt (SPI_GETWHEELSCROLLCHARS) are read but not checked"
			# 3 lines are 40 points, as a notch on macOS; one screen at a time is the window's height (700).
			steps: ('platform:windows;' + $ROWS + 'display:wheel-lines=3;notch:@scrollarea:Rows|-1;wait:500;expect-offset:@scrollarea:Rows|0,40;display:wheel-lines=6;notch:@scrollarea:Rows|-1;wait:500;expect-offset:@scrollarea:Rows|0,120;display:wheel-lines=page;notch:@scrollarea:Rows|-1;wait:500;expect-offset:@scrollarea:Rows|0,820')
		}
		{
			id: "PT-329"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Precision Touchpad gives pixel deltas and inertia from the OS; legacy touchpads give line deltas that must not be multiplied again"
			manual: "On Windows or Linux with a precision touchpad, two-finger scroll must give pixel deltas with inertia. On a legacy touchpad the line deltas must not be multiplied again."
		}
		{
			id: "PT-330"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win: Swipe from the edge (touch) and Alt+Left/Right go back/forward; Linux uses the mouse buttons 8/9 (X11)"
			needs: "Edge swipe needs a touch screen and the Linux buttons 8/9 are not scripted; only Alt+Left is checked"
			steps: 'platform:windows;idle;click:@option:Forms;idle;click:@option:Lists;idle;key:alt+left;idle;expect:option "Forms" selected'
		}
		{
			id: "PT-331"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: middle-click paste of PRIMARY selection at the pointer; the selection does not overwrite the clipboard"
			steps: 'platform:linux;clip:keep me;idle;click:@option:Document;idle;dbl:@text:Selection starts here^+10;mclick:@searchbox:Search notes;idle;expect-clip:keep me;expect:value="Selection";click:@option:Text;idle;dbl:@text:Immediate^+10;idle;expect-primary:Immediate'
		}
		{
			id: "PT-332"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Scrollbars always visible by default (classic), overlay with Windows 'Automatically hide scroll bars in Windows'"
			app: "pt-222"
			steps: 'platform:windows;idle;click:@option:Bars;idle;expect-bar:@scrollarea:Bars|shown;display:auto-hide-scrollbars=on;idle;expect-bar:@scrollarea:Bars|hidden'
		}
	]
}
