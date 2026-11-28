# FO-154..FO-230: focus restore, overlays, popovers, tooltips, toasts, pointer vs keyboard.

const APP = "idle;"
const MENUS = "idle;click:@option:Menus;idle;"
const FORMS = "idle;click:@option:Forms;idle;"
const DIALOG = "idle;click:@button:Edit profile;wait:50;"
const POPOVER = "idle;click:@button:Open popover;wait:50;"

export def items [] {
	[
		{
			id: "FO-154"
			rule: "Focus restore only if focus was inside the overlay when it closed; if the user had focus elsewhere, it is not stolen back"
			app: "fo-154"
			steps: ($POPOVER + 'expect:textbox "Width" focused;click:@textbox:Page name;idle;expect:textbox "Page name" focused;expect-not:button "Open popover" focused;expect-not:popover "Dimensions"')
		}
		{
			id: "FO-155"
			rule: "Escape closes a modal unless the app vetoes (unsaved changes); vetoing keeps it open and focus where it was"
			app: "fo-154"
			steps: ($DIALOG + 'type:Ada;key:esc;idle;expect:dialog "Edit profile" modal;expect:textbox "Profile name" value="Ada" focused')
		}
		{
			id: "FO-156"
			rule: "Click on backdrop closes a normal dialog and does nothing for alert dialogs or required answers"
			manual: "Conflicts with SY-145: on macOS a dialog is a sheet, and a click on the window behind it does nothing until it is answered. On the web build, click the backdrop of Edit profile: it closes. Open Delete account and click the backdrop: it stays."
		}
		{
			id: "FO-157"
			rule: "A mouse press starting inside the dialog and released on the backdrop does not close it"
			app: "fo-154"
			steps: ($DIALOG + 'drag:@textbox:Profile name>20,20;idle;expect:dialog "Edit profile" modal')
		}
		{
			id: "FO-158"
			rule: "Window close, Cmd+W while a sheet is open closes the sheet first (or is ignored), never the document under it"
			app: "fo-154"
			steps: ($DIALOG + 'key:cmd+w;idle;expect:Edit profile')
		}
		{
			id: "FO-159"
			rule: "macOS sheets are attached to their window, move with it, block only that window, and other windows stay usable; app-modal dialogs block all"
			manual: "Open two dui windows (or one window with a sheet). Drag the parent window: the sheet must move with it. While a sheet is open, the other window must still take clicks. An app-modal alert must block both windows."
		}
		{
			id: "FO-160"
			rule: "Sheet appearing or disappearing animation keeps the focus transfer immediate: typing right after opening goes to the sheet"
			app: "fo-154"
			steps: ($APP + 'click:@button:Edit profile;type:Ada;expect:textbox "Profile name" value="Ada" focused')
		}
		{
			id: "FO-161"
			rule: "Dialog has an accessible name and role, and the first and last stops are reachable"
			app: "fo-154"
			steps: ($DIALOG + 'expect:dialog "Edit profile" modal;key:shift+tab;expect:button "Done" focused;key:tab;expect:textbox "Profile name" focused')
		}
		{
			id: "FO-162"
			rule: "Modal larger than the window scrolls inside itself; focus reveal scrolls the panel, not the page behind"
			app: "fo-154"
			steps: ('size:500x400;idle;click:@button:Long form;wait:50;key:shift+tab;expect:textbox "Long 14" focused;expect-visible:@textbox:Long 14')
		}
		{
			id: "FO-163"
			rule: "Opening a modal while another modal is on top stacks: only the topmost is active, and the Tab trap applies to the topmost only"
			app: "fo-154"
			steps: ($DIALOG + 'click:@button:Open second;wait:50;expect:dialog "Second" modal;key:tab;expect:button "Second done" focused;key:tab;expect:textbox "Second field" focused')
		}
		{
			id: "FO-164"
			rule: "Closing the top modal re-activates the lower modal's trap and its restore point"
			app: "fo-154"
			steps: ('display:full-keyboard-access=on;' + $DIALOG + 'click:@button:Open second;wait:50;key:esc;idle;expect-not:dialog "Second";expect:dialog "Edit profile" modal;expect:button "Open second" focused;key:tab;key:tab;key:tab;expect:textbox "Profile name" focused')
		}
		{
			id: "FO-165"
			rule: "A hidden (not shown) dialog scopes and traps nothing"
			app: "fo-154"
			steps: ($APP + 'click:@button:Under;key:tab;expect:button "Open sibling" focused')
		}
		{
			id: "FO-166"
			rule: "If focus is somehow outside the modal (programmatic), it is pulled back into it the next frame"
			app: "fo-154"
			steps: ($DIALOG + 'click:@button:Focus page;idle;expect:dialog "Edit profile" modal;expect:focused')
		}
		{
			id: "FO-167"
			rule: "A modal that opens with the user mid-typing in the background field does not leak the pending keys into it"
			manual: "Click the Page name field and type quickly; press the key or click that opens Edit profile while the letters are still arriving. The dialog's Profile name field must stay empty: none of the typed letters may appear in it."
		}
		{
			id: "FO-168"
			rule: "Native OS dialogs (open/save panel, alerts) pause the in-app shortcuts and restore focus on return"
			manual: "In a dui app with a text field focused, trigger a native open or save panel (Cmd+O in a real app, or a system alert). While it is up, in-app shortcuts such as Cmd+T must do nothing. Close the panel: focus must return to the same text field."
		}
		{
			id: "FO-169"
			rule: "A popover does not trap Tab: Tab continues from the popover's last element to the anchor's next stop, leaving the popover"
			app: "fo-154"
			steps: ($POPOVER + 'expect:textbox "Width" focused;key:tab;expect:slider "Zoom" value="50" focused;key:tab;expect:button "Apply" focused;key:tab;expect:button "Under" focused;expect:popover "Dimensions"')
		}
		{
			id: "FO-170"
			rule: "Shift+Tab from the first element in a popover goes back to its anchor"
			app: "fo-154"
			steps: ($POPOVER + 'key:shift+tab;expect:button "Open popover" focused')
		}
		{
			id: "FO-171"
			rule: "Popover auto-closes on Escape, with focus restored to the anchor"
			app: "fo-154"
			steps: ($POPOVER + 'expect:popover "Dimensions";key:esc;idle;expect-not:popover "Dimensions";expect:button "Open popover" focused')
		}
		{
			id: "FO-172"
			rule: "Popover closes on a press outside it; that press continues to the target under the pointer (click-through)"
			app: "fo-154"
			steps: ($POPOVER + 'click:@button:Open sibling;idle;expect-not:popover "Dimensions";expect:popover "Sibling"')
		}
		{
			id: "FO-173"
			rule: "Menus and select popups consume the outside press instead, with no click-through (closing only)"
			app: "fo-154"
			steps: ($APP + 'click:@button:Actions;wait:50;expect:menuitem "Rename";click:@button:Under;idle;expect-not:menuitem "Rename";expect:text "Under clicks: 0"')
		}
		{
			id: "FO-174"
			rule: "A press before the popover appears, or the very press that opened it, is not outside (no instant close)"
			app: "fo-154"
			steps: ($APP + 'click:@button:Open popover;idle;expect:popover "Dimensions";wait:200;expect:popover "Dimensions"')
		}
		{
			id: "FO-175"
			rule: "A popover that lost focus to elsewhere via Tab closes only when its definition says so: menus close on blur, non-menu popovers stay"
			app: "fo-154"
			steps: ($POPOVER + 'key:tab;key:tab;key:tab;expect:button "Under" focused;expect:popover "Dimensions";click:@button:Actions;wait:50;expect:menuitem "Rename";key:tab;idle;expect-not:menuitem "Rename"')
		}
		{
			id: "FO-176"
			rule: "Light dismiss via window deactivation closes menus and popovers, not dialogs"
			app: "fo-154"
			steps: ($POPOVER + 'expect:popover "Dimensions";window:blur;idle;expect-not:popover "Dimensions";window:focus;idle;click:@button:Edit profile;wait:50;window:blur;idle;expect:dialog "Edit profile" modal')
		}
		{
			id: "FO-177"
			rule: "Light dismiss on scroll of the anchor's scroller: the popover follows the anchor or closes, not floating stale"
			app: "fo-154"
			needs: "expect-near is a proposed step (within px of its anchor, or hidden)"
			steps: ('idle;click:@button:Row tip;wait:50;expect:popover "Row details";wheel:@scrollarea:List|-120;wait:300;expect-near:@popover:Row details|@button:Row tip|40')
		}
		{
			id: "FO-178"
			rule: "If the anchor is removed or becomes hidden, the popover closes with it"
			app: "fo-154"
			steps: ($POPOVER + 'expect:popover "Dimensions";a11y:press|@button:Hide trigger;idle;expect-not:popover "Dimensions"')
		}
		{
			id: "FO-179"
			rule: "Popover opened from within a modal is inside the modal's focus scope"
			app: "fo-154"
			steps: ($DIALOG + 'click:@button:Dialog popover;wait:50;expect:textbox "Scope width" focused;key:tab;key:tab;key:tab;key:tab;expect:button "Done" focused;key:tab;expect:textbox "Profile name" focused')
		}
		{
			id: "FO-180"
			rule: "Popover open with a toast viewport present still restores focus to the right element"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status)"
			steps: ($POPOVER + 'key:cmd+t;expect:status;key:esc;idle;expect:button "Open popover" focused')
		}
		{
			id: "FO-181"
			rule: "Opening a second sibling popover closes the first (auto popovers are exclusive); opening a nested one keeps its ancestors"
			app: "fo-154"
			steps: ($POPOVER + 'a11y:press|@button:Open sibling;idle;expect-not:popover "Dimensions";expect:popover "Sibling";click:@button:Open outer;wait:50;click:@button:Open inner;wait:50;expect:popover "Outer";expect:popover "Inner"')
		}
		{
			id: "FO-182"
			rule: "Hovering a menu bar item while another menu is open switches menus"
			steps: ($MENUS + 'click:@menuitem:File;expect:menuitem "New file";hover:@menuitem:Edit;wait:50;expect:menuitem "Undo";expect-not:menuitem "New file"')
		}
		{
			id: "FO-183"
			rule: "Escape in a nested popover chain closes the innermost only"
			app: "fo-154"
			steps: ('idle;click:@button:Open outer;wait:50;click:@button:Open inner;wait:50;key:esc;idle;expect-not:popover "Inner";expect:popover "Outer";key:esc;idle;expect-not:popover "Outer"')
		}
		{
			id: "FO-184"
			rule: "Right-click while another popover is open closes it and opens the new context menu"
			steps: ($MENUS + 'click:@button:Actions;wait:50;expect:menuitem "Profile";rclick:@group:Right click area;wait:50;expect-not:menuitem "Profile";expect:menuitem "Reload"')
		}
		{
			id: "FO-185"
			rule: "Pointer capture: while a press is captured by a control, opening or closing overlays does not release or misdeliver the up event"
			app: "fo-154"
			steps: ($APP + 'press:@slider:Level^+5;a11y:press|@button:Open popover;wait:50;move:@slider:Level~+10;release;idle;expect:slider "Level" value="100"')
		}
		{
			id: "FO-186"
			rule: "A drag started in a popover may leave its bounds and still deliver moves and up to the originator (slider in a popover)"
			app: "fo-154"
			steps: ($POPOVER + 'drag:@slider:Zoom>5,700;idle;expect:slider "Zoom" value="0"')
		}
		{
			id: "FO-187"
			rule: "A modal opening during an active drag cancels the drag (pointer-cancel)"
			app: "fo-154"
			steps: ($APP + 'press:@slider:Level^+5;a11y:press|@button:Edit profile;wait:50;move:850,100;release;key:esc;idle;expect:slider "Level" value="0"')
		}
		{
			id: "FO-188"
			rule: "Overlays are above everything in hit-testing, topmost first, regardless of tree position"
			app: "fo-154"
			steps: ($POPOVER + 'click:@button:Under;idle;expect:text "Under clicks: 0";expect:popover "Dimensions"')
		}
		{
			id: "FO-189"
			rule: "Keyboard focus (focus-visible) on a control shows its tooltip, immediately or after a short delay; pointer focus does not"
			app: "fo-154"
			steps: ('idle;key:tab;wait:700;expect:tooltip "Edge tip help";click:@button:Edge tip;wait:700;expect-not:tooltip "Edge tip help"')
		}
		{
			id: "FO-190"
			rule: "Hover shows the tooltip after about 500 ms; once one tooltip is shown, adjacent ones show instantly for a short grace window"
			app: "fo-154"
			steps: ('idle;hover:@button:Edit profile;wait:200;expect-not:tooltip "Opens a modal dialog";wait:700;expect:tooltip "Opens a modal dialog";hover:@button:Delete account;wait:50;expect:tooltip "Opens a confirmation"')
		}
		{
			id: "FO-191"
			rule: "Escape hides a visible tooltip without moving focus or closing anything else"
			app: "fo-154"
			steps: ($POPOVER + 'hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";key:esc;wait:50;expect-not:tooltip "Edge tip help";expect:popover "Dimensions"')
		}
		{
			id: "FO-192"
			rule: "Tooltip stays when the pointer moves over it (hoverable), until the pointer leaves both"
			app: "fo-154"
			steps: ('idle;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";move:@tooltip:Edge tip help;wait:700;expect:tooltip "Edge tip help";move:880,700;wait:700;expect-not:tooltip "Edge tip help"')
		}
		{
			id: "FO-193"
			rule: "Tooltip persists until hover or focus is removed or it is dismissed; no auto-timeout shorter than needed"
			app: "fo-154"
			steps: ('idle;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";wait:5000;expect:tooltip "Edge tip help"')
		}
		{
			id: "FO-194"
			rule: "Tooltip never takes focus and is not a tab stop; it takes no wheel events"
			app: "fo-154"
			steps: ($POPOVER + 'key:esc;expect:button "Open popover" focused;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";expect:button "Open popover" focused;hover:@button:Row tip;wait:700;expect:tooltip "Row tip help";wheel:@tooltip:Row tip help|-240;wait:300;expect-hidden:@text:Row 2')
		}
		{
			id: "FO-196"
			rule: "Tooltip hides when a menu or popup opens on the same element, by pointer or by keyboard"
			app: "fo-154"
			steps: ('idle;hover:@button:Actions;wait:700;expect:tooltip "More options";click:@button:Actions;wait:50;expect-not:tooltip "More options";expect:menuitem "Rename";key:esc;idle;click:@button:Show toast;key:tab;wait:700;expect:tooltip "More options";key:enter;wait:50;expect-not:tooltip "More options";expect:menuitem "Rename"')
		}
		{
			id: "FO-197"
			rule: "Tooltip hides on press, on scroll, on key press (except modifiers), and on window deactivation"
			app: "fo-154"
			steps: ('idle;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";key:right;wait:50;expect-not:tooltip "Edge tip help";move:880,700;wait:700;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";press:@button:Edge tip;wait:50;expect-not:tooltip "Edge tip help";release;move:880,700;wait:700;hover:@button:Edge tip;wait:700;expect:tooltip "Edge tip help";window:blur;wait:100;expect-not:tooltip "Edge tip help";window:focus;move:880,700;wait:700;hover:@button:Row tip;wait:700;expect:tooltip "Row tip help";wheel:@button:Row tip|-24;wait:200;expect-not:tooltip "Row tip help"')
		}
		{
			id: "FO-198"
			rule: "Tooltip stays inside the window, flips when there is no room, and follows its anchor"
			app: "fo-154"
			needs: "expect-below is a proposed step"
			steps: ('idle;hover:@button:Edge tip;wait:700;expect-visible:@tooltip:Edge tip help;expect-below:@tooltip:Edge tip help|@button:Edge tip')
		}
		{
			id: "FO-200"
			rule: "After keyboard navigation in a menu, a stationary pointer does not steal the highlight; moving the pointer does"
			app: "fo-154"
			steps: ($APP + 'click:@button:Actions;wait:50;move:@menuitem:Rename;wait:50;key:down;wait:300;expect:menuitem "Duplicate" focused;expect-not:menuitem "Rename" focused;move:@menuitem:Archive;wait:50;expect:menuitem "Archive" focused')
		}
		{
			id: "FO-201"
			rule: "Disabled controls still show tooltips on hover"
			app: "fo-154"
			steps: ('idle;hover:@button:Locked;wait:700;expect:tooltip "Needs a plan"')
		}
		{
			id: "FO-202"
			rule: "Toasts appear without moving focus or changing the active element, scroll or caret"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status)"
			steps: ($APP + 'click:@textbox:Page name;type:abc;key:cmd+t;expect:status;expect:textbox "Page name" value="abc" focused')
		}
		{
			id: "FO-203"
			rule: "Toasts are not tab stops by default; their action is reachable via a documented shortcut or region (F6)"
			app: "fo-154"
			needs: "no toast widget yet; key:f6 is a proposed key name; assumes the action is labelled Undo"
			steps: ($APP + 'click:@textbox:Page name;key:cmd+t;expect:status;key:tab;expect-not:button "Undo" focused;key:f6;expect:button "Undo" focused')
		}
		{
			id: "FO-204"
			rule: "Pausing on hover or focus-within stops the auto-dismiss timer"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status)"
			steps: ($APP + 'key:cmd+t;expect:status;hover:@status:;wait:8000;expect:status')
		}
		{
			id: "FO-205"
			rule: "A toast over a modal is above it, but does not break the modal's trap, and its action button remains clickable"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status); assumes the action is labelled Undo"
			steps: ($DIALOG + 'key:cmd+t;expect:status;expect:dialog "Edit profile" modal;key:tab;expect:button "Dialog popover" focused;click:@button:Undo;idle;expect-not:status')
		}
		{
			id: "FO-206"
			rule: "Toasts raised while the window is in the background wait until active, or persist beyond the missed time"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status)"
			steps: ($APP + 'window:blur;a11y:press|@button:Show toast;window:focus;idle;expect:status')
		}
		{
			id: "FO-207"
			rule: "Escape does not dismiss a toast unless the toast is focused, so it does not consume the Escape meant for overlays"
			app: "fo-154"
			needs: "no toast widget in dui yet (role status)"
			steps: ($POPOVER + 'key:cmd+t;expect:status;key:esc;idle;expect-not:popover "Dimensions";expect:status')
		}
		{
			id: "FO-208"
			rule: "Activating a toast action again (double press) triggers it only once"
			app: "fo-154"
			needs: "no toast widget in dui yet; assumes the action is labelled Undo; the run count is not in the dump"
			steps: ($APP + 'key:cmd+t;expect:status;dbl:@button:Undo;idle;expect-not:status')
		}
		{
			id: "FO-209"
			rule: "Toast stack respects reduced motion and never covers the focused control permanently"
			app: "fo-154"
			needs: "no toast widget in dui yet; expect-clear is a proposed step"
			steps: ($APP + 'motion:0;click:@textbox:Page name;key:cmd+t;expect:status;wait:6000;expect-clear:@textbox:Page name|@status:')
		}
		{
			id: "FO-210"
			rule: "Toast text is exposed as a polite live region (status), alerts as assertive"
			app: "fo-154"
			needs: "no toast widget in dui yet; the dump does not show live politeness, so only the status role is checked"
			steps: ($APP + 'key:cmd+t;expect:status')
		}
		{
			id: "FO-211"
			rule: "Native notification click activates the app and the relevant window without altering the in-app focus if the target is already focused"
			manual: "Post a native notification from a dui app, focus another app, then click the notification. The app and its window must come forward, and the focused in-app control must keep its focus."
		}
		{
			id: "FO-212"
			rule: "Switching from mouse to keyboard shows the focus ring where the focus already is, without moving it"
			app: "fo-154"
			needs: "focus ring visibility is not in the dump; only the focus position is checked"
			steps: ('display:full-keyboard-access=on;' + $APP + 'click:@button:Show toast;key:right;expect:button "Show toast" focused')
		}
		{
			id: "FO-213"
			rule: "Menus: the first keyboard use after opening by mouse highlights the first item; hover and keyboard highlight never coexist"
			app: "fo-154"
			steps: ($APP + 'click:@button:Actions;wait:50;key:down;expect:menuitem "Rename" focused;move:@menuitem:Archive;wait:50;expect:menuitem "Archive" focused;expect-not:menuitem "Rename" focused')
		}
		{
			id: "FO-214"
			rule: "Scrolling by wheel does not change focus"
			app: "fo-154"
			steps: ($APP + 'click:@textbox:Page name;wheel:@scrollarea:List|-240;wait:200;expect:textbox "Page name" focused')
		}
		{
			id: "FO-215"
			rule: "Clicking in a scroll bar does not take focus from a text field"
			app: "fo-154"
			steps: ($APP + 'click:@textbox:Page name;hover:@scrollarea:List~-3;wait:300;click:@scrollarea:List~-3;idle;expect:textbox "Page name" focused')
		}
		{
			id: "FO-216"
			rule: "Cursor hide-while-typing (macOS) reveals on mouse move; hover effects do not trigger from a stationary pointer after layout shifts without a move"
			manual: "Put the pointer over the Edge tip button and type in the Page name field: the cursor must hide while typing. Move the mouse: it must reappear. Then, with the pointer still, make the layout shift under it (Hide trigger) and check the button under the pointer does not show hover until the mouse moves."
		}
		{
			id: "FO-217"
			rule: "The first click on an inactive window both activates it and acts on the control (click-through) for normal controls on macOS; text fields focus too"
			manual: "Click another app so the dui window is inactive. Click a normal button in the dui window once: it must activate and press. Click a text field once: it must activate and take focus."
		}
		{
			id: "FO-218"
			rule: "After window activation by click, focus is restored to the previous element; the click target is focused only if it takes click focus"
			app: "fo-154"
			needs: "the activating click itself needs a real window; window:blur and window:focus cover the focus restore part"
			steps: ($APP + 'click:@textbox:Page name;window:blur;window:focus;idle;expect:textbox "Page name" focused')
		}
		{
			id: "FO-219"
			rule: "Hover and press feedback is suppressed for inert elements and those under a modal"
			app: "fo-154"
			steps: ($DIALOG + 'hover:70,281;wait:700;expect-not:tooltip "Opens a modal dialog"')
		}
		{
			id: "FO-220"
			rule: "Focus changes made inside focus-lost or focus-gained handlers are handled without recursion or lost events"
			app: "fo-154"
			needs: "dui has no focus-lost or focus-gained callback; approximated by rapid Tab churn"
			steps: ($APP + 'repeat:40|key:tab;expect:focused')
		}
		{
			id: "FO-221"
			rule: "At most one element has focus per window at any time; the focused id always references a live element at event dispatch"
			app: "fo-154"
			steps: ($POPOVER + 'key:esc;a11y:press|@button:Hide trigger;key:tab;expect:focused;expect-not:popover "Dimensions"')
		}
		{
			id: "FO-222"
			rule: "Tab through a long list of stops performs reveal smoothly at 120 Hz without layout thrash"
			manual: "Build a window with a long list of focusable rows. Hold Tab down: focus must move at key-repeat rate and each reveal must scroll smoothly without stutter at 120 Hz (ProMotion). Use the frame counter or Instruments to confirm no layout thrash."
		}
		{
			id: "FO-223"
			rule: "Reduced motion disables the ring and overlay animations but never the focus ring itself"
			manual: "Turn on Reduce Motion in System Settings and open the Overlays popover and the Edit profile dialog: they must appear without fade or slide. The focused control must still show its focus ring."
		}
		{
			id: "FO-224"
			rule: "No keyboard trap anywhere: every focused component can be left with standard keys, or the exit is documented"
			steps: ($FORMS + 'click:@textarea:Bio;key:esc;key:tab;expect-not:textarea "Bio" focused')
		}
		{
			id: "FO-225"
			rule: "Every function operable by pointer is operable by keyboard (shortcuts for drag, reorder, resize)"
			steps: ('display:full-keyboard-access=on;idle;click:@option:Todo;idle;click:@checkbox:Ship it;key:alt+up;idle;expect-below:@group:Test with VoiceOver|@group:Ship it')
		}
		{
			id: "FO-226"
			rule: "Focus does not cause context changes: receiving focus never submits, navigates or opens a dialog"
			app: "fo-154"
			steps: ($POPOVER + 'key:esc;key:tab;key:tab;key:tab;key:tab;key:tab;expect:button "Delete account" focused;expect-not:dialog "Are you absolutely sure?";expect-not:dialog "Edit profile"')
		}
		{
			id: "FO-227"
			rule: "Focus order preserves meaning and operability when the layout is rearranged (responsive reflow)"
			app: "fo-154"
			steps: ($POPOVER + 'key:esc;size:560x720;idle;key:tab;expect:button "Under" focused;key:tab;expect:button "Open sibling" focused')
		}
		{
			id: "FO-228"
			rule: "Embedded web view or native view: Escape and Cmd shortcuts reach the toolkit when the foreign view does not use them"
			manual: "In an example with an embedded web view (or native view), focus the view, then press Escape and Cmd+T. A dui overlay must close on Escape, and dui's Cmd shortcut must run when the web view does not handle it."
		}
		{
			id: "FO-229"
			rule: "Keys pressed while a dialog's closing animation plays route to the underlying element only after the dialog is gone"
			manual: "Open Edit profile, press Escape, and type letters right away while the dialog fades out. The letters must not go into the dialog. Check the underlying field only gets them after the dialog has gone."
		}
		{
			id: "FO-230"
			rule: "Exit animation of a closing overlay does not keep it in the focus order or hit-testing"
			app: "fo-154"
			steps: ($POPOVER + 'key:esc;key:tab;expect-not:textbox "Width" focused;expect-not:button "Apply" focused;expect:button "Under" focused')
		}
	]
}
