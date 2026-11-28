# PT-112..PT-221: first click, drags, wheel and trackpad, scroll keys and scroll into view.

export def items [] {
	[
		{
			id: "PT-112"
			rule: "Mouse-down in an inactive window that is dragged (click and drag a non-active window background) moves the window or starts drag without raising when Cmd is held."
			manual: "Make another window active, then Cmd-drag the background of this one. The window moves (or the drag starts) and does not come to the front."
		}
		{
			id: "PT-113"
			rule: "A first click that is swallowed also swallows its release and subsequent drag; it does not produce a stray click on mouse-up."
			manual: "In an inactive window, press a button, drag it off and release. Nothing is clicked on release, and the swallowed first click does not act on the drag either."
		}
		{
			id: "PT-114"
			rule: "Context-menu and scroll events reach an inactive window without activating it (scroll over a background window scrolls it)."
			app: "pt-112-scroll"
			steps: "idle;window:blur;wheel:@Scroll B|-120;idle;expect-offset:@Scroll B|*,120"
		}
		{
			id: "PT-115"
			rule: "Hover and tooltips work in an inactive window; tooltips show for an inactive window on mac only for items that opt in (tooltips need not show)."
			manual: "Click another app window so this one is inactive, then hover the Add icon button on the gallery Buttons page. Hover must still work; a tooltip may or may not show on mac, as the rule allows."
		}
		{
			id: "PT-116"
			rule: "Inactive windows draw controls in an inactive style (dimmed selection, grey controls) that returns on activation."
			manual: "Click another app window so this one is inactive. Its selection, focus ring, buttons and checkboxes draw in the inactive grey style, and return to normal when you click back in."
		}
		{
			id: "PT-120"
			rule: "A press becomes a drag only after movement beyond a threshold (about 3-5 DIPs mouse, larger for touch ~10); before that the gesture is still a click."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Item A^+20>@button:Item A^+22;idle;expect:Clicked A: 1;expect-not:Dropped Item A;drag:@button:Item A^+20>@group:Drop zone;idle;expect:Dropped Item A: move;expect:Clicked A: 1"
		}
		{
			id: "PT-121"
			rule: "A press that drags beyond the threshold is no click on release."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Item A^+20>@group:Drop zone;idle;expect:Dropped Item A: move;expect:Clicked A: 0"
		}
		{
			id: "PT-122"
			rule: "A press on a control that only takes clicks inside a draggable parent drags the parent once the pointer moves, and clicks the control if it does not move; controls that take moves (text input, slider) keep them."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Fav>@group:Drop zone;idle;expect:Dropped Card: move;expect:Fav clicks: 0;click:@button:Fav;idle;expect:Fav clicks: 1;click:@textbox:Title;paste:hello world;drag:@textbox:Title^+5>@textbox:Title~-5;idle;expect-sel:@textbox:Title|0,11"
		}
		{
			id: "PT-123"
			rule: "A drag source that declines (returns nil) keeps the button's click even with some movement."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Locked item^+20>@button:Locked item^+60;idle;expect:Clicked locked: 1"
		}
		{
			id: "PT-124"
			rule: "Escape cancels a drag: it drops nowhere, reports no \"missed\" event, undoes any preview, and the following release does not click."
			app: "pt-112-drag"
			steps: "idle;press:@button:Item A^+20;move:@button:Item A^+60;move:@group:Drop zone;key:esc;move:@group:Drop zone;move:@button:Item A^+20;release;idle;expect:Dropped: nothing yet;expect:Clicked A: 0"
		}
		{
			id: "PT-125"
			rule: "A system-cancelled drag ends no drop, reports canceled so the gesture undoes what it previewed, and a draggable goes back where it started."
			app: "pt-112-drag"
			steps: "idle;press:@button:Item A^+20;move:@button:Item A^+60;move:@group:Drop zone;window:blur;move:@group:Drop zone;window:focus;release;idle;expect:Dropped: nothing yet"
		}
		{
			id: "PT-126"
			rule: "Drag-to-reorder shows a gap or insertion line while hovering, and the other rows animate out of the way; releasing in the same spot as the start does not reorder."
			app: "pt-112-drag"
			steps: "idle;press:@group:Alpha;move:@group:Gamma;idle;expect-at:@group:Beta|*,92;expect-at:@group:Gamma|*,128;release;idle;expect:Order: Beta Gamma Alpha;press:@group:Gamma;move:@group:Gamma;release;idle;expect:Moves: 1"
		}
		{
			id: "PT-127"
			rule: "Every drag-only operation has a single-pointer alternative (buttons, menu, keyboard) (WCAG 2.5.7), and path-based or multipoint gestures (pinch, swipe) have a simple alternative (2.5.1)."
			steps: "idle;click:@option:Todo;idle;expect:Move up;expect:Move down"
			needs: "The Todo page has no Move up or Move down buttons, so a drag-only reorder has no single-pointer alternative"
		}
		{
			id: "PT-128"
			rule: "Draggable that throws uses release velocity (fling) to settle on snap points; bounds clamp it; catching it mid-motion picks it up from where it is."
			app: "pt-112-drag"
			steps: "idle;drag:@group:Pager^+20>@group:Pager^+220;idle;expect:Page 2"
		}
		{
			id: "PT-129"
			rule: "Axis lock: a touch or trackpad pan keeps to the axis it first went and to the container scrolling that way (list across inside list down takes only what goes across)."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Inner 2;pan-by:-30|-4;pan-by:-30|-4;pan-by:-30|-4;pan-end:0|0;idle;expect-offset:@Outer|30..200,0;expect-offset:@Inner|0,0"
		}
		{
			id: "PT-130"
			rule: "Slider/scrollbar/splitter drags use pointer position relative to the grab offset (the thumb does not jump to the centre on press)."
			app: "pt-112-scroll"
			steps: "idle;press:@slider:Level^+10;release;idle;expect-num:@Level|0,100,0;press:@slider:Level^+10;move:@slider:Level^+40;release;idle;expect-num:@Level|0,100,>0"
		}
		{
			id: "PT-131"
			rule: "Drag with Alt/Option held toggles copy; the cursor badge updates live when the key changes mid-drag without a mouse move."
			app: "pt-112-drag"
			steps: "idle;press:@button:Item A^+20;move:@group:Drop zone;hold:alt;wait:100;expect:Operation: copy;hold:;wait:100;expect:Operation: move;release"
		}
		{
			id: "PT-132"
			rule: "Drag selection (marquee/range) over rows chooses the rows between press and pointer, and keeps working when frames are slow (moves and release between frames)."
			app: "pt-112-scroll"
			steps: "idle;press:@option:Pick 1;move:@option:Pick 3;release;idle;expect-state:@option:Pick 1|selected;expect-state:@option:Pick 3|selected"
			needs: "dui has no drag selection for lists; rows have no selection state"
		}
		{
			id: "PT-133"
			rule: "Drag selection scrolls the container when held beyond the edge, faster the farther out, and continues to choose rows even when the pressed row scrolls out of view."
			app: "pt-112-scroll"
			steps: "idle;press:@option:Pick 1;move:@Pick list~-30;wait:900;expect-offset:@Pick list|*,1..999;release;idle;expect-state:@option:Pick 20|selected"
		}
		{
			id: "PT-134"
			rule: "In a list shorter than the auto-scroll zones, the drag below the middle scrolls down and above scrolls up."
			app: "pt-112-scroll"
			steps: "idle;press:@option:Short 1;move:@Short pick~-30;wait:400;expect-offset:@Short pick|*,1..999;move:@Short pick^+30;wait:400;expect-offset:@Short pick|*,0..119;release"
		}
		{
			id: "PT-140"
			rule: "The innermost element under the pointer that accepts the value's type receives the drop; a target nested in another taking other types does not block it."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Item A^+20>@group:Inner zone;idle;expect:Inner got Item A;expect-not:Outer got;drag:@button:Note^+20>@group:Inner zone;idle;expect:Outer got Note"
		}
		{
			id: "PT-141"
			rule: "One target takes values of several types; a reordering list or grid also takes other kinds of drops."
			app: "pt-112-drag"
			steps: "idle;drag:@button:Item A^+20>@group:Multi zone;idle;expect:Multi got Item A;drag:@button:Chip^+20>@group:Multi zone;idle;expect:Multi got Chip;drag:@button:Chip^+20>@group:Reorder list;idle;expect:Reorder got Chip"
		}
		{
			id: "PT-142"
			rule: "A drag image (translucent copy of the source) follows the pointer; for several items it shows a count badge; an alternative label shows beside the pointer instead of covering the target and flips away near window edges."
			manual: "Select three rows and drag them: a translucent copy follows the pointer with a count badge (3). Drag one item near the right screen edge: its alternative label sits beside the pointer and flips to the other side."
		}
		{
			id: "PT-143"
			rule: "RTL labels draw within their own box, not at the right of the wrap width."
			manual: "Drag an item whose label is Arabic text. Its drag label draws inside its own box, not pushed to the far edge of the wrap width."
		}
		{
			id: "PT-144"
			rule: "Drop targets show feedback while a valid payload is over them (highlight or insertion line) and none for invalid; feedback is cleared on leave, cancel and drop."
			app: "pt-112-drag"
			steps: "idle;press:@button:Item A^+20;move:@group:Drop zone;wait:100;expect:Over: yes;move:@button:Locked item;wait:100;expect:Over: no;move:@group:Drop zone;release;idle;expect:Dropped Item A: move;expect:Over: no;press:@button:Note^+20;move:@group:Drop zone;wait:100;expect:Over: no;release"
		}
		{
			id: "PT-145"
			rule: "Drop feedback and acceptance are decided by the payload type before the drop, using type-only checks (not reading file contents) until drop."
			manual: "Drag a file from Finder over a drop target that takes only text: no feedback shows and the file is not read. Over a target that takes files, feedback shows before the drop without reading the file."
		}
		{
			id: "PT-146"
			rule: "Drags from this app to other apps and the Finder: files (file URLs), text, images and URLs are published as OS pasteboard types; the drag image appears and the receiving app gets the data on drop (lazy file promises where the data is expensive)."
			manual: "Drag an item from the app into Finder: a file appears. Drag text into TextEdit: the text is inserted. A large item starts dragging without delay, its data promised until the drop."
		}
		{
			id: "PT-147"
			rule: "Drags in from Finder and other apps: files, text, URLs, images are accepted with the right operation (copy, link, move) and the exact drop position."
			manual: "Drag a file, a text selection, an image and a link from Finder or Safari onto a drop target. Each is accepted with the operation shown (copy, link or move) and lands at the drop position."
		}
		{
			id: "PT-148"
			rule: "Dropping files on the Dock icon or the app window opens them; multiple files arrive as one event in order."
			manual: "Select two files in Finder and drop them on the app icon in the Dock, then drop them on the window. The app opens them once, as one event, in the selected order."
		}
		{
			id: "PT-149"
			rule: "Drag in/out works across windows of the app, and across Spaces/fullscreen with the system's edge delay; the drag session survives the main window losing focus."
			manual: "Drag an item from one window of the app to another window, then to a fullscreen Space (pausing at the screen edge). The drag continues and drops in both cases."
		}
		{
			id: "PT-150"
			rule: "Spring-loading: hovering a drag over a button/tab/folder for about 0.7-1 s activates it (tab switch, folder open); moving away cancels; it is not triggered by a drag that passes through."
			app: "pt-112-drag"
			steps: "idle;press:@button:Item A^+20;move:@tab:Third;wait:100;move:@tab:Second;wait:1000;expect:tab \"Second\" selected;expect-not:tab \"Third\" selected;release"
			needs: "dui has no spring-loading: a tab does not activate on drag hover"
		}
		{
			id: "PT-151"
			rule: "Auto-scroll: a drag held near a scroll container's top/bottom/left/right edge scrolls it, faster nearer the edge, stops on leave or end, and uses a hot-zone inset (~20-40 px) not the whole container."
			app: "pt-112-scroll"
			steps: "idle;press:@group:Long 1;move:@Long list;wait:600;expect-offset:@Long list|*,0;move:@Long list~-30;wait:600;expect-offset:@Long list|*,1..999;release"
		}
		{
			id: "PT-152"
			rule: "Auto-scroll continues when the pointer is held still (time-based tick, not only on mouse move)."
			app: "pt-112-scroll"
			steps: "idle;press:@group:Long 1;move:@Long list~-30;wait:300;expect-offset:@Long list|*,1..999;wait:900;expect-offset:@Long list|*,40..999;release"
		}
		{
			id: "PT-153"
			rule: "Dragging over nested scroll areas auto-scrolls the innermost one under the pointer that can scroll in that direction."
			app: "pt-112-scroll"
			steps: "idle;press:@group:DO 1;move:@Drag inner~-30;wait:600;expect-offset:@Drag inner|*,1..999;expect-offset:@Drag outer|*,0;release"
		}
		{
			id: "PT-154"
			rule: "A drag that ends with the window's edge release or with a drop into nowhere shows the \"poof\"/returns animation on mac (drag image slides back on cancel)."
			manual: "Drag an item off the window into empty space and release. The drag image slides back to where it started (the macOS return animation) instead of vanishing."
		}
		{
			id: "PT-155"
			rule: "Undo reverts a drop (reorder, move) as a single step."
			app: "pt-112-drag"
			steps: "idle;press:@group:Alpha;move:@group:Gamma;release;idle;expect:Order: Beta Gamma Alpha;key:mod+z;idle;expect:Order: Alpha Beta Gamma"
			needs: "dui has no undo for drops; the app would need its own undo stack"
		}
		{
			id: "PT-156"
			rule: "Dropped content carries Option/Cmd modifiers to choose copy vs move vs alias per platform conventions (mac: Option copy, Cmd move); win/linux: Ctrl copy, Shift move, Alt link."
			app: "pt-112-drag"
			steps: "platform:mac;idle;hold:alt;drag:@button:Item A^+20>@group:Drop zone;hold:;idle;expect:Dropped Item A: copy;drag:@button:Item B^+20>@group:Drop zone;idle;expect:Dropped Item B: move"
		}
		{
			id: "PT-157"
			rule: "A drag selected multiple items together when pressed on an already-selected item, and drags only the item when pressed on an unselected one."
			app: "pt-112-drag"
			steps: "idle;click:@option:Pick 1;sclick:@option:Pick 2;drag:@option:Pick 1^+20>@group:Drop zone;idle;expect:Dropped 2 items;click:@option:Pick 3;drag:@option:Pick 1^+20>@group:Drop zone;idle;expect:Dropped Pick 1: move"
			needs: "dui has no multi-select list, so a drag cannot carry the selected set"
		}
		{
			id: "PT-158"
			rule: "A grid or list that reorders as it builds applies the order before the app's drop handler runs and still reports the drop."
			app: "pt-112-drag"
			steps: "idle;press:@group:Alpha;move:@group:Gamma;release;idle;expect:Order: Beta Gamma Alpha;expect:Moves: 1"
		}
		{
			id: "PT-159"
			rule: "Dropping text onto a text field inserts at the drop caret; dragging text out leaves it (move) or copies it (Option); drop feedback shows a caret."
			manual: "On the gallery Text page, drag a selected word onto the Scratch field. The text lands at the drop caret; Option-drag copies it and a plain drag moves it. The drop caret is visible while dragging."
		}
		{
			id: "PT-160"
			rule: "Window-title proxy icon drags (document files) and similar OS drag sources work (manual)."
			manual: "Drag the document proxy icon in the window title bar to Finder or another app. It drags the file."
		}
		{
			id: "PT-170"
			rule: "Trackpad and Magic Mouse scrolling (hasPreciseScrollingDeltas) uses the pixel deltas as-is; only line-based mouse wheels are multiplied by a line height (~40 DIPs, as browsers)."
			manual: "With a trackpad, scroll a little: content follows the fingers 1:1. With a notched mouse wheel, one notch scrolls about one line (~40 px). Conflicts with PT-182 and PT-219, which take wheel:|N as N px, so it can't be scripted."
		}
		{
			id: "PT-171"
			rule: "Scroll direction follows the system \"natural scrolling\" setting without re-inverting; the toolkit uses isDirectionInvertedFromDevice only for gestures that need it (swipe), not to flip scroll."
			manual: "In System Settings > Trackpad, turn Natural scrolling on, then off. Each time a two-finger swipe up moves the content the way the system says, with the app not flipping it."
		}
		{
			id: "PT-172"
			later: "Windows and Linux only; macOS turns Shift+wheel sideways itself"
			rule: "Shift+wheel scrolls horizontally on a vertical-only wheel (win/linux, and mac treats it so for mice); precise trackpad deltas already carry x."
			app: "pt-112-scroll"
			steps: "platform:windows;idle;hold:shift;wheel:@Board|-60;hold:;idle;expect-offset:@Board|60,0"
		}
		{
			id: "PT-173"
			rule: "The wheel is routed to the innermost scrollable under the pointer that can move in the delta direction, not the focused element."
			app: "pt-112-scroll"
			steps: "idle;click:@button:Outer 1;wheel:@Inner|-60;idle;expect-offset:@Inner|*,60;expect-offset:@Outer|*,0"
		}
		{
			id: "PT-174"
			rule: "Scrolling over an element whose handler leaves it goes on to the handler around it; scrolling happens only when no inner handler takes it."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Chart|-60;idle;expect-offset:@Chart host|*,60"
		}
		{
			id: "PT-175"
			rule: "Mouse wheel notches glide over a short ease-out (about 150 ms) and notches in a row add up; trackpads follow fingers with no added smoothing."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Scroll A|-24;wait:50;expect-offset:@Scroll A|*,1..23;idle;expect-offset:@Scroll A|*,24;wheel:@Scroll A|-24;wheel:@Scroll A|-24;idle;expect-offset:@Scroll A|*,72"
		}
		{
			id: "PT-176"
			rule: "The wheel glide is retargeted from the current position when the app scrolls programmatically (the app's scroll takes over from the notches on their way)."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Scroll A|-240;wait:40;click:@button:Jump to 500;idle;expect-offset:@Scroll A|*,500"
			needs: "dui has no programmatic scroll API, and the Jump to 500 button is missing"
		}
		{
			id: "PT-177"
			rule: "Reversing the wheel during a glide responds at once; the remaining travel does not absorb the turn."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Scroll A|-240;wait:40;wheel:@Scroll A|240;wait:120;expect-offset:@Scroll A|*,0..80;idle;expect-offset:@Scroll A|*,0"
		}
		{
			id: "PT-178"
			rule: "Reduced motion (system setting): a wheel notch scrolls immediately without a glide, and programmatic smooth scroll becomes instant."
			app: "pt-112-scroll"
			steps: "display:motion=reduce;idle;wheel:@Scroll A|-24;wait:30;expect-offset:@Scroll A|*,24"
		}
		{
			id: "PT-179"
			rule: "Momentum (inertia) events, NSEvent momentumPhase != none, reach the scroll handler flagged as momentum and are not treated as a new gesture."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Scroll A;pan-by:0|-30;pan-end:0|-900;wait:100;expect-offset:@Scroll A|*,31..999;idle;expect-offset:@Scroll A|*,200..999"
		}
		{
			id: "PT-180"
			rule: "Momentum stops when a finger touches the trackpad again (phase MayBegin/Began after momentum), and when content reaches an end it does not hand off to the parent."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Scroll A;pan-by:0|-30;pan-end:0|-900;wait:150;touch:@Scroll A;wait:300;expect-offset:@Scroll A|*,30..150;wait:500;expect-offset:@Scroll A|*,30..150"
		}
		{
			id: "PT-181"
			rule: "Scrolling uses latching: all events of one gesture (began to ended, and its momentum) go to the container that took the first one, even if the pointer moves over another during it."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Scroll A;pan-by:0|-20;move:@Scroll B;pan-by:0|-20;pan-end:0|0;idle;expect-offset:@Scroll A|*,40;expect-offset:@Scroll B|*,0"
		}
		{
			id: "PT-182"
			rule: "The latch expires after the gesture ends (or after a short wheel-idle time ~100-500 ms for non-phase wheels), after which a new scroll can pick a new target under the pointer."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Scroll A|-24;wheel:@Scroll B|-24;idle;expect-offset:@Scroll A|*,48;expect-offset:@Scroll B|*,0;wait:600;wheel:@Scroll B|-24;idle;expect-offset:@Scroll B|*,24"
		}
		{
			id: "PT-183"
			rule: "Scroll chaining: when the inner container is at its end in that direction and the gesture started at the end, the scroll passes to the parent; when the gesture started mid-range and arrived at the end, it is not chained within the same gesture (and momentum)."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Inner|-400;wheel:@Inner|-400;wheel:@Inner|-400;wheel:@Inner|-400;idle;expect-offset:@Inner|*,840;expect-offset:@Outer|*,0;wait:600;wheel:@Inner|-24;idle;expect-offset:@Outer|*,24"
			needs: "Outer scrolls only sideways in the test app, so a vertical chain into it cannot be seen; its y check passes trivially"
		}
		{
			id: "PT-184"
			rule: "`overscroll-behavior: contain` on a container stops chaining to the parent; `none` also disables overscroll effects and navigation swipes."
			app: "pt-112-scroll"
			steps: "idle;click:@checkbox:Contain overscroll;idle;wheel:@Inner|-1200;idle;wait:600;wheel:@Inner|-24;idle;expect-offset:@Outer|*,0"
			needs: "dui has no overscroll-behavior option, and the Contain overscroll checkbox is missing"
		}
		{
			id: "PT-185"
			rule: "Chaining uses the axis: a vertical-only inner scroller does not stop horizontal scrolls, which go to the parent."
			app: "pt-112-scroll"
			steps: "idle;hwheel:@Inner|-60;idle;expect-offset:@Outer|60,*;expect-offset:@Inner|*,0"
		}
		{
			id: "PT-186"
			rule: "A diagonal trackpad gesture scrolls both axes in a ScrollBoth container; in single-axis containers the cross-axis part is passed to the parent or dropped."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Board;pan-by:-40|-40;pan-end:0|0;idle;expect-offset:@Board|40,40;pan-start:@Vertical;pan-by:-40|-40;pan-end:0|0;idle;expect-offset:@Vertical|0,40"
		}
		{
			id: "PT-187"
			rule: "Elastic overscroll (rubber band) on mac at both ends of a scroll container that overflows, and also on non-overflowing ones in the system default (apps opt out) ; it springs back on release and follows the proportion of dragging."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;pan-start:@Bounce;pan-by:0|60;wait:50;expect-at:@Bounce 1|*,395..460;pan-end:0|0;wait:800;expect-at:@Bounce 1|*,389;pan-start:@Short bounce;pan-by:0|60;wait:50;expect-at:@Short row 1|*,395..460;pan-end:0|0;wait:800;expect-at:@Short row 1|*,389"
		}
		{
			id: "PT-188"
			rule: "Overscroll is damped (content follows the finger less and less) and springs back when lifted; with momentum it bounces once and settles."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;pan-start:@Bounce;pan-by:0|200;wait:50;expect-at:@Bounce 1|*,395..575;pan-end:0|0;wait:800;expect-at:@Bounce 1|*,389"
		}
		{
			id: "PT-189"
			rule: "Pull-to-refresh style actions fire when overscrolled past a threshold on release only."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;pan-start:@Bounce;pan-by:0|200;wait:50;expect-not:Refreshing;pan-end:0|0;idle;expect:Refreshing"
		}
		{
			id: "PT-190"
			rule: "Two-finger swipe sideways at the left/right end of content goes back/forward (when the system setting is on) only if the content did not take the scroll sideways; a swipe over content that scrolls down still goes back, over content that scrolls sideways stays a scroll."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;swipe:@Plain note|-200;idle;expect:Page: 2;swipe:@Board|-200;idle;expect-offset:@Board|200,*"
		}
		{
			id: "PT-191"
			rule: "Swipe back is tracked interactively (page follows fingers, completes past halfway or on velocity, springs back otherwise)."
			manual: "On a page with history, two-finger swipe back. The page follows the fingers, completes past halfway or on a fast flick, and springs back otherwise."
		}
		{
			id: "PT-192"
			rule: "Touch screens: a finger pans scrollable content past a slop distance; the press does not click, and a fling decays to a stop."
			app: "pt-112-scroll"
			steps: "idle;finger:@Touch 6>@Touch 1;idle;expect-offset:@Touch list|*,100..240;expect:Presses: 0"
		}
		{
			id: "PT-193"
			rule: "A finger landing on a fling stops it and taps nothing, but pans once it moves past slop; flicking repeatedly keeps the content going."
			app: "pt-112-scroll"
			steps: "idle;finger:@Touch 6>@Touch 1;wait:100;touch:@Touch 3;wait:50;expect:Presses: 0;idle;expect-offset:@Touch list|*,100..999"
		}
		{
			id: "PT-194"
			rule: "A fling survives a frame too soon after the last (time accumulates rather than ending the fling)."
			app: "pt-112-scroll"
			steps: "idle;finger:@Touch 6>@Touch 1;wait:16;expect-offset:@Touch list|*,1..999;idle;expect-offset:@Touch list|*,100..999"
			needs: "Frame timing cannot be driven from the step script; a unit test in tests/ covers it better"
		}
		{
			id: "PT-195"
			rule: "A touch on scrollable content presses only after a press delay without movement; a pan that starts sooner presses nothing."
			app: "pt-112-scroll"
			steps: "idle;finger-hold:@Touch 3|400;idle;expect:Presses: 1;finger:@Touch 6>@Touch 1;idle;expect:Presses: 1"
		}
		{
			id: "PT-196"
			rule: "Wheel and scroll events carry modifier keys; Ctrl/Cmd+wheel zooms where the app zooms (charts, maps, canvas), browsers' page zoom is not triggered by the toolkit unless asked."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;hold:cmd;wheel:@Chart|-24;hold:;idle;expect:Zoom: 110%"
		}
		{
			id: "PT-197"
			rule: "Scroll events delivered to an element that takes them (editor, chart) report whether they were consumed, so the container scrolls only if not."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;hold:cmd;wheel:@Chart|-24;hold:;idle;expect:Zoom: 110%;expect-offset:@Chart host|*,0"
		}
		{
			id: "PT-198"
			rule: "Scrolling does not drift: sub-pixel deltas accumulate across events instead of being rounded away each time (slow two-finger scrolls move)."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Scroll B;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-by:0|-0.4;pan-end:0|0;idle;expect-offset:@Scroll B|*,3.5..4.5"
		}
		{
			id: "PT-199"
			rule: "Scroll offsets are snapped to device pixels at draw time (crisp text) while keeping fractional state."
			app: "pt-112-scroll"
			steps: "idle;pan-start:@Scroll B;pan-by:0|-10.4;pan-end:0|0;idle;expect-offset:@Scroll B|*,10.3..10.5"
			needs: "Checks the fractional offset state only; the draw-time pixel snapping needs a visual check"
		}
		{
			id: "PT-200"
			rule: "Scroll speed is linear with the system setting \"Scrolling speed\" for mice, with acceleration applied by the OS and not doubled by the toolkit."
			manual: "In System Settings > Mouse, change Scrolling speed. Wheel scrolling of a list gets proportionally faster or slower, with no extra acceleration added by the app."
		}
		{
			id: "PT-201"
			rule: "Scrolling over a non-scrollable area passes to the nearest scrollable ancestor; with none, nothing happens (no bounce) and the window does not move."
			app: "pt-112-scroll"
			steps: "idle;wheel:@A 3|-24;idle;expect-offset:@Scroll A|*,24;wheel:@Plain note|-120;idle;expect-at:@heading:Scrolling|56,30"
		}
		{
			id: "PT-210"
			rule: "With nothing focused that takes the keys, Page Up/Down, Space/Shift+Space, Home/End and arrow keys scroll the container around the focus or under the pointer."
			app: "pt-112-scroll"
			steps: "idle;move:@Keys area;key:pagedown;idle;expect-offset:@Keys area|*,170..185;key:home;idle;key:space;idle;expect-offset:@Keys area|*,170..185;key:shift+space;idle;expect-offset:@Keys area|*,0..10;key:end;idle;expect-offset:@Keys area|*,1400"
		}
		{
			id: "PT-211"
			rule: "A focused element that takes those keys (text input, slider, list) gets them first; they only scroll when it declines."
			app: "pt-112-scroll"
			steps: "idle;click:@slider:Level;key:end;idle;expect:slider \"Level\" value=\"100\";expect-offset:@Slider area|*,0"
		}
		{
			id: "PT-212"
			rule: "Page step is about 87.5-90% of the viewport (keeps overlap of context); arrow step is about 40-50 DIPs; Home/End go to the extremes."
			app: "pt-112-scroll"
			steps: "idle;move:@Keys area;key:pagedown;idle;expect-offset:@Keys area|*,170..185;key:home;idle;key:down;idle;expect-offset:@Keys area|*,40..50;key:end;idle;expect-offset:@Keys area|*,1400;key:home;idle;expect-offset:@Keys area|*,0"
		}
		{
			id: "PT-213"
			rule: "Cmd+Up/Down jump to start and end on mac; Fn+arrows give Page and Home/End on laptops."
			app: "pt-112-scroll"
			steps: "platform:mac;idle;move:@Keys area;key:bottom;idle;expect-offset:@Keys area|*,1400;key:top;idle;expect-offset:@Keys area|*,0"
		}
		{
			id: "PT-214"
			rule: "Keyboard scrolls animate (short glide) unless reduced motion; repeated keys accumulate."
			app: "pt-112-scroll"
			steps: "idle;move:@Keys area;key:pagedown;wait:30;expect-offset:@Keys area|*,1..169;idle;expect-offset:@Keys area|*,170..185;key:home;idle;key:down;key:down;idle;expect-offset:@Keys area|*,80..100;display:motion=reduce;key:home;idle;key:pagedown;wait:30;expect-offset:@Keys area|*,170..185"
		}
		{
			id: "PT-215"
			rule: "Tab-focusing an element scrolls it into view in all scroll ancestors, minimally (nearest edge), and not at all if already visible."
			app: "pt-112-scroll"
			steps: "idle;click:@button:Item 1;repeat:6|key:tab;idle;expect-offset:@Tab list|*,16..30;key:shift+tab;idle;expect-offset:@Tab list|*,16..30"
		}
		{
			id: "PT-216"
			rule: "ScrollIntoView works through nested containers (inner first, then outer) and respects alignment options (start/center/end/nearest)."
			app: "pt-112-scroll"
			steps: "idle;click:@button:Outer 1;repeat:21|key:tab;idle;expect-visible:@button:Inner 20"
			needs: "No scroll-into-view API with start, center or end alignment; only the nearest-edge Tab case runs"
		}
		{
			id: "PT-217"
			rule: "Smooth scroll into view animates in nested containers and sideways, snaps when reduced motion is on, and can be retargeted."
			manual: "Conflicts with FO-071 and CO-025, which win: as in AppKit and browsers, a focus reveal jumps. In pt-112-scroll, check scroll_to with animate on nested and sideways scrollers glides, snaps with reduced motion and can be retargeted."
		}
		{
			id: "PT-218"
			rule: "Scroll-into-view accounts for sticky headers and scroll padding (scroll-padding-top) so the target does not end under a sticky element."
			app: "pt-112-scroll"
			steps: "idle;click:@button:Entry 1;repeat:10|key:tab;idle;expect-visible:@group:Sticky header;expect-visible:@button:Entry 11;repeat:8|key:shift+tab;idle;expect-visible:@button:Entry 3;expect-clear:@button:Entry 3|@group:Sticky header"
		}
		{
			id: "PT-219"
			rule: "ScrollToEnd/follow-the-end: a log follows new content only if the user was at the end, and stops following when the user scrolls up."
			app: "pt-112-scroll"
			steps: "idle;click:@button:Add line;idle;expect-offset:@Log|*,0;wheel:@Log|-1000;idle;click:@button:Add line;idle;expect-offset:@Log|*,280;wheel:@Log|24;idle;click:@button:Add line;idle;expect-offset:@Log|*,256"
			needs: "dui has no follow-the-end option for lists"
		}
		{
			id: "PT-220"
			rule: "Scroll position is kept per container by identity (key/place) across rebuilds and view navigation, and restored when going back."
			app: "pt-112-scroll"
			steps: "idle;wheel:@Pane|-120;idle;expect-offset:@Pane|*,120;click:@button:Show B;idle;click:@button:Show A;idle;expect-offset:@Pane|*,120"
		}
		{
			id: "PT-221"
			rule: "Scroll anchoring: when content above the viewport changes size (images load, rows inserted above), the visible content does not jump; no anchoring when the user is at the top or scroll offset is 0, and an anchor-opt-out exists."
			app: "pt-112-scroll"
			steps: "idle;expect-at:@group:Feed 1|*,429;click:@button:Insert above;idle;expect-at:@group:Feed 1|*,469;wheel:@Feed|-400;idle;expect-offset:@Feed|*,400;expect-at:@group:Feed 15|*,629;click:@button:Insert above;idle;expect-at:@group:Feed 15|*,629;expect-offset:@Feed|*,440"
			needs: "dui has no scroll anchor opt-out"
		}
	]
}
