# PT-001..PT-111: pointer hit testing, hover, cursor, capture and click counts.

const LAB = "idle;"
const GALLERY = "idle;click:@option:Forms;idle;"

export def items [] {
	[
		{
			id: "PT-001"
			rule: "The topmost painted element under the pointer wins; later siblings and higher z-index cover earlier ones for hover, press and wheel"
			app: "pt-001"
			steps: $"($LAB)click:@button:Over;idle;expect:Over: clicks 1;expect:Under: clicks 0;expect-state:@Over|hovered;expect-not-state:@Under|hovered"
		}
		{
			id: "PT-002"
			rule: "Hit testing agrees with what is painted: transformed, scrolled and clipped elements are hit where they show, not at their layout box"
			app: "pt-001"
			steps: $"($LAB)click:90,230;idle;expect:Moved: clicks 0;click:@Moved;idle;expect:Moved: clicks 1;wheel:440,100|-240;idle;click:@Row 12;idle;expect:Row clicked: Row 12"
		}
		{
			id: "PT-003"
			rule: "A point clipped away by an ancestor (overflow clip, scroll viewport) never hits the clipped child, even if the child's box is there"
			app: "pt-001"
			steps: $"($LAB)click:560,220;idle;expect:Clipped: clicks 0;click:510,220;idle;expect:Clipped: clicks 1"
		}
		{
			id: "PT-004"
			rule: "Rounded-corner clips and rounded backgrounds exclude the corner pixels outside the radius from hits"
			app: "pt-001"
			steps: $"($LAB)click:662,22;idle;expect:Round: clicks 0;click:710,70;idle;expect:Round: clicks 1"
		}
		{
			id: "PT-005"
			rule: "Fully transparent areas still hit unless the element opts out; an opt-out element passes events to what is below, and its children can opt back in"
			app: "pt-001"
			steps: $"($LAB)click:@Clear pad;idle;expect:Clear pad: clicks 1;click:@Under pass;idle;expect:Under pass: clicks 1;click:@Opt in;idle;expect:Opt in: clicks 1;expect:Under pass: clicks 1"
		}
		{
			id: "PT-006"
			rule: "A disabled element takes no pointer; hover and press pass to nothing, not to the element beneath"
			app: "pt-001"
			steps: $"($LAB)click:720,170;idle;expect:Beneath: clicks 0;expect:Disabled: clicks 0;hover:720,170;idle;expect-not-state:@Beneath|hovered"
		}
		{
			id: "PT-007"
			rule: "A tooltip takes no pointer, wheel included; the wheel scrolls what shows under it"
			app: "pt-001"
			steps: $"($LAB)hover:@Tip target;wait:800;idle;wheel:@Tip text|-120;idle;expect-hidden:@Tip row 1"
		}
		{
			id: "PT-008"
			rule: "An open modal backdrop takes hits: elements under it get no hover, press or wheel"
			app: "pt-001"
			steps: $"($LAB)click:@Open modal;idle;hover:@Behind;idle;expect-not-state:@Behind|hovered;wheel:440,100|-120;idle;expect-visible:@Row 1;click:@Behind;idle;key:esc;idle;expect:Behind: clicks 0"
		}
		{
			id: "PT-009"
			rule: "An element built under a motionless pointer is hit and hovered without a mouse move"
			app: "pt-001"
			steps: $"($LAB)click:@Reveal;idle;expect-state:@Fresh|hovered"
		}
		{
			id: "PT-010"
			rule: "A hit target smaller than 24x24 CSS px is still reachable: the effective target is at least 24x24"
			app: "pt-001"
			steps: $"($LAB)click:34,726;idle;expect:Tiny: clicks 1"
		}
		{
			id: "PT-011"
			rule: "A point on the window's last pixel row and column hits the content there"
			app: "pt-001"
			steps: $"($LAB)click:1799,999;idle;expect:Corner: clicks 1"
		}
		{
			id: "PT-012"
			rule: "A drag-the-window region moves the window on press-drag but not when the press is on a button inside it; its double click goes to the window unless the view claims it"
			manual: "Drag the empty titlebar strip: the window moves. Press-drag from a button inside the strip: the window stays and the button is pressed. Double-click the empty strip: the window zooms. Needs a window drag region; dui has none."
		}
		{
			id: "PT-013"
			rule: "Coordinates are in DIPs, correct on Retina and mixed-DPI monitors, and when the pointer moves between displays of different scale"
			manual: "On a Retina Mac, click each edge of a button and confirm the hit matches what is drawn. Move the window across a display with a different scale and repeat."
		}
		{
			id: "PT-014"
			rule: "Hit testing is by pointer position at event time: after a relayout in the same frame a press hits the element shown"
			app: "pt-001"
			steps: $"($LAB)click:@Reveal;idle;click:@Fresh;idle;expect:Fresh: clicks 1;expect:Reveal: clicks 1"
		}
		{
			id: "PT-020"
			rule: "Hover applies to the whole ancestor chain from the hit element up; a parent stays hovered while a child is"
			app: "pt-001"
			steps: $"($LAB)hover:@Card child;idle;expect-state:@Card|hovered;expect-state:@Card child|hovered"
		}
		{
			id: "PT-021"
			rule: "Hover is cleared when the pointer leaves the window, including leaving fast through the window edge"
			app: "pt-001"
			steps: $"($LAB)hover:@Under^;idle;expect-state:@Under|hovered;leave;idle;expect-not-state:@Under|hovered"
			needs: "uses the proposed leave step"
		}
		{
			id: "PT-022"
			rule: "Hover is re-evaluated after scroll and layout change without a mouse move, once the scroll settles"
			app: "pt-001"
			steps: $"($LAB)move:440,100;expect-state:@Row 4|hovered;wheel:440,100|-120;idle;expect-state:@Row 9|hovered"
		}
		{
			id: "PT-023"
			rule: "While scrolling, hover may be suppressed but is restored after scrolling ends; it never sticks on an element that scrolled away"
			app: "pt-001"
			steps: $"($LAB)move:440,100;wheel:440,100|-120;expect-not-state:@Row 4|hovered;idle;expect-not-state:@Row 4|hovered;expect-state:@Row 9|hovered"
		}
		{
			id: "PT-024"
			rule: "Elements under an open overlay backdrop are not hovered; hover returns the frame the overlay closes"
			app: "pt-001"
			steps: $"($LAB)click:@Open modal;idle;hover:@Behind;idle;expect-not-state:@Behind|hovered;key:esc;wait:20;expect-state:@Behind|hovered"
		}
		{
			id: "PT-025"
			rule: "While a button is held on element A, hover stays on A and other elements do not light up as the pointer passes"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;move:@Cap B;idle;expect-state:@Cap A|hovered;expect-not-state:@Cap B|hovered;release"
		}
		{
			id: "PT-026"
			rule: "Hover styling is read as built in the same frame: hover looks paint with no one-frame lag"
			app: "pt-001"
			steps: $"($LAB)hover:@Plain;expect-state:@Plain|hovered"
		}
		{
			id: "PT-027"
			rule: "Hover does not trigger from touch: a finger leaves no hover behind"
			app: "pt-001"
			steps: $"($LAB)touch:@Plain;idle;expect-not-state:@Plain|hovered"
			needs: "uses the proposed touch step"
		}
		{
			id: "PT-028"
			rule: "Hover is not given to an element that is disabled, hidden, or whose window is not under the pointer"
			app: "pt-001"
			steps: $"($LAB)hover:720,170;idle;expect-not-state:@Disabled|hovered"
			needs: "the occluded-window case (another window over this one) needs a second window and is not covered"
		}
		{
			id: "PT-029"
			rule: "Mouse-entered and moved events are delivered to an inactive window too, so hover works without focus; cursor changes follow"
			manual: "Conflicts with SY-089, which wins: native macOS shows no hover in an inactive window. On Windows or Linux, blur the window, move over a button and check it highlights."
		}
		{
			id: "PT-030"
			rule: "Hover state of the element under the pointer updates when the pointer starts inside a freshly created window after the first move"
			manual: "Open a new window with the pointer already over a button's position, then move one pixel. The button should highlight at once."
		}
		{
			id: "PT-031"
			rule: "Hover that opens a submenu uses an intent delay and a safe triangle so moving diagonally to the submenu does not switch to a neighbour"
			steps: "idle;click:@option:Menus;idle;click:@Actions;idle;hover:@menuitem:Invite users;wait:250;move:@menuitem:Profile;wait:20;expect:menuitem \"Email\""
		}
		{
			id: "PT-032"
			rule: "Hover-only content is also reachable by keyboard focus and is dismissable"
			steps: "idle;a11y:focus|@button:Add;idle;expect:tooltip \"Add an item\";key:esc;idle;expect-not:tooltip \"Add an item\""
		}
		{
			id: "PT-033"
			rule: "Hover does not change layout: hover-revealed controls do not make the pointer oscillate in and out"
			manual: "In the Lists page or any list with a control that appears on hover, move the pointer slowly across the row edge where the control appears. The row must not flicker or shift."
		}
		{
			id: "PT-034"
			rule: "Hover is idempotent when an element is rebuilt with the same key under the pointer (no leave and enter pair)"
			app: "pt-001"
			steps: $"($LAB)hover:@Stable;idle;key:t;key:t;idle;expect:Stable enters: 1"
		}
		{
			id: "PT-040"
			rule: "On macOS, buttons and links use the arrow cursor; the pointing hand is only for links"
			app: "pt-001"
			steps: $"($LAB)hover:@Plain;idle;expect-cursor:default;hover:@Docs link;idle;expect-cursor:pointer"
		}
		{
			id: "PT-041"
			rule: "Text and selectable text use the I-beam"
			steps: $"($GALLERY)hover:@textbox:Name;idle;expect-cursor:text"
		}
		{
			id: "PT-042"
			rule: "Resize cursors match the edge: ew/ns for splitters, diagonal for corners; the cursor changes where the splitter grab zone starts"
			app: "pt-001"
			steps: $"($LAB)hover:@Split;idle;expect-cursor:resize_ew"
			needs: "dui has no splitter widget; the probe sets the cursor by hand. Corner and ns variants are not covered"
		}
		{
			id: "PT-043"
			rule: "Draggable surfaces show open hand on hover and closed hand while dragging"
			app: "pt-001"
			steps: $"($LAB)hover:@Drag src;idle;expect-cursor:grab;press:@Drag src;move:@Drop here;idle;expect-cursor:grabbing;release"
			needs: "copy, move and link badge cursors are not in dui's Cursor enum"
		}
		{
			id: "PT-044"
			rule: "A drop forbidden at the pointer shows the not-allowed cursor"
			app: "pt-001"
			steps: $"($LAB)press:@Drag src;move:@No drop;idle;expect-cursor:not_allowed;release"
		}
		{
			id: "PT-045"
			rule: "Crosshair is used for canvas and pick tools; zoom-in and zoom-out shapes for zoom tools"
			app: "pt-001"
			steps: $"($LAB)hover:@Canvas;idle;expect-cursor:crosshair"
			needs: "dui's Cursor enum has no crosshair or zoom cursors"
		}
		{
			id: "PT-046"
			rule: "Cursor is set from the hit-tested element, resolved up the ancestor chain; a child with none inherits its parent's"
			app: "pt-001"
			steps: $"($LAB)hover:@Cursor child;idle;expect-cursor:pointer"
		}
		{
			id: "PT-047"
			rule: "The cursor stays as chosen while a button is down: dragging a splitter keeps the resize cursor outside the handle"
			app: "pt-001"
			steps: $"($LAB)press:@Split;move:600,800;idle;expect-cursor:resize_ew;release"
		}
		{
			id: "PT-048"
			rule: "The cursor is restored to the arrow when the pointer leaves the element, the window, or when the element disappears under it"
			app: "pt-001"
			steps: $"($LAB)hover:@Docs link;idle;expect-cursor:pointer;move:@Plain;idle;expect-cursor:default;hover:@Docs link;idle;leave;idle;expect-cursor:default"
			needs: "uses the proposed leave step"
		}
		{
			id: "PT-049"
			rule: "The cursor updates on scroll, layout change and overlay open without a mouse move"
			app: "pt-001"
			steps: $"($LAB)move:440,100;idle;expect-cursor:pointer;wheel:440,100|-120;idle;expect-cursor:default"
		}
		{
			id: "PT-050"
			rule: "A cursor set while the window is inactive and unhovered does not leak outside it; cursor rects stay correct for a non-key window"
			app: "pt-001"
			steps: $"($LAB)window:blur;hover:@Docs link;idle;expect-cursor:pointer;leave;idle;expect-cursor:default;window:focus"
		}
		{
			id: "PT-051"
			rule: "Cursor hides while typing and returns on mouse move (a system option for text editing)"
			steps: $"($GALLERY)click:@textbox:Name;type:abc;idle;expect-pointer:hidden;move:500,500;idle;expect-pointer:shown"
			needs: "needs the macOS option that hides the pointer while typing to be on"
		}
		{
			id: "PT-052"
			rule: "The system cursor size and accessibility cursor scale are respected; custom image cursors have correct hotspots and Retina variants"
			manual: "Turn on the large pointer in System Settings > Accessibility > Display and check the arrow and I-beam grow. Then check that a custom image cursor's tip lines up with what it points at on a Retina display."
		}
		{
			id: "PT-053"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: the pointing hand is the conventional link cursor and buttons are arrows; the toolkit exposes the platform default via a role"
			app: "pt-001"
			steps: $"platform:windows;($LAB)hover:@Docs link;idle;expect-cursor:pointer;hover:@Plain;idle;expect-cursor:default"
		}
		{
			id: "PT-060"
			rule: "After a press, move and release keep going to the pressed element even when the pointer leaves it; the release outside the window ends the press"
			manual: "Conflicts with PT-070, which wins: as on native macOS, a pressed button is no longer held once the pointer leaves it. Press a button, drag off it, check move and release still go to it (no hover elsewhere) and the release outside is no click."
		}
		{
			id: "PT-061"
			rule: "Dragging outside the window continues to report positions, also beyond the screen edges"
			app: "pt-001"
			steps: $"($LAB)drag:@Cap A>-40,-500;idle;expect:Pointer: -40,-500"
		}
		{
			id: "PT-062"
			rule: "A release outside the window still produces a drop report once (dropped nowhere) with a position; Escape-cancelled drops do not"
			app: "pt-001"
			steps: $"($LAB)drag:@Drag src>-40,-500;idle;expect:nowhere drops: 1;dragesc:@Drag src>-40,-500;idle;expect:nowhere drops: 1"
		}
		{
			id: "PT-063"
			rule: "A press of a source that is no longer built goes on: its copy follows and drops where it is released"
			app: "pt-001"
			steps: $"($LAB)press:@Gone src;key:g;move:@Drop here;release;idle;expect:Drop here drops: 1"
		}
		{
			id: "PT-064"
			rule: "A release that arrives with no preceding mouse move in the frame still clicks the pressed element once, even if the window loses focus right after"
			app: "pt-001"
			steps: $"($LAB)hover:@Cap A;wait:100;press:@Cap A;release;window:blur;idle;expect:Cap A: clicks 1"
		}
		{
			id: "PT-065"
			rule: "Press of an element removed before its release produces a release (cleanup) but no click on the replacement"
			app: "pt-001"
			steps: $"($LAB)press:@Vanish;key:v;release;idle;expect:Replacement: clicks 0"
		}
		{
			id: "PT-066"
			rule: "The system cancelling a press ends it with a canceled release, no click; the next press clicks as usual"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;pointer-cancel;idle;expect:Cap A: clicks 0;click:@Cap A;idle;expect:Cap A: clicks 1"
			needs: "uses the proposed pointer-cancel step"
		}
		{
			id: "PT-067"
			rule: "Window losing focus during a drag cancels the drag without dropping; the next drag works normally"
			app: "pt-001"
			steps: $"($LAB)press:@Drag src;move:@Drop here;window:blur;release;window:focus;idle;expect:Drop here drops: 0;drag:@Drag src>@Drop here;idle;expect:Drop here drops: 1"
		}
		{
			id: "PT-068"
			rule: "Window losing focus while dragging a scrollbar thumb releases the thumb"
			app: "pt-001"
			steps: $"($LAB)move:534,50;wait:300;press:534,50;move:534,120;idle;window:blur;move:534,40;release;idle;expect-visible:@Row 20"
		}
		{
			id: "PT-069"
			rule: "Press in one element then release over a different element: the click goes to neither; presses never click the element released on"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;move:@Cap B;release;idle;expect:Cap A: clicks 0;expect:Cap B: clicks 0"
		}
		{
			id: "PT-070"
			rule: "Pressing, moving off the element and back on within the same press re-arms the pressed look"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;move:-40,-40;idle;expect-not-state:@Cap A|armed;move:@Cap A;idle;expect-state:@Cap A|armed;release"
		}
		{
			id: "PT-071"
			rule: "Activation is on the up event, and can be aborted by moving off before release"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;idle;expect:Cap A: clicks 0;move:-40,-40;release;idle;expect:Cap A: clicks 0;click:@Cap A;idle;expect:Cap A: clicks 1"
		}
		{
			id: "PT-072"
			rule: "Text selection does not start as a side effect of a press-and-drag from a non-text control"
			app: "pt-001"
			steps: $"($LAB)drag:@Plain>@Paragraph text;idle;expect-sel:@Paragraph text|none"
		}
		{
			id: "PT-073"
			rule: "Modifier keys are read at the event they apply to; a drag's copy or move operation follows the live modifier state each move"
			manual: "Drag a list item and hold Option during the drag: the cursor should show copy. Release Option mid-drag: it should switch back to move. Then drop and check the list."
		}
		{
			id: "PT-074"
			rule: "A mouse button released while the app is unresponsive is not lost: double-click timing uses the event's timestamp"
			manual: "Click a button twice quickly while the app is busy (for example a slow page load). Both clicks must register, and a double-click should count as one."
		}
		{
			id: "PT-075"
			rule: "Pen, touch and mouse events carry device type and pressure; mouse pressure is 0.5 while down; pen pressure changes emit events without a move"
			manual: "With a pen tablet, press lightly and then harder without moving. The app should show pressure changes and the pen device type."
		}
		{
			id: "PT-076"
			rule: "Stylus eraser and barrel buttons map to secondary and middle buttons predictably"
			manual: "With a stylus that has an eraser end and a barrel button, press each over a button. The eraser should act like the secondary button and the barrel like the middle."
		}
		{
			id: "PT-077"
			rule: "Dragging a window's own controls works with the pointer far off the control axis; a slider keeps tracking horizontally even 500 px above"
			app: "pt-001"
			steps: $"($LAB)press:@Slide;move:500,300;idle;expect:Slide value: 83;release"
		}
		{
			id: "PT-080"
			rule: "Click count uses the system double-click interval and distance, not a hard-coded value"
			app: "pt-001"
			steps: $"($LAB)dbl:@Dbl A;idle;expect:Dbl A: clicks 2, double 1;click:@Dbl B;wait:700;click:@Dbl B;idle;expect:Dbl B: clicks 2, double 0"
		}
		{
			id: "PT-081"
			rule: "Default when the system gives nothing: 500 ms and 5 px on each axis"
			app: "pt-001"
			steps: $"($LAB)click:@Dbl A;wait:400;click:@Dbl A;idle;expect:Dbl A: clicks 2, double 1;click:@Dbl B;wait:480;click:@Dbl B;idle;expect:Dbl B: clicks 2, double 0;click:200,540;click:204,540;idle;expect:Dbl B: clicks 4, double 1"
		}
		{
			id: "PT-082"
			rule: "The count resets to 1 when the button differs from the last press, or the time or distance exceeds the limit"
			app: "pt-001"
			steps: $"($LAB)click:@Dbl A;rclick:@Dbl A;click:@Dbl A;idle;expect:Dbl A: clicks 2, double 0, right 1"
		}
		{
			id: "PT-083"
			rule: "Click count is per element: a click then a click on another element is not a double click"
			app: "pt-001"
			steps: $"($LAB)click:@Dbl A;click:@Dbl B;idle;expect:Dbl B: clicks 1, double 0;expect:Dbl A: clicks 1, double 0"
		}
		{
			id: "PT-084"
			rule: "Two handlers in the same focusable element count separately; the element pressed is the innermost one"
			app: "pt-001"
			steps: $"($LAB)dbl:@Inner;idle;expect:Inner: clicks 2, double 1;expect:Outer: clicks 0, double 0"
		}
		{
			id: "PT-085"
			rule: "A press taken by the scrollbar belongs to no element: content, bar, content in a row is not a double click"
			app: "pt-001"
			steps: $"($LAB)click:@Row 2;idle;click:534,60;idle;click:@Row 2;idle;expect:Row 2: clicks 2, double 0"
		}
		{
			id: "PT-086"
			rule: "A release carries its press's count even if another button was pressed in between"
			app: "pt-001"
			steps: $"($LAB)press:@Cap A;rclick:@Cap A;release;idle;expect:Cap A: clicks 1, double 0, right 1"
		}
		{
			id: "PT-087"
			rule: "Left, right and middle count independently; a right double click reports 2"
			app: "pt-001"
			steps: $"($LAB)rclick:@Dbl A;rclick:@Dbl A;idle;expect:Dbl A: clicks 0, double 0, right 2, count 2"
		}
		{
			id: "PT-088"
			rule: "Triple click and beyond keep counting; there is no cap at 2"
			app: "pt-001"
			steps: $"($LAB)tpl:@Dbl A;click:@Dbl A;idle;expect:Dbl A: clicks 4, double 1, right 0, count 4"
		}
		{
			id: "PT-089"
			rule: "Ctrl+left click on macOS is a secondary click, with no left-button click also fired"
			app: "pt-001"
			steps: $"($LAB)hold:ctrl;click:@Dbl A;hold:;idle;expect:Dbl A: clicks 0, double 0, right 1"
		}
		{
			id: "PT-090"
			rule: "Two-finger tap and the secondary-click trackpad setting arrive as a secondary click"
			manual: "In System Settings > Trackpad, set secondary click to two-finger tap, then bottom-right corner, then bottom-left corner. Each should open the context menu of a right-click area, and the app should get no separate gesture."
		}
		{
			id: "PT-091"
			rule: "Context menu opens on mouse down for right-click on mac, and is not opened twice by down and up"
			steps: "idle;click:@option:Menus;idle;rclick:@Right click area;wait:50;expect:menuitem \"Reload\""
		}
		{
			id: "PT-093"
			rule: "Middle click is delivered as a distinct button and does not fire primary click handlers"
			app: "pt-001"
			steps: $"($LAB)mclick:@Mid A;idle;expect:Mid A middle: 1;expect:Mid A: clicks 0"
		}
		{
			id: "PT-094"
			rule: "Mouse back and forward side buttons (buttons 4 and 5) are delivered as such and map to navigation back and forward"
			app: "pt-001"
			steps: $"($LAB)bclick:4|@Fwd A;idle;expect:Fwd A back 1"
			needs: "dui's Mouse_Button has no back or forward button, so the app cannot receive them"
		}
		{
			id: "PT-095"
			rule: "Further buttons (5 and up) are reported with their button number, not folded into primary"
			app: "pt-001"
			steps: $"($LAB)bclick:5|@Fwd A;idle;expect:Fwd A button 5: 1;expect:Fwd A: clicks 0"
			needs: "dui's Mouse_Button has no button number for buttons above 3"
		}
		{
			id: "PT-096"
			rule: "Force click on a mac trackpad (pressure stage 2) is a distinct event; a plain click is not delayed by it"
			manual: "On a Force Touch trackpad, force-click a button. The app should get a force event and the plain click should not wait for it."
		}
		{
			id: "PT-097"
			rule: "Force-touch look-up is passed to apps that implement it and ignored otherwise without a stray selection"
			manual: "Force-click a word in a paragraph. Look Up should show for the system dictionary, and no stray selection should appear in a plain text area."
		}
		{
			id: "PT-098"
			rule: "Modifier-click variants (Shift, Cmd, Option) are reported with the click so lists can extend the selection"
			steps: "idle;click:@option:Lists;idle;click:@option:Banana;sclick:@option:Mango;idle;expect:option \"Banana\" selected;expect:option \"Mango\" focused selected"
			needs: "the Fruits listbox in the gallery is single-select; dui's listbox has no multi-select"
		}
		{
			id: "PT-099"
			rule: "Cmd+click on a link whose pressed element is gone by release still delivers the release to the correct handler"
			app: "pt-001"
			steps: $"($LAB)hold:cmd;click:@Docs link;hold:;idle;expect:Docs link: clicks 1;hold:cmd;press:@Vanish;key:v;release;hold:;idle;expect:Replacement: clicks 0"
		}
		{
			id: "PT-100"
			rule: "A key Enter or Space press on an element clicks it once; the release's Shift is not applied to the keyboard click"
			app: "pt-001"
			steps: $"($LAB)a11y:focus|@button:Keyed;key:enter;idle;expect:Keyed clicks: 1;key:space;idle;expect:Keyed clicks: 2"
		}
		{
			id: "PT-101"
			rule: "Long-press fires after a threshold of about 500 ms without moving; it cancels the click"
			app: "pt-001"
			steps: $"($LAB)press:@Long A;wait:700;release;idle;expect:Long A: clicks 0;expect:Long A long press: 1"
			needs: "dui has no long-press callback, so the app cannot report one"
		}
		{
			id: "PT-102"
			rule: "Long press has an accessible alternative; it is not the only way to trigger the action"
			app: "pt-001"
			steps: $"($LAB)a11y:press|@Long A;idle;expect:Long A: clicks 1"
		}
		{
			id: "PT-110"
			rule: "Clicking in a background window activates it; by default the activating click does not act on content"
			manual: "With two windows open, click a button in the background window. It should only activate the window; the button must not fire."
		}
		{
			id: "PT-111"
			rule: "Elements that act on first click: window controls, titlebar drag, toolbar buttons, segmented tabs and sidebars; elements that must not: destructive buttons, list rows"
			manual: "Activate another app, then click each kind of control in this window once: toolbar buttons and sidebar items act at once; destructive buttons and list rows only activate the window."
		}
	]
}
