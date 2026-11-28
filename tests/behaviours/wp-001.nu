# WP-001..WP-098: press semantics, buttons, links, checkboxes, radio groups, switches.
# Fixtures in apps/wp-001 hold widgets the gallery lacks (Hold, Vanish, Unavailable, toggles, links, radios).

const B = 'idle;click:@option:Buttons;idle;'
const F = 'idle;click:@option:Forms;idle;'
const M = 'idle;click:@option:Menus;idle;'
const O = 'idle;click:@option:Overlays;idle;'
const T = 'idle;click:@option:Todo;idle;'
const W = 'idle;'

export def items [] {
	[
		{
			id: "WP-001"
			rule: 'A button fires on pointer release only if the pointer is still over it; pressing alone never fires.'
			steps: ($B + 'press:@button:Primary;wait:300;expect:text "Clicked 0 times";release;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-002"
			rule: 'Dragging off a pressed widget cancels the press visually (pressed look removed) but keeps the capture; returning over it while still held re-arms it and releasing fires.'
			steps: ($B + 'press:@button:Primary;move:@button:Secondary;wait:100;expect-not-state:@button:Primary|held;move:@button:Primary;wait:100;expect-state:@button:Primary|held;release;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-003"
			rule: 'Releasing outside the widget after dragging off fires nothing and leaves no stuck pressed state.'
			steps: ($B + 'press:@button:Primary;move:@heading:Buttons;release;wait:100;expect:text "Clicked 0 times";expect-not-state:@button:Primary|held')
		}
		{
			id: "WP-005"
			rule: 'Only the primary button (left) presses a widget; right/middle press does not fire click and does not set pressed state.'
			steps: ($B + 'mclick:@button:Primary;wait:100;expect:text "Clicked 0 times";rclick:@button:Primary;wait:100;expect:text "Clicked 0 times"')
		}
		{
			id: "WP-006"
			rule: 'macOS: Ctrl+click on a widget is treated as secondary click (context menu), not a primary press.'
			steps: ($B + 'platform:mac;hold:ctrl;click:@button:Primary;wait:100;hold:;expect:text "Clicked 0 times";' + $M + 'hold:ctrl;click:@group:Right click area;hold:;wait:100;expect:menuitem "Reload"')
		}
		{
			id: "WP-007"
			rule: 'A second pointer (multi-touch) or second mouse button pressed while a press is in progress is ignored and does not cancel the first.'
			steps: ($B + 'press:@button:Primary;rclick:@button:Primary;release;wait:100;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-008"
			rule: 'Press state is entered on pointer down (not on first move), so the pressed look appears with zero latency.'
			steps: ($B + 'press:@button:Primary;wait:50;expect-state:@button:Primary|held;release;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-009"
			rule: 'Keyboard press: Space presses on keydown (pressed look) and fires on keyup; Enter fires on keydown.'
			steps: ($B + 'a11y:focus|@button:Primary;keydown:space;wait:50;expect-state:@button:Primary|held;expect:text "Clicked 0 times";keyup:space;wait:50;expect:text "Clicked 1 times";keydown:enter;wait:50;expect:text "Clicked 2 times";keyup:enter;wait:50;expect:text "Clicked 2 times"')
		}
		{
			id: "WP-010"
			rule: 'While Space is held on a button, releasing focus (blur) or pressing Escape cancels the press without firing.'
			steps: ($B + 'a11y:focus|@button:Primary;keydown:space;wait:50;key:esc;wait:50;expect-not-state:@button:Primary|held;keyup:space;wait:50;expect:text "Clicked 0 times";a11y:focus|@button:Primary;keydown:space;wait:50;key:tab;keyup:space;wait:50;expect:text "Clicked 0 times"')
		}
		{
			id: "WP-011"
			rule: 'Key auto-repeat of Space/Enter does not fire the button repeatedly (repeat events ignored).'
			steps: ($B + 'a11y:focus|@button:Primary;keydown:enter;keyrepeat:enter;keyrepeat:enter;keyup:enter;wait:50;expect:text "Clicked 1 times";keydown:space;keyrepeat:space;keyrepeat:space;keyup:space;wait:50;expect:text "Clicked 2 times"')
		}
		{
			id: "WP-012"
			rule: 'Space press with a modifier (Cmd/Ctrl/Alt) held does not activate the widget.'
			steps: ($B + 'a11y:focus|@button:Primary;key:mod+space;key:opt+space;key:ctrl+space;wait:50;expect:text "Clicked 0 times"')
		}
		{
			id: "WP-013"
			app: "wp-001"
			rule: 'A click is not fired if the widget is disabled between pointer down and pointer up; and a widget that disappears mid-press never fires.'
			steps: ($W + 'press:@button:Vanish;a11y:press|@button:Toggle disabled;wait:50;release;wait:50;expect:text "Vanish clicks 0";a11y:press|@button:Toggle disabled;wait:50;press:@button:Vanish;a11y:press|@button:Toggle hidden;wait:50;release;wait:50;expect:text "Vanish clicks 0";expect-not:button "Vanish"')
		}
		{
			id: "WP-014"
			rule: 'Press does not steal text selection: pressing a button never starts selecting surrounding text and never changes text selection or caret in a focused field unless the button is meant to.'
			steps: ($F + 'click:@checkbox:I agree to the terms;click:@textbox:Name;paste:Ada;key:mod+a;expect-sel:@textbox:Name|0,3;press:@button:Submit;wait:50;expect-sel:@textbox:Name|0,3;release;wait:50;expect-sel:@textbox:Name|0,3')
		}
		{
			id: "WP-015"
			rule: 'Pointer down on a widget moves focus to it only if the widget accepts mouse focus; macOS buttons do not take keyboard focus on click (Full Keyboard Access off) but do show focus ring from keyboard.'
			steps: ($B + 'platform:mac;display:full-keyboard-access=off;click:@button:Primary;wait:50;expect-not-state:@button:Primary|focused;a11y:focus|@button:Primary;wait:50;expect-state:@button:Primary|focus-visible')
		}
		{
			id: "WP-016"
			rule: 'Hover state is not applied during touch or pen taps (no sticky hover after a tap); hover is tied to real mouse movement.'
			manual: 'On a touch screen, tap Primary on the gallery Buttons page and lift the finger. No hover look may stay on the button; move a mouse over it and check the hover look appears.'
		}
		{
			id: "WP-017"
			rule: 'Hover is cleared when a modal overlay or menu opens over the widget even if the pointer has not moved, and re-evaluated when it closes.'
			steps: ($O + 'hover:@button:Edit profile;wait:100;expect-state:@button:Edit profile|hovered;a11y:focus|@button:Edit profile;key:enter;wait:100;expect:dialog "Edit profile" modal;expect-not-state:@button:Edit profile|hovered;key:esc;wait:100;expect-not:dialog "Edit profile";expect-state:@button:Edit profile|hovered')
		}
		{
			id: "WP-019"
			rule: 'Hover and press do not apply to disabled widgets; disabled widgets show no hover look and take no focus.'
			steps: ($B + 'hover:@button:Disabled;wait:100;expect-not-state:@button:Disabled|hovered;press:@button:Disabled;wait:50;expect-not-state:@button:Disabled|held;release;a11y:focus|@button:Disabled;wait:50;expect-not-state:@button:Disabled|focused;expect:text "Clicked 0 times"')
		}
		{
			id: "WP-020"
			rule: 'Double-click on a button fires two clicks (each press/release), not one; no implicit debouncing.'
			steps: ($B + 'dbl:@button:Primary;wait:100;expect:text "Clicked 2 times"')
		}
		{
			id: "WP-021"
			app: "wp-001"
			rule: 'Long press (hold about 500 ms) can fire a distinct long-press action and then suppresses the normal click on release.'
			needs: "dui has no long-press API; the Hold fixture needs a long-press handler once dui has one"
			steps: ($W + 'press:@button:Hold;wait:600;expect:text "Long press fired";release;wait:50;expect:text "Hold clicks 0"')
		}
		{
			id: "WP-022"
			app: "wp-001"
			rule: 'Press on a widget inside a scrolling container that starts scrolling (touch or trackpad drag past slop) cancels the press.'
			steps: ($W + 'press:@button:Inside;wait:50;wheel:@scrollarea:Scroller|-20;wait:100;move:@button:Inside;release;wait:50;expect:text "Inside clicks 0"')
		}
		{
			id: "WP-023"
			app: "wp-001"
			rule: 'Nested pressables: pressing an inner button does not also press the outer clickable row; click does not propagate to the parent unless asked.'
			steps: ($W + 'press:@button:Inner;wait:50;expect-not-state:@button:Row A|held;release;wait:50;expect:Inner clicks 1, row clicks 0')
		}
		{
			id: "WP-024"
			rule: 'Cursor is the arrow over buttons on macOS (not the pointing hand); the hand cursor is reserved for links.'
			steps: ($B + 'platform:mac;hover:@button:Primary;wait:50;expect-cursor:default')
		}
		{
			id: "WP-025"
			rule: 'First click on an inactive window both activates it and fires the control only if click-through is configured; default macOS: the first click just activates the window.'
			manual: 'Put another app in front, then click Hold in the wp-001 fixture window. The click must only activate the window: Hold clicks stays at 0. A second click fires it once.'
		}
		{
			id: "WP-026"
			rule: 'Drag threshold: a press that moves less than about 3-4 px is still a click; larger movement over a non-draggable widget does not fire click once it leaves.'
			steps: ($B + 'drag:@button:Primary^>@button:Primary^+2;wait:100;expect:text "Clicked 1 times";drag:@button:Primary>@button:Secondary;wait:100;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-027"
			rule: 'Space and Enter both activate a focused push button; Space on keyup, Enter on keydown.'
			steps: ($B + 'a11y:focus|@button:Primary;key:space;wait:50;expect:text "Clicked 1 times";key:enter;wait:50;expect:text "Clicked 2 times"')
		}
		{
			id: "WP-028"
			rule: 'A disabled button takes neither clicks nor keyboard focus (is removed from Tab order).'
			steps: ($B + 'click:@button:Disabled;wait:50;a11y:focus|@button:Disabled;wait:50;expect-not-state:@button:Disabled|focused;expect:text "Clicked 0 times";a11y:focus|@button:Delete;key:tab;wait:50;expect-not-state:@button:Disabled|focused')
		}
		{
			id: "WP-029"
			app: "wp-001"
			rule: 'Unavailable-but-focusable variant: an aria-disabled button stays focusable, reads as disabled, ignores activation, and keeps its tooltip.'
			steps: ($W + 'a11y:focus|@button:Unavailable;wait:50;expect-state:@button:Unavailable|focused;expect-state:@button:Unavailable|disabled;press:@button:Unavailable;wait:50;release;wait:50;expect:text "Unavailable clicks 0";hover:@button:Unavailable;wait:700;expect:tooltip "Needs a login"')
		}
		{
			id: "WP-030"
			rule: 'Hover on an enabled button shows a hover look distinct from pressed; pressed look is darker or inset than hover.'
			steps: ($B + 'hover:@button:Primary;wait:50;expect-state:@button:Primary|hovered;press:@button:Primary;wait:50;expect-state:@button:Primary|held;release;expect:text "Clicked 1 times"')
		}
		{
			id: "WP-031"
			rule: 'Disabled buttons are dimmed (about 40-50% opacity) and non-interactive; the label colour change is not the only cue (also contrast or opacity).'
			steps: ($B + 'expect-state:@button:Disabled|dimmed;expect-not-state:@button:Primary|dimmed')
		}
		{
			id: "WP-032"
			rule: 'Default button (Return key) is filled with accent colour; Enter activates it from anywhere in the window except where a focused control consumes Enter (multi-line text, another button, popup).'
			needs: "dui has no default button; the test takes Submit on the Forms page as the default"
			steps: ($F + 'click:@checkbox:I agree to the terms;click:@textarea:Bio;type:x;key:enter;wait:50;expect-not:Submitted;click:@textbox:Name;paste:Ada;key:enter;wait:50;expect:Submitted Ada')
		}
		{
			id: "WP-033"
			rule: 'A focused non-default button takes Enter itself; the window default-button shortcut does not also fire.'
			needs: "dui has no default button; the test takes Save changes in the Edit profile dialog as the default"
			steps: ($O + 'click:@button:Edit profile;wait:100;a11y:focus|@button:Cancel;key:enter;wait:100;expect-not:dialog "Edit profile";expect-not:Profile saved')
		}
		{
			id: "WP-035"
			rule: 'When the window is inactive, the default button loses accent fill (renders as plain) and regains it on activation.'
			manual: 'Open the gallery Forms page, tick I agree to the terms, and check the default button (Submit) has its accent fill. Switch to another app so the gallery window is inactive: Submit must lose its accent fill. Switch back and the fill must return.'
		}
		{
			id: "WP-036"
			rule: 'A focused button shows a focus ring only for keyboard-modality focus (focus-visible), not on mouse click.'
			steps: ($B + 'click:@button:Ghost;wait:50;expect-not-state:@button:Ghost|focus-visible;a11y:focus|@button:Ghost;wait:50;expect-state:@button:Ghost|focus-visible')
		}
		{
			id: "WP-037"
			rule: 'Option key held changes a button label or behaviour only when explicitly designed (e.g. Close to Close All); the label updates live while Option is pressed or released.'
			manual: 'Hold Option over a button whose design changes with Option (none in the gallery; make one in your app). Check the label changes while Option is held and reverts on release.'
		}
		{
			id: "WP-038"
			app: "wp-001"
			rule: 'Icon-only button has an accessible name (aria-label) and a tooltip with the same text.'
			steps: ($W + 'expect:button "Search";hover:@button:Search;wait:700;expect:tooltip "Search"')
		}
		{
			id: "WP-039"
			rule: 'Button label click equals button click (the whole bounds including padding is the hit area; minimum hit target 24x24 px, 44 pt on touch).'
			steps: ($B + 'click:@button:Ghost;wait:50;expect:text "Clicked 1 times";click:@button:Ghost^;wait:50;expect:text "Clicked 2 times"')
		}
		{
			id: "WP-040"
			rule: 'A button that triggers a menu or popup exposes aria-haspopup and aria-expanded state, toggling on open and close.'
			steps: ($M + 'click:@button:Actions;wait:100;expect-state:@button:Actions|expanded;expect-state:@button:Actions|haspopup;key:esc;wait:100;expect-not-state:@button:Actions|expanded;expect-state:@button:Actions|haspopup')
		}
		{
			id: "WP-041"
			app: "wp-001"
			rule: 'A busy or pending button ignores further activation while pending but keeps focus.'
			needs: "dui has no busy state; busy is a proposed expect-state word, and the Save fixture has no pending look"
			steps: ($W + 'a11y:focus|@button:Save;key:enter;wait:50;expect-state:@button:Save|busy;key:enter;wait:50;expect:text "Save clicks 1";expect-state:@button:Save|focused')
		}
		{
			id: "WP-042"
			rule: 'Activating a button via keyboard moves no focus; if the action removes the button, focus moves to a sensible neighbour rather than being lost.'
			steps: ($B + 'a11y:focus|@button:Primary;key:enter;wait:50;expect-state:@button:Primary|focused;expect:text "Clicked 1 times";' + $T + 'a11y:focus|@button:Remove Build the core;key:enter;wait:100;expect-not:Build the core;expect:focused')
		}
		{
			id: "WP-043"
			rule: 'Button inside a form: Enter in a text field triggers the form default button; Space in a field types a space.'
			needs: "dui has no default button; the test takes Submit on the Forms page as the form default"
			steps: ($F + 'click:@checkbox:I agree to the terms;click:@textbox:Name;type:Ada Lovelace;expect:value="Ada Lovelace";key:enter;wait:50;expect:Submitted Ada Lovelace')
		}
		{
			id: "WP-044"
			rule: 'Button press animation completes at least one frame even for very quick clicks so the pressed look is perceivable (min about 100 ms visible).'
			manual: 'Click Primary on the gallery Buttons page with a quick tap and check by eye that the pressed look stays visible for about 100 ms before it returns to normal.'
		}
		{
			id: "WP-045"
			app: "wp-001"
			rule: 'A toggle button exposes pressed state (aria-pressed), toggles on Space/Enter activation and on click-release.'
			needs: "dui exposes no pressed state on toggle buttons (aria-pressed); the Bold fixture is an icon button with selected"
			steps: ($W + 'click:@button:Bold;wait:50;expect-state:@button:Bold|pressed;expect:Bold true;a11y:focus|@button:Bold;key:space;wait:50;expect:Bold false;key:enter;wait:50;expect:Bold true;expect-state:@button:Bold|pressed')
		}
		{
			id: "WP-046"
			app: "wp-001"
			rule: 'Toggle button label must not change when state changes; state is shown by look only.'
			steps: ($W + 'click:@button:Bold;wait:50;expect:button "Bold";expect:Bold true;expect-not:button "Bold on";expect-not:button "Bold off"')
		}
		{
			id: "WP-047"
			app: "wp-001"
			rule: 'Toggle buttons in a group (e.g. bold and italic) are independent; radio-like toggle groups allow exactly one pressed.'
			steps: ($W + 'click:@button:Bold;click:@button:Italic;wait:50;expect:text "Bold true, italic true, underline true, align left";click:@button:Center;wait:50;expect:align center;click:@button:Right;wait:50;expect:align right')
		}
		{
			id: "WP-048"
			app: "wp-001"
			rule: 'A toggle button in a toolbar is part of the toolbar roving tabindex; arrows move focus and Space toggles.'
			steps: ($W + 'a11y:focus|@button:Bold;key:right;wait:50;expect-state:@button:Italic|focused;key:space;wait:50;expect:Bold false, italic true;key:left;wait:50;expect-state:@button:Bold|focused;key:space;wait:50;expect:Bold true, italic true')
		}
		{
			id: "WP-049"
			app: "wp-001"
			rule: 'Disabled toggle neither toggles nor takes focus, and keeps its current pressed look dimmed.'
			steps: ($W + 'click:@button:Underline;wait:50;expect:underline true;a11y:focus|@button:Underline;wait:50;expect-not-state:@button:Underline|focused;expect-state:@button:Underline|disabled;expect-state:@button:Underline|dimmed')
		}
		{
			id: "WP-050"
			app: "wp-001"
			rule: 'Icon-only toolbar buttons show no chrome until hover (macOS borderless style) and show pressed chrome while held.'
			needs: "the no-chrome look is visual only; the test checks the hovered and held states"
			steps: ($W + 'hover:@button:Bold;wait:100;expect-state:@button:Bold|hovered;press:@button:Bold;wait:50;expect-state:@button:Bold|held;release')
		}
		{
			id: "WP-051"
			app: "wp-001"
			rule: 'Split button: the primary part triggers the action, the arrow part opens the menu; Enter or Space on the focused primary does the action, Down opens the menu; each part hovers separately.'
			needs: "dui has no split button; Deploy and Deploy options are placeholder labels"
			steps: ($W + 'a11y:focus|@button:Deploy;key:enter;wait:50;expect:text "Deployed 1 times";a11y:focus|@button:Deploy options;key:down;wait:100;expect:menuitem "Preview" focused;hover:@button:Deploy;wait:100;expect-state:@button:Deploy|hovered;expect-not-state:@button:Deploy options|hovered')
		}
		{
			id: "WP-052"
			app: "wp-001"
			rule: 'Disabling the action part of a split button leaves the arrow menu usable; disabling the group disables both.'
			needs: "dui has no split button; Deploy and Deploy options are placeholder labels"
			steps: ($W + 'a11y:press|@button:Lock deploy action;wait:50;expect-state:@button:Deploy|disabled;click:@button:Deploy options;wait:100;expect:menuitem "Preview";expect-not-state:@button:Deploy options|disabled;key:esc;wait:100;a11y:press|@button:Disable deploy;wait:50;expect-state:@button:Deploy|disabled;expect-state:@button:Deploy options|disabled')
		}
		{
			id: "WP-053"
			rule: 'Push-and-hold (pull-down) on a menu button opens the menu on pointer down, not on release.'
			steps: ($M + 'press:@button:Actions;wait:150;expect:menuitem "Profile";release;wait:50;expect:menuitem "Profile"')
		}
		{
			id: "WP-054"
			app: "wp-001"
			rule: 'Enter activates a focused link; Space does not activate it (it scrolls the container, as on the web).'
			steps: ($W + 'a11y:focus|@link:Docs;key:space;wait:50;expect:Docs opened 0 times;key:enter;wait:50;expect:Docs opened 1 times')
		}
		{
			id: "WP-055"
			app: "wp-001"
			rule: 'Link fires on pointer release over it; drag off cancels.'
			steps: ($W + 'press:@link:Docs;move:@heading:Fixtures;release;wait:50;expect:Docs opened 0 times;click:@link:Docs;wait:50;expect:Docs opened 1 times')
		}
		{
			id: "WP-056"
			app: "wp-001"
			rule: 'Pointer cursor is the pointing hand over links on all platforms.'
			steps: ($W + 'hover:@link:Docs;wait:100;expect-cursor:pointer')
		}
		{
			id: "WP-057"
			app: "wp-001"
			rule: 'Hover underlines (or intensifies) a link; visited and focus states are distinguishable not by colour alone.'
			needs: "only the hover underline is checked; visited is not a dui state"
			steps: ($W + 'hover:@link:Docs;wait:100;expect-state:@link:Docs|underlined')
		}
		{
			id: "WP-058"
			rule: 'Cmd+click (macOS) or Ctrl+click (win/linux) opens a link in a new window or tab where the host supports it; middle-click likewise.'
			manual: 'Needs a link with a URL. Cmd+click it and check it opens in a new browser tab; middle-click it and check the same.'
		}
		{
			id: "WP-059"
			app: "wp-001"
			rule: 'A context menu over a link offers Open and Copy Link Address.'
			needs: "dui link has no URL and no context menu"
			steps: ($W + 'rclick:@link:Docs;wait:100;expect:menuitem "Open";expect:menuitem "Copy Link Address"')
		}
		{
			id: "WP-060"
			app: "wp-001"
			rule: 'A link with a custom action and empty URL reports click and still acts as a link for assistive tech (role link).'
			steps: ($W + 'click:@link:Docs;wait:50;expect:Docs opened 1 times;expect:link "Docs"')
		}
		{
			id: "WP-061"
			app: "wp-001"
			rule: 'Link text selection: dragging starting on a link in selectable text starts a drag of the URL (after threshold) rather than navigating; a plain click navigates.'
			needs: "only the no-navigate and plain-click parts are checked; the URL drag is a system drag"
			steps: ($W + 'drag:@link:Docs>@heading:Fixtures;wait:100;expect:Docs opened 0 times;click:@link:Docs;wait:50;expect:Docs opened 1 times')
		}
		{
			id: "WP-062"
			app: "wp-001"
			rule: 'A disabled link is not focusable and not clickable, with the disabled look.'
			needs: "dui link has no disabled option; the Archive fixture is not disabled"
			steps: ($W + 'expect-state:@link:Archive|disabled;a11y:focus|@link:Archive;wait:50;expect-not-state:@link:Archive|focused')
		}
		{
			id: "WP-063"
			rule: 'Links inside wrapped text hit-test on every line fragment, not on the bounding rect.'
			manual: 'dui links are single-line (no wrap). When wrapped links exist: put a link at the end of a long paragraph that wraps, click the second line fragment of the link, and check it activates while the empty space to the right of the fragment does not.'
		}
		{
			id: "WP-064"
			rule: 'Space toggles a focused checkbox (on keyup like a button); Enter does not toggle.'
			steps: ($F + 'a11y:focus|@checkbox:I agree to the terms;keydown:space;wait:50;expect-not-state:@checkbox:I agree to the terms|checked;keyup:space;wait:50;expect-state:@checkbox:I agree to the terms|checked;key:enter;wait:50;expect-state:@checkbox:I agree to the terms|checked')
		}
		{
			id: "WP-065"
			rule: 'Click on the box or on its label toggles; the label hit area is part of the control and shows hover with the box.'
			steps: ($F + 'click:@checkbox:I agree to the terms^;wait:50;expect-state:@checkbox:I agree to the terms|checked;click:@checkbox:I agree to the terms~-4;wait:50;expect-not-state:@checkbox:I agree to the terms|checked;hover:@checkbox:I agree to the terms~-4;wait:100;expect-state:@checkbox:I agree to the terms|hovered')
		}
		{
			id: "WP-066"
			rule: 'Press on the label then drag off before release does not toggle; drag back on and release toggles.'
			steps: ($F + 'press:@checkbox:I agree to the terms~-4;move:@heading:Forms;release;wait:50;expect-state:@button:Submit|disabled;press:@checkbox:I agree to the terms~-4;move:@heading:Forms;move:@checkbox:I agree to the terms~-4;release;wait:50;expect-not-state:@button:Submit|disabled')
		}
		{
			id: "WP-067"
			app: "buttons"
			rule: 'Mixed state shows a dash; click or Space on a mixed checkbox moves to checked (macOS: mixed to on; next click to off).'
			steps: ('wheel:440,400|-3000;wait:300;expect-state:@checkbox:Select all|mixed;click:@checkbox:Select all;wait:300;expect-state:@checkbox:Select all|checked;expect-not-state:@checkbox:Select all|mixed;click:@button:report.pdf;wait:300;expect-state:@checkbox:Select all|mixed;a11y:focus|@checkbox:Select all;key:space;wait:300;expect-state:@checkbox:Select all|checked;expect-not-state:@checkbox:Select all|mixed')
		}
		{
			id: "WP-068"
			app: "buttons"
			rule: 'Mixed can never be reached by user clicking unless the control is explicitly tri-state; a parent select-all mixed state derives from its children.'
			steps: ('wheel:440,400|-3000;wait:300;expect-state:@checkbox:Select all|mixed;click:@checkbox:Select all;wait:300;expect-not-state:@checkbox:Select all|mixed;click:@checkbox:Select all;wait:50;expect-not-state:@checkbox:Select all|mixed')
		}
		{
			id: "WP-069"
			app: "buttons"
			rule: 'Parent checkbox: click when all checked unchecks all; otherwise (none or mixed) checks all.'
			steps: ('wheel:440,400|-3000;wait:300;expect-state:@checkbox:Select all|mixed;click:@checkbox:Select all;wait:300;expect-state:@checkbox:Select all|checked;click:@checkbox:Select all;wait:300;expect-not-state:@checkbox:Select all|checked;expect-not-state:@checkbox:Select all|mixed;click:@checkbox:Select all;wait:300;expect-state:@checkbox:Select all|checked')
		}
		{
			id: "WP-070"
			app: "wp-001"
			rule: 'Checkbox value changes immediately on click (no apply step) and Changed fires once per user click, never on a programmatic set.'
			steps: ($W + 'click:@checkbox:Notify;wait:50;expect:Notify true, changes 1;click:@button:Reset notify;wait:50;expect:Notify false, changes 1')
		}
		{
			id: "WP-071"
			app: "buttons"
			rule: 'Disabled checkbox cannot be toggled by click, label click, or Space, and is not focusable; label is dimmed too.'
			steps: ('wheel:@heading:Buttons and checkboxes|-900;wait:300;expect-state:@checkbox:Default disabled|checked;expect-state:@checkbox:Default disabled|disabled;click:@checkbox:Default disabled^;wait:50;expect-state:@checkbox:Default disabled|checked;click:@checkbox:Default disabled~-4;wait:50;expect-state:@checkbox:Default disabled|checked;a11y:focus|@checkbox:Default disabled;wait:50;expect-not-state:@checkbox:Default disabled|focused;key:space;wait:50;expect-state:@checkbox:Default disabled|checked')
		}
		{
			id: "WP-072"
			app: "wp-001"
			rule: 'Read-only checkbox keeps focusability and normal look but ignores toggling.'
			needs: "dui checkbox with indicator (read-only) is not focusable"
			steps: ($W + 'a11y:focus|@checkbox:Archived;wait:50;expect-state:@checkbox:Archived|focused;expect-state:@checkbox:Archived|readonly;click:@checkbox:Archived;wait:50;expect-not-state:@checkbox:Archived|checked')
		}
		{
			id: "WP-073"
			rule: 'Arrow keys do not change a checkbox; Tab moves between checkboxes (each is a tab stop).'
			steps: ($F + 'a11y:focus|@checkbox:I agree to the terms;key:down;key:up;wait:50;expect-state:@checkbox:I agree to the terms|focused;expect-not-state:@checkbox:I agree to the terms|checked;key:tab;wait:50;expect-state:@switch:Email notifications|focused;key:shift+tab;wait:50;expect-state:@checkbox:I agree to the terms|focused')
		}
		{
			id: "WP-074"
			rule: 'Pressing a checkbox label does not select the label text (user-select none).'
			steps: ($F + 'clip:sentinel;dbl:@checkbox:I agree to the terms~-4;wait:50;key:mod+c;wait:50;expect-clip:sentinel')
		}
		{
			id: "WP-075"
			rule: 'Shift+click on a checkbox in a list extends the toggle only if the list implements it; a lone checkbox ignores Shift.'
			needs: "only the lone-checkbox part is checked; no list with a range toggle exists yet"
			steps: ($F + 'sclick:@checkbox:I agree to the terms;wait:50;expect-state:@checkbox:I agree to the terms|checked')
		}
		{
			id: "WP-076"
			rule: 'Checkbox focus ring wraps the box (and optionally the label), shown only on keyboard focus.'
			steps: ($F + 'a11y:focus|@checkbox:I agree to the terms;wait:50;expect-state:@checkbox:I agree to the terms|focus-visible;click:@checkbox:I agree to the terms^;wait:50;expect-not-state:@checkbox:I agree to the terms|focus-visible;key:tab;key:shift+tab;wait:50;expect-state:@checkbox:I agree to the terms|focus-visible')
		}
		{
			id: "WP-077"
			rule: 'Space press on a checkbox in a keyboard-press state shows the pressed look until keyup.'
			steps: ($F + 'a11y:focus|@checkbox:I agree to the terms;keydown:space;wait:50;expect-state:@checkbox:I agree to the terms|held;keyup:space;wait:50;expect-not-state:@checkbox:I agree to the terms|held;expect-state:@checkbox:I agree to the terms|checked')
		}
		{
			id: "WP-078"
			rule: 'A radio group is one Tab stop: Tab enters on the checked radio, or on the first if none is checked; Shift+Tab enters on the checked or the last.'
			steps: ($F + 'a11y:focus|@switch:Email notifications;key:tab;wait:50;expect-state:@radio:Free|focused;expect-state:@radio:Free|checked;key:tab;wait:50;expect-not-state:@radio:Pro|focused;expect-state:@slider:Volume|focused;key:shift+tab;wait:50;expect-state:@radio:Free|focused')
		}
		{
			id: "WP-079"
			rule: 'Arrow Right or Down moves focus to the next radio and checks it; Left or Up to the previous; both wrap at the ends.'
			steps: ($F + 'a11y:focus|@radio:Free;key:right;wait:50;expect-state:@radio:Pro|focused;expect-state:@radio:Pro|checked;key:right;wait:50;expect-state:@radio:Team|checked;key:right;wait:50;expect-state:@radio:Free|checked;key:left;wait:50;expect-state:@radio:Team|checked;key:up;wait:50;expect-state:@radio:Pro|checked')
		}
		{
			id: "WP-080"
			app: "wp-001"
			rule: 'Arrow keys skip disabled radios.'
			needs: "dui radios cannot be disabled one by one; the Stage fixture has no disabled Beta"
			steps: ($W + 'a11y:focus|@radio:Alpha;key:down;wait:50;expect-not-state:@radio:Beta|checked;expect-state:@radio:Gamma|checked')
		}
		{
			id: "WP-081"
			rule: 'Space checks the focused radio if it is not already checked.'
			steps: ($F + 'a11y:focus|@radio:Pro;wait:50;expect-not-state:@radio:Pro|checked;key:space;wait:50;expect-state:@radio:Pro|checked')
		}
		{
			id: "WP-082"
			rule: 'Home and End move to the first or last radio and check it; optional, but consistent.'
			steps: ($F + 'a11y:focus|@radio:Pro;key:end;wait:50;expect-state:@radio:Team|checked;key:home;wait:50;expect-state:@radio:Free|checked')
		}
		{
			id: "WP-083"
			rule: 'In RTL, Left/Right arrow direction is mirrored for horizontal radio groups.'
			needs: "rtl:on is a proposed step; dui has no layout direction switch"
			steps: ($F + 'rtl:on;a11y:focus|@radio:Pro;key:right;wait:50;expect-state:@radio:Free|checked;rtl:off')
		}
		{
			id: "WP-084"
			app: "wp-001"
			rule: 'Clicking an already checked radio does nothing (no uncheck, no change event).'
			steps: ($W + 'click:@radio:Medium;wait:50;expect:Size Medium, changes 0;click:@radio:Large;wait:50;expect:Size Large, changes 1')
		}
		{
			id: "WP-085"
			rule: 'Click on a radio label selects the radio and focuses the group.'
			steps: ('display:full-keyboard-access=on;' + $F + 'click:@radio:Pro~-4;wait:50;expect-state:@radio:Pro|checked;expect-state:@radio:Pro|focused')
		}
		{
			id: "WP-086"
			app: "wp-001"
			rule: 'A disabled radio cannot be clicked or reached by arrows; a disabled group disables all of its radios.'
			steps: ($W + 'expect-state:@radio:Gold|disabled;click:@radio:Gold;wait:50;expect-not-state:@radio:Gold|checked;a11y:focus|@radio:Gold;wait:50;expect-not-state:@radio:Gold|focused')
		}
		{
			id: "WP-087"
			app: "wp-001"
			rule: 'A read-only group is focusable but arrows and clicks do not change the selection.'
			needs: "dui radio group has no read-only option; the fixture has no such group"
			steps: ($W + 'a11y:focus|@radio:Locked A;wait:50;expect-state:@radio:Locked A|focused;click:@radio:Locked B;wait:50;expect-not-state:@radio:Locked B|checked')
		}
		{
			id: "WP-088"
			rule: 'A radio group has an accessible group label and each radio reports its position (n of m).'
			needs: "dump has no set position for radios"
			steps: ($F + 'expect:radiogroup "Plan";expect:radio "Pro" 2 of 3')
		}
		{
			id: "WP-089"
			app: "wp-001"
			rule: 'Arrow focus movement with nothing checked checks the target (the arrow is a selection, not just a focus move).'
			steps: ($W + 'a11y:focus|@radio:Red;wait:50;expect-not-state:@radio:Red|checked;key:down;wait:50;expect-state:@radio:Green|checked')
		}
		{
			id: "WP-090"
			rule: 'A press on a radio that moves away and releases elsewhere does not select it.'
			steps: ($F + 'press:@radio:Team;move:@heading:Forms;release;wait:50;expect-not-state:@radio:Team|checked;expect-state:@radio:Free|checked')
		}
		{
			id: "WP-091"
			rule: 'Radio groups should not be used for more than about 5 options; on macOS consider a popup button (design guidance only).'
			manual: 'Design guidance, nothing in dui enforces it. Look at the radio groups in the app you are building and check none has more than about 5 options; if one does, use a popup button.'
		}
		{
			id: "WP-092"
			rule: 'Space toggles a focused switch (Enter optional per APG; macOS has no Enter toggle); the change applies immediately.'
			steps: ($F + 'platform:mac;a11y:focus|@switch:Email notifications;key:space;wait:50;expect-state:@switch:Email notifications|checked;key:space;wait:50;expect-not-state:@switch:Email notifications|checked;key:enter;wait:50;expect-not-state:@switch:Email notifications|checked')
		}
		{
			id: "WP-093"
			rule: 'Click anywhere on the switch or its label toggles.'
			steps: ($F + 'click:@switch:Email notifications^;wait:50;expect-state:@switch:Email notifications|checked;click:@switch:Email notifications~-4;wait:50;expect-not-state:@switch:Email notifications|checked')
		}
		{
			id: "WP-094"
			rule: 'Dragging the knob past halfway sets the state on release; a drag shorter than halfway snaps back to the original.'
			needs: "dui switch toggles on any click and has no knob drag"
			steps: ($F + 'drag:@switch:Email notifications^>@switch:Email notifications^+6;wait:100;expect-not-state:@switch:Email notifications|checked;drag:@switch:Email notifications^>@switch:Email notifications~-4;wait:100;expect-state:@switch:Email notifications|checked')
		}
		{
			id: "WP-095"
			rule: 'Click (press and release without drag) toggles; the knob animates to the new side in about 150-200 ms.'
			manual: 'Click Email notifications on the gallery Forms page and watch the knob: it must slide to the other side in about 150-200 ms, not jump.'
		}
		{
			id: "WP-096"
			rule: 'Knob animation reverses smoothly if toggled mid-animation, with no jump.'
			manual: 'Click Email notifications on the gallery Forms page and click it again while the knob is still moving. Check by eye that the knob reverses from where it is, without jumping.'
		}
		{
			id: "WP-097"
			app: "wp-001"
			rule: 'A disabled switch ignores input and is dimmed; a read-only switch keeps the normal look.'
			needs: "dui switch has no read-only option; the Locked switch is missing"
			steps: ($W + 'expect-state:@switch:Sync|checked;expect-state:@switch:Sync|disabled;click:@switch:Sync^;wait:50;expect-state:@switch:Sync|checked;expect-state:@switch:Sync|dimmed;expect-state:@switch:Locked|readonly;expect-not-state:@switch:Locked|dimmed')
		}
		{
			id: "WP-098"
			rule: 'A switch is role switch with on and off state; its label does not change with the state.'
			steps: ($F + 'a11y:focus|@switch:Email notifications;key:space;wait:50;expect-state:@switch:Email notifications|checked;expect:switch "Email notifications";expect-not:switch "Email notifications on"')
		}
	]
}
