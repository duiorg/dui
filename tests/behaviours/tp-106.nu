# TP-106..TP-213: linux clipboard keys, Edit menu, undo, caret, IME, placeholder, password, search, touch and very long texts.
# Most steps run tests/behaviours/apps/tp-106: Name, Other, Long, Right, Hint, Limited, Upper, Locked, Off, Secret, Notes, Log.

export def items [] {
	[
		{
			id: "TP-106"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: Shift+Insert pastes CLIPBOARD, Ctrl+Insert copies, Shift+Delete cuts"
			app: "tp-106"
			steps: (['platform:linux' 'idle' 'click:@textbox:Name' 'clip:Fresh' 'key:mod+a' 'key:shift+insert' 'expect:value="Fresh"' 'clip:zzz' 'key:mod+a' 'key:ctrl+insert' 'expect-clip:Fresh' 'clip:zzz' 'key:mod+a' 'key:shift+delete' 'expect-clip:Fresh' 'expect-sel:@textbox:Name|0,0' 'expect-not:value="Fresh"'] | str join ';')
		}
		{
			id: "TP-107"
			rule: "Middle-click never pastes on mac or windows; on linux with no PRIMARY content it does nothing"
			app: "tp-106"
			steps: (['platform:windows' 'idle' 'click:@textbox:Name' 'clip:Zed' 'mclick:@textbox:Name' 'expect-not:Zed' 'platform:mac' 'mclick:@textbox:Name' 'expect-not:Zed' 'platform:linux' 'mclick:@textbox:Name' 'expect-not:Zed'] | str join ';')
		}
		{
			id: "TP-108"
			rule: "Select All, double-click and other keyboard selections do not write the clipboard on mac; on linux a user selection updates PRIMARY only"
			app: "tp-106"
			steps: (['platform:mac' 'idle' 'clip:keep' 'dbl:@textbox:Name^+12' 'expect-clip:keep' 'key:mod+a' 'expect-clip:keep' 'platform:linux' 'clip:keep' 'wait:800' 'dbl:@textbox:Name^+12' 'expect-clip:keep' 'expect-primary:Quarterly'] | str join ';')
		}
		{
			id: "TP-109"
			rule: "Edit menu items enable or disable by the focused element's state each time the menu opens"
			app: "tp-106"
			needs: "dui has no built-in Edit menu and the test app has none, so @button:Edit is not found"
			steps: (['idle' 'click:@textbox:Name' 'click:@button:Edit' 'expect:menuitem "Cut" disabled' 'expect:menuitem "Undo" disabled' 'key:esc' 'wait:800' 'dbl:@textbox:Name^+12' 'click:@button:Edit' 'expect-not:menuitem "Cut" disabled' 'key:esc'] | str join ';')
		}
		{
			id: "TP-110"
			rule: "With no text field focused, Cut, Copy, Paste and Select All do nothing to any field"
			app: "tp-106"
			steps: (['idle' 'click:@heading:Text fields' 'clip:keep' 'key:mod+a' 'key:mod+c' 'expect-clip:keep' 'key:mod+v' 'expect:value="Quarterly report"' 'expect-not:keep'] | str join ';')
		}
		{
			id: "TP-111"
			rule: "Edit menu commands reach a custom text-input client the same way as keyboard shortcuts"
			app: "tp-106"
			needs: "dui has no built-in Edit menu and the test app has none, so @button:Edit is not found"
			steps: (['idle' 'click:@textbox:Name~-4' 'clip:Zed' 'click:@button:Edit' 'a11y:press|@menuitem:Paste' 'expect:value="Quarterly reportZed"'] | str join ';')
		}
		{
			id: "TP-112"
			rule: "Select All in a focused field selects that field's whole text, not the window's text"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'key:mod+a' 'expect-sel:@textbox:Name|0,16'] | str join ';')
		}
		{
			id: "TP-113"
			rule: "Edit > Undo and Redo name the action (Undo Typing, Undo Paste)"
			manual: "Optional. Type in Name, open the Edit menu: the Undo item reads Undo Typing. Paste, reopen the menu: it reads Undo Paste. dui has no built-in Edit menu yet."
		}
		{
			id: "TP-114"
			rule: "Undo of a drop that moves text restores the source text and the previous selection in one step"
			app: "tp-106"
			needs: "dui has no text drag and drop, so the drag does not move the text"
			steps: (['idle' 'dbl:@textbox:Name^+12' 'wait:800' 'drag:@textbox:Name^+12>@textbox:Name~-4' 'expect:textbox "Name" value=" reportQuarterly"' 'key:mod+z' 'expect:textbox "Name" value="Quarterly report"' 'expect-sel:@textbox:Name|0,9'] | str join ';')
		}
		{
			id: "TP-115"
			rule: "Undo after a paste restores the pre-paste selection, so the replaced text is selected again"
			app: "tp-106"
			steps: (['idle' 'dbl:@textbox:Name^+12' 'clip:Hi' 'key:mod+v' 'expect:value="Hi report"' 'key:mod+z' 'expect:value="Quarterly report"' 'expect-sel:@textbox:Name|0,9'] | str join ';')
		}
		{
			id: "TP-116"
			rule: "Typing coalesces into one undo step until a pause, a caret move or a click; a click breaks coalescing"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:ab' 'type:cd' 'key:mod+z' 'expect:value="Quarterly report"' 'wait:800' 'click:@textbox:Name~-4' 'type:ef' 'wait:1200' 'type:gh' 'key:mod+z' 'expect:value="Quarterly reportef"' 'wait:800' 'click:@textbox:Name~-4' 'type:ij' 'wait:800' 'click:@textbox:Name~-4' 'type:kl' 'key:mod+z' 'expect:value="Quarterly reportefij"'] | str join ';')
		}
		{
			id: "TP-117"
			rule: "An IME composition commit is one undo step for the whole composition"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'compose:nihao' 'compose:' 'paste:你好' 'expect:value="Quarterly report你好"' 'key:mod+z' 'expect:value="Quarterly report"'] | str join ';')
		}
		{
			id: "TP-118"
			rule: "Undo while composing first cancels the composition rather than undoing an older step"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:ab' 'wait:1200' 'compose:xy' 'key:mod+z' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportab"'] | str join ';')
		}
		{
			id: "TP-119"
			rule: "When the app reformats the text, the field drops its undo history: undo changes nothing"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Upper~-4' 'type:d' 'expect:value="ABCD"' 'key:mod+z' 'expect:value="ABCD"'] | str join ';')
		}
		{
			id: "TP-120"
			rule: "Text set by the app drops the field's undo history: undo does not bring back what was there before"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Other~-4' 'type:d' 'wait:800' 'click:@button:Set other' 'wait:800' 'click:@textbox:Other~-4' 'key:mod+z' 'expect:value="XYZ"'] | str join ';')
		}
		{
			id: "TP-121"
			rule: "Undo stack is per field; Cmd+Z on an unfocused field does nothing"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:ab' 'click:@textbox:Other' 'key:mod+z' 'click:@heading:Text fields' 'key:mod+z' 'expect:value="Quarterly reportab"'] | str join ';')
		}
		{
			id: "TP-122"
			rule: "Selection is drawn in the accent colour when the window and field are active, and grey when inactive"
			manual: "Select text in Name: the highlight uses the system accent colour. Switch to another app so the window is inactive: the highlight turns grey but stays visible. Refocus the field: accent again."
		}
		{
			id: "TP-123"
			rule: "The selection stays in the active colour while the context menu or a popover is open"
			manual: "Select text in Name and right-click it: the highlight keeps the active accent colour while the menu is open."
		}
		{
			id: "TP-124"
			rule: "On macOS selected text keeps its own colour and only the background changes"
			manual: "Select text in Name on macOS: the glyphs keep their colour and only the background gets the selection colour. On Windows or Linux the text may switch to the highlight-text colour."
		}
		{
			id: "TP-125"
			rule: "Selection highlight of multiline text covers full line height with no gaps and reaches the line end for selected newlines (win/linux)"
			manual: "Select from the middle of Notes down to the next line. Check the highlight has no gaps between lines and, on Windows or Linux, runs to the line end where a newline is selected."
		}
		{
			id: "TP-126"
			rule: "Selection across a bidi run boundary renders as separate visual rects matching the logical range"
			manual: "Type an RTL run (for example Arabic) inside an LTR sentence in Name, then select across the boundary: the highlight is drawn as separate rectangles in visual order that match the logical range."
		}
		{
			id: "TP-127"
			rule: "An unfocused field keeps its selection (hidden or inactive colour); refocusing by Tab restores it"
			app: "tp-106"
			steps: (['idle' 'dbl:@textbox:Name^+12' 'wait:800' 'click:@textbox:Other' 'expect-sel:@textbox:Name|0,9' 'key:shift+tab' 'expect-sel:@textbox:Name|0,9'] | str join ';')
		}
		{
			id: "TP-128"
			rule: "Caret blinks at the system rate and starts visible on focus"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'expect-caret:@textbox:Name|shown'] | str join ';')
		}
		{
			id: "TP-129"
			rule: "The caret stays solid while typing, moving or clicking, and for a while after"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:abc' 'wait:200' 'expect-caret:@textbox:Name|shown'] | str join ';')
		}
		{
			id: "TP-130"
			rule: "The caret blinks only while the field has focus in the key window and resumes blinking after a short pause"
			manual: "Click Name and watch the caret blink. Type: it stays solid, then blinks again after about a second without typing. Switch to another window: the caret stops blinking."
		}
		{
			id: "TP-131"
			rule: "Caret blink uses the frame clock; an idle focused field redraws only at blink transitions"
			manual: "Focus an empty Name and leave it idle for ten seconds with a paint counter (DUI trace): the count rises only about twice per second at blink transitions, not continuously."
		}
		{
			id: "TP-132"
			rule: "The caret is hidden while a non-empty selection exists and while composing"
			app: "tp-106"
			steps: (['idle' 'dbl:@textbox:Name^+12' 'expect-caret:@textbox:Name|hidden' 'key:right' 'expect-caret:@textbox:Name|shown' 'compose:ni' 'expect-caret:@textbox:Name|hidden' 'compose:'] | str join ';')
		}
		{
			id: "TP-133"
			rule: "The caret is hidden when the window is inactive; an inactive field's selection remains"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'expect-caret:@textbox:Name|shown' 'window:blur' 'expect-caret:@textbox:Name|hidden' 'window:focus' 'wait:800' 'dbl:@textbox:Name^+12' 'window:blur' 'expect-caret:@textbox:Name|hidden' 'expect-sel:@textbox:Name|0,9' 'window:focus'] | str join ';')
		}
		{
			id: "TP-134"
			rule: "Caret width and colour are configurable; width is in DIPs at the display scale and does not change IME geometry"
			manual: "Set a wider caret and a red colour in the field style of a test build. The caret is drawn at the new width, crisp at 2x, and the IME candidate window does not move when the width changes."
		}
		{
			id: "TP-135"
			rule: "The caret is scrolled into view after typing, paste, click, drag, undo and caret keys"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Long~-4' 'type:xyzxyzxyz' 'expect-caret-in-view:@textbox:Long' 'key:home' 'expect-caret-in-view:@textbox:Long' 'paste:abc' 'expect-caret-in-view:@textbox:Long'] | str join ';')
		}
		{
			id: "TP-136"
			rule: "Programmatic text updates keep the user's scroll position unless the caret was at the end"
			app: "tp-106"
			steps: (['idle' 'wheel:@textarea:Log|-120' 'expect-scroll:@textarea:Log|middle' 'click:@button:Append line' 'expect-scroll:@textarea:Log|middle' 'click:@textarea:Log~-4' 'key:bottom' 'click:@button:Append line' 'expect-scroll:@textarea:Log|end'] | str join ';')
		}
		{
			id: "TP-137"
			rule: "An unfocused single-line field that overflows shows the start of its text; refocusing by click scrolls to the click point"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Long~-4' 'key:end' 'expect-scroll:@textbox:Long|end' 'click:@textbox:Other' 'expect-scroll:@textbox:Long|start' 'click:@textbox:Long~-4' 'expect-caret-in-view:@textbox:Long'] | str join ';')
		}
		{
			id: "TP-138"
			rule: "Focus by Tab scrolls the view so the end of the selection (caret) is visible"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Other' 'key:tab' 'expect-scroll:@textbox:Long|end'] | str join ';')
		}
		{
			id: "TP-139"
			rule: "A layout resize that re-wraps text keeps the caret visible"
			app: "tp-106"
			steps: (['idle' 'click:@textarea:Notes~-4' 'key:bottom' 'type:the quick brown fox jumps over the lazy dog' 'size:420x760' 'wait:300' 'expect-caret-in-view:@textarea:Notes'] | str join ';')
		}
		{
			id: "TP-140"
			rule: "Text and selection are clipped to the field's rounded corners and padding when scrolled"
			manual: "Scroll Log so its text runs under the rounded corners and the padding, then select a line: the text and the highlight are clipped at the corners and the padding edge."
		}
		{
			id: "TP-141"
			rule: "Wheel and trackpad scrolling of a field does not move the caret or selection"
			app: "tp-106"
			steps: (['idle' 'click:@textarea:Notes~-4' 'key:bottom' 'type:x' 'wheel:@textarea:Notes|96' 'expect-scroll:@textarea:Notes|middle' 'expect-sel:@textarea:Notes|none'] | str join ';')
		}
		{
			id: "TP-142"
			rule: "The pointer is an I-beam over editable and selectable text and an arrow over disabled fields"
			app: "tp-106"
			steps: (['idle' 'move:@textbox:Name~-4' 'idle' 'expect-cursor:text' 'move:@text:Block B' 'idle' 'expect-cursor:text' 'move:@textbox:Off' 'idle' 'expect-cursor:default'] | str join ';')
		}
		{
			id: "TP-143"
			rule: "The I-beam becomes an arrow over a selection being dragged, and a drag cursor during a text drop"
			manual: "Select a word in Name, press on it and hold, then move slowly: the pointer becomes an arrow while the selection is the drag source and a drag cursor over a valid drop target."
		}
		{
			id: "TP-144"
			rule: "The pointer hides while typing and reappears on mouse move"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:a' 'expect-pointer:hidden' 'move:@textbox:Name~-4' 'expect-pointer:shown'] | str join ';')
		}
		{
			id: "TP-145"
			rule: "The I-beam rotates in vertical writing mode (optional)"
			manual: "Optional. In a vertical writing mode field, hover over the text: the I-beam is rotated to match the vertical text direction."
		}
		{
			id: "TP-146"
			rule: "Placeholder shows only when the text is empty and not composing; it stays visible while the empty field is focused"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Hint' 'expect-placeholder:@textbox:Hint|Search files' 'type:a' 'expect-placeholder:@textbox:Hint|none' 'key:backspace' 'expect-placeholder:@textbox:Hint|Search files' 'compose:ni' 'expect-placeholder:@textbox:Hint|none' 'compose:' 'expect-placeholder:@textbox:Hint|Search files'] | str join ';')
		}
		{
			id: "TP-147"
			rule: "Placeholder is not selectable, copyable or hit-testable: a click on it places the caret at 0"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Hint^+30' 'expect-sel:@textbox:Hint|0,0' 'clip:keep' 'wait:800' 'dbl:@textbox:Hint^+12' 'key:mod+c' 'expect-clip:keep' 'expect-placeholder:@textbox:Hint|Search files'] | str join ';')
		}
		{
			id: "TP-148"
			rule: "Placeholder uses a secondary colour with enough contrast; it truncates with an ellipsis in single line and wraps in multiline"
			manual: "Look at Hint and Notes with no text: the placeholder is a secondary colour with enough contrast. A long placeholder truncates with an ellipsis in Hint and wraps in a multiline field."
		}
		{
			id: "TP-149"
			rule: "The caret is drawn at the start of the text (RTL: right edge) over the placeholder, not after it"
			manual: "Focus an empty RTL field that has a placeholder: the caret sits at the right edge over the placeholder, not after the placeholder text."
		}
		{
			id: "TP-150"
			rule: "The field implements the text-input-client contract: marked range, selected range, attributed substring, character rect and character index for a point"
			manual: "Use an input method with Accessibility Inspector or a text-input debugger: during a composition in Name, the marked range, selected range, substring, character rect and index for a point all match what is drawn."
		}
		{
			id: "TP-151"
			rule: "Marked text is drawn inline with the input method's underline; the selected conversion clause has a thicker underline"
			manual: "Compose in Name with a Japanese input method: the marked text is inline with a thin underline, and the clause being converted has a thicker underline."
		}
		{
			id: "TP-152"
			rule: "The candidate window sits at the marked text's first rect and follows it on scroll, resize and window move"
			manual: "Compose near the bottom of the window in Name: the candidate window appears below the marked text (above when there is no room). Scroll, resize and move the window: it follows the marked text."
		}
		{
			id: "TP-153"
			rule: "The candidate window is positioned in screen coordinates on multi-monitor, Retina and non-zero origin displays"
			manual: "Move the window to a second display or a non-zero origin on a Retina screen, compose in Name: the candidate window appears next to the marked text on the same screen."
		}
		{
			id: "TP-154"
			rule: "SetMarkedText with no replacement range replaces the current marked range, or the selection if there is none"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'expect-marked:@textbox:Name|ni' 'compose:nihao' 'expect-marked:@textbox:Name|nihao' 'paste:nihao' 'expect:value="Quarterly reportnihao"' 'wait:800' 'dbl:@textbox:Name^+12' 'compose:ni' 'expect-marked:@textbox:Name|ni' 'paste:ni' 'expect:value="ni reportnihao"'] | str join ';')
		}
		{
			id: "TP-155"
			rule: "ReplaceText commits and clears the marked text"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'paste:你' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly report你"'] | str join ';')
		}
		{
			id: "TP-156"
			rule: "While composing, Enter confirms the composition and does not submit the field"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'key:enter' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportni"' 'expect-not:submitted'] | str join ';')
		}
		{
			id: "TP-157"
			rule: "While composing, Escape cancels the composition"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'key:esc' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly report"'] | str join ';')
		}
		{
			id: "TP-158"
			rule: "While composing, key presses trigger no app shortcuts"
			app: "tp-106"
			steps: (['idle' 'click:@heading:Text fields' 'key:mod+j' 'expect:shortcuts: 1' 'click:@textbox:Name~-4' 'compose:ni' 'expect-marked:@textbox:Name|ni' 'key:mod+j' 'expect:shortcuts: 1' 'compose:'] | str join ';')
		}
		{
			id: "TP-159"
			rule: "While composing, arrow keys go to the IME for candidates and do not move the caret"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:nihao' 'key:left' 'expect-marked:@textbox:Name|nihao' 'key:right' 'expect-marked:@textbox:Name|nihao'] | str join ';')
		}
		{
			id: "TP-160"
			rule: "The window tells the system whether the focused field takes composition; a field that cannot take it leaves no text input active"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'expect-text-input:on' 'click:@heading:Text fields' 'expect-text-input:off'] | str join ';')
		}
		{
			id: "TP-161"
			rule: "A composition is committed on blur, on click elsewhere, on window deactivation and on programmatic text set"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:ni' 'click:@textbox:Other' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportni"' 'wait:800' 'click:@textbox:Name~-4' 'compose:ab' 'window:blur' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportniab"' 'window:focus'] | str join ';')
		}
		{
			id: "TP-162"
			rule: "Composing over a selection replaces it at the first marked insertion; cancelling restores the selection"
			app: "tp-106"
			steps: (['idle' 'dbl:@textbox:Name^+12' 'compose:ni' 'expect-marked:@textbox:Name|ni' 'key:esc' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly report"' 'expect-sel:@textbox:Name|0,9'] | str join ';')
		}
		{
			id: "TP-163"
			rule: "Maxlength applies to committed text; marked text is not blocked and is trimmed at commit"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Limited' 'compose:abcdefg' 'expect-marked:@textbox:Limited|abcdefg' 'compose:' 'paste:abcdefg' 'expect:value="abcde"'] | str join ';')
		}
		{
			id: "TP-164"
			rule: "Text inserted while the window is not key still reaches the focused field"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'window:blur' 'type:zz' 'window:focus' 'expect:value="Quarterly reportzz"'] | str join ';')
		}
		{
			id: "TP-165"
			rule: "A dead key shows its accent as marked text; the next key composes it"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:´' 'expect-marked:@textbox:Name|´' 'compose:' 'paste:é' 'expect:value="Quarterly reporté"'] | str join ';')
		}
		{
			id: "TP-166"
			rule: "A Cmd shortcut pressed during a dead-key sequence is not composed, and the dead key is cancelled or committed"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'compose:´' 'key:mod+c' 'expect-marked:@textbox:Name|none' 'expect-not:´c' 'expect-not:ç'] | str join ';')
		}
		{
			id: "TP-167"
			rule: "Press-and-hold on a letter shows an accent popup on mac; picking an accent replaces the letter; not shown in password or number fields"
			manual: "On macOS with press-and-hold on, hold the e key in Name: an accent popup appears and picking one replaces the e. Hold e in Secret: no popup and the key repeats."
		}
		{
			id: "TP-168"
			rule: "The press-and-hold popup is placed from the caret; choosing by number or arrow and Return replaces the preceding character as one undo step"
			manual: "Hold e in Name, choose an accent with the number key or arrow and Return: the popup is placed at the caret, the e is replaced, and one Cmd+Z undoes it."
		}
		{
			id: "TP-169"
			rule: "The Emoji and Symbols picker inserts at the caret or replaces the selection"
			manual: "Put the caret in the middle of Name, open Emoji and Symbols (Ctrl+Cmd+Space) and pick an emoji: it is inserted at the caret, or replaces the selection if one exists."
		}
		{
			id: "TP-170"
			rule: "Dictation inserts text as marked text while speaking, commits it, and replaces a selection when it starts"
			manual: "Select a word in Name, start dictation (Fn Fn) and speak: the words appear as marked text, replace the selection, and commit when dictation stops."
		}
		{
			id: "TP-171"
			rule: "Reconversion works: selecting committed text and triggering the IME converts it"
			manual: "Select committed Japanese text in Name and trigger reconversion from the input method: the selected text is offered as the conversion source."
		}
		{
			id: "TP-172"
			rule: "Marked text is included in document queries at absolute offsets and is excluded from undo until commit"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:ab' 'compose:cd' 'expect-marked:@textbox:Name|cd' 'key:mod+z' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportab"'] | str join ';')
		}
		{
			id: "TP-173"
			rule: "Voice Control select and insert commands work through the text input client"
			manual: "Turn on Voice Control, focus Name with Quarterly report: say select report, then insert after Quarterly. The words are selected and text is inserted at the right place."
		}
		{
			id: "TP-174"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Windows: the IME composition window follows the caret. Linux: IBus or Fcitx preedit works with surrounding text and cursor rectangle"
			manual: "On Windows, compose in Name: the candidate list follows the caret. On Linux with IBus or Fcitx, compose in Name: the preedit appears at the caret and the candidate list follows it."
		}
		{
			id: "TP-175"
			rule: "Direct insertion when no IME is active is not marked text"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'type:ab' 'expect-marked:@textbox:Name|none' 'expect:value="Quarterly reportab"'] | str join ';')
		}
		{
			id: "TP-176"
			rule: "A field removed mid-composition cancels its composition in the IME, so the next field starts clean"
			manual: "Compose in Hint, then have the app remove Hint while the composition is still open (not by clicking away). Focus Other and type: no stale marked text appears in Other."
		}
		{
			id: "TP-179"
			rule: "Smart quotes, dashes, autocorrect and auto-capitalise are switchable per field and off for passwords, URLs, email and code"
			app: "tp-106"
			needs: "dui has no text substitution; the test assumes smart quotes are on in multiline prose fields"
			steps: (['platform:mac' 'idle' 'click:@textarea:Notes~-4' 'key:bottom' 'type:"x"' 'expect:“x”'] | str join ';')
		}
		{
			id: "TP-180"
			rule: "Text replacements expand on Space or punctuation when enabled and are one undo step"
			manual: "Add a text replacement in System Settings, type its trigger then Space in Notes: it expands. One Cmd+Z undoes the expansion."
		}
		{
			id: "TP-181"
			rule: "Smart quotes convert on typing only, not on paste; undo reverts the conversion first"
			manual: "Type a straight double quote in Notes: it becomes a curly quote. Undo reverts the conversion first. Paste a straight quote: it stays straight."
		}
		{
			id: "TP-187"
			rule: "Writing Tools appear on selected text in fields that support it and can be turned off per field"
			manual: "On macOS 15 or later, select text in Notes: Writing Tools appears. Turn it off for the field and it no longer appears."
		}
		{
			id: "TP-188"
			rule: "Inline predictive text can be disabled per field"
			manual: "On macOS 14 or later, type in Notes: predictive text appears inline. Turn it off for the field and it stops."
		}
		{
			id: "TP-189"
			only: "mac"
			rule: "A password field shows bullets, never exposes plaintext through copy, cut, drag or accessibility, and enables secure event input"
			app: "tp-106"
			needs: "dui has no text drag, so the drag part of the rule is not checked"
			steps: (['idle' 'clip:keep' 'click:@password:Secret' 'type:hunter2' 'key:mod+a' 'key:mod+c' 'expect-clip:keep' 'key:mod+x' 'expect-sel:@password:Secret|0,7' 'expect-not:hunter2' 'expect-secure-input:on'] | str join ';')
		}
		{
			id: "TP-190"
			rule: "A password field disables IME composition"
			app: "tp-106"
			steps: (['idle' 'click:@password:Secret' 'compose:ni' 'expect-marked:@password:Secret|none' 'compose:'] | str join ';')
		}
		{
			id: "TP-191"
			rule: "Double-click in a password field selects all text; Option+arrow moves by character"
			app: "tp-106"
			manual: "Conflicts with TK-145, which follows macOS: Option+arrow in a password field moves over the whole value as one word. Type ab cd in Secret and double-click it: all text is selected."
		}
		{
			id: "TP-192"
			only: "mac"
			rule: "Secure input is disabled again on blur, so no other field keeps it"
			app: "tp-106"
			steps: (['idle' 'click:@password:Secret' 'expect-secure-input:on' 'click:@textbox:Name' 'expect-secure-input:off'] | str join ';')
		}
		{
			id: "TP-193"
			rule: "A password reveal toggle, if present, swaps bullets for text without losing the selection; copy works only while revealed (option)"
			manual: "Optional. If the password field has a reveal toggle, toggle it with a selection and the caret set: the selection is kept. Copy works only while revealed."
		}
		{
			id: "TP-194"
			rule: "Paste is permitted in a password field"
			app: "tp-106"
			steps: (['idle' 'clip:hunter2' 'click:@password:Secret' 'key:mod+v' 'expect-sel:@password:Secret|7,7' 'expect-not:hunter2'] | str join ';')
		}
		{
			id: "TP-195"
			rule: "A number field accepts only digits, sign, locale decimal separator and exponent; other typed characters are ignored"
			needs: "dui has no number field, so @spinbutton:Quantity is not found"
			steps: (['idle' 'click:@spinbutton:Quantity' 'key:mod+a' 'type:a1b2' 'expect:spinbutton "Quantity" value="12"'] | str join ';')
		}
		{
			id: "TP-196"
			rule: "A number field steps with Up and Down by its step, and one step is one undo step"
			needs: "dui has no number field, so @spinbutton:Quantity is not found"
			steps: (['idle' 'click:@spinbutton:Quantity' 'key:mod+a' 'type:5' 'key:up' 'expect:spinbutton "Quantity" value="6"' 'key:mod+z' 'expect:spinbutton "Quantity" value="5"'] | str join ';')
		}
		{
			id: "TP-197"
			rule: "A search field shows a clear button when non-empty; clearing keeps focus; Escape clears first"
			app: "tp-106"
			steps: (['idle' 'click:@searchbox:Search' 'type:abc' 'expect:button "Clear search"' 'key:esc' 'expect-not:value="abc"' 'expect:searchbox "Search" focused'] | str join ';')
		}
		{
			id: "TP-198"
			rule: "A search field shows a magnifier icon at the leading edge and keeps its text on Enter"
			app: "tp-106"
			steps: (['idle' 'expect:image "Search"' 'click:@searchbox:Search' 'type:cats' 'key:enter' 'expect:searchbox "Search" value="cats"'] | str join ';')
		}
		{
			id: "TP-199"
			rule: "Read-only selectable text can be selected and copied but not cut, pasted or typed into"
			app: "tp-106"
			steps: (['idle' 'dbl:@text:Read only^+10' 'key:mod+c' 'expect-clip:Read' 'key:mod+x' 'expect:text "Read only paragraph one"'] | str join ';')
		}
		{
			id: "TP-200"
			rule: "Selectable text has one global selection: clicking elsewhere clears it and a selection in another block replaces it"
			app: "tp-106"
			steps: (['idle' 'dbl:@text:Read only^+10' 'expect-sel:@text:Read only|0,4' 'wait:800' 'dbl:@text:Block B^+10' 'expect-sel:@text:Read only|none' 'expect-sel:@text:Block B|0,5' 'click:@heading:Text fields' 'expect-sel:@text:Block B|none'] | str join ';')
		}
		{
			id: "TP-201"
			rule: "A disabled field is greyed and cannot be focused or selected; a read-only field can be selected and copied but not edited"
			app: "tp-106"
			steps: (['idle' 'expect:textbox "Off" value="Disabled text" disabled' 'click:@textbox:Off' 'expect-sel:@textbox:Off|none' 'click:@textbox:Locked' 'key:mod+a' 'expect-sel:@textbox:Locked|0,14' 'key:mod+c' 'expect-clip:Read only text' 'type:zz' 'expect-not:zz'] | str join ';')
		}
		{
			id: "TP-202"
			rule: "A single-line field shows an end ellipsis when unfocused and overflowing (optional); focused it shows scrolled text without ellipsis"
			manual: "Optional. Long in the fixture has overflowing text: unfocused it ends with an ellipsis; focused it shows the scrolled text with no ellipsis."
		}
		{
			id: "TP-203"
			rule: "A field in a form lines its label up with the first text baseline"
			manual: "In a form row, check the label of a field aligns with the baseline of the first line of its text, at 1x and 2x scale."
		}
		{
			id: "TP-204"
			rule: "Right-aligned single-line text keeps click hit-testing in sync with the alignment offset"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Right^+4' 'expect-sel:@textbox:Right|0,0' 'wait:800' 'click:@textbox:Right~-4' 'expect-sel:@textbox:Right|16,16'] | str join ';')
		}
		{
			id: "TP-205"
			rule: "A programmatic value set to the same text keeps the selection; a different text clamps the selection to the new length"
			app: "tp-106"
			steps: (['idle' 'click:@textbox:Name~-4' 'key:mod+a' 'expect-sel:@textbox:Name|0,16' 'key:mod+r' 'expect-sel:@textbox:Name|0,16' 'key:mod+l' 'expect:value="Hi"' 'expect-sel:@textbox:Name|0,2'] | str join ';')
		}
		{
			id: "TP-207"
			rule: "Trackpad two-finger scroll scrolls a field"
			app: "tp-106"
			steps: (['idle' 'wheel:@textarea:Log|-120' 'expect-scroll:@textarea:Log|middle'] | str join ';')
		}
		{
			id: "TP-208"
			rule: "Touch: tap places the caret, double-tap selects a word, long-press shows handles and a magnifier, and handles extend the selection with auto-scroll"
			manual: "On a touchscreen (Windows or Linux) in Name: tap places the caret, double-tap selects a word, long-press shows handles and a magnifier, and dragging a handle extends the selection with auto-scroll at the edge."
		}
		{
			id: "TP-209"
			rule: "A pen or stylus press is treated as a primary click"
			app: "tp-106"
			steps: (['idle' 'pen:@textbox:Name~-4' 'expect-sel:@textbox:Name|16,16' 'wait:800' 'pen:@textbox:Name^-2' 'expect-sel:@textbox:Name|0,0'] | str join ';')
		}
		{
			id: "TP-210"
			rule: "Typing, Enter and undo work at the start, middle and end of a very long text, with the caret in view"
			app: "tp-210"
			steps: (['idle' 'click:@textarea:File' 'key:top' 'type:A' 'expect:text "first: Aline 0"' 'key:enter' 'expect:text "lines: 20001"' 'expect-caret-row:@textarea:File|1' 'expect-caret-in-view:@textarea:File' 'key:bottom' 'type:Z' 'expect:text "last: line 19999Z"' 'expect-caret-in-view:@textarea:File' 'key:up' 'key:up' 'key:enter' 'expect:text "lines: 20002"' 'expect-caret-in-view:@textarea:File' 'key:mod+z' 'key:mod+z' 'key:mod+z' 'key:mod+z' 'expect:text "lines: 20000"' 'expect:text "first: line 0"' 'expect:text "last: line 19999"'] | str join ';')
		}
		{
			id: "TP-211"
			rule: "Deleting, undoing and pasting over all of a very long text"
			app: "tp-210"
			steps: (['idle' 'click:@textarea:File' 'key:mod+a' 'key:backspace' 'expect:text "lines: 1"' 'expect-caret-row:@textarea:File|0' 'key:mod+z' 'expect:text "lines: 20000"' 'expect:text "last: line 19999"' 'key:mod+a' 'paste:one' 'expect:text "lines: 1"' 'expect:text "last: one"' 'expect-caret-row:@textarea:File|0' 'key:mod+z' 'expect:text "lines: 20000"'] | str join ';')
		}
		{
			id: "TP-212"
			rule: "Composing in a very long text shows the marked text at the caret, and cancels or commits it"
			app: "tp-210"
			steps: (['idle' 'click:@textarea:File' 'key:bottom' 'compose:にほ' 'expect-marked:@textarea:File|にほ' 'expect-caret-in-view:@textarea:File' 'expect:text "last: line 19999"' 'compose:' 'expect-marked:@textarea:File|none' 'expect:text "last: line 19999"' 'compose:日' 'type:日本' 'expect:text "last: line 19999日本"' 'key:mod+z' 'expect:text "last: line 19999"'] | str join ';')
		}
		{
			id: "TP-213"
			rule: "A very long text the app changes, replaces or wraps differently is laid out again, and typing goes on"
			app: "tp-210"
			steps: (['idle' 'click:@textarea:File' 'key:top' 'key:mod+j' 'expect:text "first: from the app"' 'expect:text "lines: 20001"' 'key:bottom' 'type:!' 'expect:text "last: line 19999!"' 'expect-caret-row:@textarea:File|20000' 'key:mod+l' 'idle' 'key:bottom' 'type:?' 'expect:text "last: line 19999!?"' 'expect-caret-in-view:@textarea:File' 'key:mod+l' 'idle' 'key:bottom' 'key:up' 'expect-caret-row:@textarea:File|19999' 'key:mod+r' 'expect:text "lines: 20000"' 'expect:text "first: line 0"'] | str join ';')
		}
	]
}
