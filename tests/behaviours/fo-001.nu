# FO-001..FO-076: tab order, groups, focus rings, programmatic focus and scroll reveal.

const APP = "fo-001"

def seq [...steps: any]: nothing -> string {
	$steps
		| flatten
		| str join ";"
}

def to-page [name: string]: nothing -> list<string> {
	["idle" $"click:@button:Show ($name)" "idle"]
}

def to-gallery [name: string]: nothing -> list<string> {
	["idle" $"click:@option:($name)" "idle"]
}

export def items [] {
	[
		{
			id: "FO-001"
			rule: "Tab moves focus to the next tab stop in visual/DOM order; Shift+Tab to the previous"
			steps: (seq (to-gallery "Forms") 'click:@textbox:Name' 'key:tab' 'expect:textbox "Email" focused' 'key:shift+tab' 'expect:textbox "Name" focused' 'key:tab' 'key:tab' 'expect:password "Password" focused')
		}
		{
			id: "FO-002"
			rule: "Tab from the last stop wraps to the first and Shift+Tab from the first to the last, within the window or modal scope"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Omega' 'key:tab' 'expect:button "Far button" focused' 'key:tab' 'expect:textbox "Alpha" focused' 'key:shift+tab' 'expect:button "Far button" focused' (to-page "overlays") 'click:@button:Open dialog' 'idle' 'click:@textbox:Reason' 'key:tab' 'expect:button "Cancel" focused' 'key:tab' 'expect:button "OK" focused' 'key:tab' 'expect:textbox "Reason" focused' 'key:shift+tab' 'expect:button "OK" focused')
		}
		{
			id: "FO-003"
			rule: "With nothing focused, Tab focuses the first stop and Shift+Tab the last"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@button:Blur' 'key:tab' 'expect:textbox "Alpha" focused' 'click:@button:Blur' 'key:shift+tab' 'expect:button "Far button" focused')
		}
		{
			id: "FO-004"
			rule: "Tab order follows tree order, not visual position: visually reversed buttons are still reached in tree order"
			app: $APP
			steps: (seq (to-page "visual order") 'click:@textbox:Start' 'key:tab' 'expect:button "First" focused' 'key:tab' 'expect:button "Second" focused' 'key:tab' 'expect:button "Third" focused')
		}
		{
			id: "FO-005"
			rule: "Elements opt out of Tab but stay focusable programmatically (focusable = false)"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'expect:button "Beta" focused' 'key:tab' 'expect:button "Focus delta" focused' 'a11y:press|@button:Focus delta' 'expect:button "Delta" focused')
		}
		{
			id: "FO-006"
			rule: "Disabled and zero-size elements are never tab stops"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'key:tab' 'key:tab' 'key:tab' 'expect:textbox "Omega" focused' (to-page "zero size") 'click:@textbox:Before zero' 'key:tab' 'expect:textbox "After zero" focused')
		}
		{
			id: "FO-007"
			rule: "An element scrolled out of view by a scroller remains a tab stop, and Tab scrolls it into view"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Omega' 'expect-hidden:@button:Far button' 'key:tab' 'expect:button "Far button" focused' 'expect-visible:@button:Far button')
		}
		{
			id: "FO-008"
			rule: "Static text is not a tab stop; read-only selectable text is focusable by click only"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'expect:button "Beta" focused' 'key:tab' 'expect:button "Focus delta" focused' 'click:@textbox:Omega' 'key:shift+tab' 'expect:button "Focus gamma" focused' 'click:@text:Copy me' 'expect:text "Copy me" focused')
		}
		{
			id: "FO-009"
			rule: "Tab in a multiline text editor follows the editor's contract; focus can still leave the editor"
			steps: (seq (to-gallery "Forms") 'click:@textarea:Bio' 'key:tab' 'expect-not:textarea "Bio" focused')
		}
		{
			id: "FO-010"
			rule: "Tab into a single-line text field moves focus and selects all its text"
			steps: (seq (to-gallery "Forms") 'click:@textbox:Name' 'paste:abc' 'click:@textbox:Email' 'paste:xyz' 'click:@textbox:Name' 'key:tab' 'expect-sel:@textbox:Email|0,3')
		}
		{
			id: "FO-011"
			rule: "Tab pressed with Ctrl, Alt or Cmd held is not treated as focus movement"
			manual: "Conflicts with TK-098, which wins as native macOS: Ctrl+Tab moves to the next key view out of a text field. On Windows, check Ctrl+Tab, Alt+Tab and Cmd+Tab in a field leave focus there; on macOS Alt+Tab and Cmd+Tab do (dui passes)."
		}
		{
			id: "FO-012"
			rule: "A Tab already claimed by the focused element is not also used to move focus"
			app: $APP
			steps: (seq (to-page "claim") 'click:@textbox:Cell' 'key:tab' 'expect:Tab claimed: 1' 'expect:textbox "Cell" focused' 'expect-not:textbox "Next" focused')
		}
		{
			id: "FO-013"
			rule: "Held Tab auto-repeats focus moves at the key-repeat rate without skipping or looping"
			manual: "In the fo-001 app, open Show tab order, click Alpha and hold Tab. Focus should step through Beta, Focus delta, Focus gamma, Omega, Far button and wrap, at the key-repeat rate, without skipping or stalling."
		}
		{
			id: "FO-014"
			rule: "Tab order is recomputed on every tree change: insertions and removals are respected"
			app: $APP
			steps: (seq (to-page "tree") 'click:@button:Insert' 'click:@textbox:Before' 'key:tab' 'expect:textbox "Inserted" focused' 'click:@button:Remove middle' 'click:@textbox:Inserted' 'key:tab' 'expect:textbox "After" focused')
		}
		{
			id: "FO-015"
			rule: "Tab onto an embedded foreign view (web view, native control) sends keys to it and Tab leaving continues from there"
			manual: "dui has no embedded web view, by decision. If one is added, check Tab into it sends keys to the page and Tab out continues with the next control."
		}
		{
			id: "FO-016"
			rule: "Tab order inside a popover follows its anchor: popover elements come right after the anchor"
			app: $APP
			steps: (seq (to-page "overlays") 'click:@textbox:Before' 'key:tab' 'expect:button "Options" focused' 'key:enter' 'idle' 'key:shift+tab' 'expect:button "Options" focused' 'key:tab' 'expect:button "Inside" focused' 'key:tab' 'expect:textbox "After" focused')
		}
		{
			id: "FO-017"
			rule: "Nested popovers are ordered recursively after their own anchors"
			app: $APP
			steps: (seq (to-page "overlays") 'click:@textbox:Before' 'key:tab' 'key:enter' 'idle' 'key:enter' 'idle' 'key:shift+tab' 'expect:button "Inside" focused' 'key:tab' 'expect:button "Deep" focused' 'key:tab' 'expect:textbox "After" focused')
		}
		{
			id: "FO-018"
			rule: "macOS: with Keyboard navigation off, Tab reaches only text fields and lists; Ctrl+F7 toggles it"
			manual: "Turn off System Settings > Keyboard > Keyboard navigation. Open Show tab order in the fo-001 app, click Alpha and press Tab: buttons must be skipped, text fields reached. Ctrl+F7 toggles the setting. Passes if dui honours it or documents that it is always on."
		}
		{
			id: "FO-019"
			rule: "macOS: with Keyboard navigation off, Option+Tab reaches all controls, or the toolkit documents it as unsupported"
			manual: "With Keyboard navigation off (see FO-018), press Option+Tab in the fo-001 Show tab order page. Buttons must be reached. Passes if the toolkit documents it as unsupported."
		}
		{
			id: "FO-020"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: all interactive controls are Tab stops regardless of the keyboard setting"
			steps: (seq "platform:windows" (to-gallery "Forms") 'a11y:focus|@checkbox:I agree' 'key:tab' 'expect:switch "Email notifications" focused' 'key:tab' 'expect:radio "Free" focused')
		}
		{
			id: "FO-021"
			rule: "A radio group, tab list or toolbar is one Tab stop: Tab enters it and the next Tab leaves it"
			steps: (seq (to-gallery "Forms") 'a11y:focus|@switch:Email notifications' 'key:tab' 'expect:radio "Free" focused' 'key:tab' 'expect:slider "Volume" value="40" focused')
		}
		{
			id: "FO-022"
			rule: "Tab into a group lands on the element that had focus last, when no member is checked"
			app: $APP
			needs: "dui has no toolbar and no roving group that keeps last-focused memory; the fo-001 app has no toolbar"
			steps: (seq (to-page "toolbar") 'click:@textbox:Before group' 'a11y:focus|@button:Italic' 'key:tab' 'key:shift+tab' 'expect:button "Italic" focused')
		}
		{
			id: "FO-023"
			rule: "In radio groups and tab lists, Tab enters on the checked item even if another member had focus last"
			app: $APP
			steps: (seq (to-page "groups") 'click:@textbox:Before group' 'key:tab' 'expect:radio "Free" focused' 'a11y:focus|@radio:Team' 'key:tab' 'expect:tab "Account" focused' 'key:shift+tab' 'expect:radio "Free" focused')
		}
		{
			id: "FO-024"
			rule: "A group entry never lands on a disabled or tab-stop-opted-out member"
			app: $APP
			needs: "dui has no toolbar and no per-member disabled state in radio groups or tab lists; the fo-001 app has neither"
			steps: (seq (to-page "toolbar") 'click:@textbox:Before group' 'key:tab' 'expect:button "Italic" focused' 'expect-not:button "Bold" focused')
		}
		{
			id: "FO-025"
			rule: "Arrow keys of the group orientation move focus among members and wrap at both ends"
			app: $APP
			steps: (seq (to-page "groups") 'a11y:focus|@radio:Free' 'key:left' 'expect:radio "Team" focused' 'key:right' 'key:right' 'expect:radio "Pro" focused' 'a11y:focus|@radio:Off' 'key:up' 'expect:radio "Auto" focused')
		}
		{
			id: "FO-026"
			rule: "Home and End in a group move to the first and last member"
			app: $APP
			steps: (seq (to-page "groups") 'a11y:focus|@radio:Pro' 'key:end' 'expect:radio "Team" focused' 'key:home' 'expect:radio "Free" focused' 'a11y:focus|@tab:Password' 'key:end' 'expect:tab "Team" focused' 'key:home' 'expect:tab "Account" focused')
		}
		{
			id: "FO-027"
			rule: "Arrow keys not of the group's orientation are not consumed and scroll the enclosing scroller"
			app: $APP
			steps: (seq (to-page "scroll") 'a11y:focus|@tab:Pro' 'key:down' 'key:down' 'key:down' 'key:down' 'expect-hidden:@tab:Free')
		}
		{
			id: "FO-028"
			rule: "Arrow keys skip disabled members of a group"
			app: $APP
			needs: "dui has no toolbar and no per-member disabled state; the fo-001 app has neither"
			steps: (seq (to-page "toolbar") 'a11y:focus|@button:Italic' 'key:left' 'expect:button "Underline" focused' 'expect-not:button "Bold" focused')
		}
		{
			id: "FO-029"
			rule: "A member that handles arrows itself (slider, text input) keeps them; the group does not steal them"
			app: $APP
			needs: "dui has no toolbar or group that holds a slider; the fo-001 app has none"
			steps: (seq (to-page "toolbar") 'a11y:focus|@slider:Zoom' 'key:right' 'expect:slider "Zoom" value="1" focused')
		}
		{
			id: "FO-030"
			rule: "In an RTL layout, Left moves to the next member and Right to the previous in a horizontal group"
			app: $APP
			needs: "dui has no RTL layout direction; the rtl:on step is proposed in STEPS.md but not implemented"
			steps: (seq (to-page "groups") 'rtl:on' 'a11y:focus|@radio:Free' 'key:left' 'expect:radio "Pro" focused')
		}
		{
			id: "FO-031"
			rule: "Radio group arrows move focus and select together; tab list arrows move focus"
			app: $APP
			steps: (seq (to-page "groups") 'a11y:focus|@radio:Free' 'key:right' 'expect:radio "Pro" focused checked' 'a11y:focus|@tab:Account' 'key:right' 'expect:tab "Password" focused')
		}
		{
			id: "FO-032"
			rule: "Nested groups are part of the outermost group: one Tab stop in total"
			app: $APP
			needs: "dui has no toolbar and no nested group API; the fo-001 app has no nested group"
			steps: (seq (to-page "toolbar") 'a11y:focus|@button:Italic' 'key:tab' 'expect:textbox "After group" focused')
		}
		{
			id: "FO-033"
			rule: "Shift+Tab out of a group goes to the stop before the group, not to its first member"
			app: $APP
			steps: (seq (to-page "groups") 'click:@textbox:Before group' 'key:tab' 'a11y:focus|@radio:Pro' 'key:shift+tab' 'expect:textbox "Before group" focused')
		}
		{
			id: "FO-034"
			rule: "If the whole focus order is one group, Tab does nothing"
			app: $APP
			steps: (seq (to-page "lone group") 'a11y:focus|@radio:Yes' 'key:tab' 'expect:radio "Yes" focused' 'key:shift+tab' 'expect:radio "Yes" focused')
		}
		{
			id: "FO-035"
			rule: "The last-focused member of a group is remembered across leaving and re-entering, and forgotten once removed"
			app: $APP
			needs: "dui has no toolbar and no roving group that keeps last-focused memory; the fo-001 app has no toolbar"
			steps: (seq (to-page "toolbar") 'click:@textbox:Before group' 'a11y:focus|@button:Underline' 'key:tab' 'key:shift+tab' 'expect:button "Underline" focused' 'a11y:press|@button:Remove underline' 'click:@textbox:Before group' 'key:tab' 'expect-not:button "Underline" focused')
		}
		{
			id: "FO-036"
			rule: "Focus ring shows when focus moves by keyboard, not after a mouse click on a button"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'expect-state:@button:Beta|focus-visible' 'click:@button:Beta' 'expect-not-state:@button:Beta|focus-visible')
		}
		{
			id: "FO-037"
			rule: "Text inputs always show their focus indicator, even on pointer focus"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'expect-state:@textbox:Alpha|focus-visible')
		}
		{
			id: "FO-038"
			rule: "Programmatic focus shows the ring only if the last interaction was keyboard, not after a pointer press"
			app: $APP
			steps: (seq (to-page "focus") 'click:@button:Focus plain' 'expect:button "Plain" focused' 'expect-not-state:@button:Plain|focus-visible')
		}
		{
			id: "FO-039"
			rule: "After a keyboard action the ring shows on the focused element; after a mouse press it hides"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'expect-state:@button:Beta|focus-visible' 'click:@text:Static label' 'expect-not-state:@button:Beta|focus-visible')
		}
		{
			id: "FO-040"
			rule: "Window regaining focus restores the ring state it had before blur"
			app: $APP
			steps: (seq (to-page "tab order") 'click:@textbox:Alpha' 'key:tab' 'window:blur' 'window:focus' 'expect-state:@button:Beta|focus-visible')
		}
		{
			id: "FO-041"
			rule: "Focus ring is at least 2 px thick, offset from the control, with contrast of 3:1 or more against both the control and the background"
			manual: "In Show tab order, click Alpha and Tab to Beta. Zoom in on the ring: it must be at least 2 px, sit outside the button, and stay clearly visible on the button and on the window background (3:1)."
		}
		{
			id: "FO-042"
			rule: "Focus ring is never clipped by an ancestor's clip or by a neighbouring sibling, and draws above siblings"
			manual: "In Show scroll, focus Target and scroll so its ring would meet the scroll edge. The ring must not be cut off by the scroll area and must draw above neighbouring rows."
		}
		{
			id: "FO-043"
			rule: "Focus ring follows the control's corner radius and sits outside the border without shifting layout"
			manual: "In Show clicks, Tab onto the Bold button or a rounded field. The ring must follow the rounded corners and sit outside the border, and no layout may move when it appears."
		}
		{
			id: "FO-044"
			rule: "The ring uses the system accent colour on macOS, and a 2 px high-contrast ring on win/linux"
			manual: "Check the ring colour in the fo-001 app on macOS (accent colour or the system focus halo) and on Windows or Linux (2 px, high contrast)."
		}
		{
			id: "FO-045"
			rule: "With Increase contrast (macOS) or high-contrast mode (Windows), the ring is stronger, never removed"
			manual: "Turn on Increase contrast (macOS) or a Windows high-contrast theme. Tab through the fo-001 Show tab order page: every ring must still show, and be stronger than without the setting."
		}
		{
			id: "FO-046"
			rule: "A focused element must not be covered by sticky or overlay content; scroll-into-view accounts for it"
			app: $APP
			steps: (seq (to-page "sticky") 'click:@textbox:Sticky lead' 'key:tab' 'expect:button "Sticky target" focused' 'expect-clear:@button:Sticky target|@text:Sticky footer')
		}
		{
			id: "FO-047"
			rule: "A composite widget (list, grid) shows the ring on the container or on the active item, never both"
			steps: (seq (to-gallery "Lists") 'click:@option:Banana' 'key:down' 'expect-state:@option:Blueberry|focus-visible' 'expect-not-state:@listbox:Fruits|focus-visible')
		}
		{
			id: "FO-048"
			rule: "The ring is not shown on selectable static text focused by click"
			steps: (seq (to-gallery "Document") 'dbl:@text:Selection starts here^+10' 'expect-not-state:@text:Selection starts here|focus-visible')
		}
		{
			id: "FO-049"
			rule: "The ring fades or animates at most briefly and never delays the indication beyond one frame"
			manual: "In Show tab order, Tab repeatedly and watch the ring. It must appear on the same frame as the focus move and any fade must be brief (under about 150 ms)."
		}
		{
			id: "FO-050"
			rule: "Disabled controls are not focus targets and show no ring; focusable-disabled (aria-disabled) controls do show it"
			steps: (seq (to-gallery "Buttons") 'a11y:focus|@button:Disabled' 'expect-not:button "Disabled" focused' 'expect-not-state:@button:Disabled|focus-visible')
			needs: "dui has no focusable-disabled (aria-disabled) button; only the first half is tested"
		}
		{
			id: "FO-051"
			rule: "Clicking a text field, slider or other keyboard control focuses it"
			steps: (seq (to-gallery "Forms") 'click:@textbox:Name' 'expect:textbox "Name" focused' 'click:@slider:Volume' 'expect:slider "Volume" value="50" focused')
		}
		{
			id: "FO-052"
			rule: "macOS: clicking a push button or checkbox does not take keyboard focus unless Full Keyboard Access is on"
			steps: (seq 'platform:mac' 'display:full-keyboard-access=off' (to-gallery "Buttons") 'click:@button:Primary' 'expect-not:button "Primary" focused' (to-gallery "Forms") 'click:@checkbox:I agree' 'expect-not:checkbox "I agree to the terms" focused')
		}
		{
			id: "FO-053"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: clicking a button focuses it; the policy is documented per platform"
			steps: (seq "platform:windows" (to-gallery "Buttons") 'click:@button:Primary' 'expect:button "Primary" focused')
		}
		{
			id: "FO-054"
			rule: "Clicking non-interactive background moves focus off the focused control"
			steps: (seq (to-gallery "Forms") 'click:@textbox:Name' 'click:@text:Text fields' 'expect-not:textbox "Name" focused')
		}
		{
			id: "FO-055"
			rule: "Clicking a label focuses or activates the associated control"
			steps: (seq (to-gallery "Forms") 'click:@text:Name' 'expect:textbox "Name" focused')
		}
		{
			id: "FO-056"
			rule: "Pressing the mouse on a control focuses it on press, not on release"
			steps: (seq (to-gallery "Forms") 'press:@textbox:Name' 'expect:textbox "Name" focused' 'release')
		}
		{
			id: "FO-057"
			rule: "Clicking a non-focusable child of a focusable ancestor focuses the nearest focusable ancestor"
			app: $APP
			steps: (seq (to-page "clicks") 'click:@text:Card body' 'expect:group "Card" focused')
		}
		{
			id: "FO-058"
			rule: "A click inside an already-focused element does not re-trigger focus events or reset the selection"
			app: $APP
			steps: (seq (to-page "clicks") 'click:@textbox:Watched' 'paste:abc' 'click:@textbox:Watched' 'expect:Watched events: 1' 'expect:value="abc"')
		}
		{
			id: "FO-059"
			rule: "Dragging out of a focused text field and releasing elsewhere keeps focus in the field"
			steps: (seq (to-gallery "Forms") 'click:@textbox:Name' 'drag:@textbox:Name^+4>@heading:Forms' 'expect:textbox "Name" focused')
		}
		{
			id: "FO-060"
			rule: "A toolbar button that must not steal focus can opt out of focus-on-click, leaving the editor focused"
			app: $APP
			steps: (seq "display:full-keyboard-access=on" (to-page "clicks") 'click:@textbox:Notes' 'paste:x' 'click:@button:Bold' 'expect:textbox "Notes" value="x" focused')
		}
		{
			id: "FO-061"
			rule: "Autofocus focuses the designated element on first build, once; later rebuilds do not re-focus"
			app: $APP
			steps: (seq (to-page "autofocus") 'click:@textbox:Other' 'type:ab' 'expect:textbox "Other" value="ab" focused')
		}
		{
			id: "FO-062"
			rule: "If several elements request autofocus in one scope, the first in tree order wins"
			app: $APP
			steps: (seq (to-page "autofocus") 'expect:textbox "First" focused' 'expect-not:textbox "Second" focused')
		}
		{
			id: "FO-063"
			rule: "Autofocus does not fire if the user already moved focus meanwhile"
			app: $APP
			steps: (seq (to-page "autofocus") 'click:@textbox:Other' 'type:late' 'expect:textbox "Late"' 'expect:textbox "Other" value="late" focused' 'expect-not:textbox "Late" focused')
		}
		{
			id: "FO-064"
			rule: "Programmatic focus on a focusable element focuses it and fires focus-gained exactly once"
			app: $APP
			steps: (seq (to-page "focus") 'a11y:press|@button:Focus watched' 'expect:textbox "Watched" focused' 'expect:Watched events: 1')
		}
		{
			id: "FO-065"
			rule: "Programmatic focus on a disabled, hidden or unfocusable element is a no-op"
			app: $APP
			steps: (seq (to-page "focus") 'click:@textbox:Name' 'a11y:press|@button:Focus locked' 'expect:button "Focus locked" focused' 'expect-not:button "Locked" focused')
		}
		{
			id: "FO-066"
			rule: "Programmatic focus on the already-focused element fires no events"
			app: $APP
			steps: (seq (to-page "focus") 'a11y:press|@button:Focus watched' 'wait:50' 'a11y:press|@button:Focus watched' 'wait:50' 'expect:Watched events: 1' 'expect-not:Watched events: 2')
		}
		{
			id: "FO-067"
			rule: "Programmatic focus scrolls the element into view unless prevent-scroll is requested"
			app: $APP
			steps: (seq (to-page "scroll") 'click:@button:Focus far' 'expect-visible:@button:Far button')
		}
		{
			id: "FO-068"
			rule: "Focus requested during the frame the element is built applies in that same frame"
			app: $APP
			steps: (seq (to-page "focus") 'a11y:press|@button:Show and focus new' 'expect:textbox "New field" focused')
		}
		{
			id: "FO-069"
			rule: "Programmatic focus while the window is inactive is recorded and shown on activation, without activating the window"
			app: $APP
			steps: (seq (to-page "focus") 'click:@textbox:Name' 'window:blur' 'a11y:press|@button:Focus watched' 'window:focus' 'expect:textbox "Watched" focused')
		}
		{
			id: "FO-070"
			rule: "Focus requested every frame must not fight the user's scroll position"
			app: $APP
			steps: (seq (to-page "scroll") 'a11y:press|@button:Keep focus' 'wait:50' 'wheel:@scrollarea:Items|-300' 'wait:200' 'expect-hidden:@button:Target')
		}
		{
			id: "FO-071"
			rule: "Focus by Tab scrolls the nearest scrollers minimally so the element is fully visible"
			app: $APP
			steps: (seq (to-page "scroll") 'click:@textbox:Above' 'key:tab' 'key:tab' 'key:tab' 'key:tab' 'key:tab' 'expect:button "Far button" focused' 'expect-visible:@button:Far button')
		}
		{
			id: "FO-072"
			rule: "Focus by pointer press does not scroll the element; a partly visible element clicked must not jump"
			app: $APP
			steps: (seq "display:full-keyboard-access=on" (to-page "edge") 'click:@button:Edge 3' 'expect-view:@button:Edge 3|hidden')
		}
		{
			id: "FO-073"
			rule: "Scrolling reveals across nested scrollers"
			app: $APP
			steps: (seq (to-page "nested") 'click:@textbox:Before nested' 'key:tab' 'expect:button "Deep button" focused' 'expect-visible:@button:Deep button')
		}
		{
			id: "FO-074"
			rule: "An already fully visible element causes no scroll"
			app: $APP
			steps: (seq (to-page "edge") 'wheel:@scrollarea:Edge list|-60' 'wait:200' 'expect-visible:@button:Edge 3' 'a11y:focus|@button:Edge 3' 'idle' 'expect-hidden:@button:Edge 1' 'expect:button "Edge 3" focused')
		}
		{
			id: "FO-075"
			rule: "Reveal leaves a margin for sticky headers and footers (scroll-padding)"
			app: $APP
			steps: (seq (to-page "sticky") 'click:@textbox:Sticky lead' 'key:tab' 'expect-clear:@button:Sticky target|@text:Sticky footer' 'expect-visible:@button:Sticky target')
		}
		{
			id: "FO-076"
			rule: "Reveal of a focused text caret keeps the caret visible while typing or moving"
			app: $APP
			steps: (seq (to-page "edge") 'click:@textarea:Notes' 'clip:l1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\nl9\nl10' 'key:mod+v' 'expect-caret-in-view:@textarea:Notes')
		}
	]
}
