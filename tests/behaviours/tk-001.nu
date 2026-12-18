# TK-001..TK-080: text field keyboard editing, part 1.

const NAME = "idle;click:@option:Forms;idle;click:@textbox:Name;"

# Fields of the tk-001 app (tests/behaviours/apps/tk-001).
const N = "@textbox:Name"
const A = "@textbox:Arabic"
const W = "@textarea:Wrap"
const L = "@textarea:Lines"
const G = "@textarea:Goal"
const C = "@textarea:Code"
const S = "@textarea:Short"
const LONG = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen"
const P1 = "one two"
const P2 = "three four five six seven eight nine ten eleven twelve"
const LONG_NAME = "the quick brown fox jumps over the lazy dog and keeps running far past the right edge of the box"
const LONG_CODE = "a line of code that is much longer than the text area is wide so it has to scroll sideways"
const LINE_IDS = ["l01" "l02" "l03" "l04" "l05" "l06" "l07" "l08" "l09" "l10" "l11" "l12"]

def blen [text: string]: nothing -> int {
	$text | str length --utf-8-bytes
}

def times [step: string, n: int]: nothing -> string {
	1..$n
		| each { $step }
		| str join ";"
}

# Types the twelve lines of the Lines field, one per row.
def typed-lines []: nothing -> string {
	$LINE_IDS
		| each {|line| $"type:($line)" }
		| str join ";key:enter;"
}

