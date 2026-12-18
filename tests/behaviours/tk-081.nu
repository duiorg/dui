# TK-081..TK-160: text field keyboard editing, part 2. Most use the tk-081 app; TK-099 uses the gallery.

const LINE = 'idle;click:@textbox:Line;'
const BODY = 'idle;click:@textarea:Body;'
const CAP = 'idle;click:@textbox:Capped;'
const CAP_BODY = 'idle;click:@textarea:Capped body;'
const UTF16 = 'idle;click:@textbox:Utf16;'
const PASS = 'idle;click:@password:Password;'
const SECRET = 'idle;click:@textarea:Secret body;'
const RTL = 'idle;click:@textbox:Rtl;'
const HOOKED = 'idle;click:@textarea:Hooked;'
const PASTE_HOOKED = 'idle;click:@textbox:Paste hooked;'
const SHOUT = 'idle;click:@textbox:Shout;'
const TOKENS = 'idle;click:@textbox:Token input;'
const LOCKED = 'idle;click:@textbox:Locked;'
const DISABLED = 'idle;click:@textbox:Disabled;'

export def items [] {
	let a120 = 0..119
		| each { 'a' }
		| str join
	let a201 = 1..201
		| each { 'paste:xy' }
		| str join ';'
	let undo201 = 1..201
		| each { 'key:mod+z' }
		| str join ';'
	let backspace10 = 0..9
		| each { 'key:backspace' }
		| str join '|'
	let left40 = 1..40
		| each { 'key:down' }
		| str join ';'

	[
		{
			id: "TK-081"
			rule: "Ctrl+Option+Backspace is also delete word backward"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:foo bar;key:ctrl+opt+backspace;expect:value="foo ";expect-sel:@textbox:Line|4,4')
		}
		{
			id: "TK-082"
			rule: "Cmd+Backspace deletes from the caret back to the start of the visual line; with a selection, deletes only the selection. win/linux: Alt+Backspace"
			app: "tk-081"
			steps: ($LINE + 'paste:hello world;key:left;key:left;key:left;key:left;key:left;key:shift+right;key:shift+right;key:shift+right;expect-sel:@textbox:Line|6,9;platform:mac;key:cmd+backspace;expect:value="hello ld";expect-sel:@textbox:Line|6,6;platform:linux;key:alt+backspace;expect:value="ld";expect-sel:@textbox:Line|0,0;platform:windows;key:alt+backspace;expect:value="ld";expect-sel:@textbox:Line|0,0')
		}
		{
			id: "TK-083"
			rule: "Cmd+Backspace at the very start of a line deletes the preceding newline (joining the lines) rather than doing nothing"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:enter;type:cd;key:left;key:left;key:cmd+backspace;expect:value="abcd";expect-sel:@textarea:Body|2,2')
		}
		{
			id: "TK-084"
			rule: "Cmd+Delete (Cmd+Fn+Backspace) deletes to the end of the line"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:hello world;key:left;key:left;key:left;key:left;key:left;key:left;key:cmd+delete;expect:value="hello";expect-sel:@textbox:Line|5,5')
		}
		{
			id: "TK-085"
			rule: "Cmd+Backspace on a wrapped row deletes only back to that row's start (soft line); Ctrl+K kills to the paragraph end instead"
			app: "tk-081"
			# In the Body field 120 a's wrap over several rows, wherever the font breaks them.
			steps: ($BODY + $"platform:mac;paste:($a120);key:left;key:left;key:cmd+backspace;expect-sel:@textarea:Body|row-start;expect-not:value=\"aa\";key:line-end;expect-sel:@textarea:Body|row-end;key:mod+a;paste:($a120);key:left;key:left;key:ctrl+k;key:line-end;expect-sel:@textarea:Body|118,118")
		}
		{
			id: "TK-086"
			needs: "dui has no kill ring; the yank check needs TK-114"
			rule: "Ctrl+K deletes from the caret to the end of the paragraph and stores it in the kill ring (not the system clipboard)"
			app: "tk-081"
			steps: ('platform:mac;clip:keep;' + $LINE + 'paste:hello world;key:left;key:left;key:left;key:left;key:left;key:left;key:ctrl+k;expect:value="hello";expect-clip:keep;key:ctrl+y;expect:value="hello world"')
		}
		{
			id: "TK-087"
			rule: "Ctrl+K at the end of a paragraph deletes the newline, joining the next paragraph; at the end of the text it does nothing"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:enter;type:cd;key:left;key:left;key:left;key:ctrl+k;expect:value="abcd";expect-sel:@textarea:Body|2,2;key:line-end;key:ctrl+k;expect:value="abcd";expect-sel:@textarea:Body|4,4')
		}
		{
			id: "TK-088"
			rule: "Ctrl+K on an empty line removes that line (deletes its newline)"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:enter;key:enter;type:cd;key:left;key:left;key:left;key:ctrl+k;expect-sel:@textarea:Body|3,3;key:line-end;expect-sel:@textarea:Body|5,5')
		}
		{
			id: "TK-089"
			rule: "Cut with an empty selection does nothing and leaves the clipboard unchanged"
			app: "tk-081"
			steps: ('clip:keep;' + $LINE + 'paste:abc;key:mod+x;expect-clip:keep;expect:value="abc"')
		}
		{
			id: "TK-090"
			needs: "proposed steps repeat and burst (STEPS.md)"
			rule: "Delete/Backspace repeated by key repeat removes one grapheme per repeat, and a 10-event burst between frames deletes ten in order"
			app: "tk-081"
			steps: ($LINE + 'paste:abcdefghijklmnop;burst:' + $backspace10 + ';expect:value="abcdef";repeat:3|key:backspace;expect:value="abc"')
		}
		{
			id: "TK-091"
			rule: "Delete in a read-only field does nothing"
			app: "tk-081"
			steps: ($LOCKED + 'key:home;key:delete;expect:value="locked text";key:end;key:delete;expect:value="locked text"')
		}
		{
			id: "TK-092"
			rule: "Enter in a multiline field inserts a newline (replacing any selection); Shift+Enter also inserts a newline"
			app: "tk-081"
			steps: ($BODY + 'type:ab;key:enter;expect-sel:@textarea:Body|3,3;key:shift+enter;expect-sel:@textarea:Body|4,4;type:cd;key:shift+left;key:shift+left;key:enter;expect-sel:@textarea:Body|5,5')
		}
		{
			id: "TK-093"
			rule: "Enter in a single-line field submits instead and inserts nothing; it does not move the caret"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:enter;expect:Log: submitted;expect:value="abc";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-094"
			rule: "Ctrl+Enter inserts a line break (\\n) in a multiline field; Cmd+Enter is not a newline and goes to app shortcuts (send)"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:ctrl+enter;expect-sel:@textarea:Body|3,3;key:cmd+enter;expect:Log: send;expect-sel:@textarea:Body|3,3')
		}
		{
			id: "TK-095"
			rule: "Option+Enter inserts a newline even in a field that submits on Enter; ignored in single-line fields"
			app: "tk-081"
			steps: ('platform:mac;idle;click:@textarea:Body;type:ab;key:alt+enter;type:cd;expect-sel:@textarea:Body|5,5;click:@textbox:Line;paste:ab;key:alt+enter;expect:value="ab";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-096"
			rule: "Ctrl+O inserts a newline after the caret without moving the caret (caret stays before it)"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:left;key:ctrl+o;expect-sel:@textarea:Body|1,1;key:bottom;expect-sel:@textarea:Body|3,3')
		}
		{
			id: "TK-097"
			rule: "Tab in a multiline field inserts a tab only if configured; by default Tab moves focus; Shift+Tab backs out. Option+Tab always inserts a literal tab"
			app: "tk-081"
			steps: ($BODY + 'type:ab;key:tab;expect:textbox "Capped" focused;click:@textarea:Body;key:shift+tab;expect:textbox "Line" focused;click:@textarea:Body;platform:mac;key:bottom;key:alt+tab;type:cd;expect-sel:@textarea:Body|5,5')
		}
		{
			id: "TK-098"
			rule: "Ctrl+Tab and Ctrl+Shift+Tab move to the next/previous key view, never insert text"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:ctrl+tab;expect:textarea "Body" focused;expect:textbox "Line" value="abc";key:ctrl+shift+tab;expect:textbox "Line" value="abc" focused')
		}
		{
			id: "TK-099"
			rule: "Escape in a field with no composition or popup does not edit and is passed on to dialogs or parents; Cmd+. is equivalent"
			steps: ('idle;click:@option:Forms;idle;click:@textbox:Name;paste:abc;key:esc;expect:value="abc";click:@option:Overlays;idle;click:@Edit profile;wait:50;expect:dialog "Edit profile" modal;click:@textbox:Name;key:esc;expect-not:dialog "Edit profile";platform:mac;click:@Edit profile;wait:50;click:@textbox:Name;key:cmd+.;expect-not:dialog "Edit profile"')
		}
		{
			id: "TK-100"
			rule: "Option+Escape (and F5) trigger completion; the field offers a hook or ignores it silently"
			app: "tk-081"
			steps: ($LINE + 'paste:ab;key:alt+esc;expect:value="ab";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-101"
			needs: "proposed step keytext (STEPS.md)"
			rule: "Ctrl+\" and Ctrl+' insert a straight quote without smart substitution"
			app: "tk-081"
			steps: ($LINE + 'paste:a;keytext:ctrl+"|";' + "keytext:ctrl+'|';" + 'expect-sel:@textbox:Line|3,3;expect:value="a')
		}
		{
			id: "TK-102"
			rule: "Function keys, Insert on its own and keys without text produce no characters and reach app shortcuts"
			app: "tk-081"
			steps: ($LINE + 'paste:ab;key:insert;key:f10;expect:Log: f10;expect:value="ab";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-103"
			rule: "Unmodified and Shift-only characters type text; Cmd/Ctrl chords do not (Option types the alternate character on macOS)"
			app: "tk-081"
			steps: ($LINE + 'type:Ab1;key:mod+j;key:ctrl+j;expect:value="Ab1";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-104"
			rule: "OnTextKey hook: the app sees Enter/Tab/Escape/Backspace/arrows before the field acts and returning true suppresses the default (no newline, no submit, no focus move)"
			app: "tk-081"
			needs: "dui has no OnTextKey option; the app must return true for Enter and Tab on the Hooked field"
			steps: ($HOOKED + 'type:ab;key:enter;expect-sel:@textarea:Hooked|2,2;key:tab;expect-not:textbox "Paste hooked" focused')
		}
		{
			id: "TK-105"
			rule: "Cmd+C copies the selection (win/linux Ctrl+C, Ctrl+Insert); with no selection it leaves the clipboard unchanged"
			app: "tk-081"
			steps: ('clip:keep;' + $LINE + 'paste:hello;key:mod+c;expect-clip:keep;key:shift+left;key:shift+left;key:mod+c;expect-clip:lo;platform:windows;clip:x;key:ctrl+c;expect-clip:lo')
		}
		{
			id: "TK-106"
			rule: "Cmd+X cuts the selection (win/linux Ctrl+X, Shift+Delete) in one undo step, clipboard then holds the text"
			app: "tk-081"
			steps: ($LINE + 'paste:hello;key:shift+left;key:shift+left;key:mod+x;expect:value="hel";expect-clip:lo;key:mod+z;expect:value="hello";platform:windows;key:shift+delete;expect:value="hel";expect-clip:lo')
		}
		{
			id: "TK-107"
			rule: "Cmd+V pastes at the caret, replacing the selection, with the caret after the pasted text (win/linux Ctrl+V, Shift+Insert)"
			app: "tk-081"
			steps: ($LINE + 'clip:ab;paste:hello;key:shift+left;key:shift+left;key:mod+v;expect:value="helab";expect-sel:@textbox:Line|5,5;platform:windows;clip:cd;key:shift+left;key:shift+left;key:ctrl+v;expect:value="helcd";clip:ef;key:shift+left;key:shift+left;key:shift+insert;expect:value="helef"')
		}
		{
			id: "TK-108"
			rule: "Cmd+Option+Shift+V (Paste and Match Style) pastes plain text; for plain fields identical to paste"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;clip:ab;key:cmd+opt+shift+v;expect:value="ab";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-109"
			rule: "Paste into a single-line field replaces every newline (and CRLF, lone CR) with a single space; into multiline fields CRLF and lone CR become \\n"
			app: "tk-081"
			steps: ($BODY + 'clip:a\r\nb\rc;key:mod+v;expect-sel:@textarea:Body|5,5;' + $LINE + 'clip:a\r\nb\rc;key:mod+v;expect:value="a b c"')
		}
		{
			id: "TK-110"
			rule: "Pasting empty clipboard text changes nothing and keeps the selection"
			app: "tk-081"
			steps: ($LINE + 'paste:hello;key:shift+left;key:shift+left;clip:;key:mod+v;expect:value="hello";expect-sel:@textbox:Line|3,5')
		}
		{
			id: "TK-111"
			rule: "An onPaste hook that returns true leaves text and selection untouched"
			app: "tk-081"
			needs: "dui has no onPaste option; the app must return true for paste on the Paste hooked field"
			steps: ($PASTE_HOOKED + 'paste:abc;key:shift+left;clip:xyz;key:mod+v;expect:value="abc";expect-sel:@textbox:Paste hooked|2,3')
		}
		{
			id: "TK-112"
			rule: "Paste is cut to MaxLength, not rejected"
			app: "tk-081"
			steps: ($CAP + 'clip:hello world;key:mod+v;expect:value="hello";expect-sel:@textbox:Capped|5,5')
		}
		{
			id: "TK-113"
			rule: "Cmd+C, Cmd+X and Cmd+A in a read-only field: copy and select-all work; cut does not delete"
			app: "tk-081"
			steps: ($LOCKED + 'key:mod+a;expect-sel:@textbox:Locked|0,11;key:mod+c;expect-clip:locked text;key:mod+x;expect:value="locked text"')
		}
		{
			id: "TK-114"
			needs: "dui has no kill ring or yank"
			rule: "macOS Ctrl+Y inserts the last Ctrl+K kill (yank), not redo"
			app: "tk-081"
			steps: ($LINE + 'paste:hello world;key:left;key:left;key:left;key:left;key:left;key:left;key:ctrl+k;key:ctrl+y;expect:value="hello world"')
		}
		{
			id: "TK-115"
			needs: "dui has no kill ring or yank"
			rule: "Yank inserts at the caret and replaces a selection; with an empty kill ring does nothing"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;key:ctrl+y;expect-sel:@textbox:Line|0,0;paste:abc;key:ctrl+a;key:ctrl+k;paste:xyz;key:ctrl+a;key:shift+right;key:ctrl+y;expect:value="abcyz";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-116"
			needs: "dui has no kill ring or yank"
			rule: "Consecutive Ctrl+K presses append to one kill-ring entry; any other edit or move starts a new one"
			app: "tk-081"
			steps: ($BODY + 'platform:mac;type:ab;key:enter;type:cd;key:top;key:ctrl+k;key:ctrl+k;key:ctrl+k;key:ctrl+y;expect-sel:@textarea:Body|5,5')
		}
		{
			id: "TK-117"
			needs: "dui has no kill ring or yank"
			rule: "The kill ring is separate from the system clipboard: Ctrl+K does not change Cmd+V's content and Cmd+C does not change Ctrl+Y's"
			app: "tk-081"
			steps: ('clip:keep;' + $LINE + 'paste:abc;key:ctrl+a;key:ctrl+k;expect-clip:keep;clip:zzz;key:ctrl+y;expect:value="abc"')
		}
		{
			id: "TK-118"
			rule: "Cmd+Z undoes the last step; Cmd+Shift+Z redoes (win/linux: Ctrl+Z, Ctrl+Shift+Z, and Ctrl+Y on Windows)"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:mod+z;expect-not:textbox "Line" value=;key:mod+shift+z;expect:value="abc";platform:windows;key:ctrl+z;expect-not:textbox "Line" value=;key:ctrl+shift+z;expect:value="abc";key:ctrl+z;key:ctrl+y;expect:value="abc"')
		}
		{
			id: "TK-119"
			rule: "Consecutive typing (within one second, no caret move between) is a single undo step; a pause over one second or a caret move starts a new step"
			app: "tk-081"
			steps: ($LINE + 'type:abc;key:mod+z;expect-not:textbox "Line" value=;wait:1200;type:xy;wait:1200;type:z;key:mod+z;expect:value="xy";key:mod+z;expect-not:textbox "Line" value=')
		}
		{
			id: "TK-120"
			rule: "A paste is exactly one undo step, with the caret and selection restored on undo"
			app: "tk-081"
			steps: ($LINE + 'type:ab;paste:xyz;key:mod+z;expect:value="ab";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-122"
			rule: "Undo of typing over a selection restores the original text and selects it again"
			app: "tk-081"
			steps: ($LINE + 'paste:hello;key:shift+left;key:shift+left;type:Q;expect:value="helQ";key:mod+z;expect:value="hello";expect-sel:@textbox:Line|3,5')
		}
		{
			id: "TK-123"
			rule: "Typing after an undo drops the redo stack; Redo then does nothing"
			app: "tk-081"
			steps: ($LINE + 'type:ab;key:mod+z;wait:1200;type:c;key:mod+shift+z;expect:value="c";expect-not:value="ab"')
		}
		{
			id: "TK-124"
			rule: "Redo restores the text and the post-edit caret/selection"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:left;type:X;expect:value="abXc";key:mod+z;expect:value="abc";key:mod+shift+z;expect:value="abXc";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-125"
			rule: "Undo with an empty stack does nothing; a step that changed nothing (cancelled composition) is skipped so undo takes back the real previous edit"
			app: "tk-081"
			steps: ($LINE + 'key:mod+z;expect-sel:@textbox:Line|0,0;type:ab;wait:1200;compose:に;compose:;key:mod+z;expect-not:textbox "Line" value=;key:mod+z;expect-sel:@textbox:Line|0,0')
		}
		{
			id: "TK-126"
			rule: "A keystroke refused by MaxLength leaves no undo step"
			app: "tk-081"
			steps: ($CAP + 'paste:abcde;wait:1200;type:f;key:mod+z;expect-not:textbox "Capped" value="abcde"')
		}
		{
			id: "TK-127"
			rule: "A run of Backspaces coalesces per editor policy; every non-typing edit (paste, cut, word-delete, Ctrl+K, Enter) is its own step"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:backspace;key:backspace;key:backspace;expect-not:textbox "Line" value=;key:mod+z;expect:value="abc";paste:xy;paste:zw;key:mod+z;expect:value="abcxy"')
		}
		{
			id: "TK-128"
			rule: "History is capped (mygo 200 steps); the oldest step is dropped silently"
			app: "tk-081"
			steps: ($LINE + $a201 + ';' + $undo201 + ';expect:value="xy"')
		}
		{
			id: "TK-129"
			rule: "If the app rewrites text right after typing, the field's undo history no longer fits the text and is dropped: undo leaves the app's text"
			app: "tk-081"
			steps: ($SHOUT + 'type:ab;expect:textbox "Shout" value="AB";key:mod+z;expect:textbox "Shout" value="AB"')
		}
		{
			id: "TK-130"
			needs: "proposed step repeat (STEPS.md)"
			rule: "Repeated Cmd+Z by key repeat steps back one step each; Cmd+Z during IME composition belongs to the IME"
			app: "tk-081"
			steps: ($LINE + 'paste:a;wait:1200;paste:b;wait:1200;paste:c;wait:1200;repeat:2|key:mod+z;expect:textbox "Line" value="a";key:mod+z;expect-not:textbox "Line" value=;paste:x;wait:1200;compose:に;key:mod+z;compose:;expect:textbox "Line" value="x"')
		}
		{
			id: "TK-131"
			needs: "dui has no transpose (Ctrl+T)"
			rule: "Ctrl+T (transpose) is a single undo step"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:ab;key:ctrl+t;expect:value="ba";key:mod+z;expect:value="ab"')
		}
		{
			id: "TK-132"
			needs: "dui has no transpose (Ctrl+T)"
			rule: "Ctrl+T swaps the grapheme before the caret with the one after it and moves the caret past both"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:abc;key:left;key:ctrl+t;expect:value="acb";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-133"
			needs: "dui has no transpose (Ctrl+T)"
			rule: "Ctrl+T at the end of a paragraph swaps the two graphemes before the caret; at the start of the text it does nothing"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:abc;key:ctrl+t;expect:value="acb";key:ctrl+a;key:ctrl+t;expect:value="acb";expect-sel:@textbox:Line|0,0')
		}
		{
			id: "TK-134"
			needs: "dui has no transpose (Ctrl+T)"
			rule: "Transpose swaps whole grapheme clusters (emoji sequences stay intact)"
			app: "tk-081"
			steps: ($LINE + 'platform:mac;paste:x👍🏽y;key:left;key:ctrl+t;expect:value="xy👍🏽";expect-sel:@textbox:Line|10,10')
		}
		{
			id: "TK-135"
			rule: "(opt) Mark: setMark / deleteToMark / selectToMark / swapWithMark exist in NSResponder but have no default bindings; implement only if the app opts in, with mark cleared by any edit"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:ctrl+space;expect:value="abc";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-136"
			rule: "In an RTL paragraph Left moves visually left, which is logically forward; Right the reverse. Cmd+Left goes to the visual left end of the line"
			app: "tk-081"
			steps: ($RTL + 'paste:שלום;key:home;key:left;expect-sel:@textbox:Rtl|2,2;key:right;expect-sel:@textbox:Rtl|0,0;platform:mac;key:line-start;expect-sel:@textbox:Rtl|8,8')
		}
		{
			id: "TK-137"
			rule: "At the edge of an RTL paragraph (visual left), Left moves into the next paragraph (direction flips by paragraph)"
			app: "tk-081"
			steps: ($BODY + 'type:שלום;key:enter;type:abc;key:left;key:left;key:left;key:left;expect-sel:@textarea:Body|8,8;key:left;expect-sel:@textarea:Body|9,9')
		}
		{
			id: "TK-138"
			rule: "Backspace/Delete are logical (before/after the caret in text order), not visual, in RTL text"
			app: "tk-081"
			steps: ($RTL + 'paste:שלום;key:home;key:left;expect-sel:@textbox:Rtl|2,2;key:backspace;expect:value="לום";expect-sel:@textbox:Rtl|0,0;key:delete;expect:value="ום"')
		}
		{
			id: "TK-139"
			rule: "Ctrl+Cmd+Option+Left/Right/Down set the paragraph or text writing direction (LTR/RTL/natural) in rich fields; plain fields may ignore"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:ctrl+cmd+opt+left;key:ctrl+cmd+opt+right;key:ctrl+cmd+opt+down;expect:value="abc";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-140"
			rule: "Moving the caret across a boundary between LTR and RTL runs jumps visually: two Left presses at a boundary show two distinct caret positions"
			app: "tk-081"
			manual: "Type ab then שלום in the Rtl field (the mixed text sits in one paragraph). Put the caret at the boundary between b and the Hebrew, press Left twice, and check the caret is drawn in two different visual places."
		}
		{
			id: "TK-141"
			rule: "Read-only: typing, Backspace, Delete, cut, paste, Enter and Tab-insertion change nothing; Cmd+C and Cmd+A work, and Shift+arrows extend a selection"
			app: "tk-081"
			steps: ($LOCKED + 'type:x;key:backspace;key:delete;clip:zz;key:mod+v;key:enter;expect:value="locked text";key:mod+a;key:mod+c;expect-clip:locked text;key:shift+left;expect-sel:@textbox:Locked|0,10')
		}
		{
			id: "TK-142"
			rule: "Read-only fields keep focus, show no caret, and refuse input-method edits from stale callbacks"
			app: "tk-081"
			steps: ($LOCKED + 'expect:textbox "Locked" value="locked text" focused;compose:にほ;expect:value="locked text"')
		}
		{
			id: "TK-143"
			needs: "a focused text field stops arrow keys from scrolling its container (dui/scroll.odin:412)"
			rule: "Read-only: plain arrows without Shift are left to scroll containers (mygo) — decide and test one rule"
			app: "tk-081"
			steps: ($LOCKED + 'expect-hidden:@text:Last row;' + $left40 + ';expect-visible:@text:Last row;expect:value="locked text"')
		}
		{
			id: "TK-144"
			rule: "Password: Cmd+C and Cmd+X do nothing and the clipboard keeps its old content; the selection can still be deleted by Backspace"
			app: "tk-081"
			steps: ($PASS + 'type:secret;clip:keep;key:mod+a;key:mod+c;expect-clip:keep;key:mod+x;expect-clip:keep;key:backspace;expect-sel:@password:Password|0,0')
		}
		{
			id: "TK-145"
			rule: "Password: Option+Left/Right and Option+Backspace treat the whole value as one word (caret to start/end; delete to start)"
			app: "tk-081"
			steps: ($PASS + 'type:hunter two;key:word+left;expect-sel:@password:Password|0,0;key:word+right;expect-sel:@password:Password|10,10;key:word+backspace;expect-sel:@password:Password|0,0')
		}
		{
			id: "TK-146"
			rule: "Password: text, selection and range are not exposed to input-method or accessibility queries, and no layout leaks it"
			app: "tk-081"
			steps: ($PASS + 'type:hunter2;expect-not:hunter;expect-not:password "Password" value=')
		}
		{
			id: "TK-147"
			rule: "Password mode exists only on single-line fields; a multiline field with Password stays plain"
			app: "tk-081"
			steps: ($SECRET + 'type:hunter;expect:value="hunter"')
		}
		{
			id: "TK-148"
			needs: "max_len counts graphemes, not UTF-16 units (dui/component_field.odin:258)"
			rule: "MaxLength counts UTF-16 code units (like HTML maxlength): a😀b with limit 3 keeps a😀; a surrogate pair is never split"
			app: "tk-081"
			steps: ($UTF16 + 'paste:a😀b;expect:value="a😀";expect-not:value="a😀b"')
		}
		{
			id: "TK-149"
			rule: "At the limit, typing does nothing, even at a caret mid-text; a selection replaced makes room"
			app: "tk-081"
			steps: ($CAP + 'paste:abcde;key:left;key:left;type:x;expect:value="abcde";key:shift+left;key:shift+left;type:X;expect:value="aXde"')
		}
		{
			id: "TK-150"
			rule: "A value the app sets can exceed MaxLength and is not cut; user edits then only delete"
			app: "tk-081"
			steps: ('idle;click:@button:Load long;click:@textbox:Capped;expect:value="abcdefgh";type:x;expect:value="abcdefgh";key:backspace;expect:value="abcdefg"')
		}
		{
			id: "TK-151"
			rule: "Newline counts toward MaxLength in a multiline field; Enter at the limit inserts nothing"
			app: "tk-081"
			steps: ($CAP_BODY + 'type:ab;key:enter;type:c;expect-sel:@textarea:Capped body|4,4;key:enter;expect-sel:@textarea:Capped body|4,4;type:d;expect-sel:@textarea:Capped body|4,4')
		}
		{
			id: "TK-152"
			rule: "Disabled fields take no key at all and keep their text"
			app: "tk-081"
			steps: ($DISABLED + 'type:x;key:backspace;key:delete;expect:value="fixed";expect-not:textbox "Disabled" focused')
		}
		{
			id: "TK-153"
			needs: "proposed steps repeat (STEPS.md)"
			rule: "Held arrow/Backspace/letter keys repeat; every repeat acts as a fresh press (extends with Shift held, deletes, types)"
			app: "tk-081"
			steps: ($LINE + 'paste:abcdef;repeat:4|key:backspace;expect:value="ab";repeat:3|type:x;expect:value="abxxx";repeat:2|key:shift+left;expect-sel:@textbox:Line|3,5')
		}
		{
			id: "TK-154"
			needs: "proposed step burst (STEPS.md)"
			rule: "Several key events and typed text arriving in one frame apply in arrival order; a navigation key between typed characters sees the caret after the earlier text"
			app: "tk-081"
			steps: ($LINE + 'burst:type:a|type:b|key:left|type:c;expect:value="acb";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-155"
			needs: "proposed steps press and release (STEPS.md)"
			rule: "Typing while a mouse button is still down ends the drag and does not snap the caret back to the pointer"
			app: "tk-081"
			steps: ($LINE + 'paste:hello;press:@textbox:Line^;type:Z;type:Y;release;expect:value="ZYhello";expect-sel:@textbox:Line|2,2')
		}
		{
			id: "TK-156"
			rule: "Keys the field owns (arrows, Home/End, Backspace, Cmd+A/C/X/V/Z, Ctrl emacs keys on mac) are not delivered to app shortcuts; keys it does not own (F-keys, Cmd+F, Cmd+Enter) are"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:mod+a;expect-not:Log: cmd+a;key:mod+f;expect:Log: cmd+f;key:mod+enter;expect:Log: send;key:f10;expect:Log: f10')
		}
		{
			id: "TK-157"
			rule: "On an empty token-style input, Backspace is left to the app so it can remove a token"
			app: "tk-081"
			steps: ($TOKENS + 'type:alpha;key:enter;type:beta;key:enter;expect:Tokens: alpha, beta;key:backspace;expect:Tokens: alpha;expect-not:Tokens: alpha, beta')
		}
		{
			id: "TK-158"
			rule: "Plain Cmd/Ctrl+B/I/U do nothing in a plain-text field (formatting only in rich fields)"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:mod+b;key:mod+i;key:mod+u;expect:value="abc";expect-sel:@textbox:Line|3,3')
		}
		{
			id: "TK-159"
			rule: "Insert alone has no effect (no overwrite mode) in plain fields"
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:left;key:insert;type:X;expect:value="abXc"')
		}
		{
			id: "TK-160"
			rule: "Ctrl+Cmd+Space opens the system character picker; Ctrl+Space and Cmd+Space switch input source and are not edit keys"
			# The picker is a system window; only the no-edit part is scripted here. Check the picker by hand.
			app: "tk-081"
			steps: ($LINE + 'paste:abc;key:ctrl+cmd+space;key:ctrl+space;key:cmd+space;expect:value="abc";expect-sel:@textbox:Line|3,3')
		}
	]
}
