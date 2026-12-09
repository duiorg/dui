# FO-077..FO-153: scrolling into view, focus lifecycle, key routing, Escape, dialogs.

const GALLERY_FORMS = 'idle;click:@option:Forms;idle;'
const GALLERY_OVERLAYS = 'idle;click:@option:Overlays;idle;'

export def items [] {
	[
		{
			id: "FO-077"
			rule: "Large element taller than the viewport aligns its top edge, not its centre"
			app: "fo-077"
			needs: "proposed step expect-top"
			steps: 'a11y:focus|@button:Tall;expect-top:@button:Tall|0'
		}
		{
			id: "FO-078"
			rule: "Initial focus at window open goes to the first responder the app names"
			app: "fo-077-first"
			steps: 'idle;expect:textbox "Name" focused'
		}
		{
			id: "FO-079"
			rule: "On window deactivate focus is retained; the ring and caret stop, selections go inactive"
			# ring, caret blink and inactive selection colour are visual and not in the dump
			steps: $"($GALLERY_FORMS)click:@textbox:Name;type:Ada;window:blur;wait:100;expect:textbox \"Name\" value=\"Ada\" focused;expect-sel:@textbox:Name|3,3;window:focus;wait:100;expect:textbox \"Name\" value=\"Ada\" focused"
		}
		{
			id: "FO-080"
			rule: "On window reactivate focus returns to the same element, not the first one"
			steps: $"($GALLERY_FORMS)click:@textbox:Email;window:blur;wait:100;window:focus;idle;expect:textbox \"Email\" focused;expect-not:textbox \"Name\" focused"
		}
		{
			id: "FO-081"
			rule: "Window blur ends held key state: keys are released, a Space press is cancelled, no keys stay stuck"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;keydown:space;wait:100;expect:text "Space held: yes";window:blur;wait:100;expect:text "Space held: no";keyup:space;window:focus;wait:100;expect:text "Go: 0"'
		}
		{
			id: "FO-082"
			rule: "Window deactivation closes transient popups but not modal dialogs"
			steps: $"($GALLERY_OVERLAYS)click:@Open popover;wait:50;expect:popover \"Dimensions\";window:blur;idle;expect-not:popover \"Dimensions\";window:focus;idle;click:@Edit profile;wait:50;expect:dialog \"Edit profile\" modal;window:blur;idle;expect:dialog \"Edit profile\" modal"
		}
		{
			id: "FO-083"
			rule: "Focus-lost fires when the window deactivates and focus-gained fires on reactivation"
			needs: "proposed step expect-focus-log; the harness must log dui focus events"
			steps: $"($GALLERY_FORMS)click:@textbox:Name;window:blur;window:focus;expect-focus-log:lost textbox \"Name\", gained textbox \"Name\""
		}
		{
			id: "FO-084"
			rule: "When the focused element is removed, focus moves to the nearest remaining tab stop in its scope, else root; never a stale id"
			app: "fo-077-removal"
			steps: 'a11y:focus|@button:Gamma;key:enter;expect:button "Beta" focused'
		}
		{
			id: "FO-085"
			rule: "Removing the focused element keeps the keyboard live: the next Tab moves from where it was, to the next sibling"
			app: "fo-077-removal"
			steps: 'a11y:focus|@button:Beta;key:enter;key:tab;expect:button "Gamma" focused'
		}
		{
			id: "FO-086"
			rule: "When the focused element becomes disabled, focus is dropped or moved to the next stop; no keys reach it"
			app: "fo-077-removal"
			steps: 'a11y:focus|@button:Lock;key:enter;expect:button "Lock" disabled;expect-not:button "Lock" focused;key:enter;expect:text "Lock presses: 1"'
		}
		{
			id: "FO-087"
			rule: "When the focused element becomes hidden or zero-size, focus is handled the same as removal"
			app: "fo-077-removal"
			steps: 'a11y:focus|@button:Inner;key:enter;expect-not:button "Inner" focused;expect:button "Second" focused'
		}
		{
			id: "FO-088"
			rule: "Focus-lost fires for the old element before focus-gained for the new one, once each"
			app: "fo-077-removal"
			needs: "proposed step expect-focus-log; the harness must log dui focus events"
			steps: 'a11y:focus|@textbox:Field A;key:tab;expect-focus-log:lost textbox "Field A", gained textbox "Field B"'
		}
		{
			id: "FO-089"
			rule: "Focus-lost also fires when focus leaves because the element was removed"
			app: "fo-077-removal"
			needs: "proposed step expect-focus-log; the harness must log dui focus events"
			steps: 'a11y:focus|@button:Gamma;key:enter;expect-focus-log:lost button "Gamma"'
		}
		{
			id: "FO-090"
			rule: "Rebuilding with the same element identity keeps focus, caret and selection; a different key loses them"
			app: "fo-077-removal"
			steps: 'a11y:focus|@textbox:Note;type:abc;key:mod+r;expect-sel:@textbox:Note|3,3;expect:textbox "Note" value="abc" focused;key:mod+g;expect-not:textbox "Note" focused'
		}
		{
			id: "FO-091"
			rule: "Focus moves with an element that is reordered in a list (keyed identity)"
			app: "fo-077-removal"
			steps: 'a11y:focus|@textbox:Field B;key:mod+r;expect:textbox "Field B" focused'
		}
		{
			id: "FO-092"
			rule: "Switching windows keeps independent focus per window; keystrokes go only to the key window"
			manual: "Open two windows of the app. Focus a field in each, switch between them with the mouse and Cmd+Tab, and type: each window keeps its own focused field, and keys reach only the key window."
		}
		{
			id: "FO-093"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: F6 cycles focus between panes (sidebar, content, toolbar); Shift+F6 reverses"
			app: "fo-077-keys"
			steps: 'platform:linux;a11y:focus|@button:Sidebar button;key:f6;expect:button "Content button" focused;key:f6;expect:button "Toolbar button" focused;key:shift+f6;expect:button "Content button" focused'
		}
		{
			id: "FO-094"
			rule: "macOS: Ctrl+F2 focuses the menu bar, Ctrl+F3 the Dock, Ctrl+F5 the toolbar, Ctrl+F6 the next panel, Ctrl+F8 the status menus"
			manual: "On a Mac with Full Keyboard Access on, press Ctrl+F2, Ctrl+F3, Ctrl+F5, Ctrl+F6 and Ctrl+F8 in the app. Check each one moves focus to the menu bar, the Dock, the toolbar, the next panel and the status menus (where the toolkit exposes them)."
		}
		{
			id: "FO-095"
			rule: "Cmd+` cycles app windows; Cmd+Shift+` reverses"
			manual: "Open two windows of the app. Press Cmd+` and Cmd+Shift+` and check the key window cycles forward and back."
		}
		{
			id: "FO-096"
			rule: "Key events go to the focused element first, then its ancestors, then overlays, then window shortcuts and menu key equivalents"
			app: "fo-077-route"
			steps: 'a11y:focus|@button:Go;key:enter;expect:text "Go: 1";expect:text "Window enter: 0"'
		}
		{
			id: "FO-097"
			rule: "If the focused element handles a key, the key never also reaches ancestors, shortcuts or the menu"
			app: "fo-077-keys"
			steps: 'a11y:focus|@textbox:Name;key:left;expect:text "Window left: 0"'
		}
		{
			id: "FO-098"
			rule: "A key the focused element does not handle falls through to its shortcut once, without double firing"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;key:x;expect:text "Window x: 1";expect:text "Go: 0"'
		}
		{
			id: "FO-099"
			rule: "An element takes at most one key per frame; Down then Enter in a combobox act on the updated state"
			steps: $"($GALLERY_FORMS)click:@combobox:Fruit;wait:100;burst:key:down|key:enter;expect:combobox \"Fruit\" value=\"Banana\""
		}
		{
			id: "FO-100"
			rule: "A key not handled by the current frame is retried once with the next frame's registrations, then dropped"
			app: "fo-077-keys"
			steps: 'key:k;wait:100;a11y:press|@button:Arm;wait:100;expect:text "K fired: 0"'
		}
		{
			id: "FO-101"
			rule: "Menu key equivalents fire only if the focused element did not handle them; a text field handles Cmd+C itself"
			steps: $"($GALLERY_FORMS)clip:zzz;click:@textbox:Name;type:abc;key:mod+a;key:mod+c;expect-clip:abc"
		}
		{
			id: "FO-102"
			rule: "macOS: key equivalents are offered to the menu bar first only for Cmd combos the focused view declines"
			manual: "On macOS, focus a plain button and press Cmd+C and Cmd+S with a menu item bound to each. Check the menu item runs only when the button declines the key, and text fields keep Cmd+C, Cmd+V, Cmd+X, Cmd+A and Cmd+Z for themselves."
		}
		{
			id: "FO-103"
			rule: "App shortcuts (single letters, Delete) are suppressed while focus is in a text input, but Cmd shortcuts still fire"
			app: "fo-077-keys"
			steps: 'a11y:focus|@textbox:Name;key:x;expect:text "Window x: 0";key:mod+k;expect:text "Cmd k: 1"'
		}
		{
			id: "FO-104"
			rule: "Single-key shortcuts are suppressed when focus is on an element that type-selects, such as a list"
			app: "fo-077-keys"
			steps: 'a11y:focus|@option:Apple;key:x;expect:text "Window x: 0"'
		}
		{
			id: "FO-105"
			rule: "While IME composition is active no shortcut fires, Enter does not submit and Escape does not close dialogs"
			app: "fo-077-route"
			steps: 'a11y:focus|@textbox:Name;compose:に;key:x;key:enter;expect:text "Window x: 0";expect:text "Window enter: 0";expect:text "Committed: 0"'
		}
		{
			id: "FO-106"
			rule: "Key events during composition are passed to the IME first and carry an is-composing flag"
			app: "fo-077-keys"
			needs: "dui exposes no is-composing flag on key events; this checks only that Left during composition is not a shortcut"
			steps: 'a11y:focus|@textbox:Name;compose:に;key:left;expect:text "Window left: 0"'
		}
		{
			id: "FO-107"
			rule: "Space on a focused button presses it on key-down and clicks on key-up, once however long it is held"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;keydown:space;wait:300;expect:text "Go: 0";keyup:space;wait:50;expect:text "Go: 1"'
		}
		{
			id: "FO-108"
			rule: "Enter on a focused button clicks on key-down and again on each repeat; Enter on a focused link activates it"
			app: "fo-077-keys"
			manual: "Conflicts with WP-011, where key repeat of Enter does not click a button again; dui ignores the repeats. In fo-077-keys, focus Go and press Enter (Go: 1); focus the Docs link and press Enter (Docs opened: 1)."
		}
		{
			id: "FO-109"
			rule: "If focus leaves while Space is held on a button, the key-up does not click it"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;keydown:space;a11y:focus|@textbox:Name;keyup:space;expect:text "Go: 0"'
		}
		{
			id: "FO-110"
			rule: "Space and Enter in a text field type or submit and never scroll the page"
			app: "fo-077-keys"
			steps: 'a11y:focus|@textbox:Name;key:space;expect-hidden:@text:Line 30;type:a b;expect:value="a b";expect-hidden:@text:Line 30;key:enter;expect:text "Committed: 1"'
		}
		{
			id: "FO-111"
			rule: "Space scrolls the focused scroll view one page down; Shift+Space pages up"
			app: "fo-077-keys"
			steps: 'a11y:focus|@scrollarea:Log;key:space;idle;expect-hidden:@text:Line 3;key:shift+space;idle;expect-visible:@text:Line 3'
		}
		{
			id: "FO-112"
			rule: "Arrow keys scroll the focused scroll view when nothing else takes them"
			app: "fo-077-keys"
			steps: 'a11y:focus|@scrollarea:Log;key:down;key:down;key:down;key:down;key:down;key:down;key:down;key:down;key:down;key:down;idle;expect-hidden:@text:Line 1'
		}
		{
			id: "FO-113"
			rule: "Key repeat is delivered to the app; shortcuts can opt out, and Cmd+W does not repeat"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;keyrepeat:mod+w;keyrepeat:mod+w;expect:text "Close: 0"'
		}
		{
			id: "FO-114"
			rule: "Letter shortcuts follow the keyboard layout; Cmd+. still works on a non-Latin layout"
			manual: "Switch to a Dvorak layout and to a Russian or Japanese layout. Check Cmd+Z and Cmd+C still work by letter on Dvorak, and Cmd+. still cancels a dialog on the non-Latin layout."
		}
		{
			id: "FO-115"
			rule: "Shortcuts match exact modifiers: Cmd+Shift+Z does not trigger Cmd+Z"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;key:shift+mod+z;expect:text "Undo: 0";key:mod+z;expect:text "Undo: 1"'
		}
		{
			id: "FO-116"
			rule: "Caps Lock, Fn and Num Lock do not break shortcut matching"
			app: "fo-077-keys"
			needs: "proposed step capslock:on|off"
			steps: 'a11y:focus|@button:Go;key:mod+z;capslock:on;key:mod+z;capslock:off;expect:text "Undo: 2"'
		}
		{
			id: "FO-117"
			rule: "The context-menu key and Shift+F10 open the context menu at the focused element"
			app: "fo-077-keys"
			steps: 'a11y:focus|@textbox:Name;key:menu;expect:menuitem "Select All";key:esc;expect-not:menuitem "Select All";a11y:focus|@textbox:Name;key:shift+f10;expect:menuitem "Select All"'
		}
		{
			id: "FO-119"
			rule: "Key events with focus nowhere go to the window shortcuts, never silently lost"
			app: "fo-077-keys"
			steps: 'click:2,2;key:x;expect:text "Window x: 1"'
		}
		{
			id: "FO-120"
			rule: "Key delivery to an element destroyed mid-frame is skipped without panicking"
			app: "fo-077-removal"
			steps: 'a11y:focus|@button:Gamma;key:enter;key:enter;expect:text "Gamma removed: 1"'
		}
		{
			id: "FO-121"
			rule: "A modifier key pressed alone fires no focus change and no shortcut"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Go;key:shift;expect:button "Go" focused;expect:text "Go: 0"'
		}
		{
			id: "FO-122"
			rule: "Escape goes first to the focused element if it takes it, such as clearing its text"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textbox:Query;type:abc;key:esc;expect:dialog "Form" modal;expect-not:value="abc"'
		}
		{
			id: "FO-123"
			rule: "If not taken, Escape closes the topmost overlay only, one per press"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open outer;idle;a11y:press|@button:Open inner;idle;key:esc;idle;expect:dialog "Outer" modal;expect-not:dialog "Inner"'
		}
		{
			id: "FO-124"
			rule: "A nested popup inside a dialog closes before the dialog; a second Escape closes the dialog"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open outer;idle;click:@combobox:Colour;wait:100;expect:option "Green";key:esc;idle;expect:dialog "Outer" modal;expect-not:option "Green";key:esc;idle;expect-not:dialog "Outer"'
		}
		{
			id: "FO-125"
			rule: "With no overlay open, Escape cancels an in-progress edit"
			app: "fo-077-keys"
			steps: 'a11y:focus|@textbox:Draft;type:abc;key:esc;expect-not:value="abc"'
		}
		{
			id: "FO-126"
			rule: "Only after the rest, Escape may clear the selection, in a documented order"
			manual: "Select a word in the gallery Document page, then press Escape with nothing else open: check Escape may clear the selection and closes nothing else. Then open a dialog over selected text and check the first Escape closes only the dialog and leaves the selection."
		}
		{
			id: "FO-127"
			rule: "Escape in a search field with text clears it first; a second Escape closes the field"
			app: "fo-077-keys"
			needs: "dui has no search field; a plain field with revert_on_escape stands in"
			steps: 'a11y:focus|@textbox:Search;type:abc;key:esc;expect-not:value="abc";key:esc;expect-not:textbox "Search" focused'
		}
		{
			id: "FO-128"
			rule: "Escape cancels an in-progress mouse drag and restores the original state; the following mouse-up does nothing"
			app: "fo-077-keys"
			steps: 'dragesc:@button:Chip>@button:Bin;wait:100;expect:text "Dropped: 0"'
		}
		{
			id: "FO-129"
			rule: "Escape during IME composition cancels the composition only, not the dialog"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textbox:Query;compose:にほ;key:esc;idle;expect:dialog "Form" modal'
		}
		{
			id: "FO-130"
			rule: "Unhandled Escape is returned to the platform (for example it exits full screen) rather than swallowed"
			manual: "Make the window full screen with the green button, then press Escape with no dialog or popover open. Check the window leaves full screen."
		}
		{
			id: "FO-131"
			rule: "Escape pressed before the frame builds the overlay it should close still closes it"
			steps: $"($GALLERY_OVERLAYS)click:@Open popover;key:esc;wait:300;expect-not:popover \"Dimensions\""
		}
		{
			id: "FO-132"
			rule: "macOS: Cmd+. is an alias of Escape for cancel in dialogs, sheets and menus"
			steps: $"($GALLERY_OVERLAYS)platform:mac;click:@Open popover;wait:50;expect:popover \"Dimensions\";key:cmd+.;idle;expect-not:popover \"Dimensions\";click:@Edit profile;wait:50;expect:dialog \"Edit profile\" modal;key:cmd+.;idle;expect-not:dialog \"Edit profile\""
		}
		{
			id: "FO-133"
			rule: "Enter in a dialog activates the default button, even when focus is in a non-multiline field"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textbox:Query;type:Ada;key:enter;expect:text "Saved"'
		}
		{
			id: "FO-134"
			rule: "Enter on a focused non-default button activates that button, not the default"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@button:Cancel;key:enter;expect:text "Cancelled";expect-not:text "Saved"'
		}
		{
			id: "FO-135"
			rule: "Enter in a multiline text area inserts a newline and does not trigger the default"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textarea:Notes;type:line one;key:enter;type:line two;expect:line two;expect-not:text "Saved";expect-not:text "Cancelled"'
		}
		{
			id: "FO-136"
			rule: "Enter in a single-line field in a form triggers the form's default submit action"
			steps: $"($GALLERY_FORMS)click:@checkbox:I agree;click:@textbox:Name;type:Ada;key:enter;expect:Submitted Ada"
		}
		{
			id: "FO-137"
			rule: "The default button is visually emphasised with an accent fill, and keeps that look when another button is focused on macOS"
			manual: "Open the Form dialog of the modal test app (or the gallery Edit profile dialog). Check Save changes is filled with the accent colour, and that it keeps the accent when focus moves to Cancel on macOS."
		}
		{
			id: "FO-138"
			rule: "In an alert the last button is the default and has initial focus; Enter clicks it; Escape closes without choosing a button"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open unsaved;idle;expect:button "Keep editing" focused;key:esc;idle;expect-not:dialog "Unsaved changes";expect-not:text "Kept editing";a11y:press|@button:Open unsaved;idle;expect:button "Keep editing" focused;key:enter;expect:text "Kept editing"'
		}
		{
			id: "FO-139"
			rule: "For a destructive default alert the default is not the destructive button; focus lands on the least destructive one"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open item;idle;expect:button "Keep" focused;expect-not:button "Remove" focused'
		}
		{
			id: "FO-140"
			rule: "macOS: Cmd+D (Don't Save), Cmd+Delete and the Cmd+. mnemonic in alerts work when the button is labelled so"
			manual: "On macOS, show an alert with a Don't Save button and one with a Delete button. Press Cmd+D, Cmd+Delete and Cmd+. and check each picks the labelled button."
		}
		{
			id: "FO-141"
			rule: "A disabled default button: Enter does nothing, not even closing the dialog"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textbox:Query;key:enter;expect:dialog "Form" modal;expect:button "Save" disabled;expect-not:text "Saved"'
		}
		{
			id: "FO-142"
			rule: "Keyboard activation of a button inside a row does not also activate the row"
			app: "fo-077-keys"
			steps: 'a11y:focus|@button:Delete A;key:enter;expect:text "Delete A: 1";expect:text "Row: 0"'
		}
		{
			id: "FO-143"
			rule: "Opening a modal moves focus to its autofocus element, else the first tab stop, else the dialog itself"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;expect:textbox "Query" focused;click:@button:Cancel;idle;a11y:press|@button:Open empty;idle;expect:dialog "Empty" focused'
		}
		{
			id: "FO-144"
			rule: "Tab and Shift+Tab are trapped in the modal, wrapping from last to first and back"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;a11y:focus|@textbox:Query;type:a;key:shift+tab;expect:button "Save" focused;key:tab;expect:textbox "Query" value="a" focused'
		}
		{
			id: "FO-145"
			rule: "Everything behind a modal is inert: not focusable, not clickable, not exposed to assistive technology"
			app: "fo-077-modal"
			steps: 'expect:button "Other";a11y:press|@button:Open form;idle;expect-not:button "Other";expect:textbox "Query";click:@button:Other;wait:50;expect-not:text "Other: 1"'
		}
		{
			id: "FO-146"
			rule: "The modal backdrop swallows pointer events; no hover or tooltip for controls behind it"
			app: "fo-077-modal"
			steps: 'expect:button "Other";a11y:press|@button:Open form;idle;hover:@button:Other;wait:900;expect-not:tooltip "Other tip"'
		}
		{
			id: "FO-147"
			rule: "Window-level shortcuts built behind a modal do not fire while it is open"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;key:mod+k;expect-not:text "Cmd k: 1";click:@button:Cancel;idle;expect:text "Cmd k: 0"'
		}
		{
			id: "FO-148"
			rule: "macOS: Cmd+Q, Cmd+H and Cmd+W on a sheet keep working per platform rules with a modal open"
			manual: "On macOS, open a sheet or dialog. Press Cmd+H (hides the app), Cmd+W (closes the sheet first) and Cmd+Q (asks to quit). Check each behaves as on other Mac apps."
		}
		{
			id: "FO-149"
			rule: "Closing a modal returns focus to the element that opened it, if it still exists"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open form;idle;click:@button:Cancel;idle;expect:button "Open form" focused'
		}
		{
			id: "FO-150"
			rule: "If the opener is gone, focus goes to the nearest remaining stop in its scope, else root; never the top-left default"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open item;idle;click:@button:Remove;idle;expect:button "Other" focused'
		}
		{
			id: "FO-151"
			rule: "A dialog opened from a dialog returns focus to the inner opener when closed, and to the outer opener when that closes"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open outer;idle;a11y:press|@button:Open inner;idle;key:esc;idle;expect:button "Open inner" focused;key:esc;idle;expect:button "Open outer" focused'
		}
		{
			id: "FO-152"
			rule: "A dialog closed because its opener also disappeared falls back to the outer scope's restore target"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open outer;idle;a11y:press|@button:Open inner;idle;a11y:press|@button:Remove opener;idle;key:esc;idle;expect:button "Open outer" focused'
		}
		{
			id: "FO-153"
			rule: "An overlay built focused (autofocus) in the frame it opens still records the right opener"
			app: "fo-077-modal"
			steps: 'a11y:press|@button:Open tip;idle;expect:button "Ok" focused;key:esc;idle;expect-not:popover "Tip";expect:button "Open tip" focused'
		}
	]
}
