# TP-001..TP-105: text fields, pointer, selection, drag, clipboard. Fixture: apps/tp-001.
# Mono offsets: ^+20 = caret 2, ^+30 = 3, ^+40 = 4, ^+50 = 5, ^+60 = 6, ^+70 = 7, ^+80 = 8, ^+90 = 10, ^+120 = 13, ~ = end.

const APP = "tp-001"
const SEL = 'click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;'
const ALPHA = 'click:@textbox:Mono;key:mod+a;paste:alpha beta gamma;'

export def items [] {
	[
		{
			id: "TP-001"
			rule: "Primary press in a laid-out field puts the caret at the hit index and starts a drag"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c3;expect-sel:@textbox:Mono|3,3;wait:600;drag:@textbox:Mono^c3>@textbox:Mono^c8;expect-sel:@textbox:Mono|3,8'
		}
		{
			id: "TP-002"
			rule: "Only the primary button places the caret or selects; right and middle presses never change the caret through the press path"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+30;expect-sel:@textbox:Mono|3,3;mdrag:@textbox:Mono^+80>@textbox:Mono^+80;expect-sel:@textbox:Mono|3,3;rclick:@textbox:Mono^+80;key:esc;expect-sel:@textbox:Mono|3,3'
		}
		{
			id: "TP-003"
			rule: "Click left of the first glyph puts the caret at 0; right of the last glyph on a line puts it at that line's end, before the newline"
			app: $APP
			steps: 'idle;click:@textbox:Mono^;expect-sel:@textbox:Mono|0,0;click:@textbox:Mono~;expect-sel:@textbox:Mono|16,16;click:@textarea:Brief^+290;expect-sel:@textarea:Brief|10,10'
		}
		{
			id: "TP-004"
			rule: "Click below the last line of a multiline field puts the caret at the end of the text; above the first line puts it at 0"
			app: $APP
			steps: 'idle;click:@textarea:Brief~;expect-sel:@textarea:Brief|13,13;drag:@textarea:Brief^+20>614,60;expect-sel:@textarea:Brief|0,2'
		}
		{
			id: "TP-005"
			rule: "Click in the padding of the field, outside the glyph box, still places the caret at the nearest offset"
			app: $APP
			steps: 'idle;click:@textbox:Mono~;expect-sel:@textbox:Mono|16,16;click:@textbox:Mono^;expect-sel:@textbox:Mono|0,0'
		}
		{
			id: "TP-006"
			rule: "Click on an empty field places the caret at 0 and focuses it"
			app: $APP
			steps: 'idle;click:@textbox:Name;expect:textbox "Name" focused;expect-sel:@textbox:Name|0,0'
		}
		{
			id: "TP-007"
			rule: "Click on a wrapped line's right edge puts the caret at the visual line end (upstream affinity), not the start of the next line"
			app: $APP
			steps: 'idle;click:@textarea:Notes^+268;key:shift+home;expect-sel:@textarea:Notes|0,+'
		}
		{
			id: "TP-008"
			rule: "Click in the right half of a glyph puts the caret after it; the left half puts it before"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;expect-sel:@textbox:Mono|2,2;click:@textbox:Mono^+30;expect-sel:@textbox:Mono|3,3'
		}
		{
			id: "TP-009"
			rule: "Caret placement never lands inside a grapheme cluster (emoji ZWJ sequence)"
			app: $APP
			steps: 'idle;click:@textbox:Name;paste:a👨‍👩‍👧b;click:@textbox:Name^+22;type:X;expect:👨‍👩‍👧;expect-not:👨X'
		}
		{
			id: "TP-010"
			rule: "Click inside a bidi run places the caret at the logical index matching the visual x; at the edges of the RTL run the caret is at its logical ends"
			app: $APP
			steps: 'idle;click:@textbox:Mixed^c4+1;expect-sel:@textbox:Mixed|14,14;wait:600;click:@textbox:Mixed^a4-2;expect-sel:@textbox:Mixed|4,4;wait:600;click:@textbox:Mixed^c10;expect-sel:@textbox:Mixed|10,10'
		}
		{
			id: "TP-011"
			rule: "Right-to-left field: clicking left of the text places the caret at the logical end, drawn at the right edge (not clipped)"
			app: $APP
			steps: 'idle;click:@textbox:Arabic^;expect-sel:@textbox:Arabic|25,25;expect-caret-in-view:@textbox:Arabic'
		}
		{
			id: "TP-012"
			rule: "Clicking an unfocused field both focuses it and places the caret at the click point in the same press"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;expect:textbox "Mono" value="abcdefghijklmnop" focused;expect-sel:@textbox:Mono|2,2'
		}
		{
			id: "TP-013"
			rule: "Clicking an unfocused field that was last focused with a selection replaces it with the click caret"
			app: $APP
			steps: 'idle;click:@textbox:Mono;key:mod+a;click:@textbox:Name;click:@textbox:Mono^+30;expect-sel:@textbox:Mono|3,3'
		}
		{
			id: "TP-014"
			rule: "Tabbing into a single-line field selects all of its text; click-focus does not"
			app: $APP
			steps: 'idle;click:@textbox:Right;key:tab;expect:textbox "Arabic" value="مرحبا بالعالم" focused;expect-sel:@textbox:Arabic|0,25;click:@textbox:Mono^+30;expect-sel:@textbox:Mono|3,3'
		}
		{
			id: "TP-015"
			rule: "A press cancels the pending preferred column, so the next Up/Down starts from the click x"
			app: $APP
			steps: 'idle;click:@textarea:Brief^;key:right;key:right;key:right;key:down;click:@textarea:Brief~;key:up;expect-sel:@textarea:Brief|2,2'
		}
		{
			id: "TP-016"
			rule: "A press during IME composition commits the composition first, then places the caret"
			app: $APP
			steps: 'idle;click:@textbox:Name;type:ab;compose:にほ;click:@textbox:Name^;type:c;expect:value="cabにほ"'
		}
		{
			id: "TP-017"
			rule: "Clicking a disabled field does not focus it or place a caret; a read-only field is focused and gets a caret, and takes no edits"
			app: $APP
			steps: 'idle;click:@textbox:Disabled^+30;expect-not:value="Locked" focused;expect-sel:@textbox:Disabled|none;click:@textbox:Read only^;expect:textbox "Read only" value="Fixed text" focused readonly;expect-sel:@textbox:Read only|0,0;type:zz;expect:value="Fixed text"'
		}
		{
			id: "TP-018"
			rule: "A press on an element that disappears mid-press releases the drag without leaving dragging state stuck"
			app: $APP
			steps: 'idle;press:@textbox:Mono^+30;a11y:press|@Hide mono;move:@textbox:Name;release;click:@textbox:Name;type:ok;expect:value="ok"'
		}
		{
			id: "TP-019"
			rule: "A press on a field's visible scrollbar does not start a text selection"
			app: $APP
			steps: 'idle;click:@textarea:Notes^+30;key:mod+a;click:@textarea:Notes~-3;expect-sel:@textarea:Notes|0,*'
		}
		{
			id: "TP-020"
			rule: "A selection press rebuilds layout and selection before paint, so a press-then-paint in the same frame shows the new caret"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;expect-sel:@textbox:Mono|2,2;expect-caret:@textbox:Mono|shown'
		}
		{
			id: "TP-021"
			rule: "Double-click selects the word under the pointer; dragging after the second press extends by whole words and keeps the original word selected"
			app: $APP
			steps: ($ALPHA + 'dbl:@textbox:Mono^+70;expect-sel:@textbox:Mono|6,10;ddrag:@textbox:Mono^+70>@textbox:Mono^+120;expect-sel:@textbox:Mono|6,16')
		}
		{
			id: "TP-022"
			rule: "Triple-click selects the whole paragraph (to the newline, not the wrapped line) in multiline fields and everything in single-line fields"
			app: $APP
			steps: 'idle;tpl:@textbox:Mono^+30;expect-sel:@textbox:Mono|0,16;tpl:@textarea:Notes^+30;expect-sel:@textarea:Notes|0,97'
		}
		{
			id: "TP-023"
			rule: "Dragging after a triple-click extends by whole paragraphs"
			app: $APP
			steps: 'idle;tdrag:@textarea:Brief^+30>@textarea:Brief~;expect-sel:@textarea:Brief|0,13'
		}
		{
			id: "TP-024"
			rule: "After a double-click, a drag before the start word flips the anchor to the original word's end; a drag after keeps the anchor at its start"
			app: $APP
			steps: ($ALPHA + 'ddrag:@textbox:Mono^+70>@textbox:Mono^;expect-sel:@textbox:Mono|0,10;ddrag:@textbox:Mono^+70>@textbox:Mono^+120;expect-sel:@textbox:Mono|6,16')
		}
		{
			id: "TP-025"
			rule: "Click count is per element: a click on a different element within the multi-click time counts as 1"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c7;click:@textbox:Name;click:@textbox:Mono^c7;expect-sel:@textbox:Mono|7,7'
		}
		{
			id: "TP-026"
			rule: "A release carries the click count of its press; the double-click still selects a word on release"
			app: $APP
			steps: 'idle;dbl:@textbox:Mono^+70;expect-sel:@textbox:Mono|0,16'
		}
		{
			id: "TP-027"
			rule: "Multi-click uses the system double-click interval and distance; a click moved beyond a few px resets the count to 1"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+70;click:@textbox:Mono^+100;expect-sel:@textbox:Mono|11,11'
		}
		{
			id: "TP-028"
			rule: "Fourth and later clicks stay at triple-click behaviour (count clamps to 3)"
			app: $APP
			steps: 'idle;tpl:@textbox:Mono^+70;click:@textbox:Mono^+70;expect-sel:@textbox:Mono|0,16'
		}
		{
			id: "TP-029"
			rule: "Double-click on whitespace selects the whitespace run, on punctuation the punctuation run, and a word followed by a space does not include the space"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono;key:mod+a;paste:ab  cd, ef;dbl:@textbox:Mono^+25;expect-sel:@textbox:Mono|2,4;dbl:@textbox:Mono^+60;expect-sel:@textbox:Mono|6,7;dbl:@textbox:Mono^+5;expect-sel:@textbox:Mono|0,2'
		}
		{
			id: "TP-030"
			rule: "Double-click word boundaries use dictionary word breaks for CJK text"
			app: $APP
			steps: 'idle;click:@textbox:Name;paste:日本語のテキスト;dbl:@textbox:Name^+30;expect-sel:@textbox:Name|0,9;dbl:@textbox:Name^+50;expect-sel:@textbox:Name|9,12'
		}
		{
			id: "TP-031"
			rule: "Double-click on a dotted identifier follows the platform rule: underscore joins words, dot and @ split (mac)"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono;key:mod+a;paste:a.b a_b;dbl:@textbox:Mono^+25;expect-sel:@textbox:Mono|2,3;dbl:@textbox:Mono^+55;expect-sel:@textbox:Mono|4,7'
		}
		{
			id: "TP-032"
			rule: "Double-click on an existing selection selects the word, not a drag"
			app: $APP
			steps: ($ALPHA + 'key:mod+a;dbl:@textbox:Mono^+70;expect-sel:@textbox:Mono|6,10')
		}
		{
			id: "TP-033"
			rule: "Double-click and drag does not select through intermediate characters; the selection snaps to word boundaries"
			app: $APP
			steps: ($ALPHA + 'ddrag:@textbox:Mono^+70>@textbox:Mono^+110;expect-sel:@textbox:Mono|6,16')
		}
		{
			id: "TP-034"
			rule: "Selecting a word by double-click does not copy to the clipboard on mac"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono;key:mod+a;paste:alpha beta gamma;clip:keep;dbl:@textbox:Mono^+70;expect-clip:keep'
		}
		{
			id: "TP-035"
			rule: "Shift+double-click extends the existing selection to the end of the clicked word"
			app: $APP
			steps: ($ALPHA + 'click:@textbox:Mono^+20;hold:shift;dbl:@textbox:Mono^+70;hold:;expect-sel:@textbox:Mono|2,10')
		}
		{
			id: "TP-036"
			rule: "Triple-click then Shift+click extends by paragraph units (mac)"
			app: $APP
			steps: 'platform:mac;idle;tpl:@textarea:Brief^+30;sclick:@textarea:Brief~;expect-sel:@textarea:Brief|0,13'
		}
		{
			id: "TP-037"
			rule: "Shift+click extends the selection from the existing anchor to the click point without changing the anchor"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c2;sclick:@textbox:Mono^c7;expect-sel:@textbox:Mono|2,7'
		}
		{
			id: "TP-038"
			rule: "Shift+click on an unfocused field with no previous selection uses the restored caret as anchor"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c2;click:@textbox:Name;sclick:@textbox:Mono^c7;expect-sel:@textbox:Mono|2,7'
		}
		{
			id: "TP-039"
			rule: "Shift+click after a prior shift-click swaps the active end only; the anchor stays put"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;sclick:@textbox:Mono^+70;sclick:@textbox:Mono^+30;expect-sel:@textbox:Mono|2,3'
		}
		{
			id: "TP-040"
			rule: "Shift+click then drag keeps extending from the same anchor"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;hold:shift;drag:@textbox:Mono^+70>@textbox:Mono^+100;hold:;expect-sel:@textbox:Mono|2,11'
		}
		{
			id: "TP-041"
			rule: "Cmd+click (mac) does not place multiple carets; Ctrl+click on mac is a right-click"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono^c2;hold:cmd;click:@textbox:Mono^c7;hold:;expect-sel:@textbox:Mono|7,7;hold:ctrl;click:@textbox:Mono^c7;hold:;expect:menuitem "Copy";key:esc'
		}
		{
			id: "TP-042"
			rule: "Option+click in a text field places the caret normally and does not open links"
			app: $APP
			steps: 'platform:mac;idle;aclick:@textbox:Mono^c7;expect-sel:@textbox:Mono|7,7'
		}
		{
			id: "TP-043"
			rule: "A click with modifiers uses the modifier state at press time, not at release"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c2;hold:shift;press:@textbox:Mono^c7;hold:;release;expect-sel:@textbox:Mono|2,7'
		}
		{
			id: "TP-044"
			rule: "Press and move extends the selection from the press index to the index under the pointer on every move"
			app: $APP
			steps: 'idle;drag:@textbox:Mono^c2>@textbox:Mono^c7;expect-sel:@textbox:Mono|2,7'
		}
		{
			id: "TP-045"
			rule: "Dragging outside the field bounds keeps selecting, clamped to the start or end of the text"
			app: $APP
			steps: 'idle;drag:@textbox:Mono^c7>@textbox:Mono^-60;expect-sel:@textbox:Mono|0,7;click:@textbox:Mono~-4;wait:600;drag:@textbox:Mono^c2>@textbox:Mono~+60;expect-sel:@textbox:Mono|2,16'
		}
		{
			id: "TP-046"
			rule: "Dragging above a multiline field selects to the text start, below selects to the text end"
			app: $APP
			steps: 'idle;drag:@textarea:Brief~>614,60;expect-sel:@textarea:Brief|0,13;click:@textarea:Brief~-4;wait:600;drag:@textarea:Brief^+20>@textarea:Brief~+60;expect-sel:@textarea:Brief|2,13'
		}
		{
			id: "TP-047"
			rule: "Dragging past the field edge auto-scrolls at a rate that grows with distance, even while the pointer is stationary outside"
			app: $APP
			steps: 'idle;press:@textarea:Notes^+25;move:@textarea:Brief^+30;wait:1000;release;expect-sel:@textarea:Notes|3,130'
		}
		{
			id: "TP-048"
			rule: "Auto-scroll in a single-line field scrolls horizontally when the pointer is beyond the field"
			app: $APP
			steps: 'idle;press:@textbox:Narrow^+30;move:@textbox:Narrow~+80;wait:500;release;expect-sel:@textbox:Narrow|*,43;expect-scroll:@textbox:Narrow|end'
		}
		{
			id: "TP-049"
			rule: "Auto-scroll stops when the pointer re-enters the field"
			app: $APP
			steps: 'idle;press:@textbox:Narrow^+30;move:@textbox:Narrow~+80;wait:300;move:@textbox:Narrow^+60;wait:500;release;expect-sel:@textbox:Narrow|3,*;expect-scroll:@textbox:Narrow|middle'
		}
		{
			id: "TP-050"
			rule: "Releasing the pointer before a frame processed the last moves still selects up to the release position"
			app: $APP
			steps: 'idle;drag:@textbox:Mono^c2>@textbox:Mono^c7;expect-sel:@textbox:Mono|2,7'
		}
		{
			id: "TP-051"
			rule: "If the app replaces the text mid-drag, selection indices are clamped with no panic and no stale selection"
			app: $APP
			steps: 'idle;press:@textbox:Mono^+70;a11y:press|@Clear mono;move:@textbox:Name;release;expect-sel:@textbox:Mono|0,0;expect-not:textbox "Mono" value="abcdefghijklmnop"'
		}
		{
			id: "TP-052"
			rule: "Losing window focus mid-drag ends the drag"
			app: $APP
			steps: 'idle;press:@textbox:Mono^+20;move:@textbox:Mono~+60;window:blur;move:@textbox:Mono^+30;expect-sel:@textbox:Mono|2,16'
		}
		{
			id: "TP-053"
			rule: "Enter after a drag release behaves normally, and blur after a drag release behaves normally"
			app: $APP
			steps: 'idle;drag:@textbox:Mono^c2>@textbox:Mono^c7;key:enter;key:right;expect-sel:@textbox:Mono|7,7;click:@textbox:Name;type:ok;expect:value="ok"'
		}
		{
			id: "TP-054"
			rule: "Drag-selection keeps the caret revealed, scrolling the field as it moves"
			app: $APP
			steps: 'idle;press:@textbox:Narrow^+30;move:@textbox:Narrow~+80;wait:300;release;expect-caret-in-view:@textbox:Narrow'
		}
		{
			id: "TP-055"
			rule: "A button's click waits for release: a drag that starts in a field and ends over a button does not click it"
			app: $APP
			steps: 'idle;press:@textbox:Mono^+20;move:@button:Clear mono;release;expect:value="abcdefghijklmnop"'
		}
		{
			id: "TP-056"
			rule: "Selection can span several read-only text blocks; a triple-click inside still selects one paragraph"
			app: $APP
			steps: 'idle;drag:@text:Block one^-2>@text:Block two~+10;key:mod+c;expect-clip:Block one is selectable.\nBlock two is selectable too.;tpl:@text:Block one^+10;key:mod+c;expect-clip:Block one is selectable.'
		}
		{
			id: "TP-057"
			rule: "Dragging a selection across a nested scroller scrolls it (the nearest scrollable ancestor)"
			app: $APP
			steps: 'idle;press:@text:Log line 1^+10;move:@text:Block one^;wait:800;release;expect-visible:@text:Log line 8'
		}
		{
			id: "TP-058"
			rule: "Press and hold on selected text, then move beyond the drag threshold, starts a text drag instead of a new selection"
			app: $APP
			steps: ($SEL + 'drag:@textbox:Mono^+40>@textbox:Mono~-4;expect:value="abghijklmnopcdef"')
		}
		{
			id: "TP-059"
			rule: "Pressing on selected text and releasing without movement collapses the selection to a caret at the click point, on mouse-up"
			app: $APP
			steps: ($SEL + 'press:@textbox:Mono^+40;expect-sel:@textbox:Mono|2,6;release;expect-sel:@textbox:Mono|4,4')
		}
		{
			id: "TP-060"
			rule: "Dragging selected text within the same field moves it by default"
			app: $APP
			steps: ($SEL + 'drag:@textbox:Mono^+40>@textbox:Mono^+1;expect:value="cdefabghijklmnop"')
		}
		{
			id: "TP-061"
			rule: "With Option held at drop, the drag copies instead of moves"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;hold:alt;drag:@textbox:Mono^+40>@textbox:Mono^+1;hold:;expect:value="cdefabcdefghijklmnop";key:mod+z;platform:linux;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;hold:ctrl;drag:@textbox:Mono^+40>@textbox:Mono^+1;hold:;expect:value="cdefabcdefghijklmnop"'
		}
		{
			id: "TP-062"
			rule: "While dragging, a drop caret tracks the pointer at valid positions; the original selection is not a drop target"
			app: $APP
			steps: ($SEL + 'press:@textbox:Mono^+40;move:@textbox:Mono^+90;expect-drop-caret:@textbox:Mono|10;move:@textbox:Mono^+40;expect-drop-caret:@textbox:Mono|none;release')
		}
		{
			id: "TP-063"
			rule: "Dropping a selection onto itself does nothing and creates no undo step"
			app: $APP
			steps: 'idle;click:@textbox:Mono;key:end;paste:Z;key:home;key:right;key:right;key:shift+right;key:shift+right;key:shift+right;key:shift+right;drag:@textbox:Mono^+40>@textbox:Mono^+40;key:mod+z;expect:value="abcdefghijklmnop";expect-not:value="abcdefghijklmnopZ"'
		}
		{
			id: "TP-064"
			rule: "Moving text by drag is one undo step that restores both removal and insertion; a copy-drop is one undo step"
			app: $APP
			steps: ($SEL + 'drag:@textbox:Mono^+40>@textbox:Mono^+1;expect:value="cdefabghijklmnop";key:mod+z;expect:value="abcdefghijklmnop";' + 'platform:mac;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;hold:alt;drag:@textbox:Mono^+40>@textbox:Mono^+1;hold:;expect:value="cdefabcdefghijklmnop";key:mod+z;expect:value="abcdefghijklmnop";platform:linux;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;hold:ctrl;drag:@textbox:Mono^+40>@textbox:Mono^+1;hold:;expect:value="cdefabcdefghijklmnop";key:mod+z;expect:value="abcdefghijklmnop"')
		}
		{
			id: "TP-065"
			rule: "The drop index is adjusted when the source range precedes the insertion point"
			app: $APP
			steps: ($SEL + 'drag:@textbox:Mono^+40>@textbox:Mono^+90;expect:value="abghijcdefklmnop"')
		}
		{
			id: "TP-066"
			rule: "Dropping text from another app inserts it at the drop point as plain text, and the dropped text is selected"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;drop-text:XYZ@textbox:Mono^+20;expect:value="abXYZcdefghijklmnop";expect-sel:@textbox:Mono|2,5'
		}
		{
			id: "TP-067"
			only: "mac"
			rule: "Dropping text on a read-only or disabled field is rejected with a forbidden cursor"
			app: $APP
			steps: 'idle;drag-over:text|@textbox:Read only^+30;expect-cursor:not_allowed;drag-leave;drop-text:XYZ@textbox:Read only^+30;expect:value="Fixed text";drop-text:XYZ@textbox:Disabled^+30;expect:value="Locked"'
		}
		{
			id: "TP-068"
			rule: "Dropping text into a single-line field replaces line breaks with spaces, as paste does"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;drop-text:a\nb@textbox:Mono^+20;expect:value="aba bcdefghijklmnop"'
		}
		{
			id: "TP-069"
			rule: "Dropping a file onto a text field never navigates the window"
			app: $APP
			steps: 'idle;drop-file:example.txt@textbox:Name;expect:textbox "Name";expect:textbox "Mono"'
		}
		{
			id: "TP-070"
			rule: "Escape cancels a text drag and restores the source untouched"
			app: $APP
			steps: ($SEL + 'dragesc:@textbox:Mono^+40>@textbox:Mono~+60;expect:value="abcdefghijklmnop"')
		}
		{
			id: "TP-071"
			rule: "Drag-and-drop can be disabled per field without disabling selection"
			app: $APP
			needs: "no per-field option to turn off text drag-and-drop (Mono still moves the text)"
			steps: 'click:@textbox:No drag^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;drag:@textbox:No drag^+40>@textbox:No drag^+90;expect-sel:@textbox:No drag|4,10;expect:textbox "No drag" value="abcdefghijklmnop"'
		}
		{
			id: "TP-072"
			rule: "Dropping onto an unfocused field focuses it and puts the caret after the dropped text"
			app: $APP
			steps: 'idle;drop-text:XY@textbox:Mono^+20;expect:textbox "Mono" value="abXYcdefghijklmnop" focused;expect-sel:@textbox:Mono|4,4'
		}
		{
			id: "TP-073"
			rule: "Dragging non-selected text starts a new selection; text drag from a password field is disallowed"
			app: $APP
			steps: 'idle;click:@textbox:Mono^c2;drag:@textbox:Mono^c7>@textbox:Mono^c11;expect-sel:@textbox:Mono|7,11;click:@password:Secret;key:mod+a;drag:@password:Secret^+30>@password:Secret~+60;expect-sel:@password:Secret|*,7'
		}
		{
			id: "TP-074"
			rule: "Right-click (and Ctrl+click on mac) opens a context menu at the pointer; the Menu key opens it at the caret"
			app: $APP
			steps: 'idle;rclick:@textbox:Mono^+20;expect:menuitem "Copy";key:esc;click:@textbox:Mono^+20;key:menu;expect:menuitem "Copy";key:esc'
		}
		{
			id: "TP-075"
			rule: "Right-click inside an existing selection keeps the selection; outside it moves the caret to the click point"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;rclick:@textbox:Mono^+40;expect-sel:@textbox:Mono|2,6;key:esc;rclick:@textbox:Mono^+90;key:esc;expect-sel:@textbox:Mono|10,10'
		}
		{
			id: "TP-076"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: right-click outside the selection moves the caret to the click point"
			app: $APP
			steps: 'platform:windows;idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;rclick:@textbox:Mono^+90;key:esc;expect-sel:@textbox:Mono|10,10'
		}
		{
			id: "TP-077"
			rule: "Right-click on an unfocused field focuses it and shows the menu"
			app: $APP
			steps: 'idle;expect-not:textbox "Mono" value="abcdefghijklmnop" focused;rclick:@textbox:Mono^+20;expect:menuitem "Copy";key:esc;expect:textbox "Mono" value="abcdefghijklmnop" focused'
		}
		{
			id: "TP-078"
			rule: "Context menu of an editable field has Undo, Redo, Cut, Copy, Paste, Delete, Select All; mac adds Substitutions, Transformations"
			app: $APP
			steps: 'platform:mac;idle;rclick:@textbox:Name;expect:menuitem "Undo";expect:menuitem "Redo";expect:separator;expect:menuitem "Cut";expect:menuitem "Copy";expect:menuitem "Paste";expect:menuitem "Delete";expect:menuitem "Select All";expect-not:Look Up;expect-not:Spelling;expect:Substitutions;expect:Transformations;key:esc'
		}
		{
			id: "TP-079"
			rule: "Cut, Copy and Delete are disabled with an empty selection; Cut, Paste, Delete and Undo are disabled when read-only; Paste is disabled with no text on the clipboard"
			app: $APP
			steps: 'idle;rclick:@textbox:Mono^+20;expect:menuitem "Cut" disabled;expect:menuitem "Copy" disabled;expect:menuitem "Delete" disabled;key:esc;rclick:@textbox:Read only^;expect:menuitem "Paste" disabled;expect:menuitem "Cut" disabled;expect:menuitem "Delete" disabled;expect:menuitem "Undo" disabled;key:esc;clip:;rclick:@textbox:Name;expect:menuitem "Paste" disabled;key:esc'
		}
		{
			id: "TP-080"
			rule: "Select All is disabled when the field is empty or all of it is already selected"
			app: $APP
			steps: 'idle;rclick:@textbox:Short;expect:menuitem "Select All" disabled;key:esc;click:@textbox:Mono;key:mod+a;rclick:@textbox:Mono^+30;expect:menuitem "Select All" disabled;key:esc'
		}
		{
			id: "TP-081"
			rule: "Read-only selectable text has Copy and Select All only; Copy is disabled with an empty selection"
			app: $APP
			steps: 'idle;rclick:@text:Block one^+5;expect:menuitem "Copy" disabled;expect:menuitem "Select All";expect-not:menuitem "Paste";expect-not:menuitem "Cut";key:esc'
		}
		{
			id: "TP-082"
			rule: "Password field menu omits Substitutions, and Cut and Copy are disabled"
			app: $APP
			steps: 'idle;rclick:@password:Secret;expect:menuitem "Cut" disabled;expect:menuitem "Copy" disabled;expect-not:Substitutions;key:esc'
		}
		{
			id: "TP-083"
			rule: "A menu item acts on the field that was right-clicked, and that field regains focus when the menu closes"
			app: $APP
			steps: 'idle;click:@textbox:Name;rclick:@textbox:Mono^+20;click:@menuitem:Select All;expect-sel:@textbox:Mono|0,16;expect:textbox "Mono" value="abcdefghijklmnop" focused'
		}
		{
			id: "TP-084"
			rule: "Context menu closes on Escape, outside click, window blur and scroll; the field selection stays visible while it is open"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;rclick:@textbox:Mono^+40;expect:menuitem "Copy";expect-sel:@textbox:Mono|2,6;key:esc;expect-not:menuitem "Copy";rclick:@textbox:Mono^+40;click:@textbox:Name^+20;expect-not:menuitem "Copy";rclick:@textbox:Mono^+40;window:blur;window:focus;expect-not:menuitem "Copy";rclick:@textbox:Mono^+40;wheel:@text:Log line 3^+10|-80;expect-not:menuitem "Copy";expect-sel:@textbox:Mono|2,6'
		}
		{
			id: "TP-085"
			rule: "Pasting multi-line text into a single-line field replaces each line break (LF, CRLF and lone CR) with one space"
			app: $APP
			steps: 'idle;click:@textbox:Name;clip:a\nb\r\nc\rd;key:mod+v;expect:value="a b c d"'
		}
		{
			id: "TP-086"
			rule: "A lone CR and CRLF are normalised to LF in a multiline field; no CR remains in the buffer"
			app: $APP
			steps: 'idle;click:@textarea:Brief^;key:mod+a;clip:a\nb\r\nc\rd;key:mod+v;key:mod+a;key:mod+c;expect-clip:a\nb\nc\nd'
		}
		{
			id: "TP-087"
			rule: "Paste over a non-empty selection replaces it as one operation; the caret ends after the pasted text"
			app: $APP
			steps: ($SEL + 'clip:XY;key:mod+v;expect:value="abXYghijklmnop";expect-sel:@textbox:Mono|4,4')
		}
		{
			id: "TP-088"
			rule: "Paste with an empty clipboard does nothing and creates no undo step"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;type:Q;clip:;key:mod+v;key:mod+z;expect:value="abcdefghijklmnop"'
		}
		{
			id: "TP-089"
			rule: "Paste is its own undo step, never merged with preceding typing; one undo restores the pre-paste text and selection"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;type:Q;clip:XY;key:mod+v;key:mod+z;expect:value="abQcdefghijklmnop";expect-sel:@textbox:Mono|3,3'
		}
		{
			id: "TP-090"
			rule: "Cut is copy then delete as one undo step; undo restores text and selection; the clipboard keeps the cut text"
			app: $APP
			steps: ($SEL + 'key:mod+x;expect:value="abghijklmnop";expect-clip:cdef;key:mod+z;expect:value="abcdefghijklmnop";expect-sel:@textbox:Mono|2,6')
		}
		{
			id: "TP-091"
			rule: "Copy with an empty selection leaves the clipboard unchanged"
			app: $APP
			steps: 'idle;clip:keep;click:@textbox:Mono^+20;key:mod+c;expect-clip:keep'
		}
		{
			id: "TP-092"
			rule: "Copy with an empty selection in a selectable read-only element falls through to app shortcuts"
			app: $APP
			steps: 'idle;click:@text:Block one^+5;key:mod+c;wait:200;expect:Shortcut hits: c1 v0 x0 a0 z0'
		}
		{
			id: "TP-093"
			rule: "Copy places plain UTF-8 text; the pasteboard also gets public.utf8-plain-text (mac)"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Mono;key:mod+a;paste:é日本;key:mod+a;key:mod+c;expect-clip:é日本;expect-pasteboard:public.utf8-plain-text'
		}
		{
			id: "TP-094"
			rule: "A plain field does not copy rich flavours"
			app: $APP
			needs: "no rich-text field in the fixture, so the rich-capable half is not checked"
			steps: 'idle;click:@textbox:Mono;key:mod+a;key:mod+c;expect-pasteboard-not:public.rtf;expect-pasteboard-not:public.html'
		}
		{
			id: "TP-095"
			rule: "Paste in a plain field with only HTML on the clipboard pastes the text with the markup stripped"
			app: $APP
			steps: 'idle;click:@textbox:Name;clip-html:<b>hi</b> there;key:mod+v;expect:value="hi there"'
		}
		{
			id: "TP-096"
			rule: "Cmd+Shift+V and Cmd+Option+Shift+V paste as plain text"
			app: $APP
			steps: 'platform:mac;idle;click:@textbox:Name;clip:abc;key:cmd+shift+v;expect:value="abc";clip:def;key:cmd+alt+shift+v;expect:value="abcdef"'
		}
		{
			id: "TP-097"
			rule: "Paste strips NUL and other control characters; tab in a single-line field is kept or becomes a space. win: a NUL ends text another app copies (CF_UNICODETEXT), so the paste stops there"
			app: $APP
			steps: 'idle;click:@textbox:Name;clip-hex:61016263;key:mod+v;expect:value="abc";key:mod+a;clip:a\tb;key:mod+v;expect:value="a;expect:b";expect-not:value="ab";platform:!windows;key:mod+a;clip-hex:6100620163;key:mod+v;expect:value="abc";platform:windows;key:mod+a;clip-hex:6100620163;key:mod+v;expect:value="a"'
		}
		{
			id: "TP-098"
			rule: "Paste respects maxlength: it truncates to the remaining capacity, and a selection counts as freed capacity"
			app: $APP
			steps: 'idle;click:@textbox:Short;clip:abcdefgh;key:mod+v;expect:value="abcde";key:mod+a;clip:12345678;key:mod+v;expect:value="12345"'
		}
		{
			id: "TP-099"
			rule: "Pasting very large text (e.g. 50 MB) does not freeze the UI beyond the layout cost; a limit may be applied with a defined result"
			manual: "Put a 50 MB text on the clipboard (e.g. from a file), paste it into a multiline field, and check the window keeps redrawing and the result is either the full text or a documented cap."
		}
		{
			id: "TP-100"
			rule: "An app paste hook can take the clipboard before text insertion; if it replaces the text, the replacement goes in at the caret or selection as one undo step"
			app: $APP
			needs: "dui has no paste hook on text fields, and the fixture has no Hook field"
			steps: 'idle;click:@textbox:Hook;clip:one;key:mod+v;expect:value="HOOKED";key:mod+z;expect-not:value="HOOKED"'
		}
		{
			id: "TP-101"
			rule: "Cmd+V reaches the focused text field when one is focused, and runs the window shortcut otherwise, never both"
			app: $APP
			steps: 'idle;click:@textbox:Name;clip:xy;key:mod+v;expect:value="xy";wait:200;expect:Shortcut hits: c0 v0 x0 a0 z0;click:@text:Block one^+5;key:mod+v;wait:200;expect:Shortcut hits: c0 v1 x0 a0 z0'
		}
		{
			id: "TP-102"
			rule: "Cut, Copy, Select All, Undo and Redo key equivalents are handled once, by the field or by the window"
			app: $APP
			steps: 'idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;key:mod+c;key:mod+x;key:mod+v;key:mod+a;key:mod+z;wait:200;expect:Shortcut hits: c0 v0 x0 a0 z0'
		}
		{
			id: "TP-103"
			rule: "The clipboard is read at paste time, so an external clipboard change between copy and paste is honoured"
			app: $APP
			steps: 'idle;click:@textbox:Name;clip:one;key:mod+v;expect:value="one";clip:two;key:mod+v;expect:value="onetwo"'
		}
		{
			id: "TP-104"
			rule: "Copying while a paste hook's async read is pending does not corrupt the buffer"
			manual: "Use a field whose paste hook reads the clipboard asynchronously; paste, then copy from the same field before the read finishes, and check the field text is intact."
		}
		{
			id: "TP-105"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: selecting text sets PRIMARY; middle-click pastes PRIMARY at the click point, not at the caret, without touching CLIPBOARD"
			app: $APP
			steps: 'platform:linux;idle;click:@textbox:Mono^+20;key:shift+right;key:shift+right;key:shift+right;key:shift+right;expect-primary:cdef;clip:keep;mclick:@textbox:Mono^+90;expect:value="abcdefghijcdefklmnop";expect-clip:keep'
		}
	]
}