export def items [] {
	let s = (blen $P1) + 1
	let e = $s + (blen $P2)
	let long_len = blen $LONG
	let lines_len = blen ($LINE_IDS | str join "\n")
	[
		{
			id: "TK-001"
			rule: "Left/Right move the caret one character; Left at 0 and Right at the end do nothing"
			steps: $"($NAME)paste:abc;expect-sel:@textbox:Name|3,3;
				key:right;expect-sel:@textbox:Name|3,3;
				key:left;expect-sel:@textbox:Name|2,2;
				key:left;key:left;expect-sel:@textbox:Name|0,0;
				key:left;expect-sel:@textbox:Name|0,0;
				key:right;expect-sel:@textbox:Name|1,1"
		}
		{
			id: "TK-002"
			rule: "With a selection, Left collapses to its left edge and Right to its right edge"
			steps: $"($NAME)paste:abcdef;key:line-start;key:right;key:right;
				key:shift+right;key:shift+right;expect-sel:@textbox:Name|2,4;
				key:left;expect-sel:@textbox:Name|2,2;
				key:shift+right;key:shift+right;key:right;expect-sel:@textbox:Name|4,4;
				key:shift+left;key:shift+left;expect-sel:@textbox:Name|2,4;
				key:right;expect-sel:@textbox:Name|4,4;
				key:shift+left;key:shift+left;key:left;expect-sel:@textbox:Name|2,2"
		}
		{
			id: "TK-003"
			rule: "Shift+Left/Right move only the caret end; crossing the anchor flips the selection"
			steps: $"($NAME)paste:abcdef;key:line-start;key:right;key:right;
				key:shift+right;key:shift+right;expect-sel:@textbox:Name|2,4;
				key:shift+left;expect-sel:@textbox:Name|2,3;
				key:shift+left;key:shift+left;expect-sel:@textbox:Name|1,2;
				key:shift+left;expect-sel:@textbox:Name|0,2;
				key:shift+right;key:shift+right;key:shift+right;expect-sel:@textbox:Name|2,3"
		}
		{
			id: "TK-004"
			rule: "Left/Right step over whole grapheme clusters: ZWJ emoji, skin tone, flag, combining mark"
			# a | 👨‍👩‍👧 (18 bytes) | b | 👍🏽 (8) | c | 🇯🇵 (8) | d | e + U+0301 (3) | f
			steps: ($NAME + "paste:a\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}b\u{1F44D}\u{1F3FD}c\u{1F1EF}\u{1F1F5}de\u{301}f;expect-sel:@textbox:Name|42,42;" + (
				[41 38 37 29 28 20 19 1 0] | each { $"key:left;expect-sel:@textbox:Name|($in),($in)" } | str join ";"
			) + ";" + (
				[1 19 20 28 29 37 38 41 42] | each { $"key:right;expect-sel:@textbox:Name|($in),($in)" } | str join ";"
			))
		}
		{
			id: "TK-005"
			rule: "Characters outside the BMP move as one step"
			# a | 𝒜 U+1D49C (4 bytes) | 𠀋 U+2000B (4) | b
			steps: ($NAME + "paste:a\u{1D49C}\u{2000B}b;expect-sel:@textbox:Name|10,10;
				key:left;expect-sel:@textbox:Name|9,9;
				key:left;expect-sel:@textbox:Name|5,5;
				key:left;expect-sel:@textbox:Name|1,1;
				key:shift+right;expect-sel:@textbox:Name|1,5;
				key:shift+right;expect-sel:@textbox:Name|1,9;
				key:shift+left;key:shift+left;key:shift+left;expect-sel:@textbox:Name|0,1")
		}
		{
			id: "TK-006"
			rule: "Ctrl+B / Ctrl+F act as Left / Right on macOS, including with Shift"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:abc;expect-sel:($N)|3,3;key:ctrl+b;expect-sel:($N)|2,2;key:ctrl+b;key:ctrl+b;expect-sel:($N)|0,0;key:ctrl+f;expect-sel:($N)|1,1;key:shift+ctrl+f;key:shift+ctrl+f;expect-sel:($N)|1,3;key:shift+ctrl+b;expect-sel:($N)|1,2"
		}
		{
			id: "TK-007"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Ctrl+B / Ctrl+F are not caret keys in a field and reach app shortcuts"
			app: "tk-001"
			steps: $"platform:windows;idle;click:($N);paste:abc;key:ctrl+b;expect-sel:($N)|3,3;expect:Bold shortcut;key:ctrl+f;expect-sel:($N)|3,3;expect:Find shortcut"
		}
		{
			id: "TK-008"
			rule: "Plain Left/Right in a focused field never reach app shortcuts or scroll containers; win/linux Alt+Left/Right do reach shortcuts"
			app: "tk-001"
			steps: ($"idle;click:($N);paste:abc;key:left;key:right;key:right;key:right;key:left;key:left;key:left;key:left;expect-not:Plain left shortcut;expect-not:Plain right shortcut;expect-sel:($N)|0,0;hover:@text:Cell 3;" + (times "key:right" 20) + $";expect-pos:@text:Cell 1|@Strip|inside;expect-hidden:@text:Far end;platform:windows;key:alt+left;expect:Back shortcut;key:alt+right;expect:Forward shortcut;expect-sel:($N)|3,3")
		}
		{
			id: "TK-009"
			rule: "Left at the start of a line in a multiline field moves to the end of the previous line; Right at line end moves to the next line start"
			app: "tk-001"
			steps: $"idle;click:($W);type:ab;key:enter;type:cd;expect-sel:($W)|5,5;key:left;key:left;key:left;expect-sel:($W)|2,2;key:right;expect-sel:($W)|3,3;key:right;key:right;expect-sel:($W)|5,5;key:right;expect-sel:($W)|5,5"
		}
		{
			id: "TK-010"
			rule: "Right on a soft-wrap boundary moves to the first character of the next visual line, drawn on that line"
			app: "tk-001"
			steps: $"idle;click:($W);paste:($LONG);key:top;key:down;key:left;expect-caret-row:($W)|0;key:right;expect-caret-row:($W)|1"
		}
		{
			id: "TK-011"
			rule: "Option+Left moves to the start of the current or previous word; Option+Right to the end of the current or next word"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two three;expect-sel:($N)|13,13;platform:mac;key:word+left;expect-sel:($N)|8,8;key:word+left;expect-sel:($N)|4,4;key:word+right;expect-sel:($N)|7,7;key:word+right;expect-sel:($N)|13,13;platform:linux;key:word+left;expect-sel:($N)|8,8;key:word+left;expect-sel:($N)|4,4;key:word+right;expect-sel:($N)|7,7;key:word+right;expect-sel:($N)|13,13;platform:windows;key:word+left;expect-sel:($N)|8,8;key:word+left;expect-sel:($N)|4,4;key:word+right;expect-sel:($N)|8,8;key:word+right;expect-sel:($N)|13,13"
		}
		{
			id: "TK-012"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Ctrl+Left / Ctrl+Right move by word; Windows Ctrl+Right stops after the space, Linux at the word end"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two three;platform:windows;key:ctrl+left;expect-sel:($N)|8,8;key:ctrl+left;expect-sel:($N)|4,4;key:ctrl+right;expect-sel:($N)|8,8;platform:linux;key:end;key:ctrl+left;expect-sel:($N)|8,8;key:ctrl+left;expect-sel:($N)|4,4;key:ctrl+right;expect-sel:($N)|7,7"
		}
		{
			id: "TK-013"
			rule: "Word moves skip leading whitespace and punctuation, then run to the word edge: from foo, |bar Option+Left lands at |foo"
			app: "tk-001"
			steps: $"idle;click:($N);paste:foo, bar;expect-sel:($N)|8,8;key:word+left;expect-sel:($N)|5,5;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-014"
			rule: "Option+Shift+Left/Right extends the selection by a word from the caret end, keeping the anchor"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two three;platform:mac;key:shift+word+left;expect-sel:($N)|8,13;key:shift+word+left;expect-sel:($N)|4,13;key:shift+word+right;expect-sel:($N)|7,13;platform:linux;key:end;key:shift+word+left;expect-sel:($N)|8,13;key:shift+word+left;expect-sel:($N)|4,13;key:shift+word+right;expect-sel:($N)|7,13;platform:windows;key:end;key:shift+word+left;expect-sel:($N)|8,13;key:shift+word+left;expect-sel:($N)|4,13;key:shift+word+right;expect-sel:($N)|8,13"
		}
		{
			id: "TK-015"
			rule: "Option+Shift+Left/Right that would cross the anchor stops at the anchor first instead of flipping the selection (Flutter)"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two three;key:left;key:left;key:left;expect-sel:($N)|10,10;key:shift+word+right;expect-sel:($N)|10,13;key:shift+word+left;expect-sel:($N)|10,10"
		}
		{
			id: "TK-016"
			rule: "Ctrl+Option+B / Ctrl+Option+F move by word backward and forward; with Shift they extend"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:one two three;key:ctrl+word+b;expect-sel:($N)|8,8;key:ctrl+word+b;expect-sel:($N)|4,4;key:ctrl+word+f;expect-sel:($N)|7,7;key:shift+ctrl+word+f;expect-sel:($N)|7,13"
		}
		{
			id: "TK-017"
			rule: "Underscore and digits are word characters: snake_case_2 is one word"
			app: "tk-001"
			steps: $"idle;click:($N);paste:snake_case_2 go;expect-sel:($N)|15,15;key:word+left;expect-sel:($N)|13,13;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-018"
			rule: "Apostrophe and period between letters keep one word (don't, foo.bar); hyphen always splits (UAX #29 on macOS)"
			app: "tk-001"
			steps: $"idle;click:($N);paste:don't foo.bar a-b;expect-sel:($N)|17,17;key:word+left;expect-sel:($N)|16,16;key:word+left;expect-sel:($N)|14,14;key:word+left;expect-sel:($N)|6,6;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-019"
			rule: "camelCase and PascalCase are one word in plain fields on every platform"
			app: "tk-001"
			steps: $"idle;click:($N);paste:camelCaseWord PascalCase;key:word+left;expect-sel:($N)|14,14;key:word+left;expect-sel:($N)|0,0;platform:windows;key:ctrl+right;expect-sel:($N)|14,14;key:ctrl+left;expect-sel:($N)|0,0;platform:linux;key:ctrl+right;expect-sel:($N)|13,13"
		}
		{
			id: "TK-020"
			rule: "CJK ideographs are one word stop each; Latin/CJK transitions are word boundaries"
			app: "tk-001"
			steps: $"idle;click:($N);paste:我们去公园散步;expect-sel:($N)|21,21;key:word+left;expect-sel:($N)|18,18;key:word+left;expect-sel:($N)|15,15;key:word+left;expect-sel:($N)|12,12;key:mod+a;paste:abc语言;expect-sel:($N)|9,9;key:word+left;expect-sel:($N)|6,6;key:word+left;expect-sel:($N)|3,3;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-021"
			rule: "Hangul and other space-delimited scripts use space-delimited words: 한국어 문장 stops at 한국어"
			app: "tk-001"
			steps: $"idle;click:($N);paste:한국어 문장;expect-sel:($N)|16,16;key:word+left;expect-sel:($N)|10,10;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-022"
			rule: "Thai runs stay one word by default: combining vowels do not split syllables"
			app: "tk-001"
			steps: $"idle;click:($N);paste:ภาษาไทย;expect-sel:($N)|21,21;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-023"
			rule: "Word move across a newline treats the line break as whitespace: Option+Left at a line start goes to the last word of the previous line"
			app: "tk-001"
			steps: $"idle;click:($W);paste:one two;key:enter;paste:three;expect-sel:($W)|13,13;key:word+left;expect-sel:($W)|8,8;key:word+left;expect-sel:($W)|4,4"
		}
		{
			id: "TK-024"
			rule: "Word move at the very start or end of the text does nothing"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc;key:word+right;expect-sel:($N)|3,3;key:word+right;expect-sel:($N)|3,3;key:word+left;expect-sel:($N)|0,0;key:word+left;expect-sel:($N)|0,0;key:word+right;expect-sel:($N)|3,3"
		}
		{
			id: "TK-025"
			rule: "Emoji and symbols behave like punctuation for word moves: skipped, not a stop"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one 👍 two;expect-sel:($N)|12,12;key:word+left;expect-sel:($N)|9,9;key:word+left;expect-sel:($N)|0,0"
		}
		{
			id: "TK-026"
			rule: "In an RTL paragraph Option+Left still moves visually left (logically forward) and Option+Right backward"
			app: "tk-001"
			steps: $"idle;click:($A);paste:مرحبا بالعالم;expect-sel:($A)|25,25;key:word+right;expect-sel:($A)|11,11;key:word+right;expect-sel:($A)|0,0;platform:mac;key:word+left;expect-sel:($A)|10,10;platform:linux;key:word+right;key:word+left;expect-sel:($A)|10,10;platform:windows;key:word+right;key:word+left;expect-sel:($A)|11,11"
		}
		{
			id: "TK-027"
			rule: "Cmd+Left / Cmd+Right move to the start / end of the visual line, Shift extends; win/linux Home / End"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc def;key:line-start;expect-sel:($N)|0,0;key:line-end;expect-sel:($N)|7,7;key:shift+line-start;expect-sel:($N)|0,7;platform:windows;key:home;expect-sel:($N)|0,0;key:end;expect-sel:($N)|7,7;key:shift+home;expect-sel:($N)|0,7"
		}
		{
			id: "TK-028"
			rule: "Cmd+Left and Home on a soft-wrapped row go to that row's start, not the paragraph start"
			app: "tk-001"
			steps: $"idle;click:($W);paste:($LONG);key:top;key:down;key:right;key:right;key:right;key:line-start;expect-caret-row:($W)|1;key:left;expect-caret-row:($W)|0;platform:windows;key:right;key:right;key:home;expect-caret-row:($W)|1;key:left;expect-caret-row:($W)|0"
		}
		{
			id: "TK-029"
			rule: "End on a wrapped row puts the caret at that row's end, drawn on the same row; End again stays; Home goes to the row start"
			app: "tk-001"
			steps: $"idle;click:($W);paste:($LONG);key:top;key:down;expect-caret-row:($W)|1;key:line-end;expect-caret-row:($W)|1;key:line-end;expect-caret-row:($W)|1;key:line-start;expect-caret-row:($W)|1;key:left;expect-caret-row:($W)|0;platform:windows;key:ctrl+home;key:down;key:end;expect-caret-row:($W)|1;key:end;expect-caret-row:($W)|1;key:home;expect-caret-row:($W)|1;key:left;expect-caret-row:($W)|0"
		}
		{
			id: "TK-030"
			rule: "A click at the end of a wrapped row, then Home, goes to that row's start, not the next row's"
			app: "tk-001"
			steps: $"idle;click:($W);paste:($LONG);click:($W)^+200;key:line-start;expect-caret-row:($W)|0;platform:windows;click:($W)^+200;key:home;expect-caret-row:($W)|0"
		}
		{
			id: "TK-031"
			rule: "Cmd+Up / Ctrl+Home moves to the start of the text, Cmd+Down / Ctrl+End to the end, Shift extends"
			app: "tk-001"
			steps: $"idle;click:($W);paste:one two;key:enter;paste:three;key:top;expect-sel:($W)|0,0;key:bottom;expect-sel:($W)|13,13;key:shift+top;expect-sel:($W)|0,13;platform:windows;key:ctrl+home;expect-sel:($W)|0,0;key:ctrl+end;expect-sel:($W)|13,13;key:shift+ctrl+home;expect-sel:($W)|0,13"
		}
		{
			id: "TK-032"
			rule: "In a single-line field Cmd+Up and Cmd+Down both go to the start and end of the field"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:abc def;key:line-start;expect-sel:($N)|0,0;key:cmd+down;expect-sel:($N)|7,7;key:cmd+up;expect-sel:($N)|0,0"
		}
		{
			id: "TK-033"
			rule: "Ctrl+A / Ctrl+E move to the start / end of the paragraph regardless of soft wrap; Ctrl+Shift extends (macOS)"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($W);paste:($P1);key:enter;paste:($P2);expect-sel:($W)|($e),($e);key:ctrl+a;expect-sel:($W)|($s),($s);key:ctrl+e;expect-sel:($W)|($e),($e);key:shift+ctrl+a;expect-sel:($W)|($s),($e)"
		}
		{
			id: "TK-034"
			rule: "Ctrl+A at the start of a paragraph stays there and does not jump to the previous paragraph"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($W);paste:($P1);key:enter;paste:($P2);key:ctrl+a;expect-sel:($W)|($s),($s);key:ctrl+a;expect-sel:($W)|($s),($s)"
		}
		{
			id: "TK-035"
			rule: "Option+Up goes to the paragraph start, then the previous paragraph start; Option+Down to the paragraph end, then the next"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($W);paste:($P1);key:enter;paste:($P2);key:word+up;expect-sel:($W)|($s),($s);key:word+up;expect-sel:($W)|0,0;key:word+down;expect-sel:($W)|7,7;key:word+down;expect-sel:($W)|($e),($e)"
		}
		{
			id: "TK-036"
			rule: "Option+Shift+Up / Option+Shift+Down extend the selection to the previous / next paragraph boundary"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($W);paste:($P1);key:enter;paste:($P2);key:shift+word+up;expect-sel:($W)|($s),($e);key:shift+word+up;expect-sel:($W)|0,($e);key:shift+word+down;expect-sel:($W)|7,($e)"
		}
		{
			id: "TK-037"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Ctrl+Shift+Up extends the selection by paragraph; plain Ctrl+Up does nothing in the field"
			app: "tk-001"
			steps: $"platform:windows;idle;click:($W);paste:($P1);key:enter;paste:($P2);key:ctrl+up;expect-sel:($W)|($e),($e);key:ctrl+shift+up;expect-sel:($W)|($s),($e)"
		}
		{
			id: "TK-038"
			rule: "Cmd+Shift+Left/Right/Up/Down expand the selection to the line or document boundary and keep the anchor"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc def;key:line-start;key:right;key:right;key:right;key:shift+right;expect-sel:($N)|3,4;key:shift+line-start;expect-sel:($N)|0,3;key:shift+line-end;expect-sel:($N)|3,7;click:($W);paste:one two;key:enter;paste:three;key:top;key:right;key:right;key:shift+bottom;expect-sel:($W)|2,13;key:shift+top;expect-sel:($W)|0,2"
		}
		{
			id: "TK-039"
			rule: "Ctrl+Left / Ctrl+Right act as line start / line end on macOS; with Shift they extend"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:abc def;key:ctrl+left;expect-sel:($N)|0,0;key:ctrl+right;expect-sel:($N)|7,7;key:shift+ctrl+left;expect-sel:($N)|0,7"
		}
		{
			id: "TK-040"
			rule: "macOS: plain Home/End in a multiline field scroll to the document start/end without moving the caret; in a single-line field they move the caret; Shift+Home selects to the start"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($N);paste:abc def;key:home;expect-sel:($N)|0,0;key:end;expect-sel:($N)|7,7;click:($L);" + (typed-lines) + $";expect-scroll:($L)|end;key:home;expect-scroll:($L)|start;expect-sel:($L)|($lines_len),($lines_len);key:end;expect-scroll:($L)|end;expect-sel:($L)|($lines_len),($lines_len);key:shift+home;expect-sel:($L)|0,($lines_len)")
		}
		{
			id: "TK-041"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: plain Home/End go to the visual line start/end, Ctrl+Home/End to the document; no smart Home"
			app: "tk-001"
			steps: $"platform:windows;idle;click:($N);paste:  abc;key:home;expect-sel:($N)|0,0;key:end;expect-sel:($N)|5,5;click:($W);paste:($LONG);key:ctrl+home;expect-sel:($W)|0,0;key:end;expect-caret-row:($W)|0;key:home;expect-sel:($W)|0,0;key:ctrl+end;expect-sel:($W)|($long_len),($long_len);key:shift+ctrl+home;expect-sel:($W)|0,($long_len)"
		}
		{
			id: "TK-042"
			rule: "Android (reference): End at an already-wrapped row end continues to the next row end"
			manual: "Not a dui platform (reference item). On an Android device, in a multiline EditText, put the caret at the end of a soft-wrapped row, press End, then press End again. The second press must move the caret to the end of the next row."
		}
		{
			id: "TK-043"
			rule: "Up and Down move one visual line, keeping the horizontal goal x"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;key:right;key:right;key:down;expect-caret-row:($L)|1;expect-sel:($L)|6,6;key:up;expect-caret-row:($L)|0;expect-sel:($L)|2,2")
		}
		{
			id: "TK-044"
			rule: "Goal column: Down through a short line onto a longer one returns to the original x"
			app: "tk-001"
			steps: ($"idle;click:($G);paste:abcdefghijklmnop;key:enter;paste:x;key:enter;paste:abcdefghijklmnop;key:top;" + (times "key:right" 10) + $";key:down;expect-sel:($G)|18,18;key:down;expect-sel:($G)|29,29")
		}
		{
			id: "TK-045"
			rule: "A horizontal move resets the goal column; the next Down captures a new x"
			app: "tk-001"
			steps: ($"idle;click:($G);paste:abcdefghijklmnop;key:enter;paste:x;key:enter;paste:abcdefghijklmnop;key:top;" + (times "key:right" 10) + $";key:down;expect-sel:($G)|18,18;key:left;expect-sel:($G)|17,17;key:down;expect-sel:($G)|19,19")
		}
		{
			id: "TK-046"
			rule: "Up on the first line moves to the text start, Down on the last line to the text end; Shift+Up/Down at the edge extends"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;key:right;key:right;key:up;expect-sel:($L)|0,0;key:top;" + (times "key:down" 11) + $";key:right;key:right;key:down;expect-sel:($L)|47,47;key:top;key:right;key:right;key:shift+up;expect-sel:($L)|0,2;key:bottom;key:left;key:left;key:left;key:shift+down;expect-sel:($L)|44,47")
		}
		{
			id: "TK-047"
			rule: "Up with a selection collapses it and moves from the selection's near edge (macOS)"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;" + (times "key:shift+right" 5) + $";expect-sel:($L)|0,5;key:up;expect-sel:($L)|0,0")
		}
		{
			id: "TK-048"
			rule: "Single-line field: Up goes to the start and Down to the end (macOS); win/linux Up and Down do nothing but still reach the app"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:abc;key:up;expect-sel:($N)|0,0;key:down;expect-sel:($N)|3,3;platform:windows;key:up;expect-sel:($N)|3,3;expect:Up reached app;key:down;expect-sel:($N)|3,3;expect:Down reached app"
		}
		{
			id: "TK-049"
			rule: "Up and Down on a soft-wrapped paragraph move between visual rows, not paragraphs"
			app: "tk-001"
			steps: $"idle;click:($W);paste:($LONG);key:top;expect-caret-row:($W)|0;key:down;expect-caret-row:($W)|1;key:down;expect-caret-row:($W)|2"
		}
		{
			id: "TK-050"
			rule: "Ctrl+P / Ctrl+N act as Up / Down on macOS, with Shift extending"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($W);paste:($LONG);key:top;key:ctrl+n;expect-caret-row:($W)|1;key:ctrl+p;expect-caret-row:($W)|0;expect-sel:($W)|0,0;key:shift+ctrl+n;expect-sel:($W)|0,+"
		}
		{
			id: "TK-051"
			rule: "Up/Down landing inside a grapheme cluster snaps to a cluster boundary"
			app: "tk-001"
			steps: ($"idle;click:($G);paste:aaaaaaaa;key:enter;" + "paste:\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467};key:top;key:right;key:right;key:right;key:down;key:right;" + "expect-sel:@textarea:Goal|27,27")
		}
		{
			id: "TK-052"
			rule: "Option+PageUp / Option+PageDown move the caret one page (win/linux: PageUp / PageDown); Shift extends"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;key:word+pagedown;expect-caret-row:($L)|3;key:word+pagedown;expect-caret-row:($L)|6;expect-sel:($L)|24,24;key:shift+word+pageup;expect-sel:($L)|12,24;platform:windows;key:ctrl+home;key:pagedown;expect-caret-row:($L)|3;key:pagedown;expect-caret-row:($L)|6;key:pageup;expect-caret-row:($L)|3")
		}
		{
			id: "TK-053"
			rule: "Ctrl+V moves the caret one page down and Ctrl+Shift+V extends it down (macOS)"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;key:ctrl+v;expect-sel:($L)|12,12;key:shift+ctrl+v;expect-sel:($L)|12,24")
		}
		{
			id: "TK-054"
			rule: "macOS: plain PageUp / PageDown scroll one page without moving the caret; Shift+PageUp / PageDown moves or extends the caret by a page"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;key:pagedown;expect-sel:($L)|0,0;expect-caret-row:($L)|0;expect-scroll:($L)|middle;key:shift+pagedown;expect-sel:($L)|0,12;expect-caret-row:($L)|3")
		}
		{
			id: "TK-055"
			rule: "Page distance is the viewport height minus one line, goal column kept; on the last page the caret goes to the text end"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;key:right;key:right;key:word+pagedown;expect-caret-row:($L)|3;expect-sel:($L)|14,14;key:word+pagedown;expect-sel:($L)|26,26;key:word+pagedown;expect-sel:($L)|38,38;key:word+pagedown;expect-sel:($L)|($lines_len),($lines_len)")
		}
		{
			id: "TK-056"
			rule: "macOS: Ctrl+Fn+PageUp / PageDown scroll without moving the caret"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;key:ctrl+pagedown;expect-sel:($L)|0,0;expect-caret-row:($L)|0;expect-scroll:($L)|middle")
		}
		{
			id: "TK-057"
			rule: "Any caret movement scrolls the caret into view, including after wheel-scrolling away; a wheel scroll alone moves neither the caret nor back"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;wheel:($L)|-48;expect-sel:($L)|0,0;expect-scroll:($L)|middle;wait:300;expect-scroll:($L)|middle;key:right;expect-caret-in-view:($L);expect-scroll:($L)|start;expect-sel:($L)|1,1")
		}
		{
			id: "TK-058"
			rule: "Ctrl+L centres the caret line vertically without moving the caret; no-op when everything fits"
			app: "tk-001"
			steps: ($"platform:mac;idle;click:($L);" + (typed-lines) + $";key:top;" + (times "key:down" 6) + $";expect-sel:($L)|24,24;key:ctrl+l;expect-sel:($L)|24,24;expect-caret-centred:($L);click:($S);paste:one;key:ctrl+l;expect-sel:($S)|3,3;expect-scroll:($S)|start")
		}
		{
			id: "TK-059"
			rule: "In a no-wrap area, moving to the end of a long line scrolls horizontally with the caret, Home scrolls back, and Down onto a short line follows"
			app: "tk-001"
			needs: "text_area has no no-wrap mode (Field has no wrap option), so the Code part wraps and fails"
			steps: $"idle;click:($N);paste:($LONG_NAME);expect-caret-in-view:($N);key:home;expect-caret-in-view:($N);expect-scroll:($N)|start;key:end;expect-caret-in-view:($N);expect-scroll:($N)|end;click:($C);paste:($LONG_CODE);key:enter;paste:short;key:top;key:line-end;expect-caret-row:($C)|0;expect-caret-in-view:($C);key:line-start;expect-caret-in-view:($C);key:line-end;key:down;expect-caret-row:($C)|1;expect-caret-in-view:($C)"
		}
		{
			id: "TK-060"
			rule: "Cmd+A selects all; win/linux Ctrl+A; on macOS Ctrl+A is not select-all"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc def;key:mod+a;expect-sel:($N)|0,7;platform:mac;key:ctrl+a;expect-sel:($N)|0,0;platform:linux;key:ctrl+a;expect-sel:($N)|0,7;platform:windows;key:ctrl+a;expect-sel:($N)|0,7"
		}
		{
			id: "TK-061"
			rule: "Select-all then Left puts the caret at the start, Right at the end; Backspace deletes everything"
			app: "tk-001"
			steps: $"idle;click:($N);paste:hello;key:mod+a;key:left;expect-sel:($N)|0,0;key:mod+a;key:right;expect-sel:($N)|5,5;key:mod+a;key:backspace;expect-sel:($N)|0,0;type:x;expect:value=\"x\";expect-not:value=\"hello\""
		}
		{
			id: "TK-062"
			rule: "Typing a character with a selection replaces the selection and puts the caret after the character"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abcdef;key:line-start;key:shift+right;key:shift+right;expect-sel:($N)|0,2;type:X;expect:value=\"Xcdef\";expect-sel:($N)|1,1"
		}
		{
			id: "TK-063"
			rule: "Shift+Up / Shift+Down extend the selection by line from the caret end and keep the goal x"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;key:right;key:right;key:shift+down;expect-sel:($L)|2,6;key:shift+down;expect-sel:($L)|2,10;key:shift+up;expect-sel:($L)|2,6")
		}
		{
			id: "TK-064"
			rule: "Shift+Cmd+Left/Right select to the line edge with the anchor fixed; win/linux Shift+Home/End; Shift+Home on a wrapped row selects to that row's start"
			app: "tk-001"
			steps: ($"idle;click:($N);paste:abc def;key:line-start;key:right;key:right;key:right;key:shift+line-end;expect-sel:($N)|3,7;key:shift+line-start;expect-sel:($N)|0,3;platform:windows;key:shift+end;expect-sel:($N)|3,7;key:shift+home;expect-sel:($N)|0,3;click:($L);" + (typed-lines) + $";key:ctrl+home;key:down;key:right;key:right;key:shift+home;expect-sel:($L)|4,6")
		}
		{
			id: "TK-065"
			rule: "Extending a selection starts a new undo step: typing after it is not merged with typing before it"
			app: "tk-001"
			steps: $"idle;click:($N);type:abc;key:shift+left;expect-sel:($N)|2,3;type:X;expect:value=\"abX\";key:mod+z;expect:value=\"abc\""
		}
		{
			id: "TK-066"
			rule: "Bidi selection: Copy copies only the selected ranges, typing replaces only them, Undo restores the selection"
			app: "tk-001"
			steps: $"idle;click:($N);paste:ab مرحبا cd;key:line-start;key:right;key:right;key:shift+right;key:shift+right;key:mod+c;expect-clip: ا;type:X;expect:مرحب cd;expect-not:مرحبا;key:mod+z;expect:مرحبا cd;type:Y;expect:مرحب cd;expect-not:مرحبا"
		}
		{
			id: "TK-067"
			rule: "Selecting a newline in a multiline field includes it in the selection and in Copy"
			app: "tk-001"
			steps: ($"idle;click:($L);" + (typed-lines) + $";key:top;key:shift+down;expect-sel:($L)|0,4;key:mod+c;" + 'expect-clip:l01\n')
		}
		{
			id: "TK-068"
			rule: "Collapsing a bidi selection with Right goes to its visual right edge, not the logical end"
			app: "tk-001"
			steps: $"idle;click:($N);paste:ab مرحبا cd;key:line-start;key:right;key:right;key:shift+right;key:shift+right;key:right;expect-sel:($N)|11,11"
		}
		{
			id: "TK-069"
			rule: "Selection is exposed to the app with anchor and caret; the app can set a selection and typing replaces it"
			app: "tk-001"
			needs: "dui exposes the selection as min/max only (field_selection); the anchor step needs an anchor API"
			steps: $"idle;click:($N);paste:abcdef;key:line-start;key:right;key:shift+right;key:shift+right;expect-sel:($N)|1,3;expect-anchor:($N)|1;key:shift+left;expect-sel:($N)|1,2;expect-anchor:($N)|1;click:@button:Select 2 to 4;expect-anchor:($N)|4;expect-sel:($N)|2,4;type:X;expect:value=\"abXef\""
		}
		{
			id: "TK-070"
			rule: "Backspace deletes the selection if any, else one grapheme before the caret; at offset 0 it does nothing"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc;key:backspace;expect:value=\"ab\";key:backspace;key:backspace;expect-sel:($N)|0,0;key:backspace;expect-sel:($N)|0,0;paste:wxyz;key:line-start;key:right;key:shift+right;key:shift+right;key:backspace;expect:value=\"wz\""
		}
		{
			id: "TK-071"
			rule: "Backspace over a base plus combining mark removes the mark only; over an emoji sequence removes the whole sequence"
			app: "tk-001"
			steps: "idle;click:@textbox:Name;paste:e\u{301};key:backspace;expect:value=\"e\";expect-sel:@textbox:Name|1,1;key:backspace;expect-sel:@textbox:Name|0,0;paste:a\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467};key:backspace;expect:value=\"a\";expect-sel:@textbox:Name|1,1;paste:\u{0E01}\u{0E48};key:backspace;expect:value=\"a\u{0E01}\";expect-sel:@textbox:Name|4,4"
		}
		{
			id: "TK-072"
			rule: "Forward Delete removes the whole grapheme after the caret"
			app: "tk-001"
			steps: "idle;click:@textbox:Name;paste:x\u{1F44D}\u{1F3FD}y;key:left;key:left;key:delete;expect:value=\"xy\";expect-sel:@textbox:Name|1,1"
		}
		{
			id: "TK-073"
			rule: "Backspace on a variation-selector ideograph removes both the ideograph and its selector"
			app: "tk-001"
			steps: "idle;click:@textbox:Name;paste:a\u{845B}\u{E0100};key:backspace;expect:value=\"a\";expect-sel:@textbox:Name|1,1"
		}
		{
			id: "TK-074"
			rule: "Shift+Backspace acts as Backspace; macOS Shift+Delete forward-deletes; win/linux Shift+Delete is Cut"
			app: "tk-001"
			steps: $"idle;click:($N);paste:abc;key:shift+backspace;expect:value=\"ab\";platform:mac;key:line-start;key:shift+delete;expect:value=\"b\";platform:linux;key:ctrl+a;key:shift+delete;expect-clip:b;expect-not:value=\"b\";platform:windows;key:ctrl+a;key:shift+delete;expect-clip:b;expect-not:value=\"b\""
		}
		{
			id: "TK-075"
			rule: "macOS: Ctrl+H acts as Backspace and Ctrl+D as forward Delete"
			app: "tk-001"
			steps: $"platform:mac;idle;click:($N);paste:abc;key:ctrl+h;expect:value=\"ab\";key:line-start;key:ctrl+d;expect:value=\"b\""
		}
		{
			id: "TK-076"
			rule: "macOS: Ctrl+Backspace deletes the previous character by decomposing it: composed é becomes e"
			app: "tk-001"
			steps: "platform:mac;idle;click:@textbox:Name;paste:caf\u{E9};key:ctrl+backspace;expect:value=\"cafe\";expect-sel:@textbox:Name|4,4"
		}
		{
			id: "TK-077"
			rule: "Option+Backspace deletes to the previous word start; Option+Fn+Delete to the next word end; win/linux Ctrl+Backspace / Ctrl+Delete"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two three;key:word+backspace;expect:value=\"one two \";platform:mac;key:line-start;key:word+delete;expect:value=\" two \";platform:linux;key:ctrl+a;paste:one two three;key:word+backspace;key:line-start;key:word+delete;expect:value=\" two \";platform:windows;key:ctrl+a;paste:one two three;key:ctrl+backspace;expect:value=\"one two \";key:ctrl+home;key:ctrl+delete;expect:value=\"two \""
		}
		{
			id: "TK-078"
			rule: "Option+Backspace with a selection deletes just the selection, not an additional word"
			app: "tk-001"
			steps: $"idle;click:($N);paste:one two;key:shift+word+left;expect-sel:($N)|4,7;key:word+backspace;expect:value=\"one \";expect-sel:($N)|4,4"
		}
		{
			id: "TK-079"
			rule: "Option+Backspace over trailing punctuation and spaces removes them and the word before: foo, | becomes |; foo bar| becomes foo |"
			app: "tk-001"
			steps: $"idle;click:($N);paste:foo, x;key:backspace;key:word+backspace;expect-sel:($N)|0,0;paste:foo bar;key:word+backspace;expect:value=\"foo \""
		}
		{
			id: "TK-080"
			rule: "Option+Backspace in CJK removes one ideograph or kana at a time: Go语言 loses 言, then 语, then Go"
			app: "tk-001"
			steps: "idle;click:@textbox:Name;paste:Go语言;key:word+backspace;expect:value=\"Go语\";key:word+backspace;expect:value=\"Go\";key:word+backspace;expect-sel:@textbox:Name|0,0"
		}
	]
}
