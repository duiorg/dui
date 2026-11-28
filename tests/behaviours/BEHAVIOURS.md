# UI toolkit behaviours

What a desktop UI toolkit should do so apps on it feel as good as a browser or a native Mac app. One testable behaviour per line, with its source. macOS first; `win/linux:` notes differences. `(manual)` needs a person to check. `(later)` is Windows or Linux only and stays off while dui targets macOS. `(gap)` marks where MyGo differs from the platform. `(dropped)` is out of scope for now and has no test.

1995 behaviours. Built from macOS StandardKeyBinding.dict, Flutter's text-editing shortcuts, MyGo's ui tests and docs, WAI-ARIA APG, WCAG 2.2, Apple HIG, React Aria and egui_kittest.

**Caveat:** MyGo citations were read from its code and tests. Most Apple, W3C, React Aria and Flutter citations were written from memory, not fetched, so check an item's source before treating it as fact. Text-editing key items were checked against the decoded macOS bindings in [macos-key-bindings.md](macos-key-bindings.md).

| Area | ID | Items |
|---|---|---|
| [Text field keyboard editing](#text-field-keyboard-editing) | TK | 159 |
| [Text fields: pointer, clipboard and system text services](#text-fields-pointer-clipboard-and-system-text-services) | TP | 209 |
| [Focus, keyboard routing and overlays](#focus-keyboard-routing-and-overlays) | FO | 227 |
| [Widget interaction patterns](#widget-interaction-patterns) | WP | 378 |
| [Collections: lists, trees, tables and grids](#collections-lists-trees-tables-and-grids) | CO | 255 |
| [Pointer, gestures, scrolling and drag-and-drop](#pointer-gestures-scrolling-and-drag-and-drop) | PT | 253 |
| [Accessibility tree and assistive technology](#accessibility-tree-and-assistive-technology) | AX | 247 |
| [System integration, settings and windows](#system-integration-settings-and-windows) | SY | 267 |

## Text field keyboard editing

Behaviours for single-line and multiline text fields, macOS first; `win/linux:` marks differences. Sources: SKB = StandardKeyBinding.dict selector, Flutter = default_text_editing_shortcuts.dart, mygo = /Users/guillem/projects/mygo/ui, W3C = Input Events inputType, Apple = support.apple.com/102650. "(gap)" marks where mygo differs from the macOS rule.

### Character caret movement

- **TK-001** Left moves the caret one grapheme left; Right one right. At offset 0, Left does nothing; at the end, Right does nothing. — SKB moveLeft:/moveRight:; Flutter ExtendSelectionByCharacter; mygo editor_navigation.go:197-227
- **TK-002** With a selection, plain Left collapses to the selection's left edge and Right to its right edge, without moving a further character. — SKB moveLeft:; Flutter collapseSelection: true; mygo editor_navigation.go:218-221
- **TK-003** Shift+Left/Right moves only the caret (focus) end and keeps the anchor; moving back past the anchor flips the selection direction. — SKB moveLeftAndModifySelection:; mygo editor_selection.go movePosition
- **TK-004** Left/Right step over a whole grapheme cluster: emoji ZWJ sequence, skin-tone modifier, flag pair, base plus combining marks, CRLF count as one step; the caret is never between code points of a cluster. — mygo textarea_test.go:227 TestBufferGraphemes
- **TK-005** Characters outside the BMP (surrogate pairs) move as one step, and the caret offset reported in UTF-16 never lands between the halves. — W3C; mygo maxlength_test.go:66
- **TK-006** Ctrl+B / Ctrl+F act as Left / Right on macOS, including with Shift (Ctrl+Shift+B/F extends). — SKB moveBackward:, moveForward:, moveBackwardAndModifySelection:; Flutter keyB/keyF control; mygo editor_navigation.go:180
- **TK-007** (later) win/linux: Ctrl+B / Ctrl+F are not caret keys in a field (Ctrl+F is find, Ctrl+B is app/bold shortcut) and must reach app shortcuts. — Flutter _commonShortcuts has no keyB/keyF; mygo editor_navigation.go:61
- **TK-008** Plain Left/Right while a text field has focus never reach app shortcuts or scroll containers; Left/Right with Option (win/linux: Alt) keep going to shortcuts as back/forward on non-mac. — mygo editor_navigation.go:43-46
- **TK-009** Left at the start of a line in a multiline field moves to the end of the previous line (past the newline); Right at line end moves to the start of the next. — mygo editor_selection.go visualNext paragraph step
- **TK-010** Right on a soft-wrapped boundary moves from the last character of one visual line to the first of the next, and the caret is drawn on the new line. — mygo editor_navigation.go:73-81 affinity reset

### Word movement and word rules

- **TK-011** Option+Left moves to the start of the current or previous word; Option+Right to the end of the current or next word. — mac: moveWordLeft:/moveWordRight: (SKB); mygo editor_navigation.go:211-214
- **TK-012** (later) win/linux: Ctrl+Left / Ctrl+Right; Windows Ctrl+Right lands at the start of the next word (after the space), Linux/GTK at the end of the word. — Flutter ExtendSelectionToNextWordBoundary
- **TK-013** Word moves skip leading whitespace and punctuation, then run to the edge of the word: from `foo, |bar`, Option+Left lands at `|foo`. — mygo textbuffer.go:337 prevWord; word_test
- **TK-014** Option+Shift+Left/Right extends the selection by a word from the caret end, keeping the anchor. — SKB moveWordLeftAndModifySelection:; Flutter
- **TK-015** Flutter-only refinement: Option+Shift+Left/Right that would cross the anchor stops at the anchor first, rather than flipping the selection. — Flutter ExtendSelectionToNextWordBoundaryOrCaretLocation
- **TK-016** Ctrl+Option+B / Ctrl+Option+F move by word backward/forward, and with Shift extend. — SKB moveWordBackward:, moveWordForward:, moveWordBackwardAndModifySelection:
- **TK-017** Underscore and digits are word characters: `snake_case_2` is one word. — mygo word.go:IsWordRune
- **TK-018** Word boundary between letters and punctuation: `foo.bar` and `don't` follow UAX #29 where apostrophe or period between letters keeps one word on macOS and browsers; hyphen always splits. Decide and test one rule; mygo treats every non-letter/digit/underscore as a boundary (gap for `don't`). — mygo word.go:WordBoundary
- **TK-019** camelCase and PascalCase are one word in plain fields on every platform; splitting at humps is a code-editor opt-in only (VS Code cursorWordPartLeft). — platform behaviour; mygo word.go
- **TK-020** CJK: each Han ideograph, Hiragana and Katakana is its own word stop (no dictionary), so Option+Left in `我们去公园散步` moves one character; Latin/CJK transitions are boundaries (`abc语|言`). — mygo textarea_test.go:165 TestTextInputCJKWords (#668); macOS and Chrome use dictionary segmentation (gap)
- **TK-021** Hangul and other space-separated scripts use space-delimited words (`한국어 문장` stops at 한국어). — mygo textarea_test.go:165
- **TK-022** Thai/Lao/Khmer runs are kept together as one word by default (combining vowels make per-character stops split syllables); a dictionary segmenter is the platform ideal. — mygo word.go header
- **TK-023** Word move across a newline treats the line break as whitespace: Option+Left at the start of a line goes to the start of the last word on the previous line. — mygo textbuffer.go:337 (newline is non-word)
- **TK-024** Word move at the very start/end of the text does nothing and does not beep or throw. — mygo textbuffer.go:312
- **TK-025** Emoji and symbols (non letters) behave like punctuation for word moves: skipped, not a stop. — mygo word.go IsWordRune
- **TK-026** In RTL paragraphs Option+Left still goes the way the arrow points, which is logically forward; Option+Right backward. — SKB moveWordLeft: (visual); mygo editor_navigation.go:203-208

### Line, paragraph and document navigation

- **TK-027** Cmd+Left moves to the start of the visual line; Cmd+Right to its end, with Shift extending. win/linux: Home / End. — SKB moveToLeftEndOfLine:, moveToRightEndOfLine:, ...AndModifySelection:; Flutter Home/End
- **TK-028** Cmd+Left / Home on a soft-wrapped line goes to the start of that visual row, not the paragraph. — mygo textarea_test.go:649 TestTextAreaLineEndsAtWrap
- **TK-029** End on a wrapped row puts the caret at that row's end, drawn on the same row (upstream affinity), not at the start of the next row; End again stays; Home from there goes to the same row's start. — mygo textarea_test.go:646-686; editor_navigation.go:91
- **TK-030** A click at the end of a wrapped row then Home goes to that row's start, not the next row's. — mygo textarea_test.go:675
- **TK-031** Cmd+Up / Ctrl+Home moves to the start of the text; Cmd+Down / Ctrl+End to the end, with Shift extending. — SKB moveToBeginningOfDocument:, moveToEndOfDocument:, ...AndModifySelection:; Flutter Home/End control
- **TK-032** Cmd+Left/Up/Down in a single-line field: Cmd+Up and Cmd+Down both act as start/end of the field. — mygo editor_navigation.go:229-237
- **TK-033** Ctrl+A moves to the start of the paragraph (hard line), Ctrl+E to its end, regardless of soft wrapping, with Ctrl+Shift extending. — SKB moveToBeginningOfParagraph:, moveToEndOfParagraph:, ...AndModifySelection:; mygo editor_navigation.go:335-351
- **TK-034** Ctrl+A at the start of a paragraph stays; it does not jump to the previous paragraph. — SKB moveToBeginningOfParagraph:; mygo editor_navigation.go:337
- **TK-035** Option+Up moves to the start of the paragraph, or to the previous paragraph's start if already there; Option+Down to the end of the paragraph, or to the next paragraph's end. — SKB ["moveBackward:","moveToBeginningOfParagraph:"], ["moveForward:","moveToEndOfParagraph:"]; Flutter ExtendSelectionToLineBreak with alt
- **TK-036** Option+Shift+Up/Down extends the selection to the previous/next paragraph boundary. — SKB moveParagraphBackwardAndModifySelection:, moveParagraphForwardAndModifySelection:
- **TK-037** (later) win/linux: Ctrl+Shift+Up/Down extends the selection by paragraph; plain Ctrl+Up/Down do nothing in the field. — Flutter _commonShortcuts
- **TK-038** Cmd+Shift+Left/Right/Up/Down expand the selection from the existing anchor to the line or document boundary and do not move the anchor. — Flutter ExpandSelectionToLineBreakIntent, ExpandSelectionToDocumentBoundaryIntent; SKB ...AndModifySelection:
- **TK-039** Ctrl+Left / Ctrl+Right (with Shift) act as left/right line end on macOS (note: Spaces shortcuts may swallow them system-wide). — SKB moveToLeftEndOfLine:, moveToRightEndOfLine: with ^
- **TK-040** Plain Home/End in a multiline field on macOS scroll to document start/end without moving the caret; in a single-line field they move the caret. Shift+Home/End selects to document start/end. — SKB scrollToBeginningOfDocument:, scrollToEndOfDocument:; Flutter mac ScrollToDocumentBoundaryIntent; mygo editor_navigation.go:251-264 moves the caret (gap)
- **TK-041** (later) win/linux plain Home/End move to the start/end of the visual line; Ctrl+Home/End to document start/end; no smart-Home (first non-blank) in plain fields. — Flutter _windowsShortcuts, _linuxShortcuts
- **TK-042** Android (reference): Home/End use `continuesAtWrap`, so End at an already-wrapped end continues to the next row end. — Flutter _androidShortcuts

### Vertical movement, goal column, paging

- **TK-043** Up/Down move one visual line, preserving the horizontal goal x. — SKB moveUp:/moveDown:; mygo editor_navigation.go:140-178
- **TK-044** Goal column: moving Down through a short line and onto a longer one returns the caret to the original x, not to the short line's end. — mygo editor_navigation.go:145 desiredX
- **TK-045** Any horizontal move, edit, click or Home/End resets the goal column; the next Up/Down captures a new x. — mygo editor_navigation.go:226 hasDesired = false
- **TK-046** Up on the first line moves the caret to the start of the text; Down on the last line moves it to the end (mac, and Chrome/Windows). Shift+Up/Down at the edge extends to start/end. — mygo editor_navigation.go:149-153; AppKit NSTextView
- **TK-047** Up/Down with a selection (no Shift): collapses and moves one line from the caret end; macOS moves from the selection's near edge. — Flutter collapseSelection: true; mygo editor_navigation.go:240
- **TK-048** In a single-line field Up goes to the start and Down to the end of the text (mac); on win/linux Up/Down do nothing in single-line fields but still pass to the app (list navigation). — mygo editor_navigation.go:49-50, 229-236
- **TK-049** Up/Down on a soft-wrapped paragraph moves between visual rows, not paragraphs. — mygo textarea_test.go:294 TestTextAreaLaysOutAsWholeText
- **TK-050** Ctrl+P / Ctrl+N act as Up / Down on macOS, with Shift extending. — SKB moveUp:, moveDown:, moveUpAndModifySelection:; Flutter keyN/keyP
- **TK-051** Up/Down landing in the middle of a grapheme cluster or on the right side of a bidi gap snaps to a cluster boundary. — mygo editor_navigation.go:170 textIndex
- **TK-052** Option+PageUp / Option+PageDown move the caret one page (win/linux: plain PageUp/PageDown); Shift extends. — SKB pageUp:, pageDown:, pageUpAndModifySelection:; Flutter ExtendSelectionVerticallyToAdjacentPage
- **TK-053** Ctrl+V moves the caret one page down, Ctrl+Shift+V extends down (no Ctrl+Shift page-up counterpart). — SKB pageDown:, pageDownAndModifySelection:
- **TK-054** macOS plain PageUp/PageDown (Fn+Up/Down) scroll one page without moving the caret; Shift+PageUp/PageDown moves/extends the caret by a page. — SKB scrollPageUp:, scrollPageDown:; Flutter mac ScrollIntent
- **TK-055** Page distance is the viewport height minus one line, at least one line, goal column kept; at the first/last page the caret goes to start/end. — mygo editor_navigation.go:244-250
- **TK-056** Ctrl+Fn+PageUp/PageDown scroll without moving the caret. — SKB ^ scrollPageUp:/scrollPageDown:
- **TK-057** Any caret movement or edit scrolls the caret into view (including after wheel-scrolling away); wheel scrolling alone neither moves the caret nor is undone by it. — mygo textarea_test.go:375 TestTextAreaScrolls; editor_navigation.go:85
- **TK-058** Ctrl+L scrolls so the caret line is vertically centred in the viewport; the caret and selection do not move; no-op when everything fits. — SKB centerSelectionInVisibleArea:
- **TK-059** In a no-wrap area, moving to the end of a long line scrolls horizontally with the caret, Home scrolls back, and Down onto a short line follows. — mygo textarea_nowrap_test.go:70-147

### Selection

- **TK-060** Cmd+A selects all text; win/linux Ctrl+A. On macOS Ctrl+A is not select-all. — Apple; Flutter SelectAllTextIntent; mygo editor_navigation.go:300
- **TK-061** Select-all then Left puts the caret at the start; Right at the end; Backspace deletes everything. — mygo editor_navigation.go:218-221
- **TK-062** Typing a character with a selection replaces the selection and puts the caret after the character. — W3C insertText; mygo editor_history.go:128-158 replace
- **TK-063** Shift+Up/Down extends by line from the caret end and keeps the goal x. — SKB moveUpAndModifySelection:; mygo editor_navigation.go:140
- **TK-064** Shift+Home/End and Shift+Cmd+Left/Right select to the row/line edge, anchor fixed; Shift+Home on a wrapped row selects to that row's start. — SKB moveToLeftEndOfLineAndModifySelection:; mygo editor_navigation.go:251-264; docs/ui/text-input.md:243
- **TK-065** Extending a selection starts a new undo step boundary; typing afterwards is not merged with typing before the selection. — mygo editor_navigation.go:73-87 coalesce = false
- **TK-066** A bidi (mixed LTR/RTL) Shift+arrow selection selects visually contiguous ranges, which may be several logical ranges; Copy copies only the selected ranges, typing replaces only them, and Undo restores the same visual selection. — mygo editor_input_test.go:171 TestWidgetBidiSelectionCopyReplaceAndUndo
- **TK-067** Selecting a newline in a multiline field includes it in the selection and in Copy. — mygo textarea_test.go:428 TestTextAreaSelectsAsWholeText
- **TK-068** Collapsing a bidi selection with Left/Right goes to its visual left/right edge, not the logical start/end. — mygo editor_selection.go:150 collapseVisual
- **TK-069** Selection is exposed to the app as anchor and caret (direction retained); app can set a selection and typing extends from it. — mygo docs/ui/text-input.md:243

### Deletion

- **TK-070** Backspace deletes the selection if one exists, otherwise one grapheme before the caret; at offset 0 it does nothing. — SKB deleteBackward:; W3C deleteContentBackward; mygo editor_navigation.go:267-285
- **TK-071** Backspace over a base letter plus combining mark (decomposed é, Thai tone mark) removes the mark only; over an emoji sequence (ZWJ, skin tone, VS16, flag) removes the whole sequence. — mygo textarea_test.go:138 TestTextInputBackspaceMarks
- **TK-072** Forward Delete removes the whole grapheme (base plus marks) after the caret. — SKB deleteForward:; mygo editor_navigation.go:286-295
- **TK-073** Backspace on a variation-selector ideograph (葛 + U+E0100) removes both. — mygo textarea_test.go:150
- **TK-074** Shift+Backspace behaves as Backspace; Shift+Delete forward-deletes on macOS, but is Cut on win/linux. — Flutter _macShortcuts vs _clipboardShortcuts
- **TK-075** Ctrl+H acts as Backspace and Ctrl+D as forward Delete on macOS. — SKB deleteBackward:, deleteForward:; mygo editor_navigation.go:180
- **TK-076** Ctrl+Backspace (macOS) deletes the previous character by decomposing it: composed é becomes e. — SKB deleteBackwardByDecomposingPreviousCharacter:
- **TK-077** Option+Backspace deletes back to the previous word start; Option+Fn+Delete forward to the next word end. win/linux: Ctrl+Backspace / Ctrl+Delete. — SKB deleteWordBackward:, deleteWordForward:; W3C deleteWordBackward; Flutter DeleteToNextWordBoundary
- **TK-078** Option+Backspace with a selection deletes just the selection, not an additional word. — mygo editor_navigation.go:269-270
- **TK-079** Option+Backspace over trailing punctuation and spaces removes them and the word before: `foo, |` becomes `|`; `foo bar|` becomes `foo |`. — mygo textarea_test.go:165-195; textbuffer.go:337
- **TK-080** Option+Backspace in CJK removes one ideograph or kana at a time; in `Go语言` removes 言 then 语 then Go. — mygo textarea_test.go:165
- **TK-081** Ctrl+Option+Backspace is also delete word backward. — SKB deleteWordBackward: (~^)
- **TK-082** Cmd+Backspace deletes from the caret back to the start of the visual line; with a selection, deletes only the selection. win/linux (Flutter): Alt+Backspace. — SKB deleteToBeginningOfLine:; Flutter DeleteToLineBreak; mygo editor_navigation.go:271-273
- **TK-083** Cmd+Backspace at the very start of a line deletes the preceding newline (joining the lines) rather than doing nothing. — AppKit behaviour; mygo editor_navigation.go:271 deletes nothing (gap)
- **TK-084** Cmd+Delete (Cmd+Fn+Backspace) deletes to the end of the line. — Flutter mac DeleteToLineBreak(forward); W3C deleteSoftLineForward
- **TK-085** Cmd+Backspace on a wrapped row deletes only back to that row's start (soft line); Ctrl+K kills to the paragraph end instead. — W3C deleteSoftLineBackward vs deleteHardLineBackward; mygo editor_navigation.go:337
- **TK-086** Ctrl+K deletes from the caret to the end of the paragraph and stores it in the kill ring (not the system clipboard). — SKB deleteToEndOfParagraph:; mygo editor_navigation.go:343-349
- **TK-087** Ctrl+K at the end of a paragraph deletes the newline, joining the next paragraph; at the end of the text it does nothing. — mygo ui_test.go:223 TestEmacsKeys; editor_navigation.go:344-346
- **TK-088** Ctrl+K on an empty line removes that line (deletes its newline). — mygo ui_test.go:223
- **TK-089** Cut with an empty selection does nothing and leaves the clipboard unchanged. — mygo editor_navigation.go:360-366
- **TK-090** Delete/Backspace repeated by key repeat removes one grapheme per repeat, and a 10-event burst between frames deletes ten in order. — mygo editor_input.go:46 prepare
- **TK-091** Delete in a read-only field does nothing. — mygo editor_navigation.go:357 ReadOnly guard

### Insertion, Enter, Tab and Escape

- **TK-092** Enter in a multiline field inserts a newline (replacing any selection); Shift+Enter also inserts a newline. — SKB insertNewline:; W3C insertParagraph/insertLineBreak; mygo editor_navigation.go:296-300
- **TK-093** Enter in a single-line field submits instead and inserts nothing; it does not move the caret. — mygo editor_navigation.go:300-306
- **TK-094** Ctrl+Enter inserts a line break (`\n`) in a multiline field; Cmd+Enter is not a newline and goes to app shortcuts (send). — SKB insertLineBreak: (^\r, ^\n); mygo docs/ui/text-input.md:64-90
- **TK-095** Option+Enter inserts a newline even in a field that submits on Enter; ignored in single-line fields. — SKB insertNewlineIgnoringFieldEditor: (~\r, ~\n, ~\u0003)
- **TK-096** Ctrl+O inserts a newline after the caret without moving the caret (caret stays before it). — SKB ["insertNewlineIgnoringFieldEditor:","moveBackward:"]
- **TK-097** Tab in a multiline field inserts a tab only if configured; by default Tab moves focus; Shift+Tab backs out (insertBacktab). Option+Tab always inserts a literal tab. — SKB insertTab:, insertBacktab:, insertTabIgnoringFieldEditor:; mygo editor_navigation.go:53-54
- **TK-098** Ctrl+Tab and Ctrl+Shift+Tab move to the next/previous key view, never insert text. — SKB selectNextKeyView:, selectPreviousKeyView:
- **TK-099** Escape in a field with no composition or popup does not edit and is passed on to dialogs or parents; Cmd+. is equivalent. — SKB cancelOperation:; mygo editor_navigation.go:53-54
- **TK-100** Option+Escape (and F5) trigger completion; the field offers a hook or ignores it silently. — SKB complete: (~\u001b)
- **TK-101** Ctrl+" and Ctrl+' insert a straight quote without smart substitution. — SKB insertDoubleQuoteIgnoringSubstitution:, insertSingleQuoteIgnoringSubstitution:
- **TK-102** Function keys, Insert on its own and keys without text produce no characters and reach app shortcuts. — mygo editor_navigation.go:55-58
- **TK-103** Unmodified and Shift-only characters type text; Cmd/Ctrl chords do not (Option types the alternate character on macOS). — mygo editor_navigation.go:78; editor_input.go typesText
- **TK-104** OnTextKey hook: the app sees Enter/Tab/Escape/Backspace/arrows before the field acts and returning true suppresses the default (no newline, no submit, no focus move). — mygo docs/ui/text-input.md:64-90

### Clipboard keys

- **TK-105** Cmd+C copies the selection (win/linux Ctrl+C, Ctrl+Insert); with no selection it leaves the clipboard unchanged. — Flutter _clipboardShortcuts; mygo editor_navigation.go:360-364
- **TK-106** Cmd+X cuts the selection (win/linux Ctrl+X, Shift+Delete) in one undo step, clipboard then holds the text. — W3C deleteByCut; Flutter
- **TK-107** Cmd+V pastes at the caret, replacing the selection, with the caret after the pasted text (win/linux Ctrl+V, Shift+Insert). — W3C insertFromPaste; Flutter
- **TK-108** Cmd+Option+Shift+V (Paste and Match Style) pastes plain text; for plain fields identical to paste. — mygo editor_navigation.go:372 "pasteAndMatchStyle"
- **TK-109** Paste into a single-line field replaces every newline (and CRLF, lone CR) with a single space; into multiline fields CRLF and lone CR become `\n`. — mygo editor_history.go:99-120 lineBreaks, lineBreaksAsSpaces (#1915)
- **TK-110** Pasting empty clipboard text changes nothing and keeps the selection. — mygo editor_navigation.go:380 `if s != ""`
- **TK-111** An onPaste hook that returns true leaves text and selection untouched. — mygo docs/ui/text-input.md:41-60
- **TK-112** Paste is cut to MaxLength, not rejected. — mygo maxlength_test.go:48
- **TK-113** Cmd+C, Cmd+X and Cmd+A in a read-only field: copy and select-all work; cut does not delete. — mygo editor_navigation.go:30-35
- **TK-114** macOS Ctrl+Y inserts the last Ctrl+K kill (yank), not redo. — SKB yank:; W3C insertFromYank
- **TK-115** Yank inserts at the caret and replaces a selection; with an empty kill ring does nothing. — SKB yank:
- **TK-116** Consecutive Ctrl+K presses append to one kill-ring entry; any other edit or move starts a new one. — AppKit kill ring behaviour
- **TK-117** The kill ring is separate from the system clipboard: Ctrl+K does not change Cmd+V's content and Cmd+C does not change Ctrl+Y's. — AppKit kill ring behaviour

### Undo and redo

- **TK-118** Cmd+Z undoes the last step; Cmd+Shift+Z redoes (win/linux: Ctrl+Z, Ctrl+Shift+Z, and Ctrl+Y on Windows). — Apple; Flutter UndoTextIntent/RedoTextIntent; W3C historyUndo/historyRedo; mygo editor_navigation.go:313-319
- **TK-119** Consecutive typing (within one second, no caret move between) is a single undo step; a pause over one second or a caret move starts a new step. — mygo editor_history.go:82-92 record(typing)
- **TK-120** A paste is exactly one undo step, with the caret and selection restored on undo. — mygo editor_history.go:128; browsers
- **TK-122** Undo of typing over a selection restores the original text and selects it again. — mygo editor_history.go:24-32 unchanged; editor_input_test.go:171
- **TK-123** Typing after an undo drops the redo stack; Redo then does nothing. — mygo editor_history.go:88
- **TK-124** Redo restores the text and the post-edit caret/selection. — mygo editor_history.go:193-215
- **TK-125** Undo with an empty stack does nothing; a step that changed nothing (cancelled composition) is skipped so undo takes back the real previous edit. — mygo editor_input_test.go:107; editor_history.go:196-200
- **TK-126** A keystroke refused by MaxLength leaves no undo step. — mygo maxlength_test.go:80
- **TK-127** A run of Backspaces coalesces per editor policy; every non-typing edit (paste, cut, word-delete, Ctrl+K, Enter) is its own step. — mygo editor_navigation.go:277-281 record(true) for backspace
- **TK-128** History is capped (mygo 200 steps); the oldest step is dropped silently. — mygo editor_history.go:86
- **TK-129** If the app rewrites text right after typing, undo takes both back as one step; the step keeps at most one before/after pair however often the app sets the text. — mygo textarea_test.go:546, 578
- **TK-130** Repeated Cmd+Z by key repeat steps back one step each; Cmd+Z during IME composition belongs to the IME. — mygo editor_input_test.go:44
- **TK-131** Ctrl+T (transpose) is a single undo step. — W3C insertTranspose

### Transpose, mark, centring

- **TK-132** Ctrl+T swaps the grapheme before the caret with the one after it and moves the caret past both. — SKB transpose:; Flutter TransposeCharactersIntent; W3C insertTranspose
- **TK-133** Ctrl+T at the end of a paragraph swaps the two graphemes before the caret; at the start of the text it does nothing. — AppKit behaviour
- **TK-134** Transpose swaps whole grapheme clusters (emoji sequences stay intact). — grapheme rule TK-004
- **TK-135** (opt) Mark: setMark / deleteToMark / selectToMark / swapWithMark exist in NSResponder but have no default bindings; implement only if the app opts in, with mark cleared by any edit. — AppKit NSResponder; absent from SKB

### Direction, RTL and bidi

- **TK-136** In an RTL paragraph Left moves visually left, which is logically forward; Right the reverse. Cmd+Left goes to the visual left end of the line. — mygo editor_navigation.go:203-208; editor_selection.go visualNext
- **TK-137** At the edge of an RTL paragraph (visual left), Left moves into the next paragraph (direction flips by paragraph). — mygo editor_selection.go:112-122
- **TK-138** Backspace/Delete are logical (before/after the caret in text order), not visual, in RTL text. — SKB deleteBackward:; mygo editor_navigation.go:267
- **TK-139** Ctrl+Cmd+Option+Left/Right/Down set the paragraph or text writing direction (LTR/RTL/natural) in rich fields; plain fields may ignore. — SKB makeBaseWritingDirection..., makeTextWritingDirection...
- **TK-140** Moving the caret across a boundary between LTR and RTL runs jumps visually: two Left presses at a boundary show two distinct caret positions. — mygo editor_selection.go:94-122 (affinity)

### Read-only, password, max length, disabled

- **TK-141** Read-only: typing, Backspace, Delete, cut, paste, Enter and Tab-insertion change nothing; Cmd+C and Cmd+A work, and Shift+arrows extend a selection. — mygo editor_navigation.go:30-37; docs/ui/text-input.md:35
- **TK-142** Read-only fields keep focus, show no caret, and refuse input-method edits from stale callbacks. — mygo editor_input_test.go:145
- **TK-143** Read-only: plain arrows without Shift are left to scroll containers (mygo) — decide and test one rule. — mygo editor_navigation.go:33-36
- **TK-144** Password: Cmd+C and Cmd+X do nothing and the clipboard keeps its old content; the selection can still be deleted by Backspace. — mygo editor_navigation.go:360-366; docs/ui/text-input.md:29
- **TK-145** Password: Option+Left/Right and Option+Backspace treat the whole value as one word (caret to start/end; delete to start). — platform behaviour (NSSecureTextField, browsers)
- **TK-146** Password: text, selection and range are not exposed to input-method or accessibility queries, and no layout leaks it. — mygo editor_input_test.go:145; editor_input.go:89
- **TK-147** Password mode exists only on single-line fields; a multiline field with Password stays plain. — mygo textarea_test.go:721
- **TK-148** MaxLength counts UTF-16 code units (like HTML maxlength): `a😀b` with limit 3 keeps `a😀`; a surrogate pair is never split. — mygo maxlength_test.go:66; docs/ui/text-input.md:38
- **TK-149** At the limit, typing does nothing, even at a caret mid-text; a selection replaced makes room. — mygo maxlength_test.go:17-34
- **TK-150** A value the app sets can exceed MaxLength and is not cut; user edits then only delete. — mygo maxlength_test.go:110
- **TK-151** Newline counts toward MaxLength in a multiline field; Enter at the limit inserts nothing. — mygo maxlength_test.go:100
- **TK-152** Disabled fields take no key at all and keep their text. — mygo docs/ui/text-input.md:41

### Key events, repeat and shortcuts

- **TK-153** Held arrow/Backspace/letter keys repeat; every repeat acts as a fresh press (extends with Shift held, deletes, types). — platform key repeat
- **TK-154** Several key events and typed text arriving in one frame apply in arrival order; a navigation key between typed characters sees the caret after the earlier text. — mygo editor_input.go:44-58 prepare; editor_navigation.go:370 textKey
- **TK-155** Typing while a mouse button is still down ends the drag and does not snap the caret back to the pointer. — mygo editor_press_typing_test.go:7
- **TK-156** Keys the field owns (arrows, Home/End, Backspace, Cmd+A/C/X/V/Z, Ctrl emacs keys on mac) are not delivered to app shortcuts; keys it does not own (F-keys, Cmd+F, Cmd+Enter) are. — mygo editor_navigation.go:27-70 wants
- **TK-157** On an empty token-style input, Backspace is left to the app so it can remove a token. — mygo editor_navigation.go:40-42
- **TK-158** Plain Cmd/Ctrl+B/I/U do nothing in a plain-text field (formatting only in rich fields). — W3C formatBold/Italic/Underline
- **TK-159** Insert alone has no effect (no overwrite mode) in plain fields. — browsers
- **TK-160** Ctrl+Cmd+Space opens the system character picker; Ctrl+Space and Cmd+Space switch input source and are not edit keys. — SKB cycleToNextInputScript:, togglePlatformInputSystem:, cycleToNextInputKeyboardLayout:

## Text fields: pointer, clipboard and system text services

Testable behaviours for pointer, selection, clipboard, IME and system text services. macOS primary; `win/linux:` marks differences, `(manual)` marks human checks.

### Click and caret placement

- **TP-001** Primary press in a laid-out field puts the caret at the hit index and starts a drag; a press before the first layout frame is ignored, not crashed. — mygo editor_navigation.go:402
- **TP-002** Only the primary button places the caret or selects; right/middle press never changes caret via the press path. — mygo editor_navigation.go:403
- **TP-003** Click left of the first glyph puts the caret at 0; click right of the last glyph on a line puts it at that line's end (before the newline), not at the next line start. — AppKit; browser
- **TP-004** Click below the last line of a multiline field puts caret at end of text; above the first line puts it at 0. — browser textarea
- **TP-005** Click in padding or border area of the field (outside glyph box) still places the caret on the nearest line/offset, not ignored. — browser; Flutter
- **TP-006** Click on an empty field places the caret at 0 and focuses it. — browser
- **TP-007** Click on a wrapped line's right edge puts the caret at the visual line end (upstream affinity), drawn at the end of that line, not the start of the next. — mygo editor_navigation.go:88 moveToLineEnd
- **TP-008** Click in the right half of a glyph puts the caret after it; left half before it (nearest grapheme boundary). — AppKit
- **TP-009** Caret placement never lands inside a grapheme cluster (emoji ZWJ sequence, flag, combining marks, CRLF). — Unicode UAX29; browser
- **TP-010** Click inside a bidi run places the caret at the logical index matching the visual x; at the boundary between LTR and RTL runs the caret goes to the nearest visual edge and its drawn position reflects the clicked run. — Flutter TextPosition affinity; browser
- **TP-011** Right-aligned or RTL-paragraph field: clicking left of the text places the caret at the logical end, and the caret is drawn (not clipped off) at the right edge. — mygo caret_end_test.go TestRightAlignedCaretShows
- **TP-012** Clicking an unfocused field both focuses it and places the caret at the click point in the same press (no "first click only focuses" on macOS). — AppKit; browser
- **TP-013** Clicking an unfocused field that was last focused with a selection replaces that selection with the click caret (does not restore the old selection). — browser
- **TP-014** Tabbing into a field (not clicking) selects all text in single-line fields; click-focus does not. — AppKit; browser
- **TP-015** A press cancels any pending preferred-column (vertical nav x memory) so the next Up/Down starts from the click x. — mygo editor_navigation.go:408 hasDesired
- **TP-016** A press during IME composition first commits the composition, then places the caret. — mygo editor_navigation.go:406 commitCompose
- **TP-017** Clicking a disabled field does not focus or place a caret; clicking a read-only field focuses and places a caret but shows no edit actions. — browser
- **TP-018** A press on an element that disappears mid-press releases the drag without leaving dragging state stuck. — mygo click_count_test.go TestPressOfElementGoneReleases
- **TP-019** A press on a field scrollbar or hidden-scrollbar region does not start text selection (visible scrollbar consumes it; hidden passes through). — mygo click_count_test.go TestScrollbarPressStartsOver, TestHiddenScrollbarPassesPress
- **TP-020** A selection press rebuilds layout/selection before paint, so a press-then-paint in the same frame shows the new caret. — mygo selection_press_test.go TestPressedSelectionRebuildsBeforePaint

### Click count, word and line selection

- **TP-021** Double-click selects the word under the pointer; dragging after the second press extends by whole words and keeps the original word selected. — mygo editor_navigation.go:402,456; AppKit
- **TP-022** Triple-click selects the whole paragraph (to the newline, not the wrapped visual line) in multiline fields and everything in single-line fields. — mygo editor_navigation.go:424; textselection_test.go TestSelectableTripleClickSelectsParagraph
- **TP-023** Dragging after a triple-click extends by whole paragraphs. — mygo textselection_test.go:54
- **TP-024** When a drag after double-click goes before the start word, the anchor flips to the original word's end; going after, the anchor stays at its start (original unit stays selected). — mygo editor_navigation.go:464-470
- **TP-025** Click count is per element/handler: a click on a different element within the multi-click time is count 1, not 2. — mygo click_count_test.go TestClickOnNewElementIsNotDouble, TestBackendCountPerElement
- **TP-026** Release carries the click count of its press (not recomputed at release). — mygo click_count_test.go TestReleaseCarriesPressCount
- **TP-027** Multi-click time uses the system double-click interval and distance tolerance; a click moved beyond a few px resets to 1. — NSEvent.clickCount; win: GetDoubleClickTime
- **TP-028** Fourth and later clicks stay at triple-click behaviour (count clamps to 3). — mygo editor_navigation.go:410
- **TP-029** Double-click on whitespace selects the whitespace run (macOS) ; on punctuation selects the punctuation run; on a word followed by a space does not include the trailing space (macOS text fields; win: Windows selects trailing space). — AppKit; browser
- **TP-030** Double-click word boundaries use Unicode word segmentation and for CJK use dictionary word breaks (e.g. Chinese words). — mygo textarea_test.go TestTextInputCJKWords; UAX29
- **TP-031** Double-click on a URL, email or identifier with underscores follows the platform rule (underscore joins words; `.` and `@` split on mac). (manual) — AppKit
- **TP-032** Double-click on a selection that already exists selects the word, not drag-initiate (drag-and-drop only begins on single press-and-move). — browser
- **TP-033** Double-click and drag does not move the caret/selection through intermediate characters of the word; selection snaps at word boundaries only. — AppKit
- **TP-034** Selecting a word by double-click does not copy to the clipboard on mac/win; on linux it sets PRIMARY. — X11 convention
- **TP-035** Shift+double-click extends the existing selection to the end of the clicked word. — AppKit; browser
- **TP-036** Triple-click then Shift+click extends by paragraph units (mac) or by characters (browsers vary); document chosen behaviour. — AppKit

### Shift-click and modifiers

- **TP-037** Shift+click extends the selection from the existing anchor to the click point without changing the anchor. — mygo editor_navigation.go:416; AppKit
- **TP-038** Shift+click on an unfocused field with no previous selection uses the (restored) caret as anchor. — browser
- **TP-039** Shift+click after a prior shift-click swaps the active end only; the anchor stays at the original place. — AppKit
- **TP-040** Shift+click then drag keeps extending from the same anchor. — mygo editor_navigation.go
- **TP-041** Cmd+click (mac) / Ctrl+click (win/linux) in a text field does not place multiple carets and does not collapse selection unexpectedly; Ctrl+click on mac is a right-click. — AppKit
- **TP-042** Option+click in a text field places the caret normally (no link open); Option+drag in a multiline field may do rectangular selection (optional, document). — AppKit
- **TP-043** Click with modifiers is delivered to the field with modifier state at press time, not at release time. — mygo editor_press_typing_test.go; click_count_test.go TestClickModifiers

### Drag selection and auto-scroll

- **TP-044** Press and move extends selection from the press index to the index under the pointer every move event. — mygo editor_navigation.go:456
- **TP-045** Dragging outside the field bounds (above, below, left, right) keeps selecting; the pointer is clamped to the nearest line/offset and the selection reaches start/end when pointer is beyond text. — browser; AppKit
- **TP-046** Dragging above a multiline field selects to text start, below selects to text end. — browser
- **TP-047** Dragging past the field edge auto-scrolls the field, at a rate that grows with distance and continues even when the pointer is stationary outside the field (timer-driven, not move-driven). — NSTextView autoscroll; Flutter
- **TP-048** Auto-scroll in a single-line field scrolls horizontally when the pointer is left/right of the field. — browser
- **TP-049** Auto-scroll stops on mouse-up, on window deactivation, and when the pointer re-enters the field. — AppKit
- **TP-050** Releasing the pointer before a frame processed the last moves still selects up to the release position. — mygo textarea_test.go TestTextAreaDragReleaseBeforeFrame
- **TP-051** If the app replaces the text mid-drag (e.g. clears it) selection indices are clamped, no panic and no stale out-of-range selection. — mygo textarea_test.go TestTextAreaAppTextWhileDragging
- **TP-052** Release of the pointer outside the window, or when focus is lost mid-drag, ends the drag (pointer capture). — mygo click_count_test.go TestReleaseDuringPress
- **TP-053** Blur after releasing a drag, or Enter after a drag release, behaves normally (no leftover drag state swallowing the key). — mygo click_count_test.go TestBlurAfterReleaseOfDrag, TestEnterAfterReleaseOfDrag
- **TP-054** Drag-selection keeps the caret (active end) revealed, scrolling the field as it moves. — mygo editor_navigation.go:475 area.reveal
- **TP-055** A button's click waits for release (drag-select starting inside a field then leaving does not trigger neighbours). — mygo selection_press_test.go TestButtonClickStillWaitsForRelease
- **TP-056** Selection can span across multiple read-only text blocks (selectable container) and a triple-click inside still selects only one paragraph. — mygo textselection_test.go:54
- **TP-057** Dragging a selection across a nested scroller scrolls it (nearest scrollable ancestor auto-scrolls). — browser; Flutter

### Drag and drop of text

- **TP-058** Press-and-hold on existing selected text, then moving beyond the drag threshold starts a text drag instead of a new selection. — AppKit; browser
- **TP-059** Pressing on selected text and releasing without movement collapses the selection to a caret at the click point (on mouse-up, not mouse-down). — AppKit; browser
- **TP-060** Dragging selected text within the same field moves it (delete source, insert at drop) by default. — AppKit; browser
- **TP-061** With Option (mac) / Ctrl (win/linux) held at drop, the drag copies instead of moves; drop cursor shows a plus badge. — AppKit; browser
- **TP-062** While dragging, a drop caret/insertion indicator tracks the pointer at valid positions; pointer over the original selection is not a valid drop target. — browser
- **TP-063** Dropping a selection onto itself does nothing and does not create an undo step. — browser
- **TP-064** Moving text with drag is one undo step that restores both removal and insertion; a copy-drop is one undo step. — browser; AppKit
- **TP-065** The drop index is adjusted when the source range precedes the insertion point (move after the source shifts by the removed length). — browser
- **TP-066** Dropping text from another app inserts at drop point as plain text, and the resulting selection covers the dropped text. — AppKit; browser
- **TP-067** Dropping text on a read-only or disabled field is rejected (forbidden cursor). — browser
- **TP-068** Dropping text into a single-line field replaces line breaks with spaces as paste does. — browser; TP-085
- **TP-069** Dropping a file onto a text field either inserts its path (mac Terminal-like opt-in) or is rejected/passed to the app handler; it never navigates the window. — browser
- **TP-070** Dragging text out of a field to another app provides plain text (and RTF only if rich), and cancelling with Escape restores the source untouched. — AppKit
- **TP-071** Drag-and-drop of text can be disabled per field (option) without disabling selection. — AppKit NSTextView
- **TP-072** Drop onto an unfocused field focuses it and puts the caret after the dropped text. (manual) — browser
- **TP-073** Dragging non-selected text does nothing special (starts a new selection); text drag from a password field is disallowed. — browser

### Context menu

- **TP-074** Right-click (and Ctrl+click on mac, the Menu key / Shift+F10 on win/linux) opens a context menu at the pointer (keyboard: at the caret). — AppKit
- **TP-075** Right-click inside an existing selection keeps the selection and caret; outside it, it moves the caret to the point (mac: collapses; double-click-equivalent word selection only on a misspelled word). — AppKit; browser
- **TP-076** (later) win/linux: right-click outside the selection moves the caret to the click point; on mac Safari-like word selection is optional (document choice). — Chromium; AppKit
- **TP-077** Right-click on an unfocused field focuses it and shows the menu. — browser
- **TP-078** Menu contents for an editable field: Undo, Redo, separator, Cut, Copy, Paste, (Paste and Match Style optional), Delete, Select All; mac adds Look Up, Spelling, Substitutions, Transformations, Speech, Services. — AppKit NSTextView
- **TP-079** Cut/Copy/Delete are disabled when the selection is empty; Cut/Paste/Delete/Undo disabled when read-only; Paste disabled when the clipboard has no text. — AppKit validateMenuItem; browser
- **TP-080** Select All is disabled when the field is empty (or all already selected, per platform). — browser
- **TP-081** Read-only selectable text menu has only Copy (and Select All, Look Up/Translate on mac); Copy disabled with empty selection. — mygo copynothing_test.go TestSelectableCopyNothingDisabled
- **TP-082** Password field menu omits Copy/Cut (disabled), Look Up, Services, and spelling items. — AppKit NSSecureTextField
- **TP-083** Choosing a menu item acts on the field that was targeted by the right-click even if focus moved while the menu opened; the field regains focus after the menu closes. — mygo text_input_client_test.go TestTextInputClientEditMenu
- **TP-084** Context menu closes on Escape, outside click, window blur, and scroll; the field's selection remains visible while the menu is open (active appearance). — AppKit

### Clipboard

- **TP-085** Pasting multi-line text into a single-line field replaces each line break (\n, \r\n, lone \r) with a single space; multiline fields keep them as \n. — mygo paste_test.go TestPasteLoneCR; browser
- **TP-086** A lone \r (old Mac text) and \r\n are normalised to \n in a multiline field; no \r character remains in the buffer. — mygo paste_test.go:195
- **TP-087** Paste over a non-empty selection replaces it as one operation; caret ends after the pasted text. — AppKit
- **TP-088** Paste with an empty clipboard or without a text flavour does nothing and creates no undo step. — AppKit
- **TP-089** Paste is its own undo step, never merged with preceding typing; one undo restores the pre-paste text and selection. — mygo paste_test.go TestPasteIsItsOwnUndoStep
- **TP-090** Cut = copy then delete as one undo step; undo restores text and selection; clipboard keeps the cut text. — AppKit
- **TP-091** Copy with an empty selection leaves the clipboard unchanged (does not clear it). — mygo copynothing_test.go; AppKit
- **TP-092** Copy with an empty selection in a selectable read-only element falls through to app shortcuts (Cmd+C is not swallowed). — mygo copynothing_test.go TestSelectableCopyNothingGoesToShortcuts
- **TP-093** Copy places plain UTF-8 text; the pasteboard also receives public.utf8-plain-text (mac), CF_UNICODETEXT (win), text/plain;charset=utf-8 (linux). — AppKit; Win32
- **TP-094** Plain fields do not copy rich flavours; rich-capable fields copy RTF/HTML plus plain text, and paste into plain fields uses the plain flavour. — AppKit NSTextView richText
- **TP-095** Paste in a plain field with only HTML/RTF on the clipboard pastes the text stripped of markup (derived plain text). — AppKit
- **TP-096** Cmd+Shift+V / Cmd+Opt+Shift+V pastes and matches style (plain); in rich fields plain paste strips formatting. — AppKit; Chrome
- **TP-097** Paste of NUL or other control chars (except tab and newline) strips them; tab in a single-line field is kept or turned into a space (document). — browser
- **TP-098** Paste respects maxlength: truncates to remaining capacity by grapheme clusters, never splitting a cluster or surrogate pair; selection counted as freed capacity. — browser maxlength
- **TP-099** Pasting very large text (e.g. 50 MB) does not freeze the UI beyond the layout cost; a limit may be applied with a defined result. (manual) — Flutter issue pitfalls
- **TP-100** Pasting files/images: an app paste hook can take the clipboard before text insertion; if the hook replaces the text, it's inserted at the caret/selection in the same frame as one undo step. — mygo paste_test.go TestOnPasteReplaceText
- **TP-101** The Edit menu's Cmd+V reaches the focused text field when one is focused and runs the window shortcut otherwise, never both (no double paste). — mygo paste_test.go TestPasteCommandShortcut
- **TP-102** Same for Cut, Copy, Select All, Undo, Redo: menu key equivalents are handled once. — mygo paste_test.go:167
- **TP-103** Clipboard read happens at paste time (not cached) and an external clipboard change between copy and paste is honoured. — AppKit NSPasteboard changeCount
- **TP-104** Copying while a paste hook's async reading is pending does not corrupt the buffer. (manual) — Flutter
- **TP-105** (later) linux: selecting text sets PRIMARY; middle-click pastes PRIMARY at the click point (not at caret) in editable fields, without affecting CLIPBOARD. — X11/GTK convention
- **TP-106** (later) linux: Shift+Insert pastes CLIPBOARD, Ctrl+Insert copies, Shift+Delete cuts. — GTK/Win32
- **TP-107** Middle-click on mac/win does not paste (win: autoscroll in some apps); on linux with no PRIMARY content it does nothing. — convention
- **TP-108** Select-all, double-click and other programmatic selections do not write the clipboard on mac; on linux they update PRIMARY only on user-driven selection. — X11

### Edit menu and commands

- **TP-109** The app's Edit menu items enable/disable by the focused element's state (Undo/Redo from history, Cut/Copy by selection, Paste by clipboard, Select All by content) each time the menu opens or a key equivalent is tried. — AppKit validateMenuItem
- **TP-110** With no text field focused, Cut/Copy/Paste/Select All items are disabled (or routed to the first responder if it supports them, e.g. selectable text). — AppKit
- **TP-111** Edit menu commands reach a custom text-input client the same way as keyboard shortcuts. — mygo text_input_client_test.go:431
- **TP-112** Edit > Select All selects the field's entire text and not the whole window's visible text when a field is focused. — AppKit
- **TP-113** Edit > Undo/Redo label names the action ("Undo Typing", "Undo Paste") (optional, manual). — AppKit

### Undo

- **TP-114** Undo of a drop (move) restores the source text and the previous selection in one step. — TP-064
- **TP-115** Undo after paste restores the pre-paste selection (the replaced text is selected again). — AppKit
- **TP-116** Typing runs coalesce into one undo step until a pause, caret move, click, or focus change; a click breaks coalescing. — AppKit; Chrome
- **TP-117** An IME composition commit is one undo step for the whole composition, not one per keystroke. — mygo ime_undo_test.go TestWidgetCompositionUndoesOnce
- **TP-118** Undo while composing first cancels the composition rather than undoing an older step. (manual) — AppKit
- **TP-119** Undo history survives app-side reformatting of the text (the app changing the text keeps undo consistent). — mygo textarea_test.go TestTextAreaUndoAppChanges
- **TP-120** Programmatic text set by the app clears or logs undo per documented policy and the last undo step restores the original. — mygo textarea_test.go TestTextAreaUndoAppLog
- **TP-121** Undo stack is per field and is dropped when the field is destroyed or loses its identity; Cmd+Z on an unfocused field does nothing. — AppKit

### Appearance: selection, caret, scrolling

- **TP-122** Selection is drawn with the system accent colour when the window and field are active, and a grey inactive colour when the window is not key or the field is not focused. — AppKit selectedTextBackgroundColor / unemphasized
- **TP-123** When the context menu or a popover is open, the selection stays in the active colour. — AppKit
- **TP-124** Selected text keeps its own colour on macOS and only the background shows the selection colour; win/linux may switch the text to the highlight-text colour. — AppKit; Win32; GTK
- **TP-125** Selection highlight of multiline text covers full line height with no gaps between lines and extends to the line end for selected newlines (win/linux; mac draws a small newline stub). — AppKit; browser
- **TP-126** Selection across a bidi run boundary renders as separate visual rects matching logical range. — Flutter getBoxesForSelection
- **TP-127** An unfocused field keeps its selection hidden or inactive-colour but retained; refocusing by Tab restores it. — browser
- **TP-128** Caret blinks at the system rate (mac default ~0.5 s on/off; win GetCaretBlinkTime), starts visible on focus. — AppKit; Win32
- **TP-129** The caret stays solid (blink timer restarted) while typing, moving or clicking, and for the period after. — mygo editor_input.go:47,56 blinkStart
- **TP-130** The caret blinks only while the field has focus in the key window; it stays solid while typing or moving and resumes blinking after a short pause. (manual) — AppKit; Win32; Flutter
- **TP-131** Blink uses the frame clock, not a separate thread timer; an idle focused field requests redraws only at blink transitions. — mygo caret_width_test.go TestCaretWidthRemovalAndBlinkUseTheFrameClock
- **TP-132** Caret is hidden while a non-empty selection exists and while composing (marked text drawn instead). — AppKit
- **TP-133** Caret is hidden when the window is inactive; only an inactive field's selection remains. — AppKit
- **TP-134** Caret width and colour are configurable; width is in DIPs and rasterised at the display scale; it does not change IME or candidate window geometry. — mygo caret_width_test.go; caretcolor_test.go
- **TP-135** The caret is revealed (scrolled into view) after typing, paste, click, drag, undo and caret keys; with padding it stays visible inside the padding. — mygo textarea_test.go TestTextAreaRevealsWrapped
- **TP-136** Programmatic text updates (e.g. log appended) keep the user's scroll position unless the caret was at the end. — mygo textarea_test.go TestTextAreaKeepsViewOnAppText
- **TP-137** An unfocused single-line field whose text overflows shows the start of the text (scrollX reset to 0) after blur; refocus by click scrolls to the click point. — browser input; AppKit
- **TP-138** Focus by Tab/select-all scrolls the view so the end of the selection (caret) is visible. — browser
- **TP-139** Layout resize that re-wraps text keeps the caret visible. — mygo textarea_test.go TestTextAreaRevealsWrapped
- **TP-140** Text and selection are clipped to the field's rounded corners and padding when scrolled. — mygo textarea_test.go TestTextAreaClipsToCorners
- **TP-141** Wheel and trackpad scrolling of a field is smooth and does not move the caret or selection. — mygo textarea_test.go TestTextAreaScrolls

### Cursor and placeholder

- **TP-142** The pointer is an I-beam over editable and selectable text, an arrow over non-text parts of the field (padding where text is not hit is still I-beam per platform) and over disabled fields. — HIG pointing; AppKit
- **TP-143** The I-beam becomes an arrow over a selection being dragged (drag-source) and a drag cursor during DnD. — AppKit
- **TP-144** The cursor hides while typing (mac "hide pointer while typing") and reappears on mouse move. — AppKit NSCursor setHiddenUntilMouseMoves
- **TP-145** I-beam is vertical text (rotated) in vertical writing mode (optional). — AppKit
- **TP-146** Placeholder is shown only when the text is empty AND no composition is in progress; it stays visible when the empty field is focused (until the first character) on mac/browser. — browser; AppKit
- **TP-147** Placeholder is not selectable, copyable, or hit-testable: a click on it places the caret at 0. — browser
- **TP-148** Placeholder uses a secondary colour with sufficient contrast and truncates with ellipsis in single line; it wraps in multiline. — HIG
- **TP-149** Caret is drawn at the start (RTL: right edge) over the placeholder, not after it. — browser

### IME composition

- **TP-150** The field implements the text-input-client contract: marked range, selected range, attributed substring, character rect (first rect for range), character index for point. — Apple NSTextInputClient
- **TP-151** Marked text is drawn inline with the thick/thin underline of the input method, selected-conversion clause with a thicker underline. — Apple NSTextInputClient; AppKit
- **TP-152** The candidate window is positioned at the marked text's first rect (below the line, flipped above if no room), and follows on scroll, resize, window move and wrap. — Apple firstRect(forCharacterRange:)
- **TP-153** Candidate window position is in screen coordinates correct on multi-monitor / Retina / non-zero origin displays. (manual) — Apple
- **TP-154** SetMarkedText with a nil replacement range replaces the current marked range, or the selection if none; the selection range is relative to the marked text. — mygo text_input_client.go:34-37
- **TP-155** ReplaceText commits and clears the marked text; UnmarkText clears the marked state while keeping the text. — mygo text_input_client.go:36
- **TP-156** While composing, Enter confirms the composition and does not submit forms or trigger a default action. — mygo ime_*_test.go TestComposingEnterSubmitsNothing
- **TP-157** While composing, Escape cancels/closes the composition and does not close a dialog or popup behind. — mygo TestComposingEscapeClosesNoDialog
- **TP-158** While composing, key presses trigger no shortcuts (Cmd+letter, single-key accelerators, type-ahead). — mygo TestComposingKeyPressesNoShortcut
- **TP-159** While composing, Arrow keys navigate the candidates (reach the IME first) and do not move the caret; Tab and Space are the IME's. — Apple; mygo compose_keys_test.go
- **TP-160** The window tells the system whether the focus took the composition; if the focused element cannot take it, the input method gives up the composition rather than hanging. — mygo text_input_client_test.go TestCompositionTaken
- **TP-161** Composition is committed on blur, on click elsewhere, on window deactivation, and on programmatic text set (no lost or duplicated text). — mygo editor_navigation.go:406; Flutter
- **TP-162** Composing over a non-empty selection replaces the selection at the first marked-text insertion; cancelling the composition restores it. (manual) — AppKit
- **TP-163** Maxlength applies to committed text, and for marked text trims at commit, not by blocking composition. — browser
- **TP-164** Text inserted while the window is not key (Emoji and Symbols viewer, which resigns key) still reaches the focused field; focus moved to another element or a disabled field blocks it. — mygo text_input_client_test.go:479
- **TP-165** Dead keys (Option+E then E) show the accent as marked text, the next key composes; an incompatible key outputs the accent then the key; Escape or Space behaviours per layout. — Apple NSTextInputContext
- **TP-166** A Cmd shortcut pressed during a dead-key sequence is not composed, and the dead key is cancelled or committed. (manual) — AppKit
- **TP-167** Press-and-hold on a letter key shows the accent popup (mac), picking replaces the base letter; key repeat is suppressed for fields (ApplePressAndHoldEnabled) and the popup is not shown in password/number fields. — AppKit
- **TP-168** Press-and-hold popup is positioned from the caret rect and selecting by number key or arrow plus Return replaces the preceding character as one undo step. (manual) — AppKit
- **TP-169** Emoji & Symbols picker (Ctrl+Cmd+Space / Fn) inserts at the caret/selection; the candidate position uses the same rect as the IME. (manual) — AppKit
- **TP-170** Dictation (Fn Fn) inserts text as marked text while the user speaks then commits, and replaces the selection on start; the field supports attributedSubstring. (manual) — AppKit
- **TP-171** Reconversion (selecting committed text and triggering the IME) is supported by returning the substring for the range. (manual) — Apple; Windows TSF
- **TP-172** Marked text is included in the document queries (`attributedSubstring`) at absolute offsets and the document text excludes marked text from undo until commit. — mygo editor_input.go:13
- **TP-173** Voice Control / Dictation "select X" and "insert after Y" work via the text input client (substring, range, selection). (manual) — Apple
- **TP-174** (later) win: TSF/IMM32 composition window and candidate list follow the caret; linux: IBus/Fcitx preedit via the text-input protocol (Wayland text-input-v3, X11 XIM) with surrounding text and cursor rectangle. — Win32; Wayland
- **TP-175** Direct insertion (Cmd or Ctrl characters, Space with no IME) is not marked. When the IME is not active the keystroke is a plain key event, not composed. — Apple
- **TP-176** A composition in a field removed mid-composition (element destroyed) cancels it in the IME (discardMarkedText) so the next field starts clean. — Apple NSTextInputContext

### System text services

- **TP-177** Spell check underlines misspellings in editable fields when enabled (option, default on for multiline, off for single-line/code); right-click shows suggestions, Ignore, Learn. — AppKit NSTextView
- **TP-178** Right-click on a misspelled word selects it (mac) and shows suggestions on top of the menu. — AppKit
- **TP-179** Autocorrect, smart quotes, smart dashes, text replacement, auto-capitalise, and data detectors are individually switchable per field and off for passwords, URL, email, code. — AppKit isAutomaticQuoteSubstitutionEnabled etc.
- **TP-180** Text replacements (System Settings > Keyboard > Text Replacements) expand on Space/punctuation when enabled and are one undo step. (manual) — AppKit
- **TP-181** Smart quotes convert on typing only (not on paste) and Undo reverts the conversion first. (manual) — AppKit
- **TP-182** Services menu (app menu > Services) lists services for the current selection and runs on it, replacing the selection with the result when the service returns text; field advertises the sendable/returnable types. — AppKit NSServicesMenuRequestor
- **TP-183** Look Up (Ctrl+Cmd+D) and Force Click on a word show the Dictionary popover at the word's rect; the selection is not changed by the lookup. (manual) — AppKit
- **TP-184** Translate (right-click > Translate) works on the selection; absent for password fields. (dropped: the system popover needs a private API) — AppKit
- **TP-185** Three-finger tap/quick look-up tap is routed to the word under the pointer (not the caret). (manual) — AppKit
- **TP-186** Share/Speech (Start Speaking) acts on the selection. (manual) — AppKit
- **TP-187** Writing Tools (macOS 15+) appears on selected text in fields that support it, and can be turned off per field. (manual) — AppKit
- **TP-188** Inline predictive text / autocomplete (macOS 14+) can be disabled per field. (manual) — AppKit

### Field variants

- **TP-189** Password field shows bullets (not text), never exposes the plaintext through copy/cut/drag/accessibility, and enables secure event input so other processes can't observe keystrokes. — AppKit NSSecureTextField; EnableSecureEventInput
- **TP-190** Password field disables IME composition (ASCII-capable input source switch) and press-and-hold accents, and spellcheck and autocorrect. — AppKit
- **TP-191** Double/triple-click in a password field selects all text (no word boundaries); Option+arrow is char-based. — AppKit; browser
- **TP-192** Secure input is disabled again on blur, window close, field removal, and app deactivation; nothing leaks secure input to the next field. — Apple TN2150
- **TP-193** Password reveal toggle (if present) swaps display without losing selection/caret and re-enables copy only while revealed (option). (manual) — browser
- **TP-194** Password paste is permitted; the last typed char reveal delay is optional (mobile-style) and off on desktop. — Flutter
- **TP-195** Number field: only digits, sign, decimal separator by locale, exponent; typing other chars is ignored; paste of invalid text is filtered/sanitised to the accepted part. — browser input[type=number]
- **TP-196** Number field: Up/Down arrows step by `step`, Shift for x10 (browser) / scroll-wheel stepping off by default; stepping is one undo step and clamps at min/max. — browser
- **TP-197** Search field: shows a clear (x) button when non-empty that clears and keeps focus; Escape clears first, then blurs/second Escape propagates. — AppKit NSSearchField; browser
- **TP-198** Search field shows a magnifier icon in the leading edge and submits on Enter. Recent searches menu is optional. — HIG search field
- **TP-199** Read-only selectable text: can focus, select (click/drag/double/triple, Cmd+A), Copy, drag out as text; it can't Cut/Paste/type and shows no caret (or a thin caret in caret browsing mode). — mygo textselection_test.go; AppKit
- **TP-200** Selectable text selection is cleared when clicking elsewhere, and a selection in one text block replaces a selection in another (single global selection) unless the blocks share a container. — browser; mygo textselection.go
- **TP-201** A disabled text field shows greyed text and can't be focused or selected; a read-only field can be focused, selected and copied but not edited. — HIG; HTML disabled vs readonly
- **TP-202** Single-line field shows end-of-line ellipsis only when unfocused and overflowing (optional); focused shows scrolled text without ellipsis. — AppKit
- **TP-203** Field in a form lines up its label with the first text baseline. — mygo textarea_test.go TestTextAreaInForm
- **TP-204** Right-aligned/centred single-line text keeps click hit-testing in sync with alignment offset. — browser
- **TP-205** Programmatic `value` set to the same text keeps selection and the marked range (no spurious reset); a different text clamps the selection to the new length. — mygo textarea_test.go TestTextAreaSharesValue

### Touch/trackpad extras

- **TP-206** Force click or three-finger tap on a word does Look Up (see TP-183); in a field it must not start a drag-select. (manual) — AppKit
- **TP-207** Trackpad two-finger scroll in a field scrolls it; "tap to click" taps count as clicks for multi-click. — AppKit
- **TP-208** Touch (win/linux touchscreen): tap places the caret, double-tap selects a word, long-press shows handles and a magnifier; handles drag-extend with auto-scroll. (manual) — mygo touch_text.go; Flutter
- **TP-209** Pen/stylus press is treated as a primary click. — Win32

## Focus, keyboard routing and overlays

Testable behaviours for focus, key routing and overlays; macOS primary, `win/linux:` differences inline. Sources: mygo (`ui/input.go`, `scope.go`, `focusgroup.go`, tests), WAI-ARIA APG, HTML spec, CSS Selectors 4, Apple HIG, WCAG 2.2.

### Tab order and tab stops

- **FO-001** Tab moves focus to the next tab stop in visual/DOM order; Shift+Tab to the previous. — HTML sequential focus; mygo input.go moveFocus
- **FO-002** Tab from the last stop wraps to the first, and Shift+Tab from the first wraps to the last, within the window (or modal) scope. — mygo input.go moveFocus; macOS key view loop
- **FO-003** With nothing focused, Tab focuses the first stop and Shift+Tab the last. — mygo input.go moveFocus (`i < 0`)
- **FO-004** Tab order follows layout/tree order, not paint order or z-index; reordering visually (e.g. reverse row) does not change it unless the app asks. — WCAG 2.4.3; HTML
- **FO-005** Elements opt out of Tab but stay focusable by click/programmatically (`TabStop(false)` / tabindex=-1). — mygo focusgroup.go focusTarget; TestTabStopFalse
- **FO-006** Disabled, hidden, zero-size, off-tree and `inert` elements are never tab stops. — HTML focusable area; mygo access_disabled_test.go
- **FO-007** Elements merely scrolled out of view (clipped by a scroller) remain tab stops and Tab scrolls them into view. — HTML; mygo focus_reveal_test.go
- **FO-008** Static text, images and containers are not tab stops; read-only selectable text is focusable by click only, not by Tab. — mygo textselection.go
- **FO-009** Tab in a multiline text editor inserts/indents per the editor's contract; if the editor offers an escape (e.g. Esc then Tab, or Ctrl+Tab) focus can still leave. — WCAG 2.1.2; APG keyboard-interface
- **FO-010** Tab in a single-line text field moves focus and selects all its text on arrival (macOS/Windows convention). — mygo input.go moveFocus `selectAll`
- **FO-011** Tab pressed with Ctrl/Alt/Cmd held is not treated as focus movement. — mygo input.go (`mods == 0 || Shift`)
- **FO-012** A Tab already claimed by a focused element (code editor, grid cell navigation) is not also used to move focus. — mygo input.go `!rt.claimed(k)`
- **FO-013** Held Tab auto-repeats moving focus at key-repeat rate without skipping or looping erratically. — manual (platform feel)
- **FO-014** Tab order is recomputed on every tree change; focusing next after an insertion/removal uses the current order, not a stale list. — mygo focus_events_test.go TestFocusLeftToAnElementBuiltAfter
- **FO-015** When Tab lands on an embedded foreign view (web view, native control), keys go to it, and Tab leaving it continues from that position in the right direction. — mygo input.go tabIntoWebView
- **FO-016** Tab order inside popovers follows the anchor: the popover's elements come right after the anchor element, before the anchor's next sibling. — mygo scope.go placePopovers
- **FO-017** Nested popovers (popover from a popover) are ordered recursively after their own anchors. — mygo scope.go placePopovers `add`
- **FO-018** macOS: with System Settings > Keyboard > "Keyboard navigation" off, Tab reaches only text fields and lists; buttons, checkboxes, popups are skipped. Ctrl+F7 toggles it. Toolkit either honors the setting or documents always-on. (manual) — Apple HIG Keyboards; NSApp.isFullKeyboardAccessEnabled
- **FO-019** macOS: Option+Tab (while Keyboard navigation off) reaches all controls, as it inverts the setting; at least document if unsupported. (manual) — Apple HIG
- **FO-020** (later) win/linux: all interactive controls are Tab stops regardless of setting. — Windows/GTK convention

### Focus groups (roving tabindex)

- **FO-021** A radio group, tab list, toolbar or segmented control is one Tab stop; Tab enters it and the next Tab leaves it. — APG keyboard-interface; mygo TestFocusGroupIsOneTabStop
- **FO-022** Tab into a group lands on the element that had focus last; else the checked/selected one; else the first. — APG roving tabindex; mygo groupEntry
- **FO-023** In radio groups and tab lists, entry is the checked item even if another member had focus last (checked takes precedence). — mygo groupEntry `chooses`; TestRadioGroupEntersAtTheOneChosen
- **FO-024** A group entry never lands on a disabled or tab-stop-opted-out member. — mygo groupEntry; TestFocusGroupEntersPastTabStopFalse
- **FO-025** Arrow keys of the group's orientation move focus among members and wrap from last to first and back. — APG toolbar/radio; mygo focusgroup.go
- **FO-026** Home/End in a group move to first/last member. — APG keyboard-interface
- **FO-027** Arrow keys not of the group's orientation are not consumed and propagate (e.g. Up/Down in a horizontal toolbar scroll the page). — mygo focusgroup.go orient
- **FO-028** Arrow keys are skipped over disabled members; disabled members are not entered by Tab either. — APG toolbar; mygo TestTabsBaseDisabledTabs
- **FO-029** A member that handles arrows itself (slider, text input, combobox) keeps them; the group does not steal them. — mygo TestFocusGroupLeavesKeysToWhatTakesThem
- **FO-030** In an RTL layout, Left moves to the next member and Right to the previous in a horizontal group. — mygo groupInfo.rtl
- **FO-031** Radio group arrows move focus and select simultaneously; toolbar/tab list arrows move focus only unless the tabs are "automatic activation". — APG radio, tabs; mygo groupInfo.selects
- **FO-032** Nested groups are part of the outermost group (one stop total). — mygo scope.go enterScope
- **FO-033** Shift+Tab out of a group goes to the previous stop before the group, not to the group's first member. — mygo input.go moveFocus `groupOf`
- **FO-034** If the whole focus order is one group, Tab does nothing (no escape loop, no crash). — mygo moveFocus `next < 0`
- **FO-035** The last-focused member is remembered per group across leaving and re-entering, and is forgotten once that member is removed. — mygo noteGroups/groupLast

### Focus-visible and focus ring

- **FO-036** Focus ring shows when focus is moved by keyboard (Tab, arrows, shortcuts), not after a mouse click on a button/checkbox/link. — CSS :focus-visible; mygo focusVisible
- **FO-037** Text inputs, text areas, editors and other keyboard-entry controls always show their focus indicator (caret and ring) even on pointer focus. — :focus-visible heuristic; HTML
- **FO-038** Programmatic focus shows the ring if the previously focused element showed it, or the last interaction was keyboard; not if the last interaction was pointer. — CSS Selectors 4 :focus-visible heuristic
- **FO-039** After any keyboard action in the window (Tab, Space, Enter), ring becomes visible on the focused element; after a mouse press it hides. — mygo input.go focusVisible=true on keys, false on press
- **FO-040** Window regaining focus restores the ring state it had before blur (Chrome: ring persists if it was keyboard focus). — Chrome behaviour; HTML
- **FO-041** Focus ring is at least 2 CSS px thick (2 pt on macOS) outline, offset from the control, contrast >= 3:1 against both the control and the adjacent background. — WCAG 2.4.7, 2.4.11/2.4.13 ; mygo TestFocusRing
- **FO-042** Focus ring is never clipped by an ancestor's overflow/scroll clip or a neighbouring sibling's paint; it draws above siblings. — WCAG 2.4.11 Focus Not Obscured; mygo base_test.go TestFocusRing
- **FO-043** Focus ring follows the control's corner radius and is outside the border (not shifting layout). — mygo base_test.go TestFocusRing
- **FO-044** The ring colour on macOS uses the system accent colour (or the keyboard focus ring colour at 3pt-ish translucent halo); on win/linux a 2px high-contrast ring. (manual) — Apple HIG; Windows focus visuals
- **FO-045** In Windows high-contrast / macOS "Increase contrast" the ring is stronger, never removed. (manual) — WCAG 1.4.11
- **FO-046** A focused element must not be entirely covered by sticky/overlay content (fixed header, toast, bottom bar); scroll-into-view accounts for it. — WCAG 2.4.11 Focus Not Obscured (Minimum)
- **FO-047** A composite widget (list, grid) shows the ring on the container or on the active item, never both. — APG active-descendant
- **FO-048** The ring on text selection focus (selectable static text focused by click) is not shown. — mygo textselection.go `focusVisible=false`
- **FO-049** Ring fades/animates at most briefly and never delays the indication beyond one frame. — WCAG 2.4.7
- **FO-050** Disabled controls are not focus targets and show no ring; "focusable disabled" (APG aria-disabled) controls do show it. — APG keyboard-interface

### Focus on click, autofocus, programmatic focus

- **FO-051** Clicking a text field, editor, slider, list, or other control that takes keyboard input focuses it. — HTML; mygo
- **FO-052** macOS: clicking a push button, checkbox, radio, or segmented control does not take keyboard focus (focus stays or goes to the window's first responder) unless Full Keyboard Access is on. — AppKit refusesFirstResponder; Apple HIG
- **FO-053** (later) win/linux/web: clicking a button focuses it (Safari excluded). Toolkit documents the chosen policy per platform. — HTML; GTK/Win32
- **FO-054** Clicking non-interactive background moves focus off the focused control (blur), or to the window/root, so the keyboard no longer targets the old element. — HTML; mygo input.go
- **FO-055** Clicking on a label focuses/activates the associated control. — HTML label activation
- **FO-056** Pressing the mouse on a control focuses it on press (mousedown), not on release. — HTML; browsers
- **FO-057** Clicking a non-focusable child of a focusable ancestor focuses the nearest focusable ancestor. — HTML focusing steps
- **FO-058** A click inside an already-focused element does not re-trigger focus events or reset selection/caret. — HTML; mygo focus_events.go
- **FO-059** Dragging out of a focused text field and releasing elsewhere keeps focus in the field. — HTML; Cocoa
- **FO-060** Toolbar/auxiliary buttons that must not steal focus (formatting button in an editor) can opt out of focus-on-click, leaving the editor focused. — AppKit NSToolbar/`acceptsFirstResponder`; Chrome `mousedown preventDefault`
- **FO-061** Autofocus focuses the designated element on first build/open, once; later rebuilds do not re-focus. — HTML autofocus; mygo AutoFocus
- **FO-062** If multiple elements request autofocus in one scope, the first in tree order wins (and later ones do not steal). — HTML autofocus processing
- **FO-063** Autofocus does not fire if the user already moved focus meanwhile (e.g., typed in another field). — HTML autofocus candidates; Chrome
- **FO-064** Programmatic `focus()` on a focusable element focuses it and fires focus-gained exactly once. — HTML; mygo focus_events_test.go
- **FO-065** Programmatic focus on a disabled/hidden/unfocusable element is a no-op and leaves current focus untouched. — HTML focusing steps
- **FO-066** Programmatic focus on the already-focused element fires no events. — HTML
- **FO-067** Programmatic focus scrolls the element into view unless prevent-scroll is requested. — HTML focus(`preventScroll`); mygo TestFocusPreventScroll
- **FO-068** Focus requested during the frame the element is built applies once the element exists in that same frame (no one-frame lag). — mygo scope_test.go TestFocusWithinAnElementFocusedAsItIsBuilt
- **FO-069** Programmatic focus while the window is inactive records focus and shows it when window activates; does not activate the window. — HTML; AppKit makeFirstResponder
- **FO-070** Focus requested every frame (immediate-mode) must not fight the user's scroll position. — mygo TestFocusEveryFrameKeepsTheUserScroll

### Scroll into view

- **FO-071** Focus by Tab scrolls the nearest scrollable ancestors minimally so the focused element is fully visible. — mygo focus_reveal_test.go TestFocusScrollsTheElementIntoView
- **FO-072** Focus by pointer press does not scroll the element (a partially visible element clicked must not jump). — mygo TestFocusUnderAPressKeepsTheScroll
- **FO-073** Scrolling reveals across nested scrollers, outermost last. — CSSOM scrollIntoView
- **FO-074** Already fully visible elements cause no scroll. — mygo focus_reveal_test.go
- **FO-075** Reveal leaves padding margin for sticky headers/footers (scroll-padding). — CSS scroll-padding; WCAG 2.4.11
- **FO-076** Reveal of a focused text caret keeps the caret visible while typing/moving. — Cocoa NSTextView scrollRangeToVisible
- **FO-077** Large element taller than viewport aligns its top edge, not center. — CSSOM scrollIntoView nearest

### Focus lifecycle (window, removal, disabling)

- **FO-078** Initial focus at window open goes to the first responder the app names, else the first tab stop, else the window root; keyboard events always have a defined target. — AppKit initialFirstResponder; HTML
- **FO-079** On window deactivate, focus is retained but the ring/caret stops blinking and selections render in the inactive colour. — AppKit; mygo windowFocus
- **FO-080** On window reactivate, focus returns to the same element (not reset to first). — AppKit; HTML
- **FO-081** Window blur ends held key state (releases keys, cancels Space-press, repeat); no stuck keys. — mygo keys_held_test.go; input.go
- **FO-082** Window deactivation closes transient popups (menus, tooltips, context menus) but not modal dialogs/sheets. — AppKit menu tracking; HTML popover light dismiss
- **FO-083** Element focus-lost event fires when the window deactivates and focus-gained fires on reactivation. — HTML window blur; mygo focus_events_test.go
- **FO-084** When the focused element is removed from the tree, focus moves to a deterministic place: the previously focused ancestor scope's nearest remaining tab stop, else root; never to a stale id. — HTML focus fixup; mygo scope.go restoreFocus
- **FO-085** Removing the focused element does not leave the keyboard dead: the next Tab moves from the position where it was (next sibling after the removed one), not from the start. — Chrome sequential focus starting point
- **FO-086** When the focused element becomes disabled, focus is dropped (blur) or moved to the next stop, no keys are delivered to it. — HTML; Chrome focus fixup
- **FO-087** When the focused element becomes hidden or zero-size, same as removal. — HTML focus fixup
- **FO-088** Focus-lost fires for the old element before focus-gained for the new one, once each. — mygo focus_events_test.go TestFocusLeft
- **FO-089** Focus lost events fire also when focus leaves because the element was removed/rebuilt. — mygo TestFocusLeftToAnElementBuiltAfter
- **FO-090** Rebuilding the tree with the same element identity preserves focus, caret and selection; identity change (different key) loses it. — mygo state ids
- **FO-091** Focus moves with an element that is reordered in a list (keyed identity). — React/mygo identity
- **FO-092** Switching windows keeps independent focus per window; keystrokes go only to the key window. — AppKit
- **FO-093** (later) F6/Ctrl+F6 (win/linux) cycles focus between panes/landmarks (sidebar, content, toolbar, status); Shift reverses. — Windows/GNOME/Chrome convention; APG
- **FO-094** macOS: Ctrl+F2 focuses the menu bar, Ctrl+F3 the Dock, Ctrl+F5 toolbar, Ctrl+F6 next panel/window, Ctrl+F8 status menus, if the toolkit exposes them. (manual) — Apple HIG keyboard navigation
- **FO-095** Cmd+` cycles app windows; Cmd+Shift+` reverses. — Apple HIG

### Keyboard routing

- **FO-096** Key events go first to the focused element, then up its ancestor chain, then to overlays on top, then to the window shortcuts/menu key equivalents. — mygo input.go routeKeys
- **FO-097** If the focused element handles a key, it never also reaches ancestors, shortcuts or the menu. — mygo input.go claimed
- **FO-098** A key an element did not handle falls through to its shortcut registration in the same keypress, without double firing. — mygo input.go routeKeys delivered
- **FO-099** An element takes at most one key event per frame; a second key for it waits for the next frame, so Down then Enter in a list act on updated state. — mygo routeKeys doc
- **FO-100** Keys not handled by the build of the current frame are retried once with the next frame's registrations, then dropped. — mygo TestKeyRetriedOnce
- **FO-101** Menu key equivalents (Cmd+C, Cmd+S) fire only if the focused element did not handle them; a text field handles Cmd+C/V/X/A/Z itself. — AppKit performKeyEquivalent order
- **FO-102** macOS: key equivalents are offered to the menu bar before reaching the responder chain only for Cmd-combos the focused view declines; text fields win for editing commands. — AppKit
- **FO-103** App shortcuts (single letters, Delete) are suppressed while focus is in a text input or editor, but Cmd-shortcuts still fire. — mygo; GitHub/VS Code convention
- **FO-104** Single-key shortcuts are suppressed when focus is on elements that type-ahead (lists with type-select). — mygo flagTypeSelect
- **FO-105** While IME composition is active, no shortcut fires, Enter doesn't submit, Escape doesn't close dialogs. — mygo compose_keys_test.go
- **FO-106** Key events during composition carry an "is composing" flag (keyCode 229-like) and are passed to the IME first. — W3C UI Events; mygo compose_keys_test.go
- **FO-107** Space on a focused button presses it on key-down (Pressed visual) and clicks on key-up, once however long held. — mygo input.go spaceReleased; HTML
- **FO-108** Enter on a focused button clicks on key-down and repeats on repeat; Enter on a link activates; Space on a link scrolls instead. — mygo input.go
- **FO-109** If the focus leaves or the button is disabled while Space is held, the key-up does not click. — mygo spaceReleased
- **FO-110** Space/Enter in a text field types/submits and never scrolls the page. — mygo input.go `typesText`
- **FO-111** Space scrolls the focused scroll view (page down) when nothing else takes it; Shift+Space pages up. — HTML; AppKit
- **FO-112** Arrow keys scroll the focused scroll view when focus is in/at it and nothing takes them. — mygo scrollKey; browsers
- **FO-113** Key repeat flag is delivered; shortcuts opt in or out of repeat (e.g. Cmd+W not repeating). — mygo keyEvent.repeat
- **FO-114** Shortcuts match physical key vs character per layout rule: letters follow the layout (Dvorak), but Cmd+. and layout-independent keys survive non-Latin layouts through a fallback. — mygo physical_key_test.go; AppKit
- **FO-115** Shortcuts are matched with exact modifiers: Cmd+Shift+Z does not trigger Cmd+Z. — mygo modifier_keys_test.go
- **FO-116** Caps Lock/Fn/Num Lock do not break shortcut matching. — mygo modifiers_test.go
- **FO-117** Context-menu key and Shift+F10 open the context menu at the focused element; macOS Ctrl+Return as well. (manual) — mygo input.go menuKey; HIG
- **FO-119** Key events outside any focus (focus nowhere) go to the window shortcuts, never silently lost. — mygo routeKeys
- **FO-120** Key delivery to a destroyed element mid-frame is skipped without panic. — mygo focus tests
- **FO-121** Modifier-only key presses (Shift alone) fire no focus change or shortcut. — mygo modifier_keys_test.go

### Escape chain, Enter, cancel

- **FO-122** Escape first goes to the focused element if it takes it (clearing text, closing its own popup, cancelling a drag). — mygo TestEscapeGoesToTheFocusedElementFirst
- **FO-123** If not taken, Escape closes the topmost overlay (popup, dialog, drawer), and only that one per press. — mygo TestEscapeClosesTheOverlayOnTop
- **FO-124** A nested popup (select list inside a dialog) closes before its dialog; a second Escape closes the dialog. — mygo overlays.md
- **FO-125** If no overlay is open, Escape then cancels an in-progress edit/drag/resize/rename. — Apple HIG; Finder rename
- **FO-126** Only after all that, Escape may clear the selection / exit a mode (search, find bar), in documented order. — mygo; VS Code
- **FO-127** Escape in a search/find field with text clears it first, then a second Escape closes the field. — Safari/Chrome search behaviour
- **FO-128** Escape cancels an in-progress mouse drag and restores the original state; the following mouse-up does nothing. — mygo pointer_cancel_test.go
- **FO-129** Escape during IME composition cancels the composition only. — mygo TestComposingEscapeClosesNoDialog
- **FO-130** Unhandled Escape is returned to the platform (e.g. exits full screen) rather than swallowed. — mygo TestUnhandledEscape
- **FO-131** Escape pressed before the frame builds the overlay it should close still closes it (no ordering race). — mygo TestEscapeBeforeTheFrame
- **FO-132** macOS: Cmd+. is an alias of Escape for cancel in dialogs, sheets, and menus. — Apple HIG Keyboards
- **FO-133** Enter in a dialog activates the default button (even if focus is on a non-button, non-multiline field), unless the focused control consumes Enter. — Apple HIG default button; HTML implicit submission
- **FO-134** Enter on a focused non-default button activates that button, not the default. — mygo input.go comment on default button
- **FO-135** Enter in a multiline text area inserts a newline and does not trigger default; Cmd/Ctrl+Enter may submit. — HTML; Slack/GitHub
- **FO-136** Enter in a single-line field in a form triggers the form's default action (submit) and does not close if validation fails. — HTML implicit submission
- **FO-137** The default button is visually emphasized (accent fill) and when a different button is focused on macOS (with FKA), the default keeps its look. — Apple HIG
- **FO-138** In an alert dialog the last button is default, has initial focus, Enter clicks it, Escape closes without choosing a button. — mygo alert-dialog.md; APG alertdialog
- **FO-139** Destructive-default alerts: the default is not the destructive button; focus lands on the least destructive button. — APG alertdialog; Apple HIG alerts
- **FO-140** Cmd+D on macOS "Don't Save", Cmd+Delete, and Cmd+. mnemonic in alerts are honoured when the button is labelled so. (manual) — Apple HIG alerts
- **FO-141** Disabled default button: Enter does nothing, not even closing. — HTML implicit submission
- **FO-142** Keyboard activation of a button inside a table row/list row does not also activate the row. — mygo table_keys_test.go TestEnterOnAButtonInARow

### Modal dialogs, sheets

- **FO-143** Opening a modal moves focus into it, on the element marked autofocus else the first tab stop; with nothing focusable it focuses the dialog container itself. — APG dialog; mygo TestDialogWithNothingToFocusTakesTheFocus
- **FO-144** Tab and Shift+Tab are trapped in the modal, wrapping from last to first and back. — APG dialog; mygo moveFocus modal
- **FO-145** Everything behind a modal is inert: not focusable, not clickable, not hit-testable, hover states off, not exposed to assistive tech, no scroll by wheel. — HTML modal dialog; mygo access_inert_test.go
- **FO-146** The modal's backdrop swallows pointer events; no hover/cursor changes for obscured controls. — mygo TestBehindADialogIsHidden
- **FO-147** Window-level shortcuts built behind a modal do not fire while it is open; app-level (quit, preferences) per policy. — mygo TestShortcutsWaitBehindADialog
- **FO-148** macOS: Cmd+Q, Cmd+H, Cmd+W-on-sheet semantics keep working per platform even with a modal sheet. (manual) — AppKit
- **FO-149** Closing a modal returns focus to the element that opened it, if it still exists. — APG dialog; mygo TestOverlayGivesTheFocusBack
- **FO-150** If the opener is gone, focus goes to a sensible fallback (nearest remaining stop in the opener's scope, else the window root); never to the top-left default. — APG dialog; HTML dialog close steps
- **FO-151** A dialog opened from a dialog returns focus to the inner opener when closed, and to the outer opener when that closes. — mygo TestNestedDialogGivesTheFocusBack
- **FO-152** Dialog closed because its opener also disappeared falls back to the outer scope's restore target. — mygo TestNestedDialogWithNothingToFocusGivesTheFocusBack
- **FO-153** An overlay that is built focused (autofocus) in the same frame as it opens still records the right opener. — mygo TestOverlayFocusedAsItIsBuiltGivesTheFocusBack
- **FO-154** Focus restore happens only if focus was inside the overlay when it closed; if the user had focus elsewhere, it is not stolen back. — mygo scope.go restoreFocus
- **FO-155** Escape closes a modal unless the app vetoes (unsaved changes); vetoing keeps it open and focus where it was. — mygo dialog.md Dismissed; APG
- **FO-156** Click on backdrop closes a normal dialog and does nothing for alert dialogs/required answers (it may shake or flash). — mygo alert-dialog.md; Apple HIG
- **FO-157** A mouse press starting inside the dialog and released on the backdrop does not close it. — Bootstrap/Radix behaviour
- **FO-158** Window close, Cmd+W while a sheet is open closes the sheet first (or is ignored), never the document under it. — AppKit
- **FO-159** macOS sheets are attached to their window, move with it, block only that window, and other windows stay usable; app-modal dialogs block all. — Apple HIG Sheets
- **FO-160** Sheet appearing/disappearing animation keeps the focus transfer immediate (typing right after opening goes to the sheet). — AppKit; mygo
- **FO-161** Dialog has an accessible name/role, and the first and last stops are reachable; screen readers announce it on opening. — APG dialog (out of scope detail; behavior only)
- **FO-162** Modal larger than window scrolls inside itself; focus reveal scrolls the panel, not the page behind. — mygo; HTML
- **FO-163** Opening a modal while another modal is on top stacks: only the topmost is active, Tab trap applies to the topmost only. — mygo scope.go rt.modal
- **FO-164** Closing the top modal re-activates the lower modal's trap and its restore point. — mygo scope.go
- **FO-165** A hidden (not shown) dialog scopes and traps nothing. — mygo scope.go enterScope commitHidden
- **FO-166** If focus is somehow outside the modal (programmatic), it is pulled back into it the next frame. — mygo arrangeFocus
- **FO-167** A modal that opens with the user mid-typing in the background field does not leak the pending keys into it. — manual; Chrome showModal
- **FO-168** Native OS dialogs (open/save panel, alerts) pause the in-app shortcuts and restore focus on return. (manual) — AppKit NSOpenPanel

### Popovers and non-modal overlays

- **FO-169** A popover does not trap Tab: Tab continues from the popover's last element to the anchor's next stop, leaving the popover. — mygo scope.go popover; HTML popover
- **FO-170** Shift+Tab from the first element in a popover goes back to its anchor. — mygo placePopovers
- **FO-171** Popover auto-closes on Escape, with focus restored to the anchor. — HTML popover=auto; mygo overlays.md
- **FO-172** Popover closes on a press outside it; that press continues to the target under the pointer (click-through: the other button also activates). — HTML light dismiss; mygo overlays.md
- **FO-173** Menus/select popups (system style) consume the outside press instead, with no click-through (closing only). — mygo overlays.md; AppKit NSMenu
- **FO-174** A press before the popover appears, or the very press that opened it, is not "outside" (no instant close). — mygo overlays.md PressedOutside
- **FO-175** A popover that lost focus to elsewhere via Tab closes only when its definition says so (menus close on blur; non-menu popovers stay). — HTML popover; Radix
- **FO-176** Light dismiss via window deactivation closes menus/popovers; not dialogs. — AppKit; HTML
- **FO-177** Light dismiss on scroll of the anchor's scroller: the popover follows the anchor or closes, not floating stale. — mygo TestPopoverFollowsItsAnchor
- **FO-178** If the anchor is removed or becomes hidden, the popover closes with it. — mygo scope; Floating UI
- **FO-179** Popover opened from within a modal is inside the modal's focus scope. — mygo enterScope
- **FO-180** Popover open with a toast viewport present still restores focus to the right element. — mygo scope_test.go TestPopoverRestoresFocusWithToastViewport
- **FO-181** Opening a second sibling popover closes the first (auto popovers are exclusive); opening a nested one keeps ancestors. — HTML popover stack
- **FO-182** Hovering a menu bar item while another menu is open switches menus (menu tracking). — AppKit
- **FO-183** Escape in a nested popover chain closes the innermost only. — HTML popover; mygo
- **FO-184** Right-click while another popover is open closes it and opens the new context menu. — AppKit; Chrome
- **FO-185** Pointer capture: while a drag/press is captured by a control, opening/closing overlays does not release or misdeliver the up event. — mygo pointer_cancel_test.go
- **FO-186** A drag started in a popover may leave its bounds and still deliver moves/up to the originator (slider in popover). — Pointer Events setPointerCapture
- **FO-187** A modal opening during an active drag cancels the drag (pointer-cancel). — mygo pointer_cancel_test.go
- **FO-188** Overlays are above everything in hit-testing in z-order, topmost first, regardless of tree position. — mygo overlays.md

### Tooltips

- **FO-189** Keyboard focus (focus-visible) on a control shows its tooltip, immediately or after a short delay; pointer focus does not. — WCAG 1.4.13; mygo TestTooltipFocus
- **FO-190** Hover shows the tooltip after ~500 ms; once one tooltip is shown, adjacent ones show instantly for a short grace window. — mygo TestTooltipDelay; AppKit/Chrome
- **FO-191** Escape hides a visible tooltip without moving focus or closing anything else (it gets the key before overlays). — WCAG 1.4.13 Dismissible
- **FO-192** Tooltip stays when the pointer moves over it (hoverable), until pointer leaves both. — WCAG 1.4.13 Hoverable
- **FO-193** Tooltip persists until hover/focus is removed or dismissed; no auto-timeout shorter than needed. — WCAG 1.4.13 Persistent
- **FO-194** Tooltip never takes focus and is not a tab stop; it takes no wheel events. — mygo TestTooltipTakesNoWheel
- **FO-196** Tooltip hides when a menu/popup opens on the same element, by pointer or keyboard. — mygo TestTooltipHidesWithMenu/ByKeys
- **FO-197** Tooltip hides on press, on scroll, on key press (except modifiers), and on window deactivation. — Chrome/AppKit
- **FO-198** Tooltip stays inside the window, flips when no room and follows its anchor. — mygo TestTooltipAnchored
- **FO-200** After keyboard navigation in a menu, a stationary pointer does not steal highlight; moving the pointer does. — mygo menutooltip_test.go TestMenuKeysThenPointer
- **FO-201** Disabled controls still show tooltips on hover. — HTML/Chrome behaviour (explaining disabled state)

### Toasts and notifications

- **FO-202** Toasts appear without moving focus or changing the active element, scroll or caret. — APG alert; mygo toast.go
- **FO-203** Toasts are not tab stops by default; their action is reachable via a documented shortcut or region (F6) and while open persist long enough. — WCAG 2.2.1; Sonner/Radix F8 hotkey
- **FO-204** Pausing on hover or focus-within stops the auto-dismiss timer. — WCAG 2.2.1; Radix toast
- **FO-205** A toast over a modal is above it, but does not break the modal's trap, and an action button remains clickable. — mygo toast_test.go TestToastAfterDialog
- **FO-206** Toasts raised while the window is in background wait until active, or persist beyond the missed time. — mygo TestToastInBackground
- **FO-207** Escape does not dismiss a toast unless the toast is focused, so it does not consume the Escape meant for overlays. — Radix toast
- **FO-208** Activating a toast action again (double press) triggers it only once. — mygo TestToastActionAgain
- **FO-209** Toast stack respects reduced motion and never covers the focused control permanently (focus-not-obscured). — WCAG 2.4.11
- **FO-210** Toast text is exposed as a polite live region (status), alerts as assertive. — WCAG 4.1.3 (boundary with a11y)
- **FO-211** Native notification click activates the app and the relevant window without altering the in-app focus if the target is already focused. (manual) — Apple HIG Notifications

### Pointer vs keyboard interplay

- **FO-212** Switching from mouse to keyboard shows the ring where the focus already is, without moving it. — Chrome :focus-visible
- **FO-213** Menus: the first keyboard use after opening by mouse highlights the first/selected item; hover highlight and keyboard highlight never coexist. — AppKit; mygo
- **FO-214** Scrolling by wheel does not change focus. — HTML
- **FO-215** Clicking in a scroll bar does not take focus from a text field. — AppKit; browsers
- **FO-216** Cursor hide-while-typing (macOS) reveals on mouse move; hover effects do not trigger from a stationary pointer after layout shifts without move. — AppKit; mygo hover_look_test.go
- **FO-217** The first click on an inactive window both activates and acts on the control (click-through) for normal controls on macOS; text fields focus too. (manual) — AppKit acceptsFirstMouse
- **FO-218** After window activation by click, focus is restored to the previous element, and the click's target is focused only if it takes click focus. — AppKit; Chrome
- **FO-219** Hover and press feedback is suppressed for inert/disabled elements and those under a modal. — mygo access_inert_test.go

### Misc and robustness

- **FO-220** Focus changes made inside focus-lost or focus-gained handlers are handled without recursion or lost events. — HTML focus events
- **FO-221** At most one element has focus per window at any time; focused id always references a live element at event dispatch. — mygo engine invariant
- **FO-222** Tab through a long list of stops performs reveal smoothly at 120 Hz without layout thrash. (manual) — performance
- **FO-223** Reduced motion setting disables the ring/overlay animations but never the focus ring itself. — WCAG 2.3.3; macOS
- **FO-224** No keyboard trap anywhere: every focused component can be left with standard keys, or the exit is documented. — WCAG 2.1.2
- **FO-225** Every function operable by pointer is operable by keyboard (shortcuts for drag, reorder, resize). — WCAG 2.1.1
- **FO-226** Focus does not cause context changes: receiving focus never submits, navigates or opens a dialog. — WCAG 3.2.1
- **FO-227** Focus order preserves meaning and operability when the layout is rearranged (responsive reflow). — WCAG 2.4.3
- **FO-228** Embedded web view or native view: Escape and Cmd shortcuts reach the toolkit when the foreign view does not use them. (manual) — mygo webview.go
- **FO-229** Pressing keys while a dialog is closing animation plays route to the underlying element only after the dialog is gone. — mygo overlay_transition_test.go
- **FO-230** Exit animation of a closing overlay does not keep it in the focus order or hit-testing. — mygo overlay_transition_test.go

## Widget interaction patterns

Testable per-widget behaviours for a desktop UI toolkit, macOS primary, `win/linux:` differences inline. Sources: WAI-ARIA APG, React Aria (RA), Apple HIG, MyGo ui tests/docs (mygo).

### Press semantics (all clickable widgets)
- **WP-001** A button fires on pointer release only if the pointer is still over it; pressing alone never fires. — RA usePress; mygo button_click_still_waits_for_release (press_button_test.go)
- **WP-002** Dragging off a pressed widget cancels the press visually (pressed look removed) but keeps the capture; returning over it while still held re-arms it and releasing fires. — RA usePress; Apple HIG Buttons
- **WP-003** Releasing outside the widget after dragging off fires nothing and leaves no stuck pressed state. — RA usePress onPressEnd(over=false)
- **WP-005** Only the primary button (left) presses a widget; right/middle press does not fire click and does not set pressed state. — RA usePress (button===0)
- **WP-006** macOS: Ctrl+click on a widget is treated as secondary click (context menu), not a primary press. — HIG Context menus; mygo context-menu.md
- **WP-007** A second pointer (multi-touch) or second mouse button pressed while a press is in progress is ignored and does not cancel the first. — RA usePress
- **WP-008** Press state is entered on pointer down (not on first move), so the pressed look appears with zero latency. — RA usePress onPressStart
- **WP-009** Keyboard press: Space presses on keydown (pressed look) and fires on keyup; Enter fires on keydown. — RA usePress; APG Button
- **WP-010** While Space is held on a button, releasing focus (blur) or pressing Escape cancels the press without firing. — RA usePress key handling; mygo TestSpaceHoldsAButtonDown
- **WP-011** Key auto-repeat of Space/Enter does not fire the button repeatedly (repeat events ignored). — RA usePress (e.repeat)
- **WP-012** Space press with a modifier (Cmd/Ctrl/Alt) held does not activate the widget. — RA usePress; AppKit key equivalents
- **WP-013** A click is not fired if the widget is disabled between pointer down and pointer up; and a widget that disappears mid-press never fires. — RA usePress; mygo TestPressedInsideLeavesThePress
- **WP-014** Press does not steal text selection: pressing a button never starts selecting surrounding text and never changes text selection/caret in a focused field unless the button is meant to. — RA usePress (preventDefault on mousedown); AppKit NSButton refusesFirstResponder
- **WP-015** Pointer down on a widget moves focus to it only if the widget accepts mouse focus; macOS buttons do not take keyboard focus on click (Full Keyboard Access off) but do show focus ring from keyboard. — Apple HIG Focus and selection; macOS Full Keyboard Access
- **WP-016** Hover state is not applied during touch/pen taps (no sticky hover after tap); hover is tied to real mouse movement. — RA useHover
- **WP-017** Hover is cleared when a modal overlay/menu opens over the widget even if the pointer has not moved, and re-evaluated when it closes. — RA useHover; mygo menu hover tests (menu_test.go TestMenuKeysThenPointer)
- **WP-019** Hover and press do not apply to disabled widgets; disabled widgets show no hover look and take no focus. — RA useHover isDisabled; mygo button.md
- **WP-020** Double-click on a button fires two clicks (each press/release), not one; no implicit debouncing. — RA usePress (manual)
- **WP-021** Long press (hold ~500 ms) can fire a distinct long-press action and then suppresses the normal click on release. — RA useLongPress
- **WP-022** Press on a widget inside a scrolling container that starts scrolling (touch/trackpad drag past slop) cancels the press. — RA usePress
- **WP-023** Nested pressables: pressing an inner button does not also press the outer clickable row; click does not propagate to the parent unless asked. — RA usePress stopPropagation; mygo TestPressedInsideLeavesThePress
- **WP-024** Cursor is the arrow over buttons on macOS (not the pointing hand); the hand cursor is reserved for links. win/linux: buttons also use the arrow. — Apple HIG Pointing devices
- **WP-025** First click on an inactive window both activates it and fires the control for non-title-bar controls only if "click-through" is configured; default macOS: first click just activates the window. — AppKit acceptsFirstMouse (manual)
- **WP-026** Drag threshold: a press that moves less than ~3-4 px is still a click; larger movement over a draggable/non-draggable widget does not fire click on non-draggable controls once it leaves. — RA useMove/usePress; mygo draggable_test.go

### Button
- **WP-027** Space and Enter both activate a focused push button; Space on keyup, Enter on keydown. — APG Button; RA usePress; mygo button.md
- **WP-028** A disabled button takes neither clicks nor keyboard focus (is removed from Tab order). — mygo button.md; Apple HIG Buttons
- **WP-029** "Unavailable but focusable" variant: aria-disabled button stays focusable, reads as disabled, ignores activation, and keeps its tooltip. — APG Button disabled note; mygo AccessDisabled, TestAccessDisabledMenuButtonTip
- **WP-030** Hover on an enabled button shows a hover look distinct from pressed; pressed look is darker/inset than hover. — HIG Buttons; RA useHover
- **WP-031** Disabled buttons are dimmed (~40-50% opacity) and non-interactive; the label colour change is not the only cue (also contrast/opacity). — HIG Buttons; mygo disabled_dimming_test.go
- **WP-032** Default button (Return key) is filled with accent colour; Enter activates it from anywhere in the window except where a focused control consumes Enter (multi-line text, another button, popup). — HIG Buttons (Default button); mygo button.md default button shortcut
- **WP-033** A focused non-default button takes Enter itself; the window's default-button shortcut does not also fire. — mygo TestEnterWithWindowShortcut
- **WP-035** When the window is inactive, the default button loses accent fill (renders as plain) and regains it on activation. — HIG Buttons (manual)
- **WP-036** A focused button shows a focus ring only for keyboard-modality focus (focus-visible), not on mouse click. — RA useFocusRing; WCAG 2.4.7
- **WP-037** Option key held changes a button's label/behaviour only when explicitly designed (e.g. "Close" -> "Close All"); label updates live while Option is pressed/released. — HIG Buttons (manual)
- **WP-038** Icon-only button has an accessible name (aria-label) and a tooltip with the same text. — APG Button; mygo tooltip.md
- **WP-039** Button label click equals button click (the whole bounds including padding is the hit area; minimum hit target 24x24 px, 44 pt on touch). — WCAG 2.5.8; HIG
- **WP-040** A button that triggers a menu/popup exposes aria-haspopup and aria-expanded state, toggling on open/close. — APG Menu Button; mygo menu_haspopup_test.go
- **WP-041** A busy/pending button ignores further activation while pending but keeps focus. — RA Button isPending (manual)
- **WP-042** Activating a button via keyboard moves no focus; if the action removes the button, focus moves to a sensible neighbour rather than being lost. — APG Button; focus model
- **WP-043** Button inside a form: Enter in a text field triggers the form's default button; Space in field types a space. — mygo form.md; HIG
- **WP-044** Button press animation completes at least one frame even for very quick clicks so the pressed look is perceivable (min ~100 ms visible). — RA usePress / Material (manual)

### Toggle button, icon button, default button
- **WP-045** A toggle button exposes pressed state (aria-pressed), toggles on Space/Enter activation and on click-release. — APG Button (toggle); mygo toggle.md
- **WP-046** Toggle button label must not change when state changes; state is shown by look only. — APG Button toggle
- **WP-047** Toggle buttons in a group (e.g. bold/italic) are independent; radio-like toggle groups allow exactly one pressed. — APG Toolbar; mygo toggle_test.go TestToggle
- **WP-048** A toggle button in a toolbar is part of the toolbar's roving tabindex; arrows move focus, Space toggles. — APG Toolbar
- **WP-049** Disabled toggle neither toggles nor takes focus, and keeps its current pressed look dimmed. — mygo toggle.md
- **WP-050** Icon-only toolbar buttons show no chrome until hover (macOS "borderless" style) and show pressed chrome while held. — HIG Toolbars; mygo toolbar.md
- **WP-051** Split button: primary part triggers the action, arrow part opens menu; Enter/Space on the focused primary does the action, Down opens the menu; each part hovers separately. — mygo split-button.md splitbutton_test.go
- **WP-052** Disabling a split button's action leaves the arrow menu usable; disabling the group disables both. — mygo split-button.md TestSplitButtonDisabled
- **WP-053** Push-and-hold (pull-down) on a menu button opens the menu on pointer down, not on release. — HIG Pull-down buttons; mygo menu-button.md

### Link
- **WP-054** Enter activates a focused link; Space does not activate it (it scrolls the container, as on the web). — APG Link; mygo link.md TestLinkTakesEnterAlone
- **WP-055** Link fires on pointer release over it; drag off cancels. — RA usePress
- **WP-056** Pointer cursor is the pointing hand over links on all platforms. — HIG Pointing devices; CSS cursor:pointer convention
- **WP-057** Hover underlines (or intensifies) link; visited/focus states are distinguishable not by colour alone. — WCAG 1.4.1
- **WP-058** Cmd+click (macOS) / Ctrl+click (win/linux) opens a link in a new window/tab where the host supports it; middle-click likewise. — browser convention (manual)
- **WP-059** Context menu over a link offers Open, Copy Link Address. — Safari/Chrome convention; mygo link.md (manual)
- **WP-060** A link with a custom action and empty URL reports click and still acts as a link for assistive tech (role link). — mygo link.md
- **WP-061** Link text selection: dragging starting on a link in selectable text starts a drag of the URL (after threshold) rather than navigating; a plain click navigates. — browser convention (manual)
- **WP-062** Disabled link is not focusable and not clickable, with disabled look. — RA Link isDisabled
- **WP-063** Links inside wrapped text hit-test on every line fragment, not on the bounding rect. — mygo inline_test.go (manual)

### Checkbox
- **WP-064** Space toggles a focused checkbox (on keyup like a button); Enter does not toggle. — APG Checkbox; HIG Checkboxes
- **WP-065** Click on the box or on its label toggles; label hit area is part of the control and shows hover with the box. — mygo checkbox.md; HIG
- **WP-066** Press on label then drag off before release does not toggle; drag back on and release toggles. — RA usePress
- **WP-067** Mixed state shows a dash; click or Space on a mixed checkbox moves to checked (macOS: mixed -> on; next click -> off). — APG Checkbox (mixed); HIG Checkboxes
- **WP-068** Mixed can never be reached by user clicking unless the control is explicitly tri-state-cycling; parent "select all" mixed derives from children. — APG Checkbox (mixed); mygo checkbox.md
- **WP-069** Parent checkbox: click when all checked unchecks all; otherwise (none or mixed) checks all. — mygo checkbox.md
- **WP-070** Checkbox value changes immediately on click (no apply step) and `Changed` fires once per user click, never on programmatic set. — mygo checkbox.md
- **WP-071** Disabled checkbox cannot be toggled by click, label click, or Space, and is not focusable; label is dimmed too. — HIG Checkboxes; RA useCheckbox
- **WP-072** Read-only checkbox keeps focusability and normal look but ignores toggling. — RA useCheckbox isReadOnly
- **WP-073** Arrow keys do not change a checkbox; Tab moves between checkboxes (each is a tab stop). — APG Checkbox
- **WP-074** Pressing a checkbox's label does not select the label's text (user-select none). — browser convention
- **WP-075** Shift+click on a checkbox in a list extends/ranges the toggle (list behaviour) only if the list implements it; a lone checkbox ignores Shift. — Finder/Mail convention (manual)
- **WP-076** Checkbox focus ring wraps box (and optionally label), shown only on keyboard focus. — HIG Focus; mygo TestFocusRing
- **WP-077** Space press on a checkbox in a keyboard-press state shows pressed look until keyup. — RA usePress

### Radio group
- **WP-078** A radio group is one Tab stop: Tab enters on the checked radio, or on the first if none is checked; Shift+Tab enters on the checked or the last. — APG Radio Group; mygo TestRadioGroupEntersAtTheOneChosen
- **WP-079** Arrow Right/Down moves focus to next radio and checks it; Left/Up to previous; both wrap at ends. — APG Radio Group; mygo TestRadioGroupArrowsChoose
- **WP-080** Arrow keys skip disabled radios. — APG Radio Group; RA useRadioGroup
- **WP-081** Space checks the focused radio if it is not already checked. — APG Radio Group
- **WP-082** Home/End: not required by APG, but mygo moves to first/last and checks; implement as optional and consistent. — mygo radio.md
- **WP-083** In RTL, Left/Right arrow direction is mirrored for horizontal radio groups. — RA useRadioGroup; mygo right-to-left.md
- **WP-084** Clicking an already checked radio does nothing (no uncheck, no change event). — HIG Radio buttons; APG
- **WP-085** Click on radio label selects the radio and focuses the group. — mygo radio.md
- **WP-086** Disabled radio cannot be clicked or reached by arrows; disabled group disables all. — RA useRadioGroup
- **WP-087** Read-only group focusable but arrows/clicks do not change selection. — RA useRadioGroup isReadOnly
- **WP-088** Radio group has an accessible group label and each radio reports position (n of m). — APG Radio Group
- **WP-089** Arrow focus movement with nothing checked checks the target (arrow is a selection, not just focus move). — APG Radio Group (manual)
- **WP-090** A press on a radio that moves away and releases elsewhere does not select. — RA usePress
- **WP-091** Radio groups should not be used for more than ~5 options; on macOS consider popup button (design guidance only). — HIG Radio buttons

### Switch
- **WP-092** Space toggles a focused switch (Enter optional per APG; macOS has no Enter toggle); change applies immediately. — APG Switch; mygo switch.md
- **WP-093** Click anywhere on the switch or its label toggles. — mygo switch.md; HIG Toggles
- **WP-094** Dragging the knob past halfway sets the state on release; a drag shorter than halfway snaps back to the original. — HIG Toggles (macOS), iOS UISwitch (manual)
- **WP-095** Click (press+release without drag) toggles; the knob animates to the new side (~150-200 ms). — mygo switch.md (manual)
- **WP-096** Knob animation reverses smoothly if toggled mid-animation, no jump. — manual
- **WP-097** Disabled switch ignores input and is dimmed; read-only keeps normal look. — RA useSwitch
- **WP-098** Switch is role=switch with on/off state; label not changed with state. — APG Switch
- **WP-099** Switch immediate-effect semantic: do not require a separate Apply; pressing Enter in a form does not toggle it. — HIG Toggles

### Slider
- **WP-100** Right/Up arrow increases by one step; Left/Down decreases by one step. — APG Slider; mygo slider.md
- **WP-101** Home sets the minimum and End sets the maximum. — APG Slider; mygo slider.md
- **WP-102** Page Up/Down change by a larger step (default 10% of the range or 10 steps). — APG Slider; mygo slider.md
- **WP-103** Shift+Arrow changes by the large step (macOS native sliders: Option+Arrow = fine; Shift = coarse is a design-tool convention). — RA useSlider; Figma convention (manual)
- **WP-104** Values clamp to min/max and snap to step multiples relative to min. — APG Slider; RA useSliderState
- **WP-105** Dragging the thumb tracks the pointer with the initial grab offset preserved (no jump to the pointer centre). — RA useMove; HIG Sliders
- **WP-106** Pressing on the track (not the thumb) jumps the thumb to that position, then continues as a drag if the pointer moves. — mygo slider.md; Windows/Web convention
- **WP-107** macOS: click on track of a native NSSlider jumps thumb under the pointer; win32 trackbar instead pages by large step toward pointer. win/linux: GTK jumps with middle-click, pages with primary. — AppKit NSSlider; GTK GtkScale (manual)
- **WP-108** Drag continues tracking when the pointer leaves the track perpendicular to its axis; only the axis coordinate matters. — HIG Sliders; AppKit tracking
- **WP-109** Drag with discrete tick marks snaps to nearest tick; keyboard steps follow ticks ("only stop at tick marks"). — HIG Sliders; mygo slider.md
- **WP-110** Escape during a thumb drag restores the pre-drag value (when the host supports cancel). — Win/Qt convention (manual)
- **WP-111** Value change events: continuous during drag, one commit event on release (onChangeEnd). — RA useSlider onChangeEnd
- **WP-112** Keyboard focus ring on the thumb; thumb is the focusable element with role=slider, aria-valuenow/min/max/valuetext. — APG Slider
- **WP-113** Mouse wheel / trackpad scroll over a focused/hovered slider changes value only if explicitly enabled; by default it scrolls the page. — mygo slider.md (manual)
- **WP-114** Vertical slider: Up increases, Down decreases; for horizontal RTL, Left increases and the value axis flips. — APG Slider; mygo right-to-left.md
- **WP-115** Value tooltip/label appears while dragging or keyboard adjusting, follows the thumb, and hides on release/blur. — HIG Sliders; Material Slider
- **WP-116** Disabled slider ignores pointer/keyboard, is dimmed, not focusable; read-only shows normal look but does not change. — RA useSlider isDisabled
- **WP-117** Thumb hit area is larger than its visual (>=24 px) and extends over the track end so min/max are reachable. — WCAG 2.5.8
- **WP-118** Double-click on a slider thumb (or Option+click on macOS) resets to default value when one is defined. — Design-tool convention (manual)
- **WP-119** Minimum and maximum icons/labels on slider ends are decorative and not hit targets unless specified; click on them may step to min/max (macOS volume slider icons). — HIG Sliders (manual)
- **WP-120** Floating point steps (e.g. 0.1) do not drift: after 10 increments from 0 the value equals 1.0 and displays "1". — RA useSliderState (precision)
- **WP-121** Press on the track while focus is elsewhere moves focus to the thumb. — APG Slider

### Range slider
- **WP-122** Two thumbs, each a separate Tab stop; arrows/Home/End move that thumb only. — APG Slider (Multi-Thumb); mygo range-slider.md
- **WP-123** Thumbs cannot cross: lower thumb max is upper thumb value, and vice versa. — APG Slider (Multi-Thumb); RA useSliderState
- **WP-124** Home/End on a thumb go to its allowed bound (min or the other thumb), not the global bound. — APG Slider (Multi-Thumb)
- **WP-125** Click on the track moves the nearest thumb; ties resolve towards the thumb that can move in that direction. — RA useSlider (manual)
- **WP-126** When both thumbs share a position at the end of range, the thumb drawn on top is the one that can still move away. — RA useSlider (manual)
- **WP-127** Dragging the range bar between thumbs (if supported) moves both preserving width. — Material range slider (manual)
- **WP-128** Each thumb has its own accessible name (Minimum/Maximum) and value. — APG Slider (Multi-Thumb)

### Spin button / number field
- **WP-129** Up arrow increases by step; Down decreases; Page Up/Down change by a larger step; Home/End go to min/max if defined. — APG Spinbutton; mygo number-input.md
- **WP-130** Arrow keys in the field must not move the caret vertically through text; Up/Down are consumed as step. — APG Spinbutton
- **WP-131** Shift+Arrow steps by 10x; Alt/Option+Arrow steps by 0.1x (design-tool convention). — Figma/Sketch convention; RA useNumberField (manual)
- **WP-132** Holding the stepper arrow button auto-repeats: first step immediately, after ~400-500 ms repeat, accelerating while held. — mygo stepper.md; RA useSpinButton
- **WP-133** Press on stepper arrow keeps pointer capture; moving off pauses repeating, moving back resumes. — RA useSpinButton; usePress
- **WP-134** Releasing pointer outside the arrow stops the repeat and leaves no timer running. — RA useSpinButton
- **WP-135** Stepper arrows are not tab stops; field is the focusable element; clicking arrows focuses the field and keeps text selected. — RA useNumberField; AppKit NSStepper
- **WP-136** Disabled bound: when value equals max the up arrow is disabled and repeat stops. — RA useNumberField
- **WP-137** Typing is validated on commit (blur/Enter), not each keystroke; invalid text reverts to last valid value on blur. — APG Spinbutton; RA useNumberField
- **WP-138** Enter commits the typed value and keeps focus; Escape reverts the edit to the last committed value. — RA useNumberField; Figma convention
- **WP-139** Committed value is clamped to min/max and snapped to step; the display reformats (e.g. "3" -> "3.00" with fixed decimals). — RA useNumberField
- **WP-140** Locale-aware parsing: decimal comma accepted in comma locales; group separators ignored or handled. — RA useNumberField; mygo decimal-input.md
- **WP-141** Typing math expressions (e.g. "10+5*2") evaluated on commit is optional in design tools; invalid expression reverts. — Figma/Sketch convention (manual)
- **WP-142** Wheel over a focused number field steps value by one step (scrolling up = increase); never when unfocused, to avoid accidental edits. — RA useNumberField isWheelDisabled; Chrome number input (manual)
- **WP-143** Scrub-by-drag on the field's label (or icon) changes the value horizontally with a resize cursor; Shift = x10, Alt = x0.1; pointer wraps at the screen edge (pointer lock). — Figma/Sketch/Blender convention (manual)
- **WP-144** Scrub drag shows no text selection or I-beam; one undo step per scrub gesture. — Figma convention (manual)
- **WP-145** Click on label without dragging focuses the field and selects the content. — design-tool convention; Apple HIG Text fields
- **WP-146** Tab/click into a number field selects all text; typing replaces. — HIG Text fields (macOS full select on Tab)
- **WP-147** Increment/decrement preserve unit suffix (e.g. "12 px") when units are supported. — RA useNumberField formatOptions (manual)
- **WP-148** Empty field commits as "no value" (or reverts) per config, and Up arrow from empty starts at min or 0 (or step). — RA useNumberField
- **WP-149** Value announced as aria-valuenow with text; aria-valuenow omitted when empty. — APG Spinbutton
- **WP-150** Read-only field allows selecting/copy but arrows and wheel do not change it. — RA useNumberField isReadOnly
- **WP-151** Press-and-hold stepper does not start a text selection drag. — AppKit NSStepper

### Select / popup button
- **WP-152** Click on a macOS popup button opens the menu with the current item positioned over the button (menu overlaps button), pointer already on the current item. win/linux: list opens below, flipping above when out of room. — HIG Pop-up buttons; Windows combo box
- **WP-153** Pull-down menu button (not popup) opens below with a title item; selected state not shown. — HIG Pull-down buttons
- **WP-154** Enter, Space, Up or Down on the focused collapsed select open it (macOS: Space, Return, Up/Down arrows). — APG Select-Only Combobox; mygo select.md
- **WP-155** (later) Alt+Down opens (and Alt+Up closes and commits) on win/linux; optional on macOS. — APG Select-Only Combobox
- **WP-156** Opening via keyboard highlights the current selection (or first if none); via Up highlights last when none. — APG Select-Only Combobox; mygo TestMenuBaseUpOpensOnLast
- **WP-157** (later) Typeahead on closed select changes the value directly (Windows) or opens list (macOS popup: highlights match). — APG Select-Only Combobox; HIG (manual)
- **WP-158** Typeahead in the open list: typed chars within ~1 s buffer form a prefix; repeated same letter cycles matches. — APG Select-Only Combobox; ARIA listbox
- **WP-159** Press on trigger, drag onto an item and release chooses it in one gesture (macOS menu-drag); a quick click opens persistently. — AppKit NSPopUpButton; HIG (manual)
- **WP-160** Release over the trigger itself after a long hold (>~300 ms drag) closes without choosing; quick release keeps the list open. — AppKit menu tracking (manual)
- **WP-161** Arrows move highlight, Home/End jump to first/last, Page Up/Down move by a page; highlight scrolls into view. — APG Select-Only Combobox; mygo select.md
- **WP-162** Enter or Space chooses the highlighted option and closes; focus returns to the trigger. — APG Select-Only Combobox
- **WP-163** Escape closes without changing the value and returns focus to the trigger. — APG Select-Only Combobox; mygo select.md
- **WP-164** (later) Tab in the open list chooses the highlighted option (native select on Windows) or just closes (macOS); define consistently. — APG Select-Only Combobox (manual)
- **WP-165** Disabled options are skipped by arrows and ignore click, shown dimmed; highlight never lands on them. — mygo TestSelectBaseDisabledItems
- **WP-166** Hover over an item highlights it and takes the highlight from the keyboard until keys are used again. — mygo menu_test.go TestMenuKeysThenPointer
- **WP-167** Mouse leaving the list leaves the last highlight (macOS clears it); click outside closes without choosing and swallows or passes the click per platform. — HIG Menus (manual)
- **WP-168** Clicking the trigger while open closes it. — mygo menu-button.md
- **WP-169** Selected option shows a checkmark (macOS) / highlight; the trigger shows the selected label truncated with ellipsis. — HIG Pop-up buttons
- **WP-170** Open list flips/clamps to the screen, and is scrollable with arrows (scroll arrows on macOS) when taller than available space. — mygo TestPopupsOpenWhereTheyFit
- **WP-171** Wheel scroll inside the list scrolls it, never the page behind. — mygo tooltip/popover tests (TestTooltipTakesNoWheel) (manual)
- **WP-172** Disabled select neither opens nor takes focus; read-only select is focusable but does not open. — RA useSelect
- **WP-173** Choosing the same value closes the list without firing change. — RA useSelectState (manual)

### Combobox / autocomplete
- **WP-174** Typing filters the list and opens it; focus stays in the input while aria-activedescendant tracks the highlighted option. — APG Combobox; mygo combobox.md
- **WP-175** Down Arrow opens the list (all items) and moves highlight to first; Up Arrow opens with last highlighted. — APG Combobox
- **WP-176** Alt+Down opens the list without moving focus/highlight; Alt+Up closes it. — APG Combobox
- **WP-177** Enter chooses the highlighted option, sets the input and closes; with no highlight Enter commits the typed text (or does nothing if not free-form). — APG Combobox
- **WP-178** Escape closes the list; a second Escape clears the input (when clearable). — APG Combobox
- **WP-179** Home/End in the input move the caret (not the list) while focus is in the text field. — APG Combobox
- **WP-180** Left/Right arrows move the caret only and never change highlight (list nav is Up/Down). — APG Combobox
- **WP-181** Click on an option selects it and closes; mousedown on an option must not blur the input before selection. — mygo TestComboboxClickSelectsChoice; RA useComboBox
- **WP-182** Click on the input shows all options and selects the existing choice's text for replacement. — mygo combobox.md
- **WP-183** Click on the toggle chevron opens/closes without losing input focus. — RA useComboBox
- **WP-184** Inline autocomplete (completion selected after caret) is accepted by Tab/Right/End, cancelled by Backspace/Delete. — APG Combobox (Autocomplete Both); mygo autocomplete.md
- **WP-185** Filtering matches prefix first, then substring; empty results show "No results" and aria-live announces counts. — mygo TestComboboxBaseNoMatches; APG Combobox
- **WP-186** Highlight resets to first (or none) when the filter text changes; it scrolls into view. — mygo TestComboboxScrollsPastHighlight
- **WP-187** Blur commits per mode: strict mode reverts to the last valid value, free-form keeps text. — RA useComboBox allowsCustomValue
- **WP-188** Hover highlights option but does not change input text until chosen. — APG Combobox
- **WP-189** Disabled items skipped by Up/Down and cannot be clicked. — RA ComboBox
- **WP-190** Tab closes list and moves focus; if Autocomplete Both, accepts the inline completion first. — APG Combobox
- **WP-191** Search field: Escape clears text, a clear button appears when non-empty, and Enter submits. — HIG Search fields; mygo search-field.md
- **WP-192** IME composition: Enter during composition commits composition, not the option; arrows during composition don't navigate list. — RA useComboBox; mygo ime tests (manual)

### Menu button
- **WP-193** Pointer down on a menu button opens the menu (not on release); release over an item after drag chooses it. — HIG Pop-up/pull-down; mygo menu-button.md
- **WP-194** Enter, Space, Down open the menu and focus the first item; Up opens and focuses the last. — APG Menu Button
- **WP-195** Pressing the button again while open closes it (toggle). — mygo menu-button.md
- **WP-196** On close the focus returns to the button; Escape, Tab and choosing close; Tab closes and moves focus onward. — APG Menu Button; mygo menu-button.md
- **WP-197** Button shows pressed/expanded look while the menu is open, even when the pointer is elsewhere. — HIG Menus
- **WP-198** Menu anchors below the button start (flips above if no room; at the end edge for RTL or ⋯ buttons). — mygo menu-button.md anchors
- **WP-199** Disabled button does not open; "unavailable" button is focusable and shows tip only. — mygo TestAccessDisabledMenuButtonTip
- **WP-200** A choice in the menu fires its action after the menu closes (macOS blinks the chosen item ~2 times before closing). — HIG Menus (manual)

### Menu and submenus
- **WP-201** Down/Up move highlight among enabled items, skipping separators and (platform dependent) disabled items, wrapping at ends. macOS: disabled items are skipped; win/linux: may be focusable. — APG Menu Button; mygo context-menu.md
- **WP-202** Home/End go to first/last enabled item. — APG Menu
- **WP-203** Enter or Space chooses the item; Enter on a submenu parent opens its submenu and focuses first item. — APG Menu
- **WP-204** Right arrow on a submenu parent opens the submenu and focuses the first item; Left closes it and returns to the parent. — APG Menu; mygo menu-button.md
- **WP-205** Left on a top-level (non-submenu) context menu does nothing; in a menubar it moves to the previous top-level menu. — APG Menubar
- **WP-206** Escape closes the current submenu only (returns focus to parent item); Escape at top level closes the whole menu. — APG Menu; HIG Menus
- **WP-207** Typeahead: typing printable characters moves highlight to the next item whose label starts with the buffer; buffer resets after ~1 s. — APG Menu; mygo menu-button.md
- **WP-208** Typeahead ignores disabled items on macOS (consistent with arrows) and matches on label prefix, case-insensitively, ignoring leading mnemonic markers. — APG Menu (manual)
- **WP-209** Space is typeahead continuation (not choose) while a typeahead buffer is active. — APG Menu (manual); AppKit
- **WP-210** (later) Windows/Linux mnemonics: Alt+letter / underlined letter in an open menu chooses the item; a unique mnemonic activates immediately. win only. — Windows menu conventions; GTK mnemonics
- **WP-211** Hover over an item highlights it immediately and opens its submenu after ~150-250 ms hover delay (macOS ~0.2s; win ~400 ms). — Win32 MENUSHOWDELAY; AppKit (manual)
- **WP-212** Hovering a different sibling item while a submenu is open closes that submenu after a delay unless the pointer is travelling toward it (safe triangle). — Material/Radix safe polygon; AppKit NSMenu
- **WP-213** Safe-triangle: pointer moves within the triangle between the last pointer position and the submenu's near edge keep the submenu open and do not switch highlight. — Radix/Floating UI safePolygon (manual)
- **WP-214** Moving the pointer out of the safe area switches highlight to the item under the pointer and closes the old submenu. — Floating UI safePolygon
- **WP-215** Clicking a submenu parent item does not close the menu; it opens the submenu immediately (no delay). — HIG Menus; APG Menu
- **WP-216** Disabled items: show dimmed, highlight on hover is absent on macOS, click is ignored and does NOT close the menu. — HIG Menus; mygo TestMenuUnavailablePointerSkip
- **WP-217** Disabled submenu parent cannot open its submenu by hover, click, or Right arrow. — mygo TestMenuUnavailableSubmenu
- **WP-218** "Unavailable" item (aria-disabled) is reachable by arrows, reads as disabled, shows its tooltip, and activation does nothing. — mygo TestMenuUnavailableItemKeys, TestMenuItemTooltipByKeys
- **WP-219** Separators are not focusable, not selectable, role=separator, and consecutive/leading/trailing separators are collapsed. — APG Menu; HIG Menus
- **WP-220** Checkable items show a checkmark (macOS: ✓ in leading column) and expose aria-checked; choosing toggles and closes the menu (unless keep-open). — APG Menu (menuitemcheckbox); mygo menu-button.md
- **WP-221** Radio items in a menu: choosing one unchecks siblings in its group; group boundaries are separators. — APG Menu (menuitemradio); mygo TestMenuBaseGroupKeys
- **WP-222** Keep-open items (e.g. toggles in a filter menu) toggle without closing on click. — mygo TestMenuBaseKeepOpenPointer
- **WP-223** Shortcuts show right-aligned with macOS glyphs in order Ctrl Opt Shift Cmd then key (^⌥⇧⌘K); win/linux: "Ctrl+Shift+K". — HIG Menus; Windows menu convention
- **WP-224** Shortcut column aligned across all items in one menu; submenu items show a chevron in the same column. — HIG Menus
- **WP-225** Showing a shortcut on an item does not itself register the shortcut; the app handler does and it works with menu closed. — mygo context-menu.md
- **WP-226** Pressing a displayed accelerator while the menu is open activates that item and closes the menu (macOS). — AppKit NSMenu (manual)
- **WP-227** Option key held changes alternate items live (e.g. "Close" -> "Close All"). — HIG Menus (manual)
- **WP-228** Press, drag and release over an item picks it (menu-drag); release on the originating button does not close if released within the click-time. — AppKit menu tracking (manual)
- **WP-229** Mouse-up soon after opening (quick click) over the opener leaves the menu open; the first mouse-up on the item under the pointer within ~150 ms of opening is ignored (prevents accidental choose). — Win32 / Chrome menu (manual)
- **WP-230** Click outside closes the menu and the click is consumed (macOS) or passes through (win/linux: consumed too for menu bars). — HIG Menus; Windows (manual)
- **WP-231** Menu closes when window loses focus, the app deactivates, window resizes/moves, or the anchor scrolls out. — HIG Menus (manual)
- **WP-232** Scroll wheel over a menu taller than the screen scrolls it; hovering the top/bottom scroll arrow auto-scrolls. — AppKit NSMenu (manual)
- **WP-233** Keys after pointer hover: arrow continues from the pointer-highlighted item; hover after keys takes over highlight. — mygo TestMenuKeysThenPointer
- **WP-234** Tab in an open menu closes it (and moves focus onward); it never cycles menu items. — APG Menu Button; mygo menu-button.md
- **WP-235** Menu items have a min height (~22-24 pt macOS) and entire row width is hit target, including the padding and checkmark column. — HIG Menus
- **WP-236** Opened-by-keyboard menu focuses first item; opened-by-pointer highlights no item until the pointer moves/hovers or keys. — APG Menu Button; mygo TestMenuBasePointer
- **WP-237** Submenu positions to the right of the parent aligned with its first item, flips to the left when no room, and overlaps by a few px for continuous hover. — AppKit; Floating UI (manual)
- **WP-238** Submenu closing delay lets the pointer cross the gap between parent and submenu without closing. — Radix Menu (manual)
- **WP-239** Typing a shortcut key for another item while a menu is open with typeahead disabled for shortcuts is not interpreted as typeahead. — AppKit (manual)
- **WP-240** Menu items in a drawn (in-window) menu take the focus from the previously focused control and give it back on close; text selection in that control is preserved. — mygo menu-button.md

### Menubar
- **WP-241** Menubar is one Tab stop; arrows move among top-level items (Left/Right) and Down/Enter/Space open the menu. — APG Menubar
- **WP-242** With a menu open, Left/Right move to the adjacent top-level menu and open it, keeping first item highlighted; Right on a leaf item of the last menu wraps to the first. — APG Menubar
- **WP-243** Down/Up on closed menubar item opens its menu with first/last item. — APG Menubar
- **WP-244** Home/End in the menubar go to first/last top-level; typeahead jumps to a matching top-level label. — APG Menubar
- **WP-245** Once a menu is open, hovering another top-level title switches menus immediately (no delay). — HIG Menus; Windows
- **WP-246** macOS: Ctrl+F2 (or Fn+Ctrl+F2) focuses the menu bar; Cmd+Shift+? opens Help search. — macOS Keyboard shortcuts (manual)
- **WP-247** (later) win/linux: pressing and releasing Alt alone focuses the menubar; Alt+letter opens a menu by mnemonic; Escape returns focus to where it was; F10 also activates it on Windows/GTK. — Windows menu conventions (manual)
- **WP-248** Escape from an open top-level menu closes it and keeps menubar focus (win) or returns to content (mac). — APG Menubar
- **WP-249** Disabled top-level menu titles are dimmed, remain hoverable on mac only if they have enabled items, and are skipped by arrows. — HIG Menu bar (manual)
- **WP-250** Menus on macOS live in the system menu bar; app-level items (About, Quit, Hide, Settings Cmd+,) must be present and wired. — HIG The menu bar (manual)
- **WP-251** Menu titles must update items' enabled/checked state just before opening (validate on open), not stale from the last frame. — AppKit validateMenuItem (manual)
- **WP-252** Window/Help menu contain standard items (Minimize Cmd+M, Zoom, Bring All to Front; Help search). — HIG The menu bar (manual)

### Context menu
- **WP-253** Right-click opens the menu at the pointer on pointer down (macOS) or on release (win); Ctrl+click on macOS likewise. — HIG Context menus; mygo context-menu.md
- **WP-254** Menu key or Shift+F10 opens it below the focused element (or at the caret/selection); on macOS Ctrl+Return / VoiceOver actions. — mygo TestContextMenuFromTheKeyboard; Windows convention
- **WP-255** The innermost element with a context menu wins; right-click on a nested row shows the row's menu, not the container's. — mygo TestInnermostContextMenu
- **WP-256** Right-click selects/targets the item under the pointer first (not changing selection if already part of selection) so the menu acts on it. — HIG Context menus; Finder
- **WP-257** Right-click while a menu is open closes it and reopens at the new location if on a menu target. — Windows/macOS (manual)
- **WP-258** Menu stays within the screen: flips left or up as needed and offsets so the pointer is inside the first item area. — HIG Context menus; mygo TestPopupsOpenWhereTheyFit
- **WP-259** Context menu on text fields includes Cut/Copy/Paste/Select All with enabled states mirroring the selection and clipboard. — mygo TestTextInputContextMenu, TestEditMenuEnabled
- **WP-260** A menu item's action leaves the menu closed and focus returned to the element that had it. — mygo context-menu.md
- **WP-261** A context menu must never be the only way to reach an action; the same actions exist in menus or toolbars. — HIG Context menus
- **WP-262** Long-press (touch) opens context menu; trackpad two-finger click opens it on macOS. — HIG Context menus (manual)

### Tabs
- **WP-263** Tab list is one Tab stop; Tab moves focus into the selected tab, then onward to the tabpanel (or next focusable). — APG Tabs; mygo TestTabsAreOneTabStop
- **WP-264** Left/Right arrows move focus between tabs (and wrap); Home/End to first/last; vertical tabs use Up/Down. — APG Tabs; mygo tabs.md
- **WP-265** Automatic activation: moving focus with arrows also selects the tab and shows its panel; manual activation: arrows only move focus and Space/Enter selects. — APG Tabs
- **WP-266** Use manual activation when panels load slowly; automatic is default when content shows instantly. — APG Tabs
- **WP-267** Disabled tabs are skipped by arrows and Home/End and cannot be clicked. — mygo tabs.md TestTabsBaseDisabledTabs
- **WP-268** Click selects a tab on pointer down (macOS/web tabs: on down for tab strips; on release for segmented-style tab views). — HIG Tab views (manual)
- **WP-269** Delete key on a focused closable tab (or Cmd+W/Ctrl+W) closes it, and selection moves to the neighbour (next, else previous). — APG Tabs (Delete optional); browser convention
- **WP-270** Close button on a tab: shown on hover/selected, click closes without selecting the tab first; middle-click closes the tab. — browser/Safari/Xcode convention (manual)
- **WP-271** Closing the selected tab selects the adjacent one; closing a background tab keeps current selection. — browser convention
- **WP-272** Closing tabs by clicking the X repeatedly: tab widths stay fixed until the pointer leaves the strip so the next X remains under the pointer. — Chrome/Safari tab-strip convention (manual)
- **WP-273** Reorder by dragging a tab horizontally past neighbours' midpoints; others animate aside; drop fixes position; Escape cancels the drag. — Safari/Chrome convention (manual)
- **WP-274** Dragging a tab off the strip past a vertical threshold may detach it to a new window (if supported). — Chrome/Safari (manual)
- **WP-275** Keyboard reorder: Cmd+Shift+[ / ] or Ctrl+PageUp/Down switches tabs; Ctrl+Shift+PageUp/Down (win/linux) or Cmd+Opt+arrows reorders if supported. — browser/Xcode convention (manual)
- **WP-276** Ctrl+Tab / Ctrl+Shift+Tab (macOS and win) and Cmd+Shift+[ / ] (macOS) cycle tabs app-wide regardless of focus. — HIG Tab views; browser convention
- **WP-277** Cmd+1..9 jumps to tab n (9 = last) in tabbed browsers/editors. — Safari/Chrome convention (manual)
- **WP-278** Overflowing tab strip scrolls or shows an overflow menu; selecting a hidden tab scrolls it into view. — mygo tabs.md (manual)
- **WP-279** Tab panel exposes aria-labelledby the tab and tab exposes aria-controls the panel; selected tab has aria-selected. — APG Tabs
- **WP-280** Pressing and holding on a non-selected tab in a strip shows hover and pressed look; releasing off the tab does not select. — RA usePress

### Disclosure / accordion
- **WP-281** Enter or Space on a header button toggles its panel; click toggles. — APG Disclosure; mygo collapsible.md
- **WP-282** Disclosure exposes aria-expanded on the button and aria-controls referencing the panel. — APG Disclosure
- **WP-283** Accordion headers: Down/Up move focus to next/previous header (wrap optional), Home/End to first/last. — APG Accordion; mygo TestAccordion
- **WP-284** Accordion single-open mode: opening a panel closes the others; "collapsible" lets all close. If one open panel can't be collapsed, header is aria-disabled. — APG Accordion
- **WP-285** Disabled headers are skipped by arrows and cannot toggle. — mygo TestAccordionDisabledHeaders
- **WP-286** Tab moves through headers and any focusable controls inside open panels (headers are Tab stops). — APG Accordion
- **WP-287** The arrow/chevron rotates (macOS disclosure triangle: right = collapsed, down = expanded) and content animates height; animation does not block interaction. — HIG Disclosure controls; mygo TestCollapsibleAnimates
- **WP-288** Click on the label of a disclosure triangle toggles too (macOS: the title is clickable in an NSDisclosureButton group). — HIG Disclosure controls (manual)
- **WP-289** Option+click on a macOS disclosure triangle expands/collapses all descendants (outline views). — AppKit NSOutlineView (manual)
- **WP-290** Collapsed content is removed from tab order and a11y tree (hidden), not just zero height. — APG Disclosure; mygo hidden_test.go
- **WP-291** Panel open/close preserves child state (scroll, input) unless declared otherwise. — mygo collapsible.md (manual)
- **WP-292** Focus stays on the header when the panel toggles; a panel that closes while focus is inside moves focus to its header. — APG Accordion

### Tooltip
- **WP-293** Tooltip appears after the pointer rests ~500-1000 ms on the element (macOS ~1 s), instantly if another tooltip was visible within ~300 ms (warm-up window). — mygo tooltip.md TestTooltipDelay; HIG Help tags
- **WP-294** Tooltip appears immediately on keyboard focus (focus-visible), not on mouse click focus. — APG Tooltip; mygo TestTooltipFocus
- **WP-295** Escape dismisses the tooltip without moving focus, until the pointer leaves and returns or focus returns. — APG Tooltip; WCAG 1.4.13
- **WP-296** Pointer press or click on the element hides the tooltip and it does not reappear until pointer leaves and re-enters. — mygo tooltip.md
- **WP-297** Tooltip is hoverable: moving the pointer onto the tooltip itself keeps it visible (WCAG 1.4.13), unless it is non-interactive help text where macOS hides it. — WCAG 1.4.13 (manual)
- **WP-298** Tooltip persists while the pointer or focus stays; hides on pointer leave after short grace (~100-300 ms). — WCAG 1.4.13
- **WP-299** Positioned above, centred, flipping below when no room; clamped to the window/screen with margin. — mygo TestTooltipAnchored; HIG Help tags
- **WP-300** The tooltip never covers the element it describes or the pointer. — mygo tooltip.md (manual)
- **WP-301** Disabled elements show no tooltip (macOS help tags do show for disabled controls if set; pick one policy); "unavailable" elements keep it. — mygo tooltip.md TestAccessDisabledMenuButtonTip
- **WP-302** Tooltip hides while a menu opens from the element or when the window deactivates/scrolls. — mygo TestTooltipHidesWithMenu
- **WP-303** Menu item tooltips show for the keyboard-highlighted item and for the hovered item. — mygo TestMenuItemTooltip, TestMenuItemTooltipByKeys
- **WP-304** Innermost element with a tooltip wins when nested. — mygo TestTooltipInnermost
- **WP-305** Tooltip does not intercept wheel/scroll or clicks beneath (hit test passes through unless hoverable). — mygo TestTooltipTakesNoWheel
- **WP-306** Tooltip is role=tooltip, linked with aria-describedby, is supplementary text only and never contains interactive content. — APG Tooltip
- **WP-307** Tooltip hides on touch/pen (no hover), or shows on long press only. — RA useTooltipTrigger (manual)
- **WP-308** Keyboard shortcut for the action is shown in the tooltip where relevant ("Bold (Cmd+B)"). — HIG Help tags (manual)

### Toolbar
- **WP-309** Toolbar is one Tab stop (roving); Left/Right move between controls, Home/End to first/last; Tab leaves the toolbar. — APG Toolbar; mygo TestToolbarEntersAtItsFirst
- **WP-310** Re-entering a toolbar via Tab focuses the control that last had focus. — APG Toolbar; mygo TestToolbarEntersWhereItWasLeft
- **WP-311** Wrapping at ends is optional (APG says may wrap); be consistent. — APG Toolbar
- **WP-312** Up/Down arrows in a vertical toolbar replace Left/Right. — APG Toolbar
- **WP-313** Controls that use Left/Right themselves (text field, slider, spinbutton) in a toolbar keep those keys and need another way out (Tab). — APG Toolbar
- **WP-314** Overflowing items collapse into a "»" overflow menu in order, with their state preserved; menu items mirror the buttons. — mygo TestToolbarOverflows; HIG Toolbars
- **WP-315** Toolbar button disabled state is shown dim; disabled buttons stay in roving focus only if they use aria-disabled "unavailable" pattern. — APG Toolbar (manual)
- **WP-316** macOS toolbar: right-click offers Customize Toolbar / Icon and Text options; items can be reordered by Cmd+drag. — HIG Toolbars (manual)
- **WP-317** Separators in toolbar are not focusable. — APG Toolbar

### Segmented control
- **WP-318** Click on a segment selects it and deselects the previous (single-select) on pointer down/release; momentary mode fires without keeping selection. — HIG Segmented controls; mygo segmented.md
- **WP-319** Arrows move between segments (choosing, like tabs/radio automatic); Home/End first/last; control is one Tab stop. — mygo segmented.md TestSegmented
- **WP-320** Disabled segments are skipped by arrows and cannot be clicked. — mygo segmented.md
- **WP-321** Press, drag across segments and release selects the segment under the pointer on release (macOS). — AppKit NSSegmentedControl (manual)
- **WP-322** Multi-select ("select any") mode toggles each segment independently with Space/click. — AppKit NSSegmentedControl trackingMode (manual)
- **WP-323** Equal-width option makes all segments equal; long labels truncate with an ellipsis and show tooltip. — mygo TestSegmentedFillEqually
- **WP-324** Segment selected state reads as pressed-in/accent fill and is exposed as aria-selected (tab-like) or aria-checked (radio-like). — mygo segmented.md; HIG
- **WP-325** Segmented control in an inactive window renders de-emphasised (grey selected fill). — HIG Segmented controls (manual)

### Color well / color picker
- **WP-326** Click on a color well opens the color popover/panel; Space/Enter on focused well opens it. — HIG Color wells; mygo color-picker.md
- **WP-327** Colour area (2D) responds to arrows (1% step), Shift+arrows (10%), Page Up/Down and Home/End for the secondary channel. — RA ColorArea
- **WP-328** Hue/alpha slider: normal slider keys; value tooltip shows percent or degrees. — RA ColorSlider
- **WP-329** Dragging within the saturation/value area tracks outside the area clamped to its edges. — RA ColorArea
- **WP-330** Hex input accepts #RGB, #RRGGBB, #RRGGBBAA, with or without #; commits on Enter/blur; invalid reverts. — mygo color-picker.md; RA ColorField
- **WP-331** Eyedropper (macOS: NSColorSampler) samples any screen pixel; Escape cancels without change. — HIG Color wells (manual)
- **WP-332** Colour changes emit live during drag and one committed change on release/Close; Escape in the popover cancels (optional). — RA ColorPicker (manual)
- **WP-333** Dragging a colour onto a well sets it; dragging from the well provides a colour swatch. — AppKit NSColorWell (manual)
- **WP-334** Swatch list is a listbox: arrows move, Space/Enter selects, selected swatch has visible check/ring and contrast-safe indicator. — RA ColorSwatchPicker
- **WP-335** Colour value announced by name or channel values to assistive tech. — RA ColorArea

### Date picker
- **WP-336** Calendar grid: Arrow keys move by day/week, Home/End to start/end of week, PageUp/PageDown by month, Shift+PageUp/Down by year. — APG Date Picker Dialog; mygo calendar.md
- **WP-337** Enter/Space selects the focused day; Escape closes the popup without change and returns focus to the trigger. — APG Date Picker Dialog
- **WP-338** Disabled/unavailable dates are skipped or flagged and cannot be selected; keyboard focus may still land on them (aria-disabled) depending on policy. — RA Calendar
- **WP-339** Month navigation buttons repeat on hold; Today shortcut available. — HIG Date pickers (manual)
- **WP-340** Date input segments (day/month/year) are individually focusable: Left/Right move between segments, Up/Down increment/decrement with wrap, typing digits auto-advances. — RA DateField; mygo date-input.md
- **WP-341** Backspace clears the focused segment; typing past full range advances to next segment; invalid combined dates clamp. — RA DateField
- **WP-342** Range selection: first click sets the start, hover previews the range, second click sets the end; Escape cancels the pending range. — RA RangeCalendar (manual)
- **WP-343** Week starts at locale first-day-of-week; header and Home/End follow it. — RA Calendar; mygo calendar_month_test.go
- **WP-344** Tab out of the date field after partial entry either commits valid or flags invalid. — mygo date-input.md (manual)

### Progress / meter
- **WP-345** Progress and meter are not focusable and not interactive; no hover or press. — APG Meter; HIG Progress indicators
- **WP-346** Determinate progress exposes aria-valuenow/min/max; indeterminate omits valuenow. — WAI-ARIA progressbar
- **WP-347** Indeterminate animation continues only while visible and is replaced by static look with Reduce Motion. — HIG Progress indicators; accessibility (manual)
- **WP-348** Progress value changes announce at most every few seconds (polite live) not every percent. — RA ProgressBar (manual)
- **WP-349** Meter has role=meter with min/max/low/high/optimum; threshold colours are not the only cue. — APG Meter
- **WP-350** Progress shown in inactive window keeps its colour on macOS; bar disables only when truly disabled. — HIG (manual)

### Breadcrumb
- **WP-351** Each ancestor is a link; Tab moves through links; Enter activates. — APG Breadcrumb; mygo breadcrumbs.md
- **WP-352** The current page is not a link and has aria-current=page. — APG Breadcrumb; mygo CurrentPage
- **WP-353** Separators are decorative (hidden from a11y tree) and not hit targets. — APG Breadcrumb
- **WP-354** Overflowing trails collapse middle items into an ellipsis menu, keeping first and last; Escape closes the menu. — RA Breadcrumbs (manual)
- **WP-355** Landmark nav with accessible label "Breadcrumb". — APG Breadcrumb

### Splitter / resizable panes
- **WP-356** Divider is focusable with role=separator and aria-valuenow/min/max; Tab reaches it. — APG Window Splitter; mygo split.md
- **WP-357** Left/Right (vertical divider) or Up/Down (horizontal) arrows move the divider by a step; Shift gives larger step. — APG Window Splitter
- **WP-358** Enter toggles collapse of the primary pane (and restores the previous size); Home/End move to min/max where defined. — APG Window Splitter
- **WP-359** Double-click on the divider resets to default size (or collapses, per config). — mygo SplitReset; HIG Split views
- **WP-360** Cursor changes to the resize cursor on hover over the divider and during drag, even when pointer leaves the divider. — HIG Split views; mygo split_test.go
- **WP-361** Divider hit area is wider (~6-10 px) than its visible 1 px line, and extends into panes. — HIG Split views (manual)
- **WP-362** Dragging beyond a min/max size clamps and "waits" there until the pointer returns past the limit (no jumping). — mygo TestSplitLimitsDrag
- **WP-363** Dragging far past the minimum of a collapsible pane snaps it to collapsed (macOS: ~half of min size), re-expanding when dragged back. — HIG Split views; AppKit NSSplitView canCollapse (manual)
- **WP-364** Window resize keeps the non-proportional pane at fixed size and gives extra space to the flexible one. — mygo TestSplitLimitsResize
- **WP-365** Percentage-based sizes remain proportional after window resize; pixel-based remain fixed. — mygo TestSplitLimitsPercent
- **WP-366** Divider position persists across sessions (autosave name) and restores even if the window is smaller (clamped). — AppKit autosaveName (manual)
- **WP-367** Cmd+/ or menu item toggles sidebar collapse; collapse animates and preserves the previous width. — HIG Sidebars (manual)
- **WP-368** Dragging cancel with Escape restores the pre-drag size. — Win/Qt convention (manual)
- **WP-369** During a drag, text underneath is not selected and iframes/web views do not steal events. — mygo web-view.md (manual)
- **WP-370** Both panes' min sizes conflicting with window size degrades gracefully rather than overlapping. — mygo TestSplitLimitsConflict
- **WP-371** Secondary-pane (second) size can be the controlled value, and arrows/drag adjust it in the right direction. — mygo TestSplitLimitsSecond

### Window-like panels
- **WP-372** Floating panel/inspector can be dragged by its title bar; drag past screen edges is clamped so the title bar stays reachable. — HIG Panels; AppKit NSPanel
- **WP-373** Panel resize from any edge/corner shows correct resize cursors and respects min/max size. — HIG Windows (manual)
- **WP-374** Clicking a panel raises it above sibling panels without stealing key focus if it is a non-activating panel. — AppKit NSPanel nonactivating (manual)
- **WP-375** Escape closes a transient panel/popover; closing returns focus to the opener. — HIG Popovers; APG Dialog
- **WP-376** Popover closes on outside click, and for transient popovers on app deactivation; semi-transient stays until explicitly dismissed. — HIG Popovers; AppKit NSPopover behavior (manual)
- **WP-377** Popover arrow/anchor follows the anchor on window move/scroll and repositions on edge collision. — mygo popover.md (manual)
- **WP-378** Double-click on the panel title bar collapses (window shade) or zooms per user preference. — AppKit (manual)
- **WP-379** Panel close/minimise/zoom buttons show glyphs on hover of the group and dim when inactive. — HIG Windows (manual)
- **WP-380** Dragging by a title bar uses pointer capture; moving the pointer fast over other windows or webviews does not drop the drag. — AppKit; mygo windows.md
- **WP-381** Panel remembers position and size between launches and restores onto a visible screen if the monitor is gone. — HIG Windows (manual)

## Collections: lists, trees, tables and grids

Testable behaviours for list, outline, table, grid and sidebar widgets. macOS first; `win/linux:` notes differences. Sources: mygo (ui/*_test.go, docs/ui), WAI-ARIA APG, React Aria, AppKit/Finder.

### Mouse selection (single, multiple, extended)

- **CO-001** Plain click on a row selects only that row, clears others, sets cursor and anchor to it, and gives the list keyboard focus. — APG listbox; mygo list_test.go TestListSelection
- **CO-002** Cmd+click on an unselected row adds it, moves the cursor and anchor to it, and keeps the rest. — Finder; mygo list.md
- **CO-003** Cmd+click on a selected row removes it from the selection; the anchor moves to that row. — Finder; AppKit
- **CO-004** Cmd+click on the only selected row leaves an empty selection (allowed in multi-select lists). — AppKit allowsEmptySelection
- **CO-005** Shift+click selects the contiguous range from the anchor to the clicked row, replacing the previous selection, and keeps the anchor unchanged. — APG listbox; mygo TestExtendToFromPivot
- **CO-006** A second Shift+click on another row re-ranges from the same anchor (shrinks or grows or flips direction), not from the last shift target. — AppKit; mygo
- **CO-007** Shift+Cmd+click adds the anchor-to-clicked range to the existing selection without removing others. — Finder; React Aria
- **CO-008** Shift+click with no anchor set uses the cursor row, else the first row, as the anchor. — React Aria selection manager
- **CO-009** Click on empty space below the last row deselects all (in lists where empty selection is allowed). — Finder; AppKit
- **CO-010** Click on empty space with Cmd or Shift held does not deselect. — Finder
- **CO-011** Plain click on an already-selected row in a multi-selection collapses the selection to that row on mouse up, not on mouse down, so a drag of the group can start. — Finder; AppKit; mygo TestPressChoosesInDragAndCellLists
- **CO-012** Plain click on the already-selected row in a single-selection list keeps it selected and reports no selection change. — mygo list.md (Changed reports nothing new)
- **CO-013** Single-selection lists ignore Cmd+click toggling and Shift+click ranges: they just select the clicked row (APG: Ctrl+click toggles only in multi-select). — APG listbox
- **CO-014** Mouse down on a row selects it on press when the list supports drag-select or the row is unselected; otherwise selection commits on release. — mygo dragselect_test.go
- **CO-015** A press that selected a row but ended as a drag away does not swallow the next click on that row. — mygo TestPressChoiceDoesNotSwallowClicks
- **CO-016** Release of one row and press of another within one frame do not cross: each gets its own selection result. — mygo dragselect_test.go
- **CO-017** Primary-button click without modifiers reports a "row clicked" event even on the already-selected row; keyboard navigation, Shift-click and Cmd-click do not. — mygo list.md RowClicked
- **CO-018** Ctrl+click on macOS opens the context menu (does not toggle selection); win/linux: Ctrl+click toggles. — AppKit; mygo list.md
- **CO-019** Selection changes caused by click report a single change event per gesture, not one per frame. — mygo TestRightClickChoiceIsChanged
- **CO-020** The selected row shows the accent color while the list has focus and a neutral gray when the list is unfocused (source-list style). — AppKit; mygo sidebar.md
- **CO-021** Clicking a control inside a row (button, checkbox, disclosure arrow) activates that control and does not change row selection unless specified. — mygo list_test.go; React Aria
- **CO-022** Clicking a row that holds a button on Enter/Space clicks the button when it has focus, rather than the list handling the key. — mygo table_keys_test.go TestEnterOnAButtonInARow
- **CO-023** Hover highlight shows on rows under the pointer without changing selection, and disappears while scrolling with a held drag. — AppKit; mygo list_test.go TestListRowPointerState
- **CO-024** A press on a row shows a pressed state without selecting when selection happens on release. — mygo TestListRowPressedWithoutChoosing

### Keyboard navigation and selection

- **CO-025** Down moves the cursor to the next row and, in a selecting list, selects it, replacing the selection; the new row is scrolled into view. — APG listbox; mygo TestListSelection
- **CO-026** Up moves the cursor to the previous row; Up on the first row does nothing and does not wrap. — mygo TestListChoiceAtTheEnds; AppKit
- **CO-027** Down on the last row keeps it selected and scrolls it fully into view (no change otherwise). — mygo TestListChoiceAtTheEnds
- **CO-028** Home selects the first row and scrolls it to the top edge; End selects the last and scrolls it to the bottom edge. — APG listbox; mygo TestListSelection
- **CO-029** Cmd+Up goes to the first row and Cmd+Down to the last (macOS equivalent of Home/End on laptops); fn+Up/Down is Page Up/Down. — Finder (manual)
- **CO-030** (later) Page Down moves the cursor by about one visible page, keeping the cursor at the same visual offset, and clamps to the last row. — APG; AppKit
- **CO-031** (later) Page Up mirrors Page Down and clamps to the first row. — APG; AppKit
- **CO-032** (later) Page Up/Down with variable row heights move by visible rows, not a fixed count. — mygo TestListVariableHeights
- **CO-033** On macOS Page Up/Down in a list scroll only (do not move selection); win/linux: they move and select. — mygo list.md
- **CO-034** Shift+Down extends the selection one row from the anchor, keeping the anchor; Shift+Up back over the anchor shrinks then flips direction. — APG listbox; mygo TestExtendToFromPivot
- **CO-035** Shift+Home extends from the anchor to the first row; Shift+End to the last. — APG listbox
- **CO-036** Shift+Page Down/Up extends the selection by a page from the anchor. — APG listbox
- **CO-037** Shift+Down at the last row does nothing and keeps the range. — AppKit
- **CO-038** Shift+arrow after a click uses the clicked row as anchor, even after a rebuild/re-render of the list. — mygo TestPivotKeptAcrossRebuilds
- **CO-039** Down after Shift extension collapses the selection to the single row below the cursor. — AppKit; mygo cellselect_test.go TestCellSelectKeys
- **CO-040** Cmd+A selects all rows in a multi-select list; in single-select it does nothing. — APG; mygo list.md
- **CO-041** Cmd+A selects all, including off-screen rows, without building them. — mygo (virtualization)
- **CO-042** Escape clears the selection in a multi-select list when no popup/drag/edit is active; in single-select it does nothing. — React Aria escapeKeyBehavior (clearSelection)
- **CO-043** Escape does not clear the selection while a drag, rename, menu, or type-select search is active; it cancels that first. — React Aria; mygo drag-and-drop.md
- **CO-044** (later) win/linux: Ctrl+Up/Down moves the cursor without changing selection; Ctrl+Space toggles the cursor row. — APG listbox; mygo list.md
- **CO-045** (later) win/linux: Ctrl+Shift+Up/Down moves the cursor and extends selection. — APG listbox
- **CO-046** Space on a macOS list does not change selection (it opens Quick Look in Finder-style apps); in focus-and-select-separate lists (APG multi-select) Space toggles the cursor row. — APG listbox; Finder (manual)
- **CO-047** Enter on the selected row(s) triggers the "open/submit" action once per press. — mygo TestListSelection (Submitted)
- **CO-048** Enter with an empty selection does nothing. — AppKit
- **CO-049** Key auto-repeat of Down moves one row per repeat and keeps the cursor row visible every frame. — mygo TestListSelection (Down loop)
- **CO-050** The cursor row (focus ring/indicator) and the selected set are distinct; with Cmd+arrow-style navigation (win/linux Ctrl+arrow) the cursor can sit on an unselected row and shows a focus ring. — APG; React Aria focusedKey
- **CO-051** Tab enters the collection as a single tab stop, landing on the last-focused/selected row (else the first); Tab again leaves it. — APG listbox/tree roving tabindex; mygo TestTreeBase
- **CO-052** Shift+Tab into the collection lands on the same remembered row as Tab does. — mygo TestTreeBase
- **CO-053** Focusing the collection by Tab with no selection does not change the selection (focus lands on the first row but does not select it). — React Aria; APG (manual)
- **CO-054** Focusing by Tab on a single-select list with focus-follows-selection selects the focused row only if the app opts in; default leaves selection alone. — APG listbox (manual)
- **CO-055** Arrow keys are ignored (and left for scrolling or parents) when a modifier combination like Cmd+Option is not defined. — AppKit (manual)

### Type-select

- **CO-056** Typing a printable character moves the cursor (and selects) to the first row whose label starts with it, case-insensitively. — APG; mygo TestTreeBase
- **CO-057** Typing the same character again moves to the next row that starts with that character, wrapping around. — APG; mygo TestTreeBase (m, m, m)
- **CO-058** Typing several characters within the pause window matches the first row starting with the whole string. — mygo TestTreeBase (g, o)
- **CO-059** After a pause of about 1 second the typed string resets and the next character starts a new search. — mygo typePause = 1s
- **CO-060** Each typed character restarts the pause timer (the window measures from the last keystroke). — mygo input.go typedAt
- **CO-061** A space is part of the typed string only once a character was typed; a leading space is not type-select (Space acts as select/toggle). — mygo input.go (r != ' ' || typed != "")
- **CO-062** Type-select ignores keys pressed with Cmd or Ctrl (shortcuts), but accepts Shift for capital letters. — mygo typedRune
- **CO-063** Type-select searches search all rows, including off-screen rows in a virtualized list, using the accessible label. — mygo list.md (Label); React Aria
- **CO-064** Type-select with no match leaves the cursor and selection unchanged. — React Aria
- **CO-065** In a tree, type-select considers only visible rows (children of collapsed nodes are skipped). — APG tree view; mygo TestTreeBase
- **CO-066** Type-select compares by locale-aware collation (accents, case folded). — AppKit; React Aria useTypeSelect (manual)
- **CO-067** Type-select works while rows hold a custom label only if the row exposes one; rows with button content use their declared label. — mygo list.md RowClicked Label
- **CO-068** Type-select does not start while a text input/rename field in the collection has focus. — React Aria

### Tree and outline

- **CO-069** Right on a collapsed branch expands it and keeps the cursor on it. — APG tree view; mygo TestTreeBase
- **CO-070** Right on an expanded branch moves the cursor to its first child. — APG tree view; mygo TestTreeBase
- **CO-071** Right on a leaf does nothing. — APG tree view; mygo TestTreeBase
- **CO-072** Left on an expanded branch collapses it and keeps the cursor on it. — APG tree view; mygo TestTreeBase
- **CO-073** Left on a collapsed branch or a leaf moves the cursor to its parent. — APG tree view; mygo TestTreeBase
- **CO-074** Left on a top-level collapsed row does nothing. — APG tree view
- **CO-075** RTL: Left expands/goes to first child and Right collapses/goes to parent. — mygo tree.md
- **CO-076** Down/Up in a tree move through visible rows only, in display order, crossing depth levels. — APG tree view
- **CO-077** Home/End move to the first/last visible row. — APG tree view; mygo TestTreeBase
- **CO-078** Collapsing a branch that contains the cursor or selected descendants moves the cursor to the collapsed branch. — AppKit NSOutlineView; React Aria (manual)
- **CO-079** Collapsing a branch keeps hidden selected descendants selected (AppKit) or deselects them (Finder list); decide and apply consistently. — AppKit (manual)
- **CO-080** Option+click on a disclosure arrow expands or collapses the branch and all its descendants (macOS); win/linux: Shift+click is not defined. — Finder; AppKit
- **CO-081** Option+Right expands a branch and all its descendants; Option+Left collapses it and all descendants (Finder list view). — Finder (manual)
- **CO-082** `*` (asterisk) expands all siblings at the same level as the cursor row. — APG tree view
- **CO-083** Clicking the disclosure arrow toggles expansion without changing the selection or taking focus away from the cursor row. — Finder; AppKit
- **CO-084** Double click on a branch row opens/toggles it per app convention (Finder list: opens the item, does not toggle). — Finder (manual)
- **CO-085** Click on a branch row's label selects it and does not toggle expansion (except in sidebars, where section titles toggle). — AppKit; mygo sidebar.md
- **CO-086** Expanding keeps the focused row stable when rows come above it; the cursor follows the keyed item. — mygo TestTreeBase
- **CO-087** Each tree row exposes level, position-in-set, set size, and expanded/collapsed state to assistive technology. — APG tree view; mygo TestTreeBase
- **CO-088** Assistive technology "expand/collapse" actions toggle the branch exactly as the keys do. — mygo TestTreeBase
- **CO-089** Indentation increases by a fixed step per depth, and the disclosure arrow is vertically centered and has a hit target of at least row height. — AppKit HIG (manual)
- **CO-090** Expanded state persists by item key across rebuilds, sort and filter. — React Aria; mygo OutlineState
- **CO-091** Expanding a branch with lazy children shows a loading row and keeps the cursor stable when children arrive. — React Aria (manual)
- **CO-092** Selecting a parent in a multi-select tree does not implicitly select its descendants (unless the widget is a checkbox tree). — APG; AppKit
- **CO-093** Shift+click range in a tree spans visible rows only. — Finder; AppKit
- **CO-094** An outline builds only rows in view while keeping expansion, focus and selection for all rows. — mygo tree.md
- **CO-095** A layers-panel row supports drag handle/visibility/lock icons that click without selecting the row. — Figma-style (manual)

### Sidebar (source list)

- **CO-096** Sidebar is one tab stop; Up/Down/Home/End and type-select choose items; Tab leaves. — mygo sidebar.md
- **CO-097** Sidebar section header click toggles the section; its arrow shows only while the pointer is over the header. — mygo sidebar.md; Finder
- **CO-098** Selected sidebar item shows accent while focused and gray when the sidebar is unfocused. — mygo sidebar.md; AppKit
- **CO-099** Sidebar selection is single and cannot be emptied by clicking empty space. — Finder (manual)
- **CO-100** Collapsed section state persists across launches; selecting an item in a collapsed section (programmatically) expands it. — Finder (manual)

### Inline rename

- **CO-101** Enter on a single selected row starts rename (macOS); win/linux: F2 starts rename and Enter opens. — Finder; Windows Explorer
- **CO-102** Rename with multiple rows selected does nothing. — Finder
- **CO-103** Click on an already-selected row (single selection, list focused) starts rename after a delay of about the double-click interval; a double click opens instead and cancels the pending rename. — Finder; Explorer (manual)
- **CO-104** Click on a selected row in an unfocused window or list first focuses and does not rename. — Finder (manual)
- **CO-105** The rename field opens with the name selected, excluding the file extension if the app treats names that way. — Finder (manual)
- **CO-106** Enter commits the rename and returns focus to the row, which stays selected. — Finder
- **CO-107** Escape cancels the rename, restores the old name and returns focus to the row. — Finder; APG
- **CO-108** Blur (click elsewhere) commits the rename; Tab commits and does not move to the next row. — Finder (manual)
- **CO-109** An empty or invalid name on commit keeps the editor open (or reverts) and does not clear the row. — Finder (manual)
- **CO-110** While renaming, list keys (arrows, type-select, Delete) go to the text field, not the list. — mygo TestEditableTextInTable
- **CO-111** A rename that changes sort order moves the row and keeps it selected and scrolled into view. — Finder
- **CO-112** Right-click on a rename field shows the text-edit menu, not the row menu. — AppKit (manual)

### Context menu

- **CO-113** Right-click (or Ctrl+click) on an unselected row selects only that row, then opens its menu for that row. — Finder; mygo TestRightClickChoosesRowOutsideSelection
- **CO-114** Right-click on a row inside a multi-selection keeps the selection and the menu acts on all selected rows. — Finder; mygo TestRightClickChoosesRowOutsideSelection
- **CO-115** Right-click on empty space deselects (Finder) and opens the list's background menu. — Finder (manual); mygo list_menukey_test.go
- **CO-116** A right-click chooses its row by the rows at the time of the next build; rows gone since the last frame open no menu and select nothing. — mygo TestRightClickAfterRowsChanged
- **CO-117** A right-click that selects reports selection change like a click. — mygo TestRightClickChoiceIsChanged
- **CO-118** The Menu key and Shift+F10 open the menu of the selected/cursor row, anchored below the row, not at the pointer. — mygo TestMenuKeyOpensChosenRowsMenu
- **CO-119** The Menu key with no row chosen opens the list's own menu. — mygo TestMenuKeyWithoutChosenRow
- **CO-120** Single-choice lists (selection by index) may leave selection unchanged on right-click while the menu targets the clicked row; document which is used. — mygo TestRightClickSingleChoiceKeepsChoice
- **CO-121** Menu opened on a row highlights that row (a context ring) while the menu is open if the row is not selected. — Finder (manual)
- **CO-122** In a table the cell menu covers the whole cell including padding and knows row and column. — mygo TestTableCellMenu

### Open, double-click and delete

- **CO-123** Double click on a row reports first click as a click and second as a double click; the selection is the clicked row. — mygo list.md
- **CO-124** Double click on empty space does nothing. — Finder
- **CO-125** Double click inside a multi-selection opens all selected rows (Finder) or only the clicked one; document which. — Finder (manual)
- **CO-126** Cmd+Down opens the selected item(s) in Finder-style lists; Cmd+Up goes to the parent. — Finder (manual)
- **CO-127** Delete (Backspace on macOS keyboards) or Cmd+Backspace removes the selected rows when the app enables it; a no-selection press does nothing. — Finder; Explorer
- **CO-128** After deleting selected rows, the selection moves to the row that took the place of the first deleted row (next); if it was last, to the previous row. — Finder; React Aria (manual)
- **CO-129** After deleting, focus stays in the list on the new cursor row; it is not lost to the window. — React Aria; mygo (key-follow)
- **CO-130** After deleting the last remaining row the list shows its empty state and focus moves to a sensible target. — APG (manual)
- **CO-131** Delete with several non-contiguous selections picks the row after the last deleted for new selection. — Finder (manual)
- **CO-132** Cmd+Z undoes the delete and restores rows, order, and selection. — Finder (manual)

### Drag-select (marquee) and drag-to-select

- **CO-133** Press on a row and drag over other rows selects the rows between, and release keeps them selected even if the pointer returns to the first row. — mygo TestDragSelectRows
- **CO-134** Drag selection computed from the pointer position at release even if moves and release arrive between frames. — mygo TestDragSelectBetweenFrames
- **CO-135** Cmd+drag adds rows from the pressed row to the pointer row to the selection, and going back removes only what the drag added. — mygo TestDragSelectAddingShrinksBack
- **CO-136** Shift+press extends the selection and a drag from it goes on extending from the original anchor, not from the pressed row. — mygo TestShiftPressDragExtends
- **CO-137** Dragging past the bottom or top edge auto-scrolls the list and keeps selecting, even when the pressed row scrolls out of view. — mygo TestDragSelectScrollsAtEdge
- **CO-138** Auto-scroll speed increases as the pointer goes farther beyond the edge and stops when the pointer returns or is released. — mygo drag-and-drop.md; Finder (manual)
- **CO-139** Short lists (shorter than their edges) scroll toward the pointer: held below the middle scrolls down, above scrolls up. — mygo TestDragSelectShortListScrollsTowardThePointer
- **CO-140** Drag-select works under a transformed (scaled/translated) container using the rows as drawn. — mygo TestDragSelectUnderTransform
- **CO-141** The app can tell a drag-select is in progress so it defers heavy work until release. — mygo TestDragSelecting
- **CO-142** Press on an already-selected row starts a drag of the selection (move/drop) rather than a marquee; press on an unselected row or empty space starts a marquee. — Finder; AppKit
- **CO-143** Press on empty space in a grid/icon view starts a rubber-band rectangle; rectangle selects every item it intersects and updates live. — Finder icon view (manual)
- **CO-144** Rubber-band with Shift/Cmd toggles intersected items relative to the selection at press time. — Finder icon view (manual)
- **CO-145** Rubber-band that starts on empty space and stays empty deselects all on release (plain). — Finder (manual)
- **CO-146** Drag-select in a table over cells selects a rectangular block of rows and columns. — mygo TestCellSelectClickShiftDrag
- **CO-147** A list configured with row-drag (DragRows) or reorder does not marquee-select; mixing both is a configuration error. — mygo TestDragSelectWithReorderPanics

### Drag-to-reorder and drag-and-drop

- **CO-148** A drag starts after the pointer moves past a small threshold (about 3-5 px); under the threshold the press is a click. — mygo TestDragRowsNilKeepsButtonClick; AppKit
- **CO-149** Dragging a selected row drags all selected rows, with a badge showing the count when more than one. — mygo TestListDragRows; Finder
- **CO-150** Dragging an unselected row selects it first (replacing selection) and drags only it. — Finder; React Aria
- **CO-151** A drop indicator (insertion line between rows) shows at the nearest gap while the pointer moves between rows. — mygo TestListReorder; APG
- **CO-152** In a list, dropping in the upper half of a row inserts before it and in the lower half after it. — mygo TestListReorder (b below d middle)
- **CO-153** Dropping where the rows already are does nothing and fires no move. — mygo TestListReorder
- **CO-154** Dropping several selected rows moves them together in their original relative order. — mygo TestListReorder
- **CO-155** The drop target is computed from the pointer position at release even if it moved before the next frame. — mygo TestListReorder
- **CO-156** In a tree, hovering the middle of a branch row shows a "drop into" highlight (outlined row); hovering the top/bottom edge shows an insertion line between. — AppKit NSOutlineView; React Aria DropIndicator on/between
- **CO-157** Tree insertion lines are indented to the depth the drop would land at; hovering near the left changes the depth. — AppKit; React Aria (manual)
- **CO-158** Dragging an item onto itself or into its own descendants is rejected, with no indicator shown. — AppKit; React Aria
- **CO-159** Spring-loaded expand: hovering a collapsed branch for about 0.5-1 s during a drag expands it; leaving cancels; the app collapses what it auto-expanded on drop/cancel (Finder). — Finder; AppKit (manual)
- **CO-160** Auto-scroll when the drag nears the top or bottom edge of the container, faster nearer to the edge, and the drop indicator updates as it scrolls. — mygo drag-and-drop.md; AppKit
- **CO-161** Escape during a drag cancels it, restores the original order, and does not fire a drop; the source reports escaped, not missed. — mygo TestDragMissed; drag-and-drop.md
- **CO-162** Letting go outside any target reports the drag as missed once, with position; Escape does not. — mygo TestDragMissed
- **CO-163** Option held at drop copies instead of moves on macOS (cursor shows plus badge); win/linux: Ctrl copies, Shift moves. — mygo drag-and-drop.md; Finder
- **CO-164** Cmd held requests move (macOS) and the cursor reflects the operation live as modifiers change mid-drag. — mygo drag-and-drop.md; AppKit (manual)
- **CO-165** The dragged source is dimmed in place while dragging. — mygo drag-and-drop.md (Dragging)
- **CO-166** The drag preview is a copy of the row(s) or a label beside the pointer, which near a window edge moves to the other side so it does not leave the window. — mygo TestListDragLabel
- **CO-167** The drag label in RTL scripts draws inside its box. — mygo TestListDragLabelRTL
- **CO-168** A drag whose source row is removed/rebuilt mid-drag continues and drops where released. — mygo TestDragSourceGone
- **CO-169** A drop target built under a stationary pointer (view just appeared) counts as the one hovered and receives the drop. — mygo TestDragTargetBuiltUnderPointer
- **CO-170** A press on a button inside a draggable row drags the row once the pointer moves, and is no click; without movement it clicks the button. — mygo TestDragAroundControls
- **CO-171** Rows not draggable (DragRows returns nil) leave button clicks intact even if the press wiggles. — mygo TestDragRowsNilKeepsButtonClick
- **CO-172** A reorderable list also accepts other dropped values (files, other lists). — mygo TestListReorderTakesOtherDrops
- **CO-173** A reorderable grid reorders in 2D: the indicator shows before/after the nearest item along the flow, and also accepts other drops. — mygo TestGridReorder
- **CO-174** Animate the rows into place on reorder (about 200 ms) and keep rows unmoved in place when only distant rows change. — mygo TestListMoveAnimation
- **CO-175** Dragging an item to another collection (list to list or window to window) transfers it per app semantics, with accepted types filtered. — mygo drag-and-drop.md
- **CO-176** Drag a file from another app onto a list highlights the list or row as a drop target. — mygo drag-and-drop.md; AppKit (manual)
- **CO-177** Disabled drop targets show no indicator and reject drops. — React Aria isDisabled
- **CO-178** Drag begin and end are announced to screen readers; keyboard drag is provided. — React Aria useDraggableCollection (manual)

### Keyboard reorder

- **CO-179** Alt+Up/Down (or Cmd+Option+Up/Down) moves the selected rows one place up/down in a reorderable list, keeping selection and focus on them. — React Aria keyboard DnD; Figma layers (manual)
- **CO-180** Keyboard move at the first/last row does nothing, with no wrap. — convention
- **CO-181** Keyboard move of several selected rows keeps their relative order and treats non-contiguous groups as moving together past the next unselected row. — convention (manual)
- **CO-182** Keyboard reorder scrolls the moved rows into view and animates them. — mygo TestListMoveAnimationRevealsAtOnce
- **CO-183** In a tree, keyboard indent/outdent (Tab/Shift+Tab inside the tree is an exception; use Option+Right/Left or app shortcut) changes parent without losing selection. — Figma/Finder (manual)

### Tables and grids

- **CO-184** Click on a sortable header sorts ascending by that column; a second click reverses; the header shows the direction indicator. — APG sortable table; mygo TestTableSort
- **CO-185** Sorting is exposed as aria-sort (ascending/descending/none) on the header; only one column has it. — APG sortable table
- **CO-186** Cmd+click (win/linux: Ctrl+click) or Shift+click on a header adds a secondary sort column; again makes it descending; a third removes it; a plain click returns to one column. — mygo TestTableSortBy
- **CO-187** Headers with several sort columns show their sort priority number. — mygo table.md
- **CO-188** A sortable header is a button for the keyboard: Tab reaches it; Enter or Space sorts; a mouse click leaves focus on the table. — mygo TestSortableHeaderByKeyboard
- **CO-189** The selection stays selected after sort and stays on the same items (by key), and the list scrolls to keep the first selected row visible if it was visible before. — mygo list.md (Key); AppKit (manual)
- **CO-190** The selection stays after filter if rows still match; rows filtered out leave the selection (or stay hidden-selected per app); the cursor moves to a visible row. — React Aria; AppKit (manual)
- **CO-191** Scroll position stays stable when the sort changes the order of rows; the viewport keeps the selected row or first visible row in place. — Finder (manual)
- **CO-192** Dragging a column header's edge resizes the column with a resize cursor; the minimum width is enforced; the last column's right edge has no handle when it fills the remaining space. — mygo TestTableResize, TestTableLastColumnEdge
- **CO-193** Double-click on a column edge fits the column to its content. — AppKit; Excel (manual)
- **CO-194** Dragging a column header past a threshold reorders columns; the dragged header stays under the pointer while others slide aside, even across several columns. — mygo TestTableReorder, TestTableReorderFar
- **CO-195** A column resize or move reports one change per gesture on release, not per pointer move, so the app saves layout once. — mygo TestTableColumnsChanged
- **CO-196** Fixed columns cannot be moved or resized; frozen (pinned) columns stay in place while others scroll beneath, and a click on the covered area hits the pinned column. — mygo TestTableFrozenHitTest
- **CO-197** Pinned cells are opaque (even when row hover/selection colors are translucent) so scrolled cells do not show through. — mygo TestFrozenStyleIsOpaque
- **CO-198** The header stays pinned at the top while rows scroll and scrolls sideways with the columns. — mygo table.md
- **CO-199** Right-click on the header opens the header menu with the clicked column index, or -1 past the last column; with no items no menu opens. — mygo TestTableHeaderMenu
- **CO-200** Table with row selection: click anywhere on the row selects the row; the cell content is not separately selectable. — AppKit NSTableView
- **CO-201** Grid with cell selection: click selects a cell; arrows move the cell cursor in two dimensions; Home/End go to the row's first/last cell; Ctrl+Home/End go to the first/last cell of the grid. — APG grid
- **CO-202** Grid Page Up/Down moves the cell cursor by a page in the same column. — APG grid
- **CO-203** Grid Left at the first cell and Right at the last cell do nothing (no wrap). — APG grid; mygo TestCellSelectKeys
- **CO-204** Grid Tab moves out of the grid (single tab stop), not through cells, unless cells are widgets; widgets inside cells are reached with Tab in cell-content mode (F2 or Enter). — APG grid
- **CO-205** Spreadsheet-style: Shift+click and Shift+arrow extend a rectangular block; Cmd+A selects all cells. — mygo TestCellSelectKeys
- **CO-206** In cell-selection mode Left/Right leave a single cell; the keys that move rows keep the column. — mygo TestCellSelectLeftRightCollapseRows
- **CO-207** Clicking a row header selects the whole row; clicking the corner header selects all and does not sort; dragging over row headers selects rows. — mygo TestRowHeaderSelectsRowsAndAll
- **CO-208** Whole selected rows show their row header as selected; a partial block does not. — mygo TestRowHeaderShowsWholeRowsChosen
- **CO-209** Drag over cells past the right edge scrolls sideways and keeps extending columns. — mygo TestCellSelectDragScrollsSideways
- **CO-210** Right-click on a cell outside the block selects only that cell; on a cell inside the block keeps the block. — mygo TestCellSelectRightClick
- **CO-211** RTL tables: Left/Right swap (Left goes to the screen-left column) and pinned columns go to the right. — mygo TestCellSelectKeys RTL, TestTableVirtualColumnsRightToLeft
- **CO-212** Treegrid: Right/Left expand/collapse the row when the cursor is on the first cell or in row mode; otherwise they move between cells. — APG treegrid; mygo TestOutlineTableCellSelectKeys
- **CO-213** Selected cells expose a selected state to assistive tech; the cursor cell has a visible focus border distinct from the selection color. — mygo TestCellSelectAccessibility
- **CO-214** Tables with virtual columns build only visible columns plus the focused column, and keep the focused/dragged column built while the cursor or drag is on it. — mygo TestTableVirtualColumnsKeepTheFocusedColumn
- **CO-215** Row header/column header and cells expose row/column index and spans to assistive tech even when virtualized (aria-rowindex/colindex). — APG grid; mygo table_access_test.go
- **CO-216** Striped rows alternate with the selection color taking priority; selection colors paint over stripes. — mygo TestCellsStyleTwoLevelAndStripes
- **CO-217** Editable cell: Enter or F2 or double click starts the edit; Enter commits and moves down (spreadsheet) or stays (table); Escape cancels; Tab commits and moves right. — APG grid; mygo TestEditableTextInTable
- **CO-218** The header's context-menu hit area and tooltip do not intercept resize/reorder drags. — mygo table_test.go (manual)

### Virtualization, scroll and state

- **CO-219** The focused row stays built (and keeps focus) when scrolled out of view, and releases once focus leaves. — mygo TestListKeepsTheFocusedRow
- **CO-220** Selection and cursor are kept by item key, not by index, when rows are inserted, removed or sorted. — mygo TestListKeysKeepTheChoice
- **CO-221** Rows inserted above the cursor row move the cursor index with its item; the viewport stays at the same item (scroll anchoring). — mygo TestListKeepsPlaceAsRowsAboveChange
- **CO-222** A selected item that disappears leaves no selection (index -1), not a neighbor. — mygo TestListChoiceAtTheEnds
- **CO-223** The app selecting a different item at the same index (a new row inserted above, then selected) is not treated as rows moving; the selection follows the app's choice. — mygo TestListKeysAppChoiceAtTheSameIndex, TestListChooseAtTheSameIndex
- **CO-224** Without keys, selection stays at its index across rebuilds. — mygo list.md
- **CO-225** The cursor row (non-selecting list) follows its item as rows come above it and is gone with the item. — mygo TestListCursorFollowsItsItemNotChosen
- **CO-226** Navigating with keys scrolls the target row fully into view with minimal scrolling; far jumps (End) reveal the target without a gap or flicker. — mygo TestListRevealsAFarRowWithoutAGap
- **CO-227** Tab into a list reveals the row that takes the focus. — mygo TestListTabRevealsRows
- **CO-228** The scrollbar thumb drag tracks the pointer even when estimated row heights change as rows are measured. — mygo TestListScrollBarDragFollowsThePointerAsEstimatesChange
- **CO-229** Wheel scroll with variable row heights scrolls pixel-smoothly and returns to the same place scrolling back. — mygo TestListVariableHeights
- **CO-230** Lists with a million rows scroll at frame rate and keep memory proportional to visible rows. — mygo BenchmarkListScroll
- **CO-231** Scroll position persists across resizes and rebuilds of the list (same key), but a new list state starts at the top. — mygo TestListKeepsPlaceAcrossResizes, TestListNewStateStartsAtTheStart
- **CO-232** Follow-end lists (chat, logs) stick to the bottom as rows arrive until the user scrolls up; scrolling back to the end re-engages; a click that grows the last row does not jump. — mygo TestListFollowEnd, list_hold_test.go
- **CO-233** Near-end callback fires once when the user's scroll nears the end (not on app scroll, resize, or each frame) and again after loading more. — mygo list_end_test.go
- **CO-234** Sticky section headers pin at the top while their rows scroll under, and the selected row is not hidden under them when revealed. — mygo TestListStickyHeaders, TestListRowsShowBelowThePinnedHeader
- **CO-235** The list reports itself as a list with row count and each row's position to assistive tech. — mygo TestListBoxSemantics; APG listbox
- **CO-236** Selection is exposed as aria-selected (aria-multiselectable on the container for multi-select). — APG listbox
- **CO-237** List state survives moving to another window (tab torn off), while two lists sharing one state in one window is an error. — mygo TestListStateMovesToAnotherWindow
- **CO-238** Rows horizontally overflowing make the list scroll sideways and the header scroll with them. — mygo list.md; TestListRowWidth

### Empty state, disabled rows and misc

- **CO-239** An empty list shows its empty-state message, takes focus without error, and arrow keys do nothing. — mygo TestListEmpty
- **CO-240** An empty collection stays keyboard-reachable only if it has actions; otherwise it is skipped by Tab. — APG (manual)
- **CO-241** Disabled rows are skipped by arrow navigation and type-select, cannot be selected by click, and show a dimmed style. — APG listbox (aria-disabled); React Aria disabledKeys
- **CO-242** Disabled rows still count in position-in-set and set size, and are exposed as disabled. — React Aria; APG
- **CO-243** Shift+click range across a disabled row skips the disabled row but selects the others. — React Aria (manual)
- **CO-244** Cmd+A skips disabled rows. — React Aria
- **CO-245** Drag may still be allowed for a disabled-selection row only if the app says so; otherwise a disabled row cannot be dragged or dropped on. — React Aria (manual)
- **CO-246** A row with a stable key survives rebuilds: hover/press/focus state is not reset when the list rebuilds with the same keys. — mygo TestListKeepsPlaceWhenBuiltAnew
- **CO-247** After app-driven state reset (new ListState), right-click, drag-select and assistive actions still work. — mygo list_reset_test.go
- **CO-248** Selection changes from the app (programmatic) scroll into view only when asked (ScrollIntoView), never automatically while the user is scrolling. — mygo list.md (manual)
- **CO-249** Lists inside transformed or scaled containers hit-test rows as drawn. — mygo TestCellSelectUnderTransform
- **CO-250** Window deactivation keeps selection but changes its color to inactive; returning restores it. — AppKit
- **CO-251** Selection mode is explicit: none, single, multiple; clicks in "none" lists do not select but still report row click. — mygo list.md; React Aria selectionMode
- **CO-252** Selection mode "replace" (default, desktop: plain click replaces) versus "toggle" (touch/checkbox: click toggles) is chosen by input; a checkbox column toggles without modifier keys. — React Aria selectionBehavior
- **CO-253** The select-all checkbox in a table header shows checked, unchecked and mixed states matching the selection. — React Aria useTable (manual)
- **CO-254** Pressing Enter on a row with a default action while rows are multi-selected opens all of them. — Finder (manual)
- **CO-255** Selection is announced to screen readers (e.g., "3 of 20 selected") after bulk changes. — React Aria live announcer (manual)

## Pointer, gestures, scrolling and drag-and-drop

Testable behaviours for a desktop UI toolkit; macOS is the reference, `win/linux:` notes differences. Sources: mygo `ui/` (paths relative to /Users/guillem/projects/mygo), Apple HIG/AppKit, React Aria, CSS specs, WCAG 2.2.

### Hit testing

- **PT-001** The topmost painted element under the pointer wins; later siblings and higher z-index cover earlier ones for hover, press and wheel. — mygo ui/zindex_test.go; CSS stacking
- **PT-002** Hit testing agrees with what is painted: transformed (2D/3D), scrolled, sticky, positioned, clipped and zoomed elements are hit where they show, not at their layout box. — mygo ui/hitfilter_test.go; ui/zoom_test.go TestZoomHitTesting
- **PT-003** A point clipped away by an ancestor (overflow clip, scroll viewport) never hits the clipped child, even if the child's box is there. — mygo ui/hitfilter_test.go; CSS overflow
- **PT-004** Rounded-corner clips and rounded backgrounds exclude the corner pixels outside the radius from hits. — mygo ui/corner_clip_test.go, hitfilter_test.go; CSS border-radius hit testing
- **PT-005** Fully transparent areas of an element still hit unless the element opts out (pointer-events none); an opt-out element passes events to what is below it, and its children can opt back in. — CSS pointer-events; mygo ui/ignoreinput_test.go
- **PT-006** A disabled element takes no pointer; hover/press pass to nothing (not to the element beneath) unless it is marked to keep them for tooltips. — mygo docs/ui/tooltip.md (Disabled vs AccessDisabled)
- **PT-007** A tooltip, drag copy or other non-interactive overlay takes no pointer, wheel included; the wheel scrolls what shows under it. — mygo ui/tooltip_test.go TestTooltipTakesNoWheel
- **PT-008** An open modal/popup backdrop takes hits: elements under it get no hover, press or wheel. — mygo ui/unhover_test.go; HIG Modality
- **PT-009** Hit testing uses the frame as painted: an element built under a motionless pointer (view just appeared) is hit and hovered without a mouse move. — mygo ui/dragdrop_test.go TestDragTargetBuiltUnderPointer
- **PT-010** A hit target smaller than the minimum is still reachable: the effective target is at least 24x24 CSS px (WCAG 2.5.8) or has spacing so a 24px circle on it does not overlap another target. — WCAG 2.5.8
- **PT-011** Window-edge pixels: a point exactly on the window's last pixel row/column hits the content there; resize edges and traffic-light/titlebar drag regions win over content only inside their own area. — mygo ui/window_drag_region_test.go
- **PT-012** A drag-the-window region moves the window on press-drag but not when the press is on a button inside it; its double click goes to the window (zoom/maximise) unless the view claims it. — mygo ui/window_double_click_test.go; NSWindow
- **PT-013** Coordinates are in DIPs, correct on Retina and mixed-DPI monitors, and when the pointer moves between displays of different scale. — AppKit backing scale
- **PT-014** Hit testing is by pointer position at event time, not stale layout: after a relayout in the same frame a press hits the element shown, not one that moved away. — mygo ui/click_count_test.go TestPressOfElementGoneReleases (analogous)

### Hover

- **PT-020** Hover applies to the whole ancestor chain from the hit element up (CSS :hover); a parent stays hovered while a child is. — CSS :hover; mygo ui/input.go Hovered
- **PT-021** Hover is cleared when the pointer leaves the window (mouse exited), including leaving fast through the window edge. — NSTrackingArea mouseExited
- **PT-022** Hover is re-evaluated after scroll and layout change without a mouse move, once the scroll settles (content moved under a still pointer). — Chromium fake mouse move after scroll
- **PT-023** While scrolling, hover may be suppressed for cheapness but is restored after scrolling ends; it never sticks on an element that scrolled away. — Chromium; mygo ui/hover_look_test.go
- **PT-024** Elements under an open overlay/menu backdrop are not hovered; hover returns the frame the overlay closes (no one-frame dark flash). — mygo ui/unhover_test.go TestHoverAsPopupCloses
- **PT-025** While a button is held on element A, hover stays on A, and other elements do not light up as the pointer passes (capture), except valid drop targets during a drag. — React Aria useHover; CSS
- **PT-026** Hover styling is read as built in the same frame: hover looks paint with no one-frame lag. — mygo ui/hover_look_test.go TestHoverLookPaintsAsBuilt
- **PT-027** Hover does not trigger from touch/pen-less emulated mouse events: a finger leaves no hover behind and scrollbars do not show from a tap. — React Aria useHover (ignores touch); mygo ui/touch_test.go
- **PT-028** Hover is not given to an element that is disabled, hidden, or whose window is not under the pointer (another window covers it). — NSWindow occlusion; mygo ui/occluded_test.go
- **PT-029** Mouse-entered and moved events are delivered to an inactive window too (hover works without focus), as macOS does with tracking areas set to activeAlways; cursor changes follow. — NSTrackingArea options; HIG (manual)
- **PT-030** Hover state of the element under the pointer updates when the pointer starts inside a freshly created window (first frame) after the first move. — AppKit (manual)
- **PT-031** Hover that opens a flyout or submenu uses an intent delay and safe triangle so moving diagonally to the submenu does not switch to a neighbour. — mygo ui/popovermenu_aim_test.go; Apple menus
- **PT-032** Hover-only content is also reachable by keyboard focus and is dismissable, hoverable and persistent (WCAG 1.4.13). — WCAG 1.4.13
- **PT-033** Hover does not change layout (no jitter): hover-revealed controls are laid out or overlaid so the pointer does not oscillate in and out. — general
- **PT-034** Hover is idempotent when an element is rebuilt with the same key under the pointer (no leave/enter pair). — immediate-mode identity; mygo ui/unhover_test.go

### Cursor shapes

- **PT-040** On macOS, buttons and links use the arrow cursor; the pointing hand is only for links in web-like content and explicit "link" affordances. — HIG Pointing devices; NSCursor
- **PT-041** Text and selectable text use the I-beam; vertical text uses the vertical I-beam. — NSCursor.iBeam
- **PT-042** Resize cursors match the edge: ew/ns for splitters, diagonal for corners, with row/column variants; the cursor changes where the splitter grab zone starts, not only on the visual line. — NSCursor resize; mygo ui/split_test.go
- **PT-043** Draggable surfaces show open hand on hover and closed hand while dragging; drag-and-drop shows copy/move/link (plus-badge, arrow-badge) according to the operation. — NSCursor.openHand/closedHand/dragCopy/dragLink
- **PT-044** A drop forbidden at the pointer shows not-allowed (operationNotAllowed) cursor. — NSCursor.operationNotAllowed
- **PT-045** Crosshair is used for canvas/pick tools; zoom-in/zoom-out shapes for zoom tools; context-menu and poof cursors when relevant. — NSCursor.crosshair; CSS cursor
- **PT-046** Cursor is set from the hit-tested element, resolved up the ancestor chain; a child with none inherits its parent's. — CSS cursor
- **PT-047** The cursor stays as chosen while a button is down (capture): dragging a splitter keeps the resize cursor outside the handle; dragging in text keeps I-beam outside text. — Chromium; AppKit cursor rects
- **PT-048** The cursor is restored to the arrow when the pointer leaves the element, the window, or when the element disappears under it. — AppKit cursorUpdate
- **PT-049** The cursor updates on scroll, layout change and overlay open without a mouse move. — Chromium
- **PT-050** A cursor set while the window is inactive and unhovered does not leak outside it; macOS cursor-rect handling for a non-key window stays correct (manual). — NSCursor push/pop; (manual)
- **PT-051** Cursor hides while typing and returns on mouse move (a system option for text editing). — NSCursor.setHiddenUntilMouseMoves
- **PT-052** The system cursor size and accessibility cursor scale (Display setting) are respected; custom image cursors have correct hotspots and Retina variants. — NSCursor(image:hotSpot:) (manual)
- **PT-053** (later) win/linux: pointer hand is the conventional link cursor on Windows and Linux buttons are arrow; the toolkit exposes the platform default via a role, not hard-coding. — platform conventions

### Pointer capture and drags

- **PT-060** After a press, move and release events keep going to the pressed element even when the pointer leaves the element or the window; the release outside the window ends the press. — mouseDragged/mouseUp; Pointer Events setPointerCapture
- **PT-061** Dragging outside the window continues to report positions (also beyond screen edges) with extended coordinates; auto-scroll can use them. — AppKit mouseDragged
- **PT-062** A release outside the window still produces release and drops (or "dropped nowhere" report once, with a position); Escape-cancelled drops do not. — mygo ui/dragdrop_test.go TestDragMissed
- **PT-063** A press of a source that is no longer built goes on: its copy follows and drops where it is released. — mygo ui/dragdrop_test.go TestDragSourceGone
- **PT-064** A release that arrives with no preceding mouse move in the frame still clicks the pressed element once, even if the window loses focus right after. — mygo ui/click_count_test.go (release no frame read)
- **PT-065** Press of an element that was removed before its release produces a release (cleanup) but no click on the replacement. — mygo ui/click_count_test.go TestPressOfElementGoneReleases
- **PT-066** The system cancelling a press (pointercancel: e.g. touch becomes scroll, window blur, display sleep) ends the press with a Canceled release, no click, and the next press clicks as usual. — mygo ui/pointer_cancel_test.go; Pointer Events
- **PT-067** Window losing key status/focus during a drag cancels the drag without dropping; the next drag works normally. — mygo ui/pointer_cancel_test.go TestDragCanceledOnBlur
- **PT-068** Window losing focus while dragging a scrollbar thumb releases the thumb. — mygo ui/pointer_cancel_test.go TestScrollbarDragCanceledOnBlur
- **PT-069** Press in element then release over a different element: click goes to neither unless a common ancestor handles it (browsers fire click on the common ancestor); presses never click the element released on. — DOM click; React Aria usePress
- **PT-070** Pressing, moving off the element and back on within the same press re-arms the pressed look (press visuals follow whether pointer is inside). — React Aria usePress onPressStart/End
- **PT-071** Pointer cancellation: activation is on the up event, and can be aborted by moving off before release (WCAG 2.5.2); down-event actions are limited to essential cases. — WCAG 2.5.2
- **PT-072** Text selection and native-looking dragging do not start as a side effect of a press-and-drag on non-text controls (user-select none on buttons). — React Aria usePress
- **PT-073** Modifier keys are read at the event they apply to: a release carries the modifiers of its own time, but a drag's operation (copy/move) follows the live modifier state each move. — NSDraggingInfo; mygo ui/click_count_test.go
- **PT-074** A mouse button that is released while the app is unresponsive is not lost: it uses the event's timestamp for double-click timing, not time of processing. — mygo internal/platform/clicks.go ("event's time rather than now's")
- **PT-075** Pen/touch/mouse events carry device type and pressure; mouse pressure is 0.5 while down, pen as reported; pen pressure changes with no move still emit events. — mygo ui/pointer_device_test.go
- **PT-076** Stylus eraser/barrel buttons map to secondary/middle buttons predictably. — Pointer Events buttons (manual)
- **PT-077** Dragging a window's own controls (slider thumb, scrollbar) works with the pointer far off the control axis (slider keeps tracking horizontally even when the pointer is 500 px above). — AppKit NSSlider

### Click counts, buttons and modifiers

- **PT-080** Click count uses the system double-click interval and distance (NSEvent.clickCount; GetDoubleClickTime/SM_CXDOUBLECLK; GTK settings), not a hard-coded value. — mygo internal/platform/clicks.go; NSEvent.clickCount
- **PT-081** Default when the system gives nothing: 500 ms and 5 px on each axis. — mygo internal/platform/clicks.go DefaultDoubleClick
- **PT-082** The count resets to 1 when the button differs from the last press, or the time/distance exceeds the limit. — mygo internal/platform/clicks.go
- **PT-083** Click count is per element: a click then a click on another element is not a double click, even if close in time and space. — mygo ui/click_count_test.go TestClickOnNewElementIsNotDouble, TestBackendCountPerElement
- **PT-084** Two handlers in the same focusable element count separately; the element pressed is the innermost one. — mygo ui/click_count_test.go TestBackendCountPerHandlerInFocusable
- **PT-085** A press taken by the scrollbar belongs to no element: content, bar, content in a row is not a double click. — mygo ui/click_count_test.go TestScrollbarPressStartsOver
- **PT-086** A release carries its press's count even if another button was pressed in between. — mygo ui/click_count_test.go TestReleaseCarriesPressCount
- **PT-087** Left, right and middle count independently; a right double click reports 2. — mygo ui/click_count_test.go TestHandlerClickCount
- **PT-088** Triple click and beyond keep counting (no cap at 2); consumers use count modulo or thresholds per widget. — NSEvent.clickCount
- **PT-089** Ctrl+left click on macOS is a secondary click (context menu), with Ctrl not forwarded as a Ctrl modifier to the click handler, and no left-button click is also fired. — mygo internal/darwin/surface.go:1175; HIG Contextual menus
- **PT-090** Two-finger tap / "Secondary click" trackpad setting (two-finger, bottom-right corner, bottom-left) arrives as a secondary click; the toolkit does not interpret it separately. — System Settings > Trackpad (manual)
- **PT-091** Context menu opens on mouse down for right-click on mac and win/linux on release (platform convention) and is not opened twice by down+up. — AppKit menuForEvent vs Windows WM_CONTEXTMENU
- **PT-093** Middle click is delivered as a distinct button (e.g. closes tab, autoscroll, paste on linux primary selection) and does not fire primary click handlers. — DOM auxclick; X11 PRIMARY
- **PT-094** Mouse back/forward side buttons (buttons 3 and 4) are delivered as such and map to navigation back/forward where a router exists. — mygo ui/router_back_escape_test.go; DOM mouse buttons 3/4
- **PT-095** Further buttons (5+) are reported with their button number, not folded into primary. — NSEvent.buttonNumber
- **PT-096** Force click / deep press on mac trackpad (pressure stage 2) is delivered as a distinct event (look-up, quick look); a plain click is not delayed by it. — NSEvent.pressureChange / stage
- **PT-097** Force-touch look-up (three-finger tap, force click on text) is passed to apps that implement it and ignored otherwise without a stray selection. — NSTextView quickLook (manual)
- **PT-098** Modifier-click variants (Shift, Cmd/Ctrl, Option) are reported with the click so lists and links can extend the selection or open in a new tab. — mygo ui/dragselect_test.go TestShiftPressDragExtends
- **PT-099** Cmd+click on a link whose pressed element is gone by release still delivers the release to the correct handler. — mygo ui/click_count_test.go (Command-click side panel)
- **PT-100** A key Enter/Space press on an element whose release is pending clicks it once after the release; the release's Shift is not applied to the keyboard click. — mygo ui/click_count_test.go
- **PT-101** Long-press (touch or hold) fires after a threshold (about 500 ms) without moving beyond slop; it cancels the click and any hold that moves. — mygo ui/touch_test.go TestTouchLongPress; React Aria useLongPress
- **PT-102** Long press has an accessible alternative; it is not the only way to trigger the action. — React Aria useLongPress; WCAG 2.5.1

### First click on an inactive window

- **PT-110** Clicking in a background window activates it; by default the activating click does not act on content (acceptsFirstMouse false), except for window-moving, toolbar buttons, traffic lights, and tab/sidebar items that opt in. — NSView.acceptsFirstMouse; HIG Windows
- **PT-111** Elements that act on first click: window controls, titlebar drag, toolbar buttons, segmented tabs and sidebars; elements that must not: destructive buttons, text fields (but they place the caret in many apps), list rows (select, but do not open). — AppKit conventions (manual)
- **PT-112** Mouse-down in an inactive window that is dragged (click and drag a non-active window background) moves the window or starts drag without raising when Cmd is held. — NSWindow movableByWindowBackground; Cmd-drag (manual)
- **PT-113** A first click that is swallowed also swallows its release and subsequent drag; it does not produce a stray click on mouse-up. — AppKit (manual)
- **PT-114** Context-menu and scroll events reach an inactive window without activating it (scroll over a background window scrolls it). — macOS default (manual)
- **PT-115** Hover and tooltips work in an inactive window; tooltips show for an inactive window on mac only for items that opt in (tooltips need not show). — NSToolTip (manual)
- **PT-116** Inactive windows draw controls in an inactive style (dimmed selection, grey controls) that returns on activation. — HIG Windows (manual)

### Drag thresholds and gestures

- **PT-120** A press becomes a drag only after movement beyond a threshold (about 3-5 DIPs mouse, larger for touch ~10); before that the gesture is still a click. — mygo docs/ui/drag-and-drop.md ("a few DIPs"); iOS touch slop
- **PT-121** A press that drags beyond the threshold is no click on release. — mygo ui/dragdrop_test.go
- **PT-122** A press on a control that only takes clicks inside a draggable parent drags the parent once the pointer moves, and clicks the control if it does not move; controls that take moves (text input, slider) keep them. — mygo ui/dragdrop_test.go TestDragAroundControls
- **PT-123** A drag source that declines (returns nil) keeps the button's click even with some movement. — mygo ui/dragdrop_test.go TestDragRowsNilKeepsButtonClick
- **PT-124** Escape cancels a drag: it drops nowhere, reports no "missed" event, undoes any preview, and the following release does not click. — mygo docs/ui/drag-and-drop.md; ui/dragdrop_test.go
- **PT-125** A system-cancelled drag ends no drop, reports canceled so the gesture undoes what it previewed, and a draggable goes back where it started. — mygo ui/pointer_cancel_test.go
- **PT-126** Drag-to-reorder shows a gap or insertion line while hovering, and the other rows animate out of the way; releasing in the same spot as the start does not reorder. — mygo ui/dragdrop_test.go TestListReorder
- **PT-127** Every drag-only operation has a single-pointer alternative (buttons, menu, keyboard) (WCAG 2.5.7), and path-based or multipoint gestures (pinch, swipe) have a simple alternative (2.5.1). — WCAG 2.5.7, 2.5.1
- **PT-128** Draggable that throws uses release velocity (fling) to settle on snap points; bounds clamp it; catching it mid-motion picks it up from where it is. — mygo ui/draggable_test.go
- **PT-129** Axis lock: a touch or trackpad pan keeps to the axis it first went and to the container scrolling that way (list across inside list down takes only what goes across). — mygo ui/touch_test.go TestTouchLocksAxis
- **PT-130** Slider/scrollbar/splitter drags use pointer position relative to the grab offset (the thumb does not jump to the centre on press). — AppKit NSSlider; mygo ui/draggable_test.go
- **PT-131** Drag with Alt/Option held toggles copy; the cursor badge updates live when the key changes mid-drag without a mouse move. — NSDraggingInfo.draggingSourceOperationMask (manual)
- **PT-132** Drag selection (marquee/range) over rows chooses the rows between press and pointer, and keeps working when frames are slow (moves and release between frames). — mygo ui/dragselect_test.go TestDragSelectBetweenFrames
- **PT-133** Drag selection scrolls the container when held beyond the edge, faster the farther out, and continues to choose rows even when the pressed row scrolls out of view. — mygo ui/dragselect_test.go TestDragSelectScrollsAtEdge
- **PT-134** In a list shorter than the auto-scroll zones, the drag below the middle scrolls down and above scrolls up. — mygo ui/dragselect_test.go TestDragSelectShortListScrollsTowardThePointer

### Drag and drop within and across apps

- **PT-140** The innermost element under the pointer that accepts the value's type receives the drop; a target nested in another taking other types does not block it. — mygo docs/ui/drag-and-drop.md
- **PT-141** One target takes values of several types; a reordering list or grid also takes other kinds of drops. — mygo ui/dragdrop_test.go TestDropSeveralTypes, TestListReorderTakesOtherDrops
- **PT-142** A drag image (translucent copy of the source) follows the pointer; for several items it shows a count badge; an alternative label shows beside the pointer instead of covering the target and flips away near window edges. — mygo ui/dragdrop_test.go TestListDragLabel; HIG Drag and drop
- **PT-143** RTL labels draw within their own box, not at the right of the wrap width. — mygo ui/dragdrop_test.go TestListDragLabelRTL
- **PT-144** Drop targets show feedback while a valid payload is over them (highlight or insertion line) and none for invalid; feedback is cleared on leave, cancel and drop. — HIG Drag and drop
- **PT-145** Drop feedback and acceptance are decided by the payload type before the drop, using type-only checks (not reading file contents) until drop. — NSDraggingInfo; DOM dataTransfer protected mode
- **PT-146** Drags from this app to other apps and the Finder: files (file URLs), text, images and URLs are published as OS pasteboard types; the drag image appears and the receiving app gets the data on drop (lazy file promises where the data is expensive). — NSPasteboardWriting; NSFilePromiseProvider (manual)
- **PT-147** Drags in from Finder and other apps: files, text, URLs, images are accepted with the right operation (copy, link, move) and the exact drop position. — NSDraggingDestination (manual)
- **PT-148** Dropping files on the Dock icon or the app window opens them; multiple files arrive as one event in order. — NSApplication openFiles (manual)
- **PT-149** Drag in/out works across windows of the app, and across Spaces/fullscreen with the system's edge delay; the drag session survives the main window losing focus. — NSDraggingSession (manual)
- **PT-150** Spring-loading: hovering a drag over a button/tab/folder for about 0.7-1 s activates it (tab switch, folder open); moving away cancels; it is not triggered by a drag that passes through. — HIG Drag and drop (spring-loading); NSSpringLoadingDestination
- **PT-151** Auto-scroll: a drag held near a scroll container's top/bottom/left/right edge scrolls it, faster nearer the edge, stops on leave or end, and uses a hot-zone inset (~20-40 px) not the whole container. — mygo docs/ui/drag-and-drop.md (Scrolling); NSScrollView autoscroll
- **PT-152** Auto-scroll continues when the pointer is held still (time-based tick, not only on mouse move). — NSView autoscroll timer
- **PT-153** Dragging over nested scroll areas auto-scrolls the innermost one under the pointer that can scroll in that direction. — NSScrollView
- **PT-154** A drag that ends with the window's edge release or with a drop into nowhere shows the "poof"/returns animation on mac (drag image slides back on cancel). — NSDraggingSession slideBack (manual)
- **PT-155** Undo reverts a drop (reorder, move) as a single step. — HIG Drag and drop
- **PT-156** Dropped content carries Option/Cmd modifiers to choose copy vs move vs alias per platform conventions (mac: Option copy, Cmd move); win/linux: Ctrl copy, Shift move, Alt link. — HIG; Windows Shell conventions
- **PT-157** A drag selected multiple items together when pressed on an already-selected item, and drags only the item when pressed on an unselected one. — HIG Drag and drop
- **PT-158** A grid or list that reorders as it builds applies the order before the app's drop handler runs and still reports the drop. — mygo ui/dragdrop_test.go TestGridReorder
- **PT-159** Dropping text onto a text field inserts at the drop caret; dragging text out leaves it (move) or copies it (Option); drop feedback shows a caret. — AppKit NSTextView (manual; text-field detail out of scope)
- **PT-160** Window-title proxy icon drags (document files) and similar OS drag sources work (manual). — NSWindow proxy icon

### Wheel and trackpad scrolling

- **PT-170** Trackpad and Magic Mouse scrolling (hasPreciseScrollingDeltas) uses the pixel deltas as-is; only line-based mouse wheels are multiplied by a line height (~40 DIPs, as browsers). — mygo internal/darwin/surface.go:863-875; NSEvent hasPreciseScrollingDeltas
- **PT-171** Scroll direction follows the system "natural scrolling" setting without re-inverting; the toolkit uses isDirectionInvertedFromDevice only for gestures that need it (swipe), not to flip scroll. — NSEvent.scrollingDeltaY; (manual)
- **PT-172** (later) Shift+wheel scrolls horizontally on a vertical-only wheel (win/linux, and mac treats it so for mice); precise trackpad deltas already carry x. — Chromium; mygo ui/input.go ~924-960
- **PT-173** The wheel is routed to the innermost scrollable under the pointer that can move in the delta direction, not the focused element. — CSS scroll chaining; mygo ui/zoom_test.go (scroll leaves element)
- **PT-174** Scrolling over an element whose handler leaves it goes on to the handler around it; scrolling happens only when no inner handler takes it. — mygo ui/zoom_test.go TestScrollLeftToContainer
- **PT-175** Mouse wheel notches glide over a short ease-out (about 150 ms) and notches in a row add up; trackpads follow fingers with no added smoothing. — mygo ui/wheel.go:11; Chrome smooth scrolling
- **PT-176** The wheel glide is retargeted from the current position when the app scrolls programmatically (the app's scroll takes over from the notches on their way). — mygo ui/wheel_test.go TestWheelListScrollTakesOver, TestWheelRevealTakesOver
- **PT-177** Reversing the wheel during a glide responds at once; the remaining travel does not absorb the turn. — mygo ui/wheel_test.go TestWheelReverseAtEnd
- **PT-178** Reduced motion (system setting): a wheel notch scrolls immediately without a glide, and programmatic smooth scroll becomes instant. — mygo ui/wheel_test.go TestWheelReducedMotion; prefers-reduced-motion
- **PT-179** Momentum (inertia) events, NSEvent momentumPhase != none, reach the scroll handler flagged as momentum and are not treated as a new gesture. — mygo ui/wheel_test.go TestWheelMomentumReachesInput; mygo darwin/surface.go:866
- **PT-180** Momentum stops when a finger touches the trackpad again (phase MayBegin/Began after momentum), and when content reaches an end it does not hand off to the parent. — NSEvent phases; Chromium scroll latching
- **PT-181** Scrolling uses latching: all events of one gesture (began to ended, and its momentum) go to the container that took the first one, even if the pointer moves over another during it. — Chromium scroll latching; AppKit
- **PT-182** The latch expires after the gesture ends (or after a short wheel-idle time ~100-500 ms for non-phase wheels), after which a new scroll can pick a new target under the pointer. — Chromium wheel latching timeout
- **PT-183** Scroll chaining: when the inner container is at its end in that direction and the gesture started at the end, the scroll passes to the parent; when the gesture started mid-range and arrived at the end, it is not chained within the same gesture (and momentum). — CSS overscroll-behavior; Chromium latching
- **PT-184** `overscroll-behavior: contain` on a container stops chaining to the parent; `none` also disables overscroll effects and navigation swipes. — CSS Overscroll Behavior Module
- **PT-185** Chaining uses the axis: a vertical-only inner scroller does not stop horizontal scrolls, which go to the parent. — mygo ui/touch_test.go TestTouchLocksAxis
- **PT-186** A diagonal trackpad gesture scrolls both axes in a ScrollBoth container; in single-axis containers the cross-axis part is passed to the parent or dropped. — Chromium
- **PT-187** Elastic overscroll (rubber band) on mac at both ends of a scroll container that overflows, and also on non-overflowing ones in the system default (apps opt out) ; it springs back on release and follows the proportion of dragging. — NSScrollView elasticity
- **PT-188** Overscroll is damped (content follows the finger less and less) and springs back when lifted; with momentum it bounces once and settles. — mygo ui/touch_test.go TestTouchOverscrolls; UIKit
- **PT-189** Pull-to-refresh style actions fire when overscrolled past a threshold on release only. — mygo ui/touch_test.go (pull refresh)
- **PT-190** Two-finger swipe sideways at the left/right end of content goes back/forward (when the system setting is on) only if the content did not take the scroll sideways; a swipe over content that scrolls down still goes back, over content that scrolls sideways stays a scroll. — mygo ui/wheel_test.go TestPointerScrollSwipe; darwin/surface.go:866-880; NSEvent.trackSwipeEvent
- **PT-191** Swipe back is tracked interactively (page follows fingers, completes past halfway or on velocity, springs back otherwise). — mygo ui/touch_back.go; UIKit interactivePopGesture
- **PT-192** Touch screens: a finger pans scrollable content past a slop distance; the press does not click, and a fling decays to a stop. — mygo ui/touch_test.go TestTouchPans
- **PT-193** A finger landing on a fling stops it and taps nothing, but pans once it moves past slop; flicking repeatedly keeps the content going. — mygo ui/touch_test.go TestTouchPansAfterCatchingFling
- **PT-194** A fling survives a frame too soon after the last (time accumulates rather than ending the fling). — mygo ui/touch_test.go TestTouchFlingSurvivesFrameTooSoon
- **PT-195** A touch on scrollable content presses only after a press delay without movement; a pan that starts sooner presses nothing. — mygo ui/touch_test.go TestTouchPressDelay
- **PT-196** Wheel and scroll events carry modifier keys; Ctrl/Cmd+wheel zooms where the app zooms (charts, maps, canvas), browsers' page zoom is not triggered by the toolkit unless asked. — mygo ui/zoom_test.go TestChartZoomsAndPans
- **PT-197** Scroll events delivered to an element that takes them (editor, chart) report whether they were consumed, so the container scrolls only if not. — mygo ui/wheel_test.go TestPointerScrollConsumed
- **PT-198** Scrolling does not drift: sub-pixel deltas accumulate across events instead of being rounded away each time (slow two-finger scrolls move). — NSEvent scrollingDelta (fractions)
- **PT-199** Scroll offsets are snapped to device pixels at draw time (crisp text) while keeping fractional state. — Chromium
- **PT-200** Scroll speed is linear with the system setting "Scrolling speed" for mice, with acceleration applied by the OS and not doubled by the toolkit. — System Settings > Mouse (manual)
- **PT-201** Scrolling over a non-scrollable area passes to the nearest scrollable ancestor; with none, nothing happens (no bounce) and the window does not move. — CSS scroll chaining

### Keyboard scrolling and scroll into view

- **PT-210** With nothing focused that takes the keys, Page Up/Down, Space/Shift+Space, Home/End and arrow keys scroll the container around the focus or under the pointer. — mygo docs/ui/scroll.md
- **PT-211** A focused element that takes those keys (text input, slider, list) gets them first; they only scroll when it declines. — mygo docs/ui/scroll.md; HTML key handling
- **PT-212** Page step is about 87.5-90% of the viewport (keeps overlap of context); arrow step is about 40-50 DIPs; Home/End go to the extremes. — Chromium scroll amounts
- **PT-213** Cmd+Up/Down jump to start and end on mac; Fn+arrows give Page and Home/End on laptops. — macOS key bindings
- **PT-214** Keyboard scrolls animate (short glide) unless reduced motion; repeated keys accumulate. — Chromium keyboard smooth scroll
- **PT-215** Tab-focusing an element scrolls it into view in all scroll ancestors, minimally (nearest edge), and not at all if already visible. — mygo ui/scroll_test.go TestTabScrollsTheFocusIntoView; CSS scrollIntoView nearest
- **PT-216** ScrollIntoView works through nested containers (inner first, then outer) and respects alignment options (start/center/end/nearest). — mygo ui/scroll_test.go TestScrollIntoViewNested, TestScrollIntoViewAlign
- **PT-217** Smooth scroll into view animates in nested containers and sideways, snaps when reduced motion is on, and can be retargeted. — mygo ui/scroll_test.go TestScrollIntoViewSmooth*
- **PT-218** Scroll-into-view accounts for sticky headers and scroll padding (scroll-padding-top) so the target does not end under a sticky element. — CSS scroll-padding
- **PT-219** ScrollToEnd/follow-the-end: a log follows new content only if the user was at the end, and stops following when the user scrolls up. — mygo ui/scroll_test.go TestTrackScrollFollowsTheEnd
- **PT-220** Scroll position is kept per container by identity (key/place) across rebuilds and view navigation, and restored when going back. — mygo docs/ui/scroll.md (Keeping the offset)
- **PT-221** Scroll anchoring: when content above the viewport changes size (images load, rows inserted above), the visible content does not jump; no anchoring when the user is at the top or scroll offset is 0, and an anchor-opt-out exists. — CSS Scroll Anchoring (overflow-anchor)
- **PT-222** List virtualisation preserves the scroll position when rows above are measured after building (estimated vs measured heights). — mygo ui/list_hold_test.go; ui/wheel.go (comment on List measuring)
- **PT-223** Position sticky: sticky headers hold at the edge, are pushed out by the next, and are hit-tested where they show. — mygo docs/ui/scroll.md Sticky; CSS sticky
- **PT-224** Scrollable regions are keyboard reachable (focusable when they overflow and have no focusable children) so keyboard-only users can scroll. — WCAG 2.1.1; Chromium 130 keyboard-focusable scrollers
- **PT-225** Anchor/fragment links and find-in-page scroll the match into view, centred when far and nearest when close. — CSS; browsers
- **PT-226** Scroll position clamps when the content shrinks, with no leftover blank space beyond the end. — AppKit
- **PT-227** Programmatic scroll interrupts a user scroll's glide and vice versa: the user scrolling stops an animated ScrollTo. — mygo docs/ui/scroll.md ScrollTo

### Scrollbars

- **PT-230** Scrollbar style follows the system setting "Show scroll bars: Automatically (by mouse/trackpad), When scrolling, Always": overlay bars with a trackpad, legacy always-visible with a mouse; reacts to the setting and to device changes live. — NSScroller.preferredScrollerStyle; mygo ui/element.go:1136-1163
- **PT-231** Overlay bars fade in on scroll, on hover over the bar zone (thickening on pointer near), and fade out after ~0.5-1 s; they stay while dragged. — NSScroller overlay; mygo ui/scrollbars_test.go
- **PT-232** Legacy (always) bars take layout space, and the content width shrinks by the bar's width; overlay bars take no space and draw over the content. — NSScroller.scrollerStyle
- **PT-233** Bars are shown only while the content overflows; no bar and no track for fits. KeepScrollbars shows them with the pointer away; Scrollbars(false) hides them. — mygo ui/scrollbars_test.go TestKeepScrollbars
- **PT-234** A hidden bar takes no press: a press on its track before the pointer showed it (first click into window) goes to the content under it; once the bar shows, a press pages. — mygo ui/click_count_test.go TestHiddenScrollbarPassesPress
- **PT-235** Hiding bars preserves scrolling, content input, keyboard and accessibility reveal; the hidden bar's active drag is cancelled with no content click. — mygo ui/scrollbars_test.go TestScrollbarsHiddenPreservesScrollingAndContentInput, TestScrollbarsHiddenCancelsActiveDragWithoutContentClick
- **PT-236** Scrollbar policy does not inherit to or hide neighbours; leaving it out reverts to default without relayout. — mygo ui/scrollbars_test.go TestScrollbarsPolicyDoesNotInheritAndDoesNotHideNeighbor
- **PT-237** Style changes (colours, thumb widths) only change indicator pixels, not layout. — mygo ui/scrollbars_test.go TestScrollbarsPolicyChangesOnlyIndicatorPixels
- **PT-238** Click on the track: "Jump to the next page" (default) scrolls one page toward the click and repeats while held; "Jump to the spot that's clicked" sets the thumb's centre at the click. The setting is read from the system (AppleScrollerPagingBehavior). — System Settings > Appearance; NSScroller
- **PT-239** Option+click on the track inverts the setting (page vs jump to spot). — AppKit NSScroller; (manual)
- **PT-240** Holding on the track repeats paging until the thumb reaches the pointer, then stops; the page step is ~viewport minus overlap. — NSScroller; Windows
- **PT-241** (later) Arrow buttons (when shown, win/linux) scroll by a line and repeat while held after a delay (~400-500 ms then ~50 ms). — Windows scrollbar conventions
- **PT-242** Thumb drag follows the pointer proportionally; the pointer may stray perpendicular far away without losing the drag (win: snaps back if beyond ~200 px, manual); the thumb does not jump on press. — NSScroller; Windows (manual)
- **PT-243** Minimum thumb length (~20-30 DIPs; Chromium 28 px) even for huge content; the thumb range stays consistent when it is clamped (offset-to-thumb mapping uses the reduced track). — Chromium; NSScroller
- **PT-244** Thumb size is proportional to viewport/content; it updates as content grows without jumping the offset. — NSScroller knobProportion
- **PT-245** Bars of nested containers are independently hit-testable and do not steal events from each other at corners; the corner (both bars) draws a corner piece. — Chromium scrollbar corner
- **PT-246** Horizontal bar shows and works in ScrollBoth containers; axes appear and disappear as content fits without layout loops. — mygo ui/scrollbar_axes_test.go
- **PT-247** Scrollbar axes are stable during a drag: the axis being dragged does not vanish if the content changes; changes finish after. — mygo ui/scrollbar_axes_test.go TestScrollbarAxesDuringDrag
- **PT-248** A scrollbar press counts as no element for click counting and does not move focus. — mygo ui/click_count_test.go
- **PT-249** Scrollbars in RTL layouts sit at the left on RTL for vertical bars, and horizontal scroll starts at the right, with 0 as the start. — mygo docs/ui/scroll.md (RTL)
- **PT-250** Scrollbar thumb colours differ for hover and active; square thumbs fill their bar's corners; a bar-width thumb changes colour instead of growing. — mygo ui/scrollbars_test.go TestScrollbarStyleSquare
- **PT-251** Scroll bars show on hover only where the pointer is on the container (not the whole window), and VoiceOver/accessibility exposes them as scroll bars with values. — NSScroller accessibility; mygo ui/access_test.go
- **PT-252** Scrollbars are drawn in a cached layer without going stale as content moves. — mygo ui/scrollbars_test.go TestScrollbarInCachedLayer
- **PT-253** Live resize and sheet transitions keep the bars at the right place with no flash. — AppKit (manual)

### Zoom, pinch, rotate, smart zoom

- **PT-260** Pinch (magnify event) zooms the element under the pointer about the pointer position, with the pointer point fixed. — NSEvent.magnification; mygo ui/zoom.go
- **PT-261** Pinch is delivered to the element that takes it; if none takes it, it is left to the container (a pinch that zooms by 1 comes to no element). — mygo ui/zoom_test.go TestZoomLeftToContainer
- **PT-262** (later) Ctrl+wheel on win/linux (browsers) delivers the same zoom event as the mac pinch (ctrlKey wheel), with a smooth factor. — Chromium wheel ctrlKey pinch
- **PT-263** Cmd/Ctrl+plus/minus/0 zoom whole-window content where the app supports it; hit testing, IME positions, accessibility frames and menus use the zoomed coordinates. — mygo ui/zoom_test.go TestZoomTellsTheWindowsCoordinates
- **PT-264** Zoomed content is rendered at screen resolution times the zoom (sharp text), not by scaling a bitmap. — mygo ui/zoom_test.go TestZoomDrawsAtTheScreensResolutionTimesTheZoom
- **PT-265** Zoom is clamped to a min/max, and the pinch has no rubber-band beyond it unless the app implements it. — Preview/Maps behaviour
- **PT-266** Smart zoom (two-finger double tap) toggles between fit and the content's natural size under the pointer, animated; it is delivered as a distinct event (NSEvent.smartMagnify). — NSEvent.smartMagnify (manual)
- **PT-267** Rotate gesture (rotation delta in degrees) is delivered with a position where the app implements it, with cumulative angle over the gesture and optional snap at 0/90 degrees. — NSEvent.rotation (manual)
- **PT-268** Gesture phases (began, changed, ended, cancelled) are delivered, and a cancelled gesture restores the state before it. — NSEvent.phase
- **PT-269** Pinch and rotate can run together (simultaneous) when the app wants. — NSMagnificationGestureRecognizer (manual)
- **PT-270** A pinch over a chart or map does not also scroll the page or zoom the browser's page; a touchpad's scroll pans it. — mygo ui/zoom_test.go TestChartZoomsAndPans
- **PT-271** Three-finger swipes, Mission Control, App Exposé, Launchpad and edge swipes are not intercepted. — HIG Trackpad gestures; (manual)
- **PT-272** Three-finger drag (accessibility) behaves as a normal mouse drag. — System Settings > Accessibility > Pointer Control (manual)
- **PT-273** Standard gestures are never the only way: pinch, rotate, swipe each have buttons/menus/keys. — WCAG 2.5.1; HIG Trackpad gestures

### Pointer position stability

- **PT-280** On layout change, the hover and press targets update to what is now under the pointer (and the press still belongs to the original element). — Chromium; mygo ui/click_count_test.go
- **PT-281** A click that moves another element under the pointer does not make the next click a double click. — mygo ui/click_count_test.go TestClickOnNewElementIsNotDouble
- **PT-282** Layout shift under the pointer: a button that moves between mouse-down and mouse-up (late loaded content) is clicked only if the press and release hit it; no accidental click on the replacement. — mygo ui/click_count_test.go; CLS general
- **PT-283** Programmatic scroll or window resize keeps the position of the pointer fixed on screen; the toolkit does not warp it. — AppKit
- **PT-284** The pointer's position is known on window show, before the first move (queried from the system), so hover and cursor are right at once. — NSWindow.mouseLocationOutsideOfEventStream
- **PT-285** Pointer lock / raw delta mode for sliders or canvases (infinite drag): hide cursor, report deltas, restore position after. — Pointer Lock API; CGAssociateMouseAndMouseCursorPosition (manual)
- **PT-286** Mouse positions are not clamped at the window edge in a drag so deltas continue beyond it. — AppKit

### Tooltips and hover intent

- **PT-290** A tooltip shows after the pointer rests on the element for the delay (default 0.6 s); moving within the element does not restart the delay beyond a small tolerance. — mygo ui/tooltip.go:13; docs/ui/tooltip.md
- **PT-291** Delay is theme-configurable; negative shows at once; 0 means default. — mygo docs/ui/tooltip.md (The delay)
- **PT-292** Warm-up: within the warm window (two thirds of the delay, 0.4 s by default) after a tip hid, the next tip shows at once; beyond that the normal delay. — mygo ui/tooltip.go:14,261; ui/tooltip_test.go TestTooltipDelay
- **PT-293** Cool-down: after the warm window passes with no tip, the delay is back to the full delay. — mygo ui/tooltip_test.go TestTooltipDelay
- **PT-294** Keyboard focus coming from the keyboard (not from the pointer) shows the tip at once; focus given by a click does not. — mygo docs/ui/tooltip.md; ui/tooltip_test.go TestTooltipFocus
- **PT-295** A tip hides on pointer leave, press, click, Escape, scroll, window deactivate and keypress; after press/click it does not return until the pointer leaves and comes back or the focus does. — mygo docs/ui/tooltip.md; WCAG 1.4.13 dismissable
- **PT-296** The tip stays while the pointer is over the tip itself (hoverable) when the tip is interactive; plain tips take no pointer and are not hoverable. — WCAG 1.4.13; mygo ui/tooltip_test.go
- **PT-297** The tip is persistent: it stays until dismissed, hover or focus is removed, or it is no longer valid (WCAG 1.4.13). — WCAG 1.4.13
- **PT-298** The tip positions by the element, not the pointer: above and centred, flipping below when there is no room above, shifted to stay inside the window horizontally; it never covers the element. — mygo ui/tooltip_test.go TestTooltipAnchored
- **PT-299** Only one tip shows at a time; for nested elements the innermost with a tip wins. — mygo ui/tooltip_test.go TestTooltipInnermost
- **PT-300** A tip hides as a menu or popover its button opens opens (however it opens), stays hidden while it shows and after it closes until pointer and focus leave. — mygo ui/tooltip_test.go TestTooltipHidesWithMenu, ...ByKeys
- **PT-301** Menu item tooltips: native menus use the system's; a drawn menu shows it as the pointer or key highlight rests on the item. — mygo ui/menutooltip_test.go
- **PT-302** A pointer taking over from keys in a menu moves the focus to the pointer's item and stops showing the former item's tip. — mygo ui/menutooltip_test.go TestMenuKeysThenPointer
- **PT-303** Disabled elements show no tip by default; elements that explain unavailability keep their tip when pressed or clicked. — mygo docs/ui/tooltip.md
- **PT-304** Tips of truncated text show only while it is truncated. — mygo docs/ui/tooltip.md (Truncated)
- **PT-305** Tips are exposed to assistive technology as the description of their element (not announced twice for label-equal text). — WAI-ARIA tooltip; mygo docs/ui/tooltip.md
- **PT-306** Tips do not show during a drag, scroll, or while another button is held. — Chromium; AppKit
- **PT-307** Hover intent for flyouts uses a short open delay and a longer close delay, with a safe-triangle; hover cards use ~0.5-0.7 s open and ~0.3 s close. — mygo ui/popovermenu_aim_test.go; Radix HoverCard
- **PT-308** Hover-open content closes on Escape without moving the pointer, and returns only after the pointer leaves and reenters. — WCAG 1.4.13

### Platform and accessibility notes

- **PT-320** Respect "Reduce motion" for scroll glides, momentum and spring-loading animations. — prefers-reduced-motion; NSWorkspace.accessibilityDisplayShouldReduceMotion
- **PT-321** Respect Accessibility > Pointer Control: spring-loading delay, click-and-drag with trackpad, and the double-click speed. — System Settings (manual)
- **PT-322** Respect the system "Double-click speed" and "Spring-loading delay" slider changes live (without restart). — System Settings > Mouse/Accessibility (manual)
- **PT-323** Increase-contrast and larger cursor settings do not break hit areas. — Accessibility settings (manual)
- **PT-324** VoiceOver: scroll areas expose the scroll bars and respond to VoiceOver scroll gestures (VO+Shift+arrows), and the focused element scrolls into view. — NSAccessibility scroll area; mygo ui/access_test.go (manual)
- **PT-325** Switch Control and Voice Control click targets are actionable with the system's synthetic clicks and press at the centre of the element's visible region. — Accessibility (manual)
- **PT-326** The automation Click with a rejected hit (element not visible, covered) sends no input and reports the miss. — mygo ui/tester_click_test.go
- **PT-327** Synthetic click on an element reaches the same element the real click at its centre reaches (including right click menus). — mygo ui/tester_click_test.go
- **PT-328** (later) win/linux: Wheel scroll lines per notch follow the system setting (SPI_GETWHEELSCROLLLINES, default 3; GTK), and WM_MOUSEHWHEEL gives horizontal wheels. — Windows API
- **PT-329** (later) win/linux: Precision Touchpad gives pixel deltas and inertia from the OS; legacy touchpads give line deltas that must not be multiplied again. — Windows Precision Touchpad
- **PT-330** (later) win: Swipe from the edge (touch) and Alt+Left/Right go back/forward; Linux uses the mouse buttons 8/9 (X11). — platform conventions
- **PT-331** (later) linux: middle-click paste of PRIMARY selection at the pointer; the selection does not overwrite the clipboard. — X11
- **PT-332** (later) win/linux: Scrollbars always visible by default (classic), overlay with Windows "Automatically hide scroll bars in Windows". — Windows 11 setting

## Accessibility tree and assistive technology

Testable behaviours a desktop toolkit must meet so VoiceOver (primary, NSAccessibility) and, secondarily, Narrator/NVDA (UIA) and Orca (ATK) treat its windows like native or browser UI. Sources: MyGo docs/ui/accessibility.md and tests (`mygo`), egui_kittest/egui docs, GPUI accessibility guide, AccessKit, WAI-ARIA 1.2 / Core-AAM, WCAG 2.2, Apple NSAccessibility.

### Names

- **AX-001** Every focusable or clickable node has a non-empty accessible name; icon-only buttons take it from an explicit label. — egui_kittest check_accessibility; MyGo docs "Names"; WCAG 4.1.2
- **AX-002** A button, link, tab, menu item or heading with visible text is named by that text with no extra label needed. — MyGo accessibility.md "Names"; accname 1.2
- **AX-003** An input with a separate visible caption is named by that caption via a labelled-by relation, and clicking the caption focuses the input. — egui `labelled_by`; MyGo `LabelledBy`
- **AX-004** A form field's visible label names its control automatically when built through the toolkit's field helper. — MyGo form.md
- **AX-005** The accessible name contains the visible label text verbatim (Voice Control "click Save" works); a longer name starts with or includes the visible text. — WCAG 2.5.3 Label in Name
- **AX-006** Names are the stored name, never a debug identifier like `save_button`; a test fails on names matching an id/snake_case pattern. — GPUI guide (`aria_label`: "Save", not "save_button")
- **AX-007** A name is not duplicated in the node's value or description unnecessarily (VoiceOver would read it twice). — NSAccessibility practice
- **AX-008** Text that is inert, fading out, or hidden from AT contributes nothing to the name of the element around it. — MyGo access_inert_test, accesshidden_test; accname step 2A
- **AX-009** A name computed from content concatenates only the children's text, skipping children that are themselves hidden, with single spaces between parts. — accname 1.2; MyGo TestAccessHiddenInline
- **AX-010** A container with a label but containing a name-from-content child (e.g. a column header holding a sort button) is named by its text without losing the child's own node. — MyGo TestColumnHeaderShowsItsChildren, TestRowHeaderKeepsChildren
- **AX-011** A name changes only when the visible text changes; a counter inside a button changes the value or name of the same node, not its identity. — GPUI guide ("Save" with changing counter)
- **AX-012** Two controls with the same name in the same context (e.g. several "Delete" buttons) are disambiguated by a labelled-by/description naming their row, or by the row's group name. — WCAG 2.4.6; Accessibility Inspector audit
- **AX-013** Localized visible strings and accessible names come from the same source so the language never differs. — WCAG 3.1.1 (cross-ref i18n agent)
- **AX-014** Placeholder text is exposed as the placeholder attribute, not as the name, and a field with only a placeholder is flagged by the harness as unnamed. — MyGo AccessNode.Placeholder; WCAG 3.3.2

### Roles

- **AX-015** Each built-in widget maps to the correct native role: button=AXButton, link=AXLink, checkbox=AXCheckBox, switch=AXSwitch (macOS 15 AXSwitch or AXCheckBox with subrole), radio=AXRadioButton, slider=AXSlider, text field=AXTextField, text area=AXTextArea, combo box=AXComboBox, popup button=AXPopUpButton, tab=AXRadioButton with tab-group parent, progress=AXProgressIndicator, meter=AXLevelIndicator, stepper=AXIncrementor. — MyGo role mapping; Core-AAM; win/linux: UIA ControlType / ATK role equivalents
- **AX-016** A custom-drawn element can be given an explicit role override and it reaches the platform (e.g. a Box as a switch with a label). — MyGo TestRole
- **AX-017** Elements with no explicit role infer one from behaviour: clickable+focusable is a button, a scroller is a scroll area, a labelled or focusable element is a group, text is static text. — MyGo access.go Role docs
- **AX-018** A "none/presentation" role removes the node but keeps its children in the tree. — MyGo RoleNone; ARIA `presentation`
- **AX-019** The window root has the window role and content under it; dialogs, alert dialogs, popovers and menus are children of the window (or separate windows) with their own roles. — MyGo TestAccessibilityOfOverlays
- **AX-020** A modal dialog node contains its buttons as descendants (parent chain reaches the dialog). — MyGo TestAccessibilityOfOverlays
- **AX-021** Menu and menu bar items use menu/menubar/menuitem/menuitemcheckbox/menuitemradio roles; native menus use NSMenu, drawn menus use AXMenu. — MyGo accessibility.md "Roles"
- **AX-022** Role description overrides (carousel/slide) reach AXRoleDescription (win: LocalizedControlType, linux: roledescription). — MyGo TestRoleDescriptionControlsPopupSort; ARIA aria-roledescription
- **AX-023** Only roles from the platform-mappable set are emitted; an unmapped role falls back to generic group, never to an invalid value. — harness check; Core-AAM
- **AX-024** Heading nodes carry a level 1-6; a heading without a level is flagged. — MyGo `Level`; WCAG 1.3.1
- **AX-025** Heading levels do not skip downwards by more than one inside a window (manual review lint, warning). — WCAG 1.3.1 best practice

### Descriptions, hints and tooltips

- **AX-026** A help text/description is exposed separately from the name (AXHelp; win: FullDescription; linux: description) and read after name and value. — MyGo "Descriptions and errors"
- **AX-027** A tooltip's text is exposed as the description of its trigger (not as a separate node in the reading order) and only when it is not already the name. — MyGo tooltip.md; WCAG 1.3.1
- **AX-028** A described-by relation resolves to a visible or hidden node and its text is read after the control's name and value. — MyGo TestDescribedBy; ARIA aria-describedby
- **AX-029** A described-by target hidden from AT still contributes its text as the description. — MyGo "Descriptions and errors"; accname 1.2
- **AX-030** A described-by target that no longer exists in the frame is dropped silently without crashing or leaving an empty description. — MyGo tester relations tests
- **AX-031** A disabled-but-focusable control's explanatory description is read with it (e.g. "Unlock the project to delete it"). — MyGo "Unavailable, still reachable"

### States

- **AX-032** Checkbox, switch, radio and toggle report checked true/false; a partially checked box reports mixed (AXValue 2; win: ToggleState Indeterminate; linux: checked/indeterminate). — MyGo `Mixed`; ARIA aria-checked="mixed"
- **AX-033** Toggle buttons report pressed state, not checked, where the platform distinguishes them (aria-pressed). — MyGo tester_access docs
- **AX-034** Selected tab, row, option, cell or tree item reports selected (AXSelected; win: SelectionItem.IsSelected). — MyGo AccessSelected
- **AX-035** A selection shown by custom styling (underline, bold, check mark) is still exposed as selected without needing the accent paint. — MyGo "Selected, without the look"
- **AX-036** A selected cell is read as "selected" after its name on VoiceOver because VoiceOver does not announce cell selection change itself; a cell selected away from focus is announced. — MyGo accessibility.md "States"
- **AX-037** Multiselectable containers (list, grid, tree, table) set the multiselectable flag and expose the selected rows/cells collection (AXSelectedRows/AXSelectedCells). — MyGo `Multiselectable`; ARIA aria-multiselectable
- **AX-038** An expandable node reports expanded true/false (AXExpanded; win: ExpandCollapse; linux: expandable+expanded); a non-expandable node reports no expanded state at all. — ARIA aria-expanded; MyGo `Expanded`
- **AX-039** A disclosure button reports expanded and has a controls relation to the region it opens. — MyGo accessibility.md "States" (disclosure example)
- **AX-040** Disabled elements report AXEnabled=false, leave the Tab order, and cannot be pressed by AT. — MyGo `Disabled`
- **AX-041** aria-disabled-but-focusable (e.g. a submit button while the form is invalid) reports disabled, stays focusable and in Tab order, and AT press/set-value actions are refused. — MyGo `AccessDisabled`, TestAccessDisabled; APG
- **AX-042** The disabled flag propagates to all descendants of a disabled container. — MyGo access_disabled_test
- **AX-043** Read-only reports on text fields, combo boxes, checkboxes, switches, sliders, steppers, radio groups, list boxes, grids and their cells, and AT set-value/increment/decrement are refused on read-only nodes (a press is not blocked; the app decides). — MyGo TestAccessReadOnlyRoles; Core-AAM
- **AX-044** A text field that cannot be edited because it is disabled is distinct from read-only: read-only text stays focusable, selectable and copyable. — ARIA aria-readonly vs disabled
- **AX-045** A required field exposes required (AXRequired; win: IsRequiredForForm; linux: required state), not only a visible asterisk. — ARIA aria-required; WCAG 3.3.2
- **AX-046** An invalid field exposes invalid (AXInvalid; win: IsDataValidForForm=false; linux: invalid-entry) independently of any error message. — MyGo `Invalid`; ARIA aria-invalid
- **AX-047** An invalid control with an error-message relation reads the error text first, before the description; a valid control with the relation reads nothing. — MyGo TestInvalidErrorMessage; ARIA aria-errormessage
- **AX-048** The error-message element is itself discoverable (reachable in the tree) and, when it appears after submit, announced via live region/alert. — WCAG 3.3.1, 4.1.3
- **AX-049** Busy (aria-busy) is exposed on regions whose content is loading; AT waits to read until busy is cleared; a loading placeholder carries a status label. — MyGo "States"; ARIA aria-busy
- **AX-050** Current (page, step, location, date, time, item) is exposed on the active nav link/step/date (AXARIACurrent; win: AriaProperties; linux: current attribute). — MyGo `Current`; ARIA aria-current
- **AX-051** An element with no role and no label but with busy or current set still appears in the tree as a group. — MyGo accessibility.md "States"
- **AX-052** Popup indicator (menu, listbox, tree, grid, dialog) is exposed on triggers (AXPopupValue / has-popup); a trigger of a popup with no kind set is not tagged as having one. — MyGo `HasPopup`; ARIA aria-haspopup
- **AX-053** Autocomplete kind (list, inline, both) is exposed on text inputs with suggestions (AXAutocompleteValue). — MyGo TestAccessAutoComplete; ARIA aria-autocomplete
- **AX-054** Sort direction (ascending, descending, other) is exposed on the sorted column header only, and unsorted headers expose none; a header with sorting is a sort button. — MyGo `Sort`; ARIA aria-sort
- **AX-055** Orientation (vertical/horizontal) is exposed on sliders, separators, scroll bars, toolbars, tab lists and menus; a separator taller than wide defaults to vertical. — MyGo "Orientation"; ARIA aria-orientation
- **AX-056** Multiline is exposed on text areas and single-line on text fields (AXTextArea vs AXTextField). — MyGo `Multiline`
- **AX-057** Password fields are exposed as secure text fields: AXSecureTextField subrole, value is never exposed in clear, the character count only if the platform expects it. — NSAccessibility; ARIA; win: IsPassword
- **AX-058** Search fields expose the search subrole (AXSearchField). — MyGo AccessSearch
- **AX-059** State changes (checked, expanded, selected, disabled) post the corresponding notification on the same node, not a whole-tree replacement. — NSAccessibility notifications; AccessKit incremental update
- **AX-060** A state flag that is false and a state flag that is "not applicable" are distinguishable (e.g. a plain button has no checked state; an unchecked checkbox has checked=false). — AccessKit `toggled()` Option; MyGo
- **AX-061** A visually dimmed (non-interactive appearance) control that is actually interactive is not marked disabled, and one marked disabled is not painted as enabled (state and look agree). — MyGo access_disabled look test; WCAG 1.3.1

### Values and ranges

- **AX-062** Sliders, progress bars, meters and steppers expose min, max, current value and step (AXMinValue/AXMaxValue/AXValue; win: RangeValue). — MyGo TestAccessibilityTree; ARIA
- **AX-063** A slider with a human-readable value (e.g. "30 percent", "Tuesday") exposes value text in addition to the number (AXValueDescription / aria-valuetext). — ARIA aria-valuetext
- **AX-064** An indeterminate progress bar exposes no numeric value (value below min or none), not 0. — MyGo Now<Min semantics; ARIA
- **AX-065** Pop-up and select buttons expose the current choice as value while the name stays the field label. — MyGo `Value`; ARIA
- **AX-066** Text fields expose value (the full text), not the name; empty fields expose empty value plus placeholder. — MyGo AccessNode
- **AX-067** Number inputs/steppers expose the numeric value updated on each change from keyboard, AT increment/decrement, or mouse drag, without waiting for blur. — NSAccessibility; ARIA spinbutton
- **AX-068** A slider value changes during a drag post value-changed notifications throttled so VoiceOver speaks the final value, not every frame. — NSAccessibility; manual
- **AX-069** An increment action on a slider moves exactly one step (its step attribute, or a sensible default), and decrement the reverse, clamped at min/max. — MyGo TestAccessibilityTree "incrementing the slider"
- **AX-070** Date and time pickers expose a value that a screen reader can read as a date (not only per-segment numbers), and segments are individually named (day, month, year). — ARIA date picker; AX practice

### Relations

- **AX-071** Labelled-by, described-by, controls, owns, flow-to, error-message and active-descendant relations point only to node IDs present in the same frame; dangling ones are flagged. — MyGo tester_access relations; ARIA
- **AX-072** Controls relation is exposed to AT (AXLinkedUIElements; win: ControllerFor; linux: controller-for plus controlled-by on target) and lets VoiceOver jump with VO-J. — MyGo accessibility.md "States"
- **AX-073** A tab controls its tab panel and the tab panel is named after its tab. — MyGo RoleTabPanel docs; ARIA Tabs pattern
- **AX-074** Owns/children: popups drawn outside the parent's geometry that logically belong to it are linked with an owns relation or parented to the trigger so VoiceOver finds them. — ARIA aria-owns; AX practice
- **AX-075** Where reading order differs from visual order, the flow-to relation is exposed so screen readers can follow the intended order (win: FlowsTo; linux: flows-to). (manual) — ARIA aria-flowto
- **AX-076** Active-descendant: a combobox or list that keeps keyboard focus points at the highlighted option and the AT focus reports that option as focused. — MyGo `ActiveDescendant`; ARIA aria-activedescendant
- **AX-077** Active-descendant changes post a focus/selection-changed notification so VoiceOver reads the new option while keyboard focus stays on the input. — ARIA; NSAccessibility
- **AX-078** Relations survive across frames by node ID; if either endpoint is recreated with a new ID the relation is re-established in the same frame. — GPUI guide stable IDs

### Structure

- **AX-079** A window exposes at most one main landmark, at most one banner and one contentinfo; the harness flags duplicates. — MyGo RoleMain/Banner/ContentInfo docs; ARIA landmarks
- **AX-080** Region and form landmarks exist only when labelled; unlabelled, they are plain groups. — MyGo TestRegionSeparatorRowHeader; ARIA
- **AX-081** Multiple landmarks of the same role (navigation, complementary, region, search) each have a unique name. — ARIA landmarks guidance; WCAG 2.4.1
- **AX-082** Landmarks (main, navigation, search, banner, complementary, contentinfo, form, region) are listed in the VoiceOver rotor and jumpable. — MyGo landmarks table (manual)
- **AX-083** Navigation (breadcrumbs, nav bars, sidebars of links) use navigation role with a label. — MyGo RoleNavigation
- **AX-084** Groups of related controls (radio groups, toolbars, segmented controls) use group/radio-group/toolbar with a name so members are read with the group name on entry. — ARIA; NSAccessibility AXRadioGroup
- **AX-085** Separators are exposed as separators (AXSplitter), not as empty groups or unnamed elements; a purely decorative divider is hidden. — MyGo RoleSeparator; ARIA
- **AX-086** Articles (feed posts, comments) are exposed with a name and allow stepping from one to the next. — MyGo RoleArticle
- **AX-087** Deletion and insertion content is exposed as such (diff lines, struck prices). — MyGo TestDeletionInsertion
- **AX-088** Static text paragraphs are exposed as static text nodes inside their container; adjacent runs of styled text in one paragraph merge into one text node (VoiceOver reads a sentence, not each span). — MyGo "sentence with a link reads as one text"; AX practice
- **AX-089** Lists expose role list/AXList, rows list items, with the item count even when only part is built. — MyGo "Lists and tables"
- **AX-090** Each list item exposes position-in-set and set-size ("3 of 50"); when items are virtualized the app can supply the real values and these win over the built count. — MyGo TestAccessPositionInSet; ARIA aria-posinset/setsize
- **AX-091** Position-in-set values are 1-based, and a value of 0 or less is treated as not given. — MyGo PositionInSet docs
- **AX-092** Trees expose level (1-based), expanded state for items with children, and position-in-set among siblings even when laid out flat. — MyGo Place in a set; ARIA tree
- **AX-093** Tree items with children are marked expandable even while collapsed, and leaves are not. — MyGo Expandable flag
- **AX-094** Tables expose row count and column count (including header rows), and each row/cell exposes its 1-based row/column index when not all rows are built. — MyGo "Grids"; ARIA aria-rowcount/colcount/rowindex/colindex
- **AX-095** Cells covering several rows/columns expose row-span/col-span; the next cell in a row after a spanning one is in the following column. — MyGo TestAccessGridSpans
- **AX-096** Column headers and row headers are exposed with the header role and associated to their cells (win: TableItem headers; linux: column/row headers; macOS: AXColumnHeaderUIElements). — MyGo TestTableRowHeaders; Core-AAM
- **AX-097** In a grid, rows contain cells directly (an unroled wrapper between them is dropped) so the row/cell structure is valid. — MyGo "Grids"
- **AX-098** Grid versus table: cells in a focusable grid are focusable and navigated with arrows; plain tables are read-only and their cells need not be focusable. — MyGo RoleGrid vs RoleTable
- **AX-099** A table without headers, or a header without a name, is flagged. — Accessibility Inspector; WCAG 1.3.1
- **AX-100** A tree grid combines tree and grid: rows expose level and expanded plus row/column indices. — MyGo RoleTreeGrid
- **AX-101** Tab lists expose tab count and selected tab; tab panels expose their name. — ARIA Tabs; MyGo TestTesterAccessTabPanel
- **AX-102** Scroll areas expose AXScrollArea with vertical/horizontal scrollbar children and value (position) so VoiceOver can report "scroll bar, 30 percent". — NSAccessibility; MyGo scroll role
- **AX-103** Split views expose a splitter with value (position) and orientation, and increment/decrement moves it. — AXSplitter; ARIA separator focusable

### Text fields

- **AX-104** A text field exposes its full value, selected range (start, length) and insertion point so VoiceOver can read the caret position and selection. — MyGo SelStart/SelEnd; NSAccessibility AXSelectedTextRange
- **AX-105** Selection offsets are in UTF-16 units (macOS NSRange) and convert correctly for emoji and combining characters; in runes for AccessKit; round-trip test on "a😀é". — MyGo access_lines_test UTF-16 note
- **AX-106** AX range-for-line, line-for-index and string-for-range work, including a trailing empty line after a final line feed and an empty text with one line. — MyGo TestAccessLines
- **AX-107** Bounds-for-range (AXBoundsForRange) returns the screen rectangle of the glyphs (per-line boxes union for multi-line ranges, wrapped lines included) so VoiceOver's cursor highlight and magnifiers sit on the right text. — MyGo TestAccessRangeBounds; WCAG 1.4.4/zoom
- **AX-108** Range bounds for a collapsed range (caret) return the caret rect, not the field rect, on the right line. — MyGo RangeBounds caret case
- **AX-109** Where a field gives no line boxes (virtualised or off-screen lines) range bounds fall back to the field bounds, never to zero or garbage. — MyGo RangeBounds fallback
- **AX-110** Collapsed regions (folded code, a diff's unchanged-lines separator) map every contained line to the one box. — MyGo TestAccessRangeBoundsCollapsed
- **AX-111** Character, word, line, sentence and paragraph boundary queries (AXRangeForPosition, AXNextTextMarker/ranges, AXStyleRangeForIndex) follow Unicode segmentation (grapheme clusters, word boundaries), so VO-Left/Right and VO-Option moves read the right unit. — NSAccessibility; UAX 29; MyGo granularity
- **AX-112** When the caret or selection moves, the toolkit posts selected-text-changed with change type (move/extend), direction and granularity (character, word, line, document) so VoiceOver reads the correct unit. — MyGo TestSelectionChange
- **AX-113** Shift-extended selection posts extend; shrinking back to a caret posts move; a click posts discontiguous move with unknown granularity. — MyGo TestSelectionChange
- **AX-114** Home/End post line-boundary moves, Cmd-Up/Down document-boundary moves. — MyGo TestSelectionChange
- **AX-115** Rich text exposes attributed runs (font family, size, weight, italic, underline, strikethrough, colour, background, link, heading) via AXAttributedStringForRange; win: UIA Text pattern attributes. — MyGo AccessTextRun; "Formats of text"
- **AX-116** Plain text fields expose no runs and AT falls back to the default font; runs not covering a rune use the default. — MyGo TextRuns docs
- **AX-117** AT can set the selection (AXSelectedTextRange) and the toolkit moves its real selection, including focusing the field. — MyGo AccessSelectText
- **AX-118** AT insertion (AXSelectedText write, AXInsertText) replaces the selection or inserts at the caret exactly as typing, and undo treats it as one edit. — MyGo TestAccessibilityTree; AX
- **AX-119** AT set-value (AXValue write) replaces the whole value, moves the caret to the end, and focuses the field; refused if read-only or disabled. — MyGo set-value test; Core-AAM
- **AX-120** A custom text input client (not the stock text field) can still expose and accept AT edits through the same interface. — MyGo TestAccessibilityEditsCustomTextInputClient
- **AX-121** During IME composition the marked text is exposed to AT, and the composed-away text is not announced as typed. — MyGo TestInputMethodContext; NSTextInputClient
- **AX-122** Typing in a secure field announces nothing readable (bullets only per platform convention); value-changed never leaks plaintext. — NSAccessibility
- **AX-123** Character count/line count and "visible character range" (AXVisibleCharacterRange) are exposed for text areas so VO can navigate by page and report position. — NSAccessibility
- **AX-124** Spell-check misspelling ranges are exposed (AXMisspelled attribute) when a spell checker is active. — NSAccessibility AXMisspelledTextAttribute (manual)

### Actions

- **AX-125** Press (AXPress) clicks the element as the pointer would, including focusing it only if focusable. — MyGo "Pressing an option"; TestRole
- **AX-126** Focus action moves keyboard focus to the element and the keyboard focus indicator follows. — MyGo AccessFocus
- **AX-127** Increment/decrement actions are offered only on sliders, steppers and spin-like controls and move one step. — MyGo ActionIncrement
- **AX-128** Set-value is offered only on text fields, sliders and similar value-editable roles, never on buttons. — Core-AAM; MyGo ActionSetValue
- **AX-129** Scroll-into-view scrolls all ancestor scroll containers to reveal the node and, for virtualized lists, builds the row first and then scrolls to it, even a row not built in the next frame. — MyGo TestAccessibilityScrollsToARowNoLongerBuilt; AXScrollToVisible
- **AX-130** Expand and collapse actions are offered on tree items with children and disclosure triggers, and pressing a tree item selects (not toggles) it. — MyGo ActionExpand
- **AX-131** Show-menu action (AXShowMenu) opens a control's popup menu or context menu; popup buttons map press to it. — MyGo HasPopup; NSAccessibility
- **AX-132** Context menu is reachable via AXShowMenu on any element that has a context menu, not only via right click. — NSAccessibility; WCAG 2.1.1
- **AX-133** Cancel and confirm actions (AXCancel, AXConfirm) dismiss dialogs/popups or accept fields where meaningful. — NSAccessibility
- **AX-134** Actions are listed per node accurately: a node with no handler offers no press action (no phantom "Press"). — AccessKit Actions bitset; MyGo
- **AX-135** Actions against an unknown or stale node ID are ignored safely, not crashes, and an action against an AT-hidden node is refused. — MyGo accesshidden_test ("cannot act on what it does not see")
- **AX-136** Custom named actions (e.g. "Delete", "Reply") are exposed as AXCustomActions on rows/items with swipe or hover-only controls, and invoking them runs the same code as the visible control. — NSAccessibility custom actions; WCAG 2.5.1; win: UIA custom pattern
- **AX-137** Hover-only controls remain in the tree (pointer-transparent but AT-pressable) so VoiceOver and Voice Control can reach them without hovering. — MyGo IgnoreInput; WCAG 2.1.1
- **AX-138** AT focus and AT actions cannot reach inert or pointer-ignored subtrees except where the toolkit deliberately keeps them pressable (IgnoreInput keeps press, drops focus). — MyGo "Out of the pointer's way"
- **AX-139** Drag-and-drop has an AT-triggerable alternative (move up/down actions, drop targets named) so it is not pointer-only. — WCAG 2.5.7; NSAccessibility AXDropEffects

### Focus tracking

- **AX-140** The AT focus (AXFocusedUIElement) always equals the keyboard-focused element and changes within the same frame as keyboard focus. — MyGo tree Focus; WCAG 2.4.3
- **AX-141** Focus change posts AXFocusedUIElementChanged exactly once per change, not on every frame the element is focused. — NSAccessibility; GPUI stable IDs
- **AX-142** When the window gains focus, AT focus is the element that had keyboard focus (or the first), and a "window focused" notification is posted. — NSAccessibility
- **AX-143** When a modal opens, focus moves into it (first control or the dialog), the dialog title/name is read, and on close focus returns to the invoking control. — WCAG 2.4.3; APG dialog
- **AX-144** Removing the focused element from the tree moves focus to a sensible node (parent or neighbour), never leaves AT focus on a dead ID. — AccessKit focus semantics; harness check
- **AX-145** Programmatic focus changes (open palette, new field after validation error) are reflected in AT focus and announced. — WCAG 3.2.2, 4.1.3
- **AX-146** Focus inside a virtualized list that scrolls the focused row out of view keeps AT focus on that logical item, or moves it deliberately. — MyGo list focus; AX practice
- **AX-147** A list that selects on focus gives AT focus to the selected row; Up/Down are read as they move the selection. — MyGo "Lists and tables"
- **AX-148** AT focus on an offscreen node is never reported with bounds outside the window without the offscreen flag. — MyGo Offscreen state

### Live regions and announcements

- **AX-149** A programmatic announce(text) is read once by VoiceOver (NSAccessibilityAnnouncementRequested), politely, after current speech; win: live-region/notification event; linux: announcement signal. — MyGo `c.Announce`; Apple AX announcement
- **AX-150** An announcement made in a frame is spoken exactly once, not repeated while the UI keeps drawing. — MyGo TestTesterAnnounceAndStatus
- **AX-151** Reading the accessibility tree between frames neither swallows nor repeats a queued announcement. — MyGo TestTesterAccessKeepsAnnouncements
- **AX-152** Announcements queued before AT attached are not replayed once it attaches. — MyGo TestTesterStatusBeforeScreenReader
- **AX-153** Announcements without any screen reader running are returned or ignored without cost (no frames described when AT is off). — MyGo "pay nothing"; TestTesterAnnouncementsWithoutScreenReader
- **AX-154** A status (polite) region reads its whole text when it changes, once, and nothing when it first appears, is unchanged or is emptied. — MyGo TestStatusLiveRegion; ARIA role=status (atomic)
- **AX-155** A log region reads only the newly added items, in order, once the log has been shown; content present at first show is not read. — MyGo TestLiveRegions; ARIA role=log
- **AX-156** Rows added to a log are told apart by stable keys, so reordering or inserting earlier rows does not re-announce old ones. — MyGo "Keyed rows keep what a log showed apart"
- **AX-157** An alert (assertive) reads its text at once, interrupting, when it appears and whenever its text changes, and not again if unchanged. — MyGo TestLiveRegions; role=alert; win: assertive LiveSetting
- **AX-158** A timer region reads nothing by itself (changes are not announced) but is readable on demand. — MyGo RoleTimer; ARIA timer
- **AX-159** A live region nested inside another live region or an alert is read as part of the outer one, not twice. — MyGo TestStatusLiveRegion
- **AX-160** A live region that appears at the same instant as its content does not announce that content (live regions must exist before they change). — ARIA live-region practice; MyGo first-show rule
- **AX-161** Live region identity is stable: inserting an element before a status does not turn it into a different status or cause a re-read; give statuses stable keys. — MyGo "give it a Key"; GPUI "Update that same node"
- **AX-162** Toasts announce their text via live region without taking focus; persistent errors are alerts, transient confirmations are status. — MyGo toast.md; WCAG 4.1.3
- **AX-163** Live-region updates are rate-limited: a value that changes every frame (progress, timer, FPS) never announces per frame; progress announces at coarse intervals only. — WCAG 4.1.3; GPUI; AX practice
- **AX-164** Page/route changes announce the new title while focus stays outside the changed area. — MyGo navigation.md
- **AX-165** While a live region is busy, partial updates are not announced; its final content is announced once when busy clears (where the platform supports it). — ARIA aria-busy
- **AX-166** Live region politeness can be off, polite or assertive; assertive is reserved for errors. — GPUI guide; ARIA

### Stable IDs (immediate-mode pitfalls)

- **AX-167** Node IDs are stable across frames for the same logical element when the app, text or layout stays equal; two frames of identical UI produce an identical tree (same IDs, parents, order). — AccessKit stable IDs; GPUI; MyGo ID docs
- **AX-168** Node IDs are unique within a frame; duplicates are a hard error in debug builds (a release build must not silently drop nodes). — GPUI `GlobalElementId` warning; AccessKit
- **AX-169** Repeated elements built in a loop get IDs from an app-supplied key or the item identity, never only from source location; a test builds a list from a helper fn and checks all IDs distinct. — GPUI text! footgun
- **AX-170** Keyed list items keep their ID when reordered, and an index-keyed list shifts IDs only as documented; reorder does not read as remove-plus-add. — MyGo Key; GPUI
- **AX-171** An ID does not change when an ancestor without an explicit key is inserted before it among siblings (positional shifts), or the harness warns where it does. — MyGo status "ID shifted" caveat; GPUI ancestors
- **AX-172** Changing a parent's ID replaces all descendant nodes; the harness diffs two frames with the same logical UI and flags unexpected ID churn. — GPUI guide
- **AX-173** A text node whose content changes keeps its ID; only its value changes. — GPUI `text!` IDs; MyGo crossfade test
- **AX-174** A recreated node with the same ID in the next frame is treated as an update and does not re-announce a name or role to VoiceOver. — NSAccessibility; GPUI
- **AX-175** Dropping a focused node's ID for one frame and restoring it (flicker) does not lose AT focus. — AccessKit; harness
- **AX-176** Description of the tree happens only when AT is attached and costs nothing otherwise; the full tree is not rebuilt each frame while AT is idle, only changed nodes are pushed. — MyGo "pay nothing"; AccessKit incremental updates

### Hidden, inert and modal content

- **AX-177** Content hidden from AT (aria-hidden equivalent) is removed from the tree with all its descendants and cannot be pressed, focused or edited by AT, while still painting. — MyGo accesshidden_test
- **AX-178** Content hidden from AT but painted (outgoing page of a transition, peeking carousel slides, fading text copy) does not contribute to names, live regions or reading order. — MyGo access_inert_test; TestAccessNameSkipsLeavingPage
- **AX-179** Invisible and display-none content (not painted) is not in the tree; zero-opacity content that is still pressable is in the tree only if intentionally kept. — MyGo Invisible/Hidden/IgnoreInput; ARIA
- **AX-180** Inert content (pointer ignored, skipped by Tab, no focus, text not selectable) is also hidden from AT when it is meant to be unreachable. — MyGo "inert"
- **AX-181** A modal dialog or sheet makes everything behind it inert for AT: VoiceOver cannot navigate into the background, and the background is marked hidden or the window is the only accessible subtree (AXModal). — ARIA aria-modal; NSAccessibility; WCAG 2.4.3
- **AX-182** Non-modal popovers and menus leave the background reachable but navigation returns after dismissal. — ARIA; manual
- **AX-183** Elements showing again after being hidden come back with the same node ID. — MyGo TestAccessHidden "came back as node"
- **AX-184** Decorative images and icons next to a text label are hidden from AT (no node or presentation); an informative image has a name/alt. — MyGo RoleNone for decorative icon; WCAG 1.1.1
- **AX-185** Icon-plus-text buttons are named once (the text), the icon is not read separately. — WCAG 1.1.1; MyGo
- **AX-186** Images that convey information expose an image role with a text alternative, and complex images a long description. — WCAG 1.1.1
- **AX-187** Canvas/custom-drawn regions (charts, game views) expose either a text summary or a structured child tree; an opaque canvas is flagged. — WCAG 1.1.1, 1.3.1; MyGo Draw+Label
- **AX-188** Offscreen virtualized rows are exposed with the offscreen flag and their true place in set; the tree does not claim a full list of N built children. — MyGo Offscreen; MyGo "Lists"
- **AX-189** Bounds in the tree are the visible box clipped by scroll containers and clips; fully clipped nodes report zero size/offscreen, and bounds are in screen coordinates for AX (flip y on macOS). — MyGo TestTesterAccessBoundsClipped; NSAccessibility frame
- **AX-190** Bounds update when the window moves, resizes or scrolls (no stale frames for VoiceOver's cursor). — NSAccessibility; manual

### Keyboard shortcuts, window and document

- **AX-191** Keyboard shortcuts of a control are exposed (AXKeyShortcutsValue; win: AcceleratorKey; linux: keyshortcuts) written with platform glyphs: "⌘K", "⇧⌘Z ⌘Y" on macOS; "Ctrl+K" elsewhere, Super as "Win". — MyGo access_keyshortcuts_test; ARIA aria-keyshortcuts
- **AX-192** Native menu bar items expose their shortcuts as the native menu does; the menu bar is reachable via VO-M. — NSMenu; manual
- **AX-193** The window exposes a title (AXTitle) that reflects the current document/page and updates on change (AXTitleChanged). — NSAccessibility; WCAG 2.4.2
- **AX-194** Document-edited, represented-file/URL and window-level attributes (AXDocument, AXMinimized, AXMain, AXFullScreen) are accurate. — NSAccessibility
- **AX-195** Application-level roles (AXApplication) expose the app name and the menu bar. — NSAccessibility
- **AX-196** Window title bar buttons (close, minimize, zoom) and traffic lights are provided by the native chrome and thus accessible; with custom chrome they are exposed with names and roles. — NSAccessibility
- **AX-197** The reading order (the tree's child order) follows visual and logical order, including after absolutely positioned or transformed elements; checked by sorting bounds. — WCAG 1.3.2; MyGo AccessAll "order screen readers read"
- **AX-198** Embedded web views are exposed as the web page's own accessibility subtree under the hosting node. — MyGo AccessNode.WebView

### VoiceOver rotor, magnification, Voice Control, Switch Control

- **AX-199** The rotor lists landmarks, headings, links, form controls, tables, lists, buttons present in the window with correct counts (manual). — VoiceOver rotor; MyGo landmarks
- **AX-200** Custom rotors (AXCustomRotors) exist for app-specific navigation (e.g. errors, comments) where useful (manual). — NSAccessibility
- **AX-201** The macOS Zoom / VoiceOver cursor follows keyboard focus and caret: focus-changed and selected-text-changed notifications carry bounds so the magnifier tracks them (manual). — NSAccessibility; WCAG 1.4.4; MyGo RangeBounds
- **AX-202** Voice Control "Show numbers" and "Show names" overlay every actionable element, which requires every pressable node (including hover-only ones) to have bounds and a press action. — Apple Voice Control; WCAG 2.5.3
- **AX-203** Voice Control commands work using the visible label text (Click Save), tested by pressing nodes by name equal to the visible text. — WCAG 2.5.3 Label in Name
- **AX-204** Switch Control scanning visits all actionable controls in logical order and can activate each; nothing requires a drag, hover or multi-finger gesture. — Apple Switch Control; WCAG 2.5.1
- **AX-205** Full Keyboard Access (macOS system setting) reaches all controls including custom widgets through AX-visible focus. — Apple FKA; cross-ref keyboard agent
- **AX-206** Increase Contrast, Reduce Motion, Reduce Transparency and larger text are observed (cross-reference: system settings agent; AX only checks the API read, not the visuals). — NSWorkspace accessibility display options

### Visual accessibility (toolkit-level)

- **AX-207** Default theme text has contrast of at least 4.5:1 (3:1 for large text, 18.66px bold or 24px) against its background in all states, light and dark. — WCAG 1.4.3
- **AX-208** UI component boundaries, icons, focus rings and state indicators have at least 3:1 against adjacent colours. — WCAG 1.4.11
- **AX-209** Disabled-state controls are exempt from contrast minimums but remain legible; a custom "disabled but focusable" control keeps at least 3:1 for its label. — WCAG 1.4.3 exemption; MyGo AccessDisabled look
- **AX-210** Placeholder text meets 4.5:1 contrast. — WCAG 1.4.3
- **AX-211** Error and invalid states are not conveyed by colour alone (an icon, text or border change accompanies the red). — WCAG 1.4.1; MyGo Invalid border plus message
- **AX-212** Selected, checked and current states are visible by more than colour. — WCAG 1.4.1
- **AX-213** Pointer targets are at least 24x24 CSS px (or have equivalent spacing) by default; the harness flags actionable nodes under 24x24 DIP without spacing. — WCAG 2.5.8
- **AX-214** Primary touch/pointer targets in the default theme are 44x44 (AAA, recommended), mac controls follow HIG sizes. — WCAG 2.5.5; Apple HIG
- **AX-215** The keyboard focus indicator is always visible for the focused node, at least 2px, 3:1 contrast and not fully covered by sticky bars or other overlays. — WCAG 2.4.7, 2.4.11, 2.4.13
- **AX-216** Focus is not obscured: a focused element scrolled under a sticky header or toolbar is scrolled into the unobscured area. — WCAG 2.4.11
- **AX-217** Text can be resized to 200% without loss of content or function, and the tree bounds follow. — WCAG 1.4.4; cross-ref system settings
- **AX-218** Content reflows at 400% zoom or narrow window widths without losing information (cross-ref layout agent). — WCAG 1.4.10
- **AX-219** Moving, blinking or auto-updating content longer than 5 s has pause/stop, and caret blink respects the system setting. — WCAG 2.2.2

### Platform differences to verify (win/linux)

- **AX-220** (later) win: every node has a UIA ControlType and a correct LocalizedControlType; supported patterns (Invoke, Toggle, Value, RangeValue, ExpandCollapse, Selection, SelectionItem, Grid, Table, Text, Scroll) match the node's role. — UIA docs; MyGo mapping
- **AX-221** (later) win: aria-only properties without a UIA field (haspopup, current, sort, autocomplete) are delivered via AriaProperties and ItemStatus. — MyGo accessibility.md
- **AX-222** (later) win: a UIA text pattern supports ranges by character, word, line, paragraph and document, with attribute queries (font, weight, colour). — MyGo "Formats of text"
- **AX-223** (later) linux: AT-SPI exposes xml-roles, rowcount/colcount/posinset/setsize attributes, and relations (described-by, error-message, controller-for, labelled-by); the `notification` signal is used for alerts when ATK 2.50+, otherwise an announcement. — MyGo linux e2e role tests
- **AX-224** (later) linux: Orca reads text attributes (bold, italic, colour) from run attributes. — MyGo "Formats of text"
- **AX-225** (later) win/linux: focus events fire UIA FocusChanged / AT-SPI focus-changed with the focused node, once per change. — platform parity

### Automated checks for the test harness

Run every check on the tree of each frame of every test and on every snapshot; each failing node reports its ID, role, name and bounds.

- **AX-226** Every node with an actionable role or press/focus action has a non-empty accessible name (or labelled-by that resolves to non-empty text). — egui_kittest check_accessibility; MyGo AccessAll idiom; WCAG 4.1.2
- **AX-227** No two nodes in a frame share an ID; the tree's parent indices form a single rooted tree with no cycles or orphans. — GPUI duplicate-ID footgun; AccessKit validity
- **AX-228** Every focusable node is reachable by Tab/arrow traversal (no keyboard trap, none unreachable except by design such as roving tabindex members) and reachable from the root in the tree. — WCAG 2.1.1, 2.1.2; harness
- **AX-229** Every role is a known role and every state or property is legal for the role (e.g. expanded not set on a plain button, checked not on a label, level only on heading/tree item, orientation only on suitable roles). — ARIA 1.2 supported states; Core-AAM
- **AX-230** Every relation target (labelled-by, described-by, controls, owns, flow-to, error-message, active-descendant) exists in the same frame; active-descendant's target is a descendant or owned. — ARIA; MyGo relations tests
- **AX-231** Required-children and required-parent roles hold (list contains listitems, row in table/grid/treegrid/rowgroup, cell in row, tab in tablist, option in listbox, menuitem in menu/menubar). — ARIA 1.2 required context roles
- **AX-232** Range controls satisfy min <= value <= max and step > 0 (or a documented 0); a progress with unknown value uses the indeterminate representation. — ARIA; MyGo Range
- **AX-233** Set-size, position-in-set, level, row/col counts and indices are positive integers and pos <= size, index <= count. — ARIA 1.2; MyGo PositionInSet
- **AX-234** Position-in-set values for a set are consecutive and unique among siblings (or consistent with offscreen rows). — ARIA; harness
- **AX-235** At most one focused node exists per window and it exists in the tree and is not hidden, disabled-and-unfocusable or inert. — MyGo Focused; WCAG 2.4.3
- **AX-236** Exactly one node of the radio group is checked (or none), and exactly one tab is selected per tab list unless multi-select. — ARIA radiogroup/tablist
- **AX-237** At most one main, banner and contentinfo landmark; same-role landmarks have unique names. — ARIA landmarks; WCAG 1.3.6
- **AX-238** A dialog or alert dialog has a name; a modal's background is not reachable. — ARIA dialog; WCAG 4.1.2
- **AX-239** Heading levels are present and 1-6; at most a configurable skip is flagged as a warning. — WCAG 1.3.1
- **AX-240** Node bounds are finite, non-negative size, inside the window unless flagged offscreen, and for actionable nodes at least 24x24 DIP or flagged. — WCAG 2.5.8; MyGo Bounds
- **AX-241** Nodes with `visible text` have names that contain that visible text (label-in-name) when both exist. — WCAG 2.5.3
- **AX-242** Text contrast check: sample drawn text colour versus background for every static text, button and field label node; fail under 4.5:1 (3:1 large), and non-text boundaries under 3:1. — WCAG 1.4.3, 1.4.11; Accessibility Inspector contrast audit
- **AX-243** Disabled nodes are not in the Tab order unless marked aria-disabled-focusable, and disabled nodes accept no AT press/set-value/increment. — MyGo Disabled vs AccessDisabled
- **AX-244** Nodes hidden from AT have no descendants in the emitted tree and no relation points into them except described-by. — MyGo accesshidden_test
- **AX-245** Two consecutive frames of unchanged UI produce byte-identical trees and no live-region announcements (idempotence). — MyGo TestTesterStatusRead; AccessKit incremental update
- **AX-246** A scripted AT action (press, focus, increment, set-value, select-text, insert-text, scroll-into-view, expand, collapse, show-menu) on every node that advertises it produces an observable app effect without panic, and unadvertised actions are refused. — MyGo actions tests; AccessKit action schema
- **AX-247** The focus indicator is visible in a screenshot for the focused node and not clipped by its parent. — WCAG 2.4.7, 2.4.11

## System integration, settings and windows

Testable behaviours for system settings, window lifecycle, menus, clipboard, files and OS events. macOS is primary; `win/linux:` notes differences. Sources: MG = /Users/guillem/projects/mygo, HIG = Apple Human Interface Guidelines, AK = AppKit docs, EL = Electron/Chromium, SDL = SDL3 hints.

### Appearance and colour settings

- **SY-001** The app reads system appearance (light/dark) at launch and draws the first frame in it, with no light flash before dark. — MG internal/darwin/system.go IsDark; HIG Dark Mode
- **SY-002** When the user flips appearance in System Settings while the app runs, every window repaints in the new scheme within one frame, with no restart. — MG architecture.md Platform differences (theme); HIG Dark Mode
- **SY-003** Auto appearance (switching at sunset) flips a running app without user input, even when the app is idle and not focused. — HIG Dark Mode (manual)
- **SY-004** An app-level appearance override (Light/Dark/System) applies to all windows and menus, and "System" restores following the OS. — MG `Theme.SetSource`
- **SY-005** Dark-mode colours are semantic tokens resolved per frame; cached textures, icons and images that bake a scheme are invalidated on switch. — HIG Dark Mode
- **SY-006** Template/monochrome icons tint to the current text or accent colour in both schemes. — MG menu_icon_test.go; HIG Icons
- **SY-007** The accent colour is read from the system (blue, purple, pink, red, orange, yellow, green, graphite) and used for selection, focus, default button and toggles. — MG system.go:348-372 controlAccentColor
- **SY-008** Changing the accent colour at runtime updates all accent-coloured widgets within one frame. — MG NSSystemColorsDidChangeNotification
- **SY-009** The accent is converted to sRGB (or the working space) in the effective appearance of the app, not the process default. — MG system.go:355-362
- **SY-010** Graphite accent makes controls render neutral gray, and the selection highlight colour follows the separate highlight setting. — AK NSColor.selectedTextBackgroundColor
- **SY-011** Text selection background uses the system highlight colour (and the inactive variant when the window is not key). — AK NSColor
- **SY-012** "Allow wallpaper tinting in windows" tints are not required, but the app does not break when system colours change under it. (manual)
- **SY-013** Reduce Motion read at launch and live: off to on switches slides, zooms, parallax, springs and auto-playing animations to fades or instant changes within one frame. — MG system.go:352; ui/motion.go; HIG Motion
- **SY-014** Reduce Motion never removes information: state changes still show a crossfade or instant change, not nothing. — HIG Motion
- **SY-015** Reduce Transparency read live: vibrancy, blur and translucent sidebars switch to opaque solid colours on toggle. — MG system.go:353; NSWorkspace
- **SY-016** Increase Contrast read live: borders thicken, separators become visible, low-contrast grays darken, focus rings strengthen. — MG system.go:354; HIG Color
- **SY-017** Differentiate Without Colour read live: status states (error, success, selected, on/off) add icon, shape or text beyond colour. — NSWorkspace accessibilityDisplayShouldDifferentiateWithoutColor
- **SY-018** Larger text/text size setting scales text (macOS 14+ per-app text size, win: Text size, linux: GNOME text-scaling-factor) without clipping and re-lays out live. — HIG Typography; win: UISettings.TextScaleFactor
- **SY-019** Text scaling never overlaps neighbours: containers grow or scroll, and tests run at 100%, 150%, 200%. — HIG Accessibility
- **SY-020** Bold text setting (accessibilityDisplayShouldBoldText) bumps font weight where supported. — NSWorkspace
- **SY-021** Invert colours / Smart Invert does not crash or render illegibly; images are not double inverted if opted out. (manual) — NSWorkspace
- **SY-022** Reduce Motion/Transparency/Contrast change notifications are delivered on the main thread and coalesced into a single redraw. — MG platform.go Preferences
- **SY-023** Preferences are read when asked and when notified, never polled per frame. — MG platform.go:1414
- **SY-024** Font smoothing: text weight and AA match the system on retina and non-retina; grayscale AA is used on transparent/vibrant backgrounds (no subpixel fringes). — AK; Chromium text rendering
- **SY-025** Display colour profile: sRGB assets are not oversaturated on P3 displays; the swapchain or layer declares its colour space. — AK NSColorSpace (manual)
- **SY-026** (later) Forced-colours / high contrast on win: the app maps to system colours (Windows contrast themes). — win: GetSystemMetrics/UISettings; EL forced-colors

### Input and timing settings

- **SY-030** Double-click interval is read from the system (NSEvent.doubleClickInterval) and a double click is recognised using it, not a hard-coded 500 ms. — AK; EL
- **SY-031** Double-click distance tolerance is respected: a second click beyond a few pixels is a new single click. — win: SM_CXDOUBLECLK
- **SY-032** Changing the double-click speed live applies on the next click. (manual)
- **SY-033** Key repeat rate and initial delay follow the system; holding a key produces repeats at that cadence, and with Key Repeat disabled in the OS, none. — AK; SDL
- **SY-034** Press-and-hold accent popup: for text fields, holding a letter shows the accent picker (macOS default) unless the app disables it; the choice is deliberate. — SDL_HINT_MAC_PRESS_AND_HOLD
- **SY-035** Press-and-hold never fires repeat events that insert text twice after the picker chooses an accent. (manual)
- **SY-036** Caret blink period follows the system (NSTextInsertionPointBlinkPeriod / win: GetCaretBlinkTime; 0 = never blinks), and the blink pauses (solid) while typing or moving. — AK; win: GetCaretBlinkTime
- **SY-037** The caret is solid and no timer runs while the window is inactive, and blink wakeups do not keep the CPU awake when not focused. — power
- **SY-038** Natural scrolling setting is respected: wheel and trackpad deltas are used as delivered with the direction flag, not inverted by the app. — AK NSEvent.isDirectionInvertedFromDevice
- **SY-039** Mouse wheel (line-based) and trackpad (pixel precise) deltas scale differently: wheel steps use lines times system line height, with scroll acceleration honoured. — AK NSEvent.hasPreciseScrollingDeltas
- **SY-040** Momentum scrolling phases (began, changed, ended, momentum) are consumed so inertia continues after the fingers lift and stops on a click. — AK
- **SY-041** Scroll bar style: Automatic/When scrolling/Always is read live; overlay bars appear on scroll and hide after ~1 s, legacy bars always visible and take layout space. — AK NSScroller.preferredScrollerStyle; HIG Scroll views
- **SY-042** Mouse connected switches Automatic to Always visible bars live (scroller style notification). — AK NSPreferredScrollerStyleDidChange
- **SY-043** Click in scroll-bar track: "Jump to the next page" vs "Jump to the spot that's clicked" follows AppleScrollerPagingBehavior. — AK defaults AppleScrollerPagingBehavior
- **SY-044** Option-click flips the track-click behaviour (page vs jump). — AK
- **SY-045** Scroll speed/tracking speed settings are applied by the OS, not re-scaled by the app. — AK
- **SY-046** Full Keyboard Access (macOS) on: Tab reaches all controls including buttons, checkboxes, pop-ups; off: Tab reaches only text fields and lists. — AK NSApp.isFullKeyboardAccessEnabled; HIG Keyboard
- **SY-047** Full Keyboard Access changes take effect without restart. (manual)
- **SY-048** Focus ring draws for keyboard focus and hides for mouse focus (focus-visible semantics), and Full Keyboard Access forces it. — HIG Focus; EL :focus-visible
- **SY-049** Mouse hide-while-typing: the pointer hides on text input and returns on movement (system behaviour is not defeated). — AK NSCursor.setHiddenUntilMouseMoves
- **SY-050** Tap-to-click, three-finger drag and Force Click are handled by the OS and not misreported as extra events. (manual)
- **SY-051** Pressure/force touch events do not create duplicate clicks. — AK

### Locale and language

- **SY-060** Preferred languages are read from the global AppleLanguages order, not just the app default, and the first supported is used. — MG architecture.md preferred languages; AK
- **SY-061** Per-app language (System Settings > Apps) overrides and takes effect at next launch. — MG ("the app's language kept")
- **SY-062** Number formatting (decimal and grouping separators) follows the current locale; "1,234.5" vs "1.234,5". — AK NSLocale
- **SY-063** Date, time and relative-time formats follow the locale and the user's region override, not only the language. — MG regional formats
- **SY-064** 12/24-hour clock follows the system setting (the "j" skeleton), also live. — MG architecture.md regional formats
- **SY-065** First day of week follows the system calendar setting, and date pickers start on it. — MG regional formats; EL Intl.Locale weekInfo
- **SY-066** Locale change while running (NSCurrentLocaleDidChange) refreshes visible formatted text within one frame. — MG regional formats
- **SY-067** Right-to-left languages mirror layout: leading/trailing flip, sidebar sides, back/forward icons, progress bars, sliders; media controls and numerals do not mirror. — HIG Right to left
- **SY-068** Text direction is per paragraph (bidi), independent of UI direction, and the caret and selection render correctly across mixed runs. — Unicode UAX 9
- **SY-069** Text alignment "natural" resolves to right for RTL paragraphs. — HIG Right to left
- **SY-070** Keyboard arrow navigation in RTL lists/menus matches the mirrored layout. — HIG
- **SY-071** Sorting and case-folding use locale collation (e.g. Swedish, Turkish dotless i), not byte order. — Unicode CLDR
- **SY-072** Long translations (+40% length, German/Finnish) do not clip or overlap UI; pseudo-localisation test passes. — HIG Localization
- **SY-073** Measurement units (metric/imperial) and currency follow the locale. — AK
- **SY-074** Spellcheck language and input method follow the locale and per-field overrides. — AK NSSpellChecker

### Window activation and focus

- **SY-080** A window is drawn active only while it is key; losing key status dims selection colour, accent colour of controls (to gray), and title/toolbar. — MG ui/window_active_test.go:13,68; HIG Windows
- **SY-081** Active state is separate from keyboard focus: focus moving to a flyout/popover inside the window leaves the window active. — MG ui/window_active_test.go:36-42
- **SY-082** A change in active state requests a frame only for views that read it, and requests none for views that did not. — MG ui/window_active_test.go:44-58
- **SY-083** Active state change keeps layout identical (no reflow, only colours change). — MG ui/window_active_test.go:186
- **SY-084** Key window vs main window: a non-key main window (e.g. with a floating panel or sheet key) keeps the active (not inactive) title treatment. — AK NSWindow.isMainWindow
- **SY-085** Floating panels, popovers and inspector panels draw active while the app is active and do not steal main status. — AK NSPanel; MG architecture.md active windows
- **SY-086** App deactivation (Cmd-Tab away) makes all windows inactive; reactivation restores them, and the previously key window is key again. — AK
- **SY-087** First mouse: clicking an inactive window both activates it and delivers the click to the control (click-through) for buttons, but not for text selection start, matching macOS convention. — SDL_HINT_MOUSE_FOCUS_CLICKTHROUGH; AK acceptsFirstMouse
- **SY-088** Clicking a window's title bar or background (non-control) to activate does not trigger the content action. — AK
- **SY-089** Hover states and tooltips do not show in an inactive window, except where macOS allows (toolbar items, tracking with activeAlways). — AK NSTrackingArea
- **SY-090** Tooltips appear after the system delay, hide on mouse down, key, or exit, and are not shown for an inactive app. — HIG Tooltips; EL
- **SY-091** Focus ring and caret hide when the window loses key, and return to the same widget on reactivation, with the field content and selection retained. — HIG
- **SY-092** Windowless focus loss (the app is hidden or Cmd-H) behaves as deactivate and cancels transient UI (menus, popovers) that should close. — AK
- **SY-093** Losing focus during a drag (Cmd-Tab, alert, window closes) ends the drag cleanly: no stuck pressed state, no crash, capture released, drag preview removed. — MG ui press-cancel (`InputEvent.Canceled`); task brief
- **SY-094** A system-cancelled press (context menu, other window grabs pointer) delivers a cancel, not a click, to the pressed control. — MG architecture.md "a press the system cancels"
- **SY-095** Modifier keys held when focus is lost are cleared; no key sticks as pressed after returning. — EL; SDL
- **SY-096** Mouse-up outside the window while a button is held (mouse capture) still reaches the originating widget. — AK; win: SetCapture
- **SY-097** Mouse leaves the window while dragging (e.g. selection) continues auto-scroll and updates until release. — HIG

### Window management

- **SY-100** Title bar double-click performs the system action from AppleActionOnDoubleClick: Zoom/Fill, Minimize, or None. — MG internal/darwin/window.go:1643-1655
- **SY-101** Custom title bars/drag regions honour the same double-click setting, and non-drag controls inside them do not start a window drag. — MG window.go:1643; EL -webkit-app-region
- **SY-102** Window drag regions work on first click, even when the window is inactive, and exclude buttons, text fields, and tabs. — AK isMovableByWindowBackground
- **SY-103** Traffic lights (close/minimise/zoom) are native, positioned correctly in custom title bars, and show the active/inactive grayscale state. — MG architecture.md "traffic lights, Dock"; win/linux: ignored
- **SY-104** Hovering over traffic lights shows the glyphs; Option-hover on green changes zoom to full-size; dirty-document close shows a dot. — HIG Windows (manual)
- **SY-105** Minimise to the Dock and restore animates (genie/scale) and the app resumes drawing; no black frame on restore. — AK (manual)
- **SY-106** The zoom (green) button: macOS 15+ shows tiling options menu on hover; clicking enters full screen or fills per user setting. — HIG Windows (manual)
- **SY-107** Full screen: enters via green button and Ctrl-Cmd-F, uses its own Space, the menu bar auto-hides and slides down on pointer at top. — HIG Going full screen
- **SY-108** Full screen exit restores the previous frame exactly, and content is laid out for the new size before the animation ends (no stretched frame). — MG window_state_events_test.go:60; AK
- **SY-109** Full screen safe area: with notched displays content avoids the camera housing, and the menu bar height (e.g. 38 pt on 14-inch) is accounted for. — MG window_state_test.go:444-470; HIG
- **SY-110** Quit in full screen, relaunch: the app restores to full screen when state restore is on. — MG window_state_test.go; HIG Going full screen
- **SY-111** Maximised/zoomed state is stored separately from its normal frame; unmaximising restores the earlier size. — MG window_state_events_test.go:34 TestWindowUnmaximize
- **SY-112** Minimised and maximised states keep the last normal bounds in both DIPs and pixels. — MG window_state_test.go:506 TestWindowStatePixelCapture
- **SY-113** Native window tabs (Window > Merge All Windows, Show Tab Bar) work, tab titles update, and tab bar shows without breaking custom layout. — HIG Windows; AK tabbingMode (manual)
- **SY-114** Tabbing identifier groups only windows of the same document type; opt-out windows (alerts, settings) never become tabs. — AK NSWindow.tabbingIdentifier
- **SY-115** Min and max window size are enforced during live resize with a rubber-band stop; the frame never goes below content minimum. — AK contentMinSize
- **SY-116** Maximum size does not disable the zoom button incorrectly; zoom goes to the best size. — AK
- **SY-117** Window aspect ratio or resize increments (if set) are respected during live resize. — AK resizeIncrements
- **SY-118** Live resize redraws every frame without stretching, with the new content size, no black/white flash on newly exposed areas, and no flicker of the title bar. — AK live resize; EL (manual)
- **SY-119** During live resize the render thread draws on the resize tick (not a frame later), and the swapchain/layer size matches the window size. — AK CAMetalLayer presentsWithTransaction
- **SY-120** Resize anchors content to the correct edge when dragging left/top edges; no jitter. — AK (manual)
- **SY-121** Resizing very small then large allocates GPU resources up to a cap and never crashes. — robustness
- **SY-122** Window position and size persist per window ID across launches, including maximised/full-screen state. — MG window_state_test.go:21,159 TestWindowStateStore
- **SY-123** Restored frame is clamped to the visible area of an attached display; a frame fully off-screen (unplugged monitor) is moved onto a display and resized to fit. — MG window_state_test.go:444 TestWindowStateFitsDisplay
- **SY-124** Restore handles a display of a different scale or arrangement: DIPs are re-derived from stored pixels where the display matches, else from DIPs. — MG window_state_test.go:364,391 (Pixels / WithoutPixels)
- **SY-125** Restore never places the title bar under the menu bar or Dock, so the window can always be dragged. — MG window_state_test.go:444; HIG
- **SY-126** Cascading new windows offsets from the key window and wraps back; a new window does not open exactly on top of another unless restored. — AK cascadeTopLeft
- **SY-127** Closing the last window: document apps keep running (macOS), single-window utility apps may quit; configured explicitly. — HIG Windows; AK applicationShouldTerminateAfterLastWindowClosed
- **SY-128** Clicking the Dock icon with no windows reopens one (applicationShouldHandleReopen). — AK
- **SY-129** Clearing saved window states (reset, on quit if configured) leaves no stale file and the next launch uses defaults. — MG window_state_test.go:226,275
- **SY-130** A dev reload or relaunch keeps UI state (scroll, selection) when the app opts in; state is not restored in release runs unless requested. — MG restore_test.go:16-60 TestRestoredState
- **SY-131** Moving a window between displays with different scale factors re-rasterises text and images at the new scale within one frame, with no blurry or double-size flash. — HIG; AK backingScaleFactor (manual)
- **SY-132** Window straddling two displays draws crisply on both (cross-display scale transitions use the dominant screen). — AK (manual)
- **SY-133** Colour space change when moving between sRGB and P3 displays updates the layer colour space; colours stay consistent. — AK NSWindow.colorSpace (manual)
- **SY-134** Display scale change (resolution settings, Retina to scaled) triggers re-layout and reallocation of GPU targets without a restart. — AK didChangeBackingProperties
- **SY-135** HiDPI crispness: 1 px lines and borders align to device pixels at 1x, 2x and fractional scales (e.g. 1.5x), and text is positioned on device pixels. — HIG; Chromium
- **SY-136** Mouse coordinates are converted with the window's scale; at fractional scale, hit-testing matches drawing. — SDL3 display scale
- **SY-137** Window shadow is present for opaque windows and recomputed (invalidateShadow) when the content shape changes for transparent/custom shaped windows. — AK NSWindow.hasShadow
- **SY-138** Rounded corners of frameless windows match system corner radius and clip content, including vibrancy. — MG architecture.md vibrancy
- **SY-139** Translucent sidebar/vibrancy materials blur what is behind the window, use the correct material per role, and switch to solid with Reduce Transparency and inactive state. — MG architecture.md vibrancy; HIG Materials
- **SY-140** Vibrancy follows window active state (inactive dims to the standard solid) except for panels that are always active. — MG architecture.md active windows
- **SY-141** Always-on-top/floating windows hide when the app is hidden, unlike system-level ones. — AK NSWindow.level
- **SY-142** Windows opened over a full-screen app (panels) appear in the same Space if configured as such. — AK collectionBehavior (manual)
- **SY-143** Spaces: moving between Spaces or Mission Control does not recreate windows or lose GPU state. — AK (manual)
- **SY-144** Stage Manager and window tiling keep resize working at new sizes and do not trigger extra min-size violations. — macOS 15 (manual)
- **SY-145** Sheets attach to their parent window, block it modally, move with it, and the parent shows inactive while the sheet is key. — HIG Sheets
- **SY-146** Modal dialogs and alerts are focusable by keyboard, Esc cancels, Enter triggers default, and they are not hidden behind the main window. — HIG Alerts
- **SY-147** Window title shows document name and proxy icon where applicable; the title updates live and truncates in the middle. — HIG Windows; AK representedURL
- **SY-148** Window opacity/minimised state is preserved in the app switcher thumbnail and Mission Control. (manual)
- **SY-149** Screenshot and screen recording: windows excluded with sharingType none do not appear in captures; password/secure windows opt in. — AK NSWindow.sharingType
- **SY-150** (later) win: Snap layouts and Aero snap keep live resize correct; DWM shadow and rounded corners (Win11) preserved on custom frames. — win
- **SY-151** (later) linux: Wayland uses client-side decorations or xdg-decoration; fractional-scale protocol is used; X11 and Wayland both get min/max sizes. — linux

### Rendering, power, frame pacing

- **SY-160** VSync: frames present aligned to the display refresh; no tearing in scrolling or resize. — AK CAMetalLayer displaySyncEnabled
- **SY-161** ProMotion/VRR: frame pacing adapts to 120 Hz and drops to the lower rate when idle; animations use real time deltas, not fixed 1/60 steps. — AK CADisplayLink; project AGENTS.md (DESIGNOBO_HZ)
- **SY-162** Moving a window to a display with a different refresh rate changes the frame clock, and animations keep the same duration. — AK (manual)
- **SY-163** Nothing changing means zero CPU and zero GPU: no frame loop, no timer wakeups other than real deadlines (caret blink in a focused field, running animation). — MG architecture.md; project PROFILING
- **SY-164** Idle power: a focused, idle window with no animation records near 0% CPU and no wakeups in Activity Monitor (idle wakeups ~0). — Apple Energy guide (manual)
- **SY-165** An unfocused window with a blinking caret or spinner stops those timers, and hidden spinners do not animate. — power
- **SY-166** Occlusion: when a window is fully covered, minimised, on another Space, or the display sleeps, rendering stops (didChangeOcclusionState). — AK NSWindow.occlusionState
- **SY-167** Becoming visible again repaints immediately with current state and no stale frame. — AK
- **SY-168** App Nap: a hidden or occluded idle app is allowed to nap; the app opts out only for active tasks (playback, export) via an activity token that is released after. — AK ProcessInfo.beginActivity
- **SY-169** Timers, animation clocks and network pollers tolerate App Nap and sleep: after resume, no catch-up burst of animations or timers. — AK
- **SY-170** Mouse move over an idle window renders only if a hover change happens (hit-test diff), not for every mouse event. — power; EL
- **SY-171** Input events are coalesced to one render per frame; high-rate mice (1000 Hz) do not cause more than one frame per vsync. — EL
- **SY-172** First frame appears quickly after launch and uses the final window size/colour, without white flash or a wrong-size frame. — HIG Launching
- **SY-173** Window background is painted by the system with the theme colour before the first GPU frame, preventing white flash in dark mode. — AK NSWindow.backgroundColor
- **SY-174** GPU device loss, GPU switch (integrated to discrete), or eGPU removal recreates all resources and redraws without losing UI state or crashing. — AK MTLDevice notifications
- **SY-175** Out-of-memory in the GPU (texture alloc fail) degrades (lower res/cache evict) rather than crashing. — robustness
- **SY-176** Display change (hot-plug, resolution, arrangement, mirror) updates screen list, window placement and scale within a frame. — AK NSApplicationDidChangeScreenParameters
- **SY-177** System sleep and wake: windows resume rendering, timers and network reconnect, and no black or stale window after wake. — AK NSWorkspaceDidWakeNotification
- **SY-178** Screen lock/unlock and fast user switching pause rendering and resume cleanly. — AK NSWorkspaceSessionDidResignActive
- **SY-179** Low Power Mode lowers frame rate or disables expensive effects (blur, animation) when set. — AK ProcessInfo.isLowPowerModeEnabled (manual)
- **SY-180** Thermal state serious/critical reduces effects or frame rate. — AK ProcessInfo.thermalState (manual)

### App menus

- **SY-190** macOS has a default menu bar with App, File, Edit, View, Window, Help menus, installed even if the app defines none. — MG architecture.md menu bar; HIG The menu bar
- **SY-191** App menu has About, Settings (Cmd-,), Services, Hide App (Cmd-H), Hide Others (Opt-Cmd-H), Show All, Quit (Cmd-Q) in standard order. — HIG The menu bar
- **SY-192** Edit menu contains Undo, Redo, Cut, Copy, Paste, Paste and Match Style, Delete, Select All, Find, Spelling, Substitutions, Transformations, Speech, Start Dictation, Emoji & Symbols. — HIG Edit menu
- **SY-193** Edit menu items act on the focused text field/selection (responder chain), including fields inside popovers, and fall to the document if nothing is focused. — AK responder chain; EL role menu items
- **SY-194** Edit menu items enable/disable per context: Copy disabled with no selection, Paste disabled with empty or incompatible clipboard, Undo shows "Undo Typing" and updates on every change. — HIG Menus; AK validateMenuItem
- **SY-195** Menu enabled state updates before the menu opens (validation at tracking begin), and while it is open if state changes. — AK NSMenuItemValidation
- **SY-196** View menu has Show/Hide Toolbar, Customize Toolbar, Show/Hide Sidebar, Enter Full Screen (Ctrl-Cmd-F), and its text toggles ("Show"/"Hide") update. — HIG The menu bar
- **SY-197** Window menu has Minimize (Cmd-M), Zoom, Move & Resize/Tile, Bring All to Front, and a list of open windows with a check on the key one and a diamond for minimised ones. — HIG Window menu; AK NSApp.windowsMenu
- **SY-198** Window menu entries update when windows open, close, retitle or change dirty state. — AK
- **SY-199** Help menu includes a search field that finds menu items by name and highlights them. — AK NSApp.helpMenu; HIG
- **SY-200** Services submenu is populated by the system with services that apply to the current selection type. — AK NSApp.servicesMenu
- **SY-201** A custom Help menu item opens the documentation or links without leaving the app unresponsive. — HIG
- **SY-202** Standard shortcuts (Cmd-C/V/X/Z/Shift-Z/A/F/G/W/Q/M/H/,/N/O/S/P) are bound to the standard menu items and not reassigned. — HIG Keyboard shortcuts
- **SY-203** Key equivalents reach the menu before the focused widget for menu-bound commands, and the focused text field gets first chance for editing commands (Cmd-A in a field = select text, not select all items). — AK performKeyEquivalent; EL accelerators
- **SY-204** Shortcuts that the menu does not own (e.g. Escape, Tab, arrows, Space) go to the widget, not the menu. — AK
- **SY-205** A disabled menu item swallows its key equivalent, or lets it pass to the widget, as chosen, but never triggers the action. — MG ui/menuunavailable_test.go:80 TestMenuUnavailableItemKeys
- **SY-206** Menu flash (the blink of the chosen item) and highlight appears on selection and closes the menu before the action runs. — AK
- **SY-207** Menu bar tracking: moving between top-level menus while one is open switches menus on hover; Esc closes; Left/Right arrow move across menus. — AK; HIG
- **SY-208** Menu items support icons (16 pt, template tinted), subtitles, checkmarks, radio state (mixed), key equivalent display with modifier glyph order (Ctrl Opt Shift Cmd), and submenus. — MG menu_item_test.go:54,87; menu_icon_test.go:55,157
- **SY-209** Menu item keyboard glyphs render for special keys (Return, Delete, arrows, F-keys, Space). — HIG Menus
- **SY-210** Type-to-select in menus and popup buttons jumps to the item beginning with the typed letters. — AK
- **SY-211** Context menus open on right-click, Ctrl-click and the Menu key / two-finger click, at the pointer, flip within screen bounds, and include relevant Services. — HIG Context menus; MG context_menu_test.go
- **SY-212** Context menu on a selection acts on the selection (not only the clicked item) when the click is inside it. — HIG
- **SY-213** A menu opened while the mouse button is down cancels the press (the control sees cancel). — MG architecture.md press cancelled
- **SY-214** Popover menus aim-guard submenu opening (the pointer moving diagonally toward a submenu does not switch the item). — MG ui/popovermenu_aim_test.go
- **SY-215** Dock menu shows recent windows and custom items; menu bar status items/tray act on click and Ctrl-click. — MG architecture.md tray; AK applicationDockMenu
- **SY-216** Menu bar remains usable while a modal sheet is open, with items disabled except those that apply (Quit, Hide, Window). — HIG
- **SY-217** Menu auto-hide menu bar (macOS full screen / "automatically hide menu bar"): global shortcuts still work. — MG architecture.md auto-hide menu bar
- **SY-218** (later) win/linux: menu bar is per-window, absent by default, Alt/F10 shows it and opens the first menu, mnemonics (&File) work. — MG architecture.md auto-hide menu bar
- **SY-219** Changing the menu structure at runtime (add/remove items, rename) updates the bar without flicker or closing an open menu unexpectedly. — MG menu_item_test.go:22 TestMenuInsert
- **SY-220** Menu items for the app display the localised names (Quit "AppName"), and the app name comes from the bundle, not the executable name. — HIG
- **SY-221** Open Recent submenu lists recent documents, has Clear Menu, and disables entries whose files are missing. — HIG File menu; AK NSDocumentController
- **SY-222** Emoji & Symbols and Dictation items open the system panels and insert into the focused field. — HIG Edit menu (manual)

### Keyboard layout and input sources

- **SY-230** Switching input source (ABC to Russian, Japanese, Arabic...) while the app runs is picked up on the next key event, no restart. — AK; SDL
- **SY-231** Key events carry both a physical key (scancode/code) and a logical key (character after layout); each is used where it belongs. — EL KeyboardEvent.code vs key; SDL scancode vs keycode
- **SY-232** Shortcuts are matched by logical key for letters on Latin layouts (Cmd-Z is the key labelled Z on AZERTY), and fall back to the physical position when the layout has no Latin letters (Russian, Greek: Cmd-C still copies). — AK charactersIgnoringModifiers; Chromium
- **SY-233** Game-like or positional controls (WASD) use physical keys so they work on any layout. — EL KeyboardEvent.code
- **SY-234** Shortcuts with punctuation (Cmd-[, Cmd-/, Cmd-+) work on layouts where the character needs Shift or sits elsewhere (German, French). — Chromium keybinding
- **SY-235** Dead keys and compose sequences do not trigger shortcuts or emit stray events; the composed character reaches the text field only once. — AK NSTextInputClient
- **SY-236** IME composition (Japanese, Chinese, Korean) shows marked text and a candidate window at the caret and does not leak raw keys to shortcuts. — MG ui text input; HIG (manual)
- **SY-237** Caps Lock as input source switch (CJK) is not intercepted as a Caps Lock key. — AK (manual)
- **SY-238** Option-key characters (Opt-E accent) do not trigger Opt-modified shortcuts when the character is typing. — AK
- **SY-239** Numpad keys and the same keys on the main row are distinguishable (key vs location) when needed. — EL KeyboardEvent.location
- **SY-240** Secure input: password fields enable secure event input so other apps cannot keylog, and it is disabled on blur or window close so it is never left on. — AK EnableSecureEventInput
- **SY-241** Password fields disable IME predictions, auto-correct and the emoji picker, and are excluded from Services and spellcheck. — HIG Text fields
- **SY-242** Password text is hidden in accessibility values and not drawn in screenshots/screen sharing where the OS offers exclusion. — AK (manual)
- **SY-243** Global hot keys register via the system (Carbon hot keys / XGrabKey / RegisterHotKey / Wayland GlobalShortcuts portal) and unregister on quit. — MG architecture.md global shortcuts

### Clipboard and data transfer

- **SY-250** Copy writes plain text plus rich formats (RTF/HTML) from rich fields; plain fields write plain text only. — MG clipboard_test.go:34 TestClipboardItemsAndNegotiation
- **SY-251** Paste negotiates the richest format the target accepts and falls back to plain text. — MG clipboard_test.go:34
- **SY-253** Images on the clipboard (PNG/TIFF/PDF) paste into image-capable widgets and can be read from the clipboard in a format they can decode. — MG data-transfer.md
- **SY-254** File copies from Finder appear as file URLs; paste into the app yields the list of files (multiple), including path with spaces and Unicode (NFC/NFD). — MG clipboard_test.go:86 TestClipboardFilesAndConveniences
- **SY-255** The clipboard change count (NSPasteboard.changeCount) is used to detect changes; unchanged count means no re-read. — MG clipboard_watch_test.go:22; AK
- **SY-256** Clipboard watchers share a single watch, do no reads when no one listens, and stop at shutdown or cancel (also from inside the callback). — MG clipboard_watch_test.go:22,134,155,198
- **SY-257** Reading and writing the clipboard from within a clipboard-change callback does not re-enter or deadlock. — MG clipboard_watch_test.go:72
- **SY-258** A watcher registered before the app is ready starts afterwards and gets no lost change. — MG clipboard_watch_test.go:255
- **SY-259** Clipboard changes made by the app itself (provider write) are marked and can be ignored. — MG clipboard_watch_test.go:227
- **SY-260** Lazy (promised) clipboard data uses a provider called when pasted, and provider failures or panics yield empty data, not a crash. — MG clipboard_test.go:134,228 TestClipboardProviderFailures/Reentry
- **SY-261** When another app takes the clipboard, the provider is released and no stale data is served; window closure does not leave a dangling provider. — MG clipboard_test.go:173,252
- **SY-262** A failed write does not clear the existing clipboard content. — MG clipboard_test.go:211
- **SY-263** Concealed/transient write (org.nspasteboard.ConcealedType, TransientType) for password managers hides it from clipboard history, and a subsequent ordinary write drops the mark. — MG clipboard_test.go:275 TestClipboardConcealed
- **SY-264** Copying from a password field is disabled, or marked concealed. — HIG; EL
- **SY-265** Clipboard content persists after the app quits (promised data is resolved on quit before exit). — AK NSPasteboard
- **SY-266** macOS 15.4+ paste privacy prompt: programmatic reads without a user paste gesture are avoided, so no "allow paste" alert appears. — AK NSPasteboard accessBehavior (manual)
- **SY-267** Universal Clipboard from iPhone pastes with slight delay without blocking the UI (read off-thread, with a timeout). — AK (manual)
- **SY-268** Large clipboard payloads (100 MB image/text) do not hang the UI. — robustness
- **SY-269** Drag and drop: dragging text, images and files out of the app and into other apps provides the right pasteboard types and a drag image. — HIG Drag and drop; MG data-transfer.md
- **SY-270** Drop targets highlight on hover, accept or reject by type, show the copy/move/link cursor per modifier (Opt = copy), and accept spring-loading on delay. — HIG Drag and drop
- **SY-271** Dropping files on the window delivers all paths and the drop position; folders and packages (.app) are treated as items. — MG window_state_test.go:532 TestFileDrop
- **SY-272** Drag from the app to another window with a different scale factor keeps the drag image correct. — AK (manual)
- **SY-273** Escape during a drag cancels it, and the source gets an end event with no operation. — HIG
- **SY-274** Drag begins only after a movement threshold, so ordinary clicks do not start drags. — HIG; EL
- **SY-275** Drag and drop works across Spaces/full screen windows, with the Space switching after a delay hover. (manual)
- **SY-276** Promised files (Photos, Mail attachments) are received via file promise and copied to a destination. — AK NSFilePromiseReceiver (manual)

### Files, documents and app lifecycle

- **SY-280** Open/Save panels are native (NSOpenPanel/NSSavePanel), present as sheets for the window, remember last directory, and return security-scoped URLs when sandboxed. — HIG File management; AK
- **SY-281** File dialogs support type filters, multiple selection, directory selection, a default name, and an accessory view; cancelling returns without error. — AK
- **SY-282** The dialogs keep the app responsive: the event loop keeps running and the window repaints while the panel is open. — AK
- **SY-283** A dialog opened while the window is closing or the app is quitting does not crash. — robustness
- **SY-284** Dragging a file onto the Dock/app icon opens it (application:openFiles:), also when the app is not yet running (queued until launch). — AK; MG documents.md
- **SY-285** Double-clicking a file associated with the app opens it in the running instance, not a second one; multiple files open together. — MG documents.md; AK
- **SY-286** Open With and default app registration come from the bundle's document types (CFBundleDocumentTypes/UTIs). — AK
- **SY-287** Custom URL schemes open the app and deliver the URL to a handler. — AK application:openURLs:
- **SY-288** Opening a file already open focuses its window instead of duplicating. — HIG Documents
- **SY-289** Recent documents are noted on open/save (noteNewRecentDocument) and appear in the Dock menu and File > Open Recent. — AK NSDocumentController; MG documents.md
- **SY-290** The document-edited dot shows in the close button when there are unsaved changes, and clears on save. — AK NSWindow.isDocumentEdited; HIG
- **SY-291** Closing a dirty document prompts Save / Don't Save / Cancel as a sheet; quitting with several dirty windows prompts each (or Review Changes). — HIG Documents
- **SY-292** Autosave in place saves without a prompt after changes, with versions (Revert to > Browse All Versions) where the app opts in. — AK NSDocument autosavesInPlace
- **SY-293** Duplicate, Rename, Move To, and Revert in the title bar menu work and update the title/proxy icon. — HIG Documents (manual)
- **SY-294** Document moved or renamed in Finder while open: the title updates and saves go to the new location. — AK NSFilePresenter
- **SY-295** External modification of an open file is detected (file watching) and the user is offered reload. — MG architecture.md watching files; AK
- **SY-296** The proxy icon drags a file reference into other apps and Cmd-click shows the path popup. — HIG (manual)
- **SY-297** Relaunch restores windows and unsaved content (state restoration), including after a force quit or crash where promised. — MG restore_test.go:79 TestKeepState; AK NSWindowRestoration
- **SY-298** The app quits cleanly on Cmd-Q, Dock > Quit, logout and shutdown (applicationShouldTerminate), and cancels shutdown only if truly needed. — AK
- **SY-299** On logout or shutdown, the app saves state quickly and does not hold up the system. — AK NSSupportsSuddenTermination
- **SY-300** Single-instance behaviour: launching a second time activates the first and forwards arguments/files. — EL requestSingleInstanceLock
- **SY-301** Hide (Cmd-H) hides windows and keeps state; unhiding shows them in prior order and key window. — AK
- **SY-302** App activation via Dock click, Cmd-Tab, URL or notification brings the right window forward, un-minimises it, and moves to its Space if configured. — AK

### Notifications, Dock, badges

- **SY-310** User notifications (UserNotifications) work only in a signed bundled app; unbundled runs fall back or fail without crashing. — MG architecture.md notifications
- **SY-311** The app requests notification permission at a meaningful time, not at launch, and handles denial gracefully. — HIG Notifications
- **SY-312** Notifications group by thread identifier, support actions and replies, and clicking one focuses the related window/content. — MG architecture.md notifications
- **SY-313** Notifications are not shown while the app is focused unless the app opts to present them (willPresent). — AK
- **SY-314** Removing delivered notifications by id works, and ClearNotifications clears all including earlier runs'. — MG architecture.md notification removal
- **SY-315** Do Not Disturb/Focus modes silence notifications through the OS without extra app logic; time-sensitive level only when necessary. — HIG (manual)
- **SY-316** Dock badge shows count or text, clears when the condition ends, and does not persist after quit unintentionally. — AK NSDockTile.badgeLabel
- **SY-317** Dock icon bounce (requestUserAttention) is critical only for urgent events, and cancelled when the app activates. — AK
- **SY-318** Dock tile menu items work and update dynamically. — AK
- **SY-319** Progress in the Dock icon is drawn via the dock tile view and updated at a low rate. — AK (manual)
- **SY-320** (later) win: taskbar progress/overlay badge and jump list; linux: launcher count via Unity API where available. — win/linux

### Robustness

- **SY-330** Closing a window during a frame, event callback or animation does not crash or leave dangling references. — robustness
- **SY-331** Rapid appearance switching (10 times quick) does not leak textures or crash. — robustness
- **SY-332** Changing displays or scale during a drag, resize or full screen transition keeps state valid. — robustness
- **SY-333** Every OS notification handler runs on the main/UI thread and does nothing if the app is shutting down. — MG internal/platform
- **SY-334** The app survives with no display attached (headless sleep) and re-attaches on display connection. — AK
- **SY-335** Missing or denied permissions (notifications, files, screen capture, accessibility) produce an explanation, not a silent failure or crash. — HIG Privacy
