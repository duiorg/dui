# CO-001..CO-085: list and tree selection, keys, type-select and tree expansion.
# Fruits and Pick (app co-001) are single-select. Multi-select rows ("Multi fruits", Kiwi..Ugli) and the
# tree (treeitem rows Src, Docs, ...) are not in dui yet, so those tests fail until they are.

def steps [parts: list<any>]: nothing -> string {
	$parts | flatten | str join ";"
}

def sel [label: string]: nothing -> string { $'expect:option "($label)" selected' }
def fsel [label: string]: nothing -> string { $'expect:option "($label)" focused selected' }
def unsel [label: string]: nothing -> string { $'expect-not:option "($label)" selected;expect-not:option "($label)" focused selected' }
def foc [label: string]: nothing -> string { $'expect:option "($label)" focused' }
def nofoc [label: string]: nothing -> string { $'expect-not:option "($label)" focused' }
def says [text: string]: nothing -> string { $'expect:text "($text)"' }
def walk [names: list<string>]: nothing -> list<string> {
	$names
		| each {|name| ['key:down' (fsel $name) $"expect-visible:@option:($name)"] }
		| flatten
}

export def items [] {
	[
		{
			id: "CO-001"
			rule: "Plain click on a row selects only that row, clears others, sets cursor and anchor to it, and gives the list keyboard focus."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				(fsel "Banana")
				(unsel "Apple")
				'key:down'
				(fsel "Blueberry")
				(unsel "Banana")
			])
		}
		{
			id: "CO-002"
			rule: "Cmd+click on an unselected row adds it, moves the cursor and anchor to it, and keeps the rest."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				(fsel "Kiwi")
				'hold:mod'
				'click:@option:Melon'
				'hold:'
				(fsel "Melon")
				(sel "Kiwi")
				'hold:mod'
				'click:@option:Fig'
				'hold:'
				(fsel "Fig")
				(sel "Kiwi")
				(sel "Melon")
				'sclick:@option:Lime'
				(fsel "Lime")
				(sel "Fig")
				(sel "Date")
				(unsel "Kiwi")
				(unsel "Melon")
			])
		}
		{
			id: "CO-003"
			rule: "Cmd+click on a selected row removes it from the selection; the anchor moves to that row."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'hold:mod'
				'click:@option:Melon'
				'hold:'
				'hold:mod'
				'click:@option:Kiwi'
				'hold:'
				(foc "Kiwi")
				(unsel "Kiwi")
				(sel "Melon")
				'sclick:@option:Date'
				(sel "Kiwi")
				(fsel "Date")
				(unsel "Lime")
			])
		}
		{
			id: "CO-004"
			rule: "Cmd+click on the only selected row leaves an empty selection (allowed in multi-select lists)."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'hold:mod'
				'click:@option:Kiwi'
				'hold:'
				(unsel "Kiwi")
				(unsel "Melon")
				(unsel "Papaya")
			])
		}
		{
			id: "CO-005"
			rule: "Shift+click selects the contiguous range from the anchor to the clicked row, replacing the previous selection, and keeps the anchor unchanged."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'click:@option:Melon'
				'sclick:@option:Date'
				(unsel "Kiwi")
				(sel "Melon")
				(sel "Papaya")
				(sel "Fig")
				(fsel "Date")
				(unsel "Lime")
			])
		}
		{
			id: "CO-006"
			rule: "A second Shift+click on another row re-ranges from the same anchor (shrinks or grows or flips direction), not from the last shift target."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Melon'
				'sclick:@option:Date'
				'sclick:@option:Fig'
				(sel "Melon")
				(sel "Papaya")
				(fsel "Fig")
				(unsel "Date")
				'sclick:@option:Lime'
				(sel "Date")
				(fsel "Lime")
				(unsel "Kiwi")
				'sclick:@option:Kiwi'
				(fsel "Kiwi")
				(sel "Melon")
				(unsel "Papaya")
				(unsel "Lime")
			])
		}
		{
			id: "CO-007"
			rule: "Shift+Cmd+click adds the anchor-to-clicked range to the existing selection without removing others."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Lime'
				'hold:mod'
				'click:@option:Kiwi'
				'hold:'
				'hold:shift+mod'
				'click:@option:Fig'
				'hold:'
				(sel "Lime")
				(sel "Kiwi")
				(sel "Melon")
				(sel "Papaya")
				(fsel "Fig")
				(unsel "Date")
			])
		}
		{
			id: "CO-008"
			rule: "Shift+click with no anchor set uses the cursor row, else the first row, as the anchor."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'sclick:@option:Date'
				(sel "Kiwi")
				(fsel "Date")
				(unsel "Lime")
			])
		}
		{
			id: "CO-009"
			rule: "Click on empty space below the last row deselects all (in lists where empty selection is allowed)."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Melon'
				'click:@listbox:Multi fruits~'
				(unsel "Melon")
			])
		}
		{
			id: "CO-010"
			rule: "Click on empty space with Cmd or Shift held does not deselect."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Melon'
				'hold:mod'
				'click:@listbox:Multi fruits~'
				'hold:'
				(fsel "Melon")
				'sclick:@listbox:Multi fruits~'
				(fsel "Melon")
			])
		}
		{
			id: "CO-011"
			rule: "Plain click on an already-selected row in a multi-selection collapses the selection to that row on mouse up, not on mouse down, so a drag of the group can start."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'hold:mod'
				'click:@option:Melon'
				'hold:'
				'press:@option:Kiwi'
				(sel "Melon")
				'release'
				(unsel "Melon")
				(fsel "Kiwi")
			])
		}
		{
			id: "CO-012"
			rule: "Plain click on the already-selected row in a single-selection list keeps it selected and reports no selection change."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				(says "Changes: 1")
				'click:@option:Banana'
				(says "Changes: 1")
				(fsel "Banana")
			])
		}
		{
			id: "CO-013"
			rule: "Single-selection lists ignore Cmd+click toggling and Shift+click ranges: they just select the clicked row (APG: Ctrl+click toggles only in multi-select)."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'hold:mod'
				'click:@option:Mango'
				'hold:'
				(fsel "Mango")
				(unsel "Banana")
				'sclick:@option:Cherry'
				(fsel "Cherry")
				(unsel "Mango")
				(unsel "Blueberry")
				(unsel "Banana")
			])
		}
		{
			id: "CO-014"
			rule: "Mouse down on a row selects it on press when the list supports drag-select or the row is unselected; otherwise selection commits on release."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'press:@option:Melon'
				(fsel "Melon")
				'release'
				(fsel "Melon")
			])
		}
		{
			id: "CO-015"
			rule: "A press that selected a row but ended as a drag away does not swallow the next click on that row."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'drag:@option:Melon>@option:Lime'
				'click:@option:Melon'
				(fsel "Melon")
				(unsel "Papaya")
				(unsel "Lime")
			])
		}
		{
			id: "CO-016"
			rule: "Release of one row and press of another within one frame do not cross: each gets its own selection result."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits); steps are 30 ms apart so they never share a frame"
			steps: (steps [
				'click:@option:Melon'
				'click:@option:Lime'
				(fsel "Lime")
				(unsel "Melon")
			])
		}
		{
			id: "CO-017"
			rule: 'Primary-button click without modifiers reports a "row clicked" event even on the already-selected row; keyboard navigation, Shift-click and Cmd-click do not.'
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				(says "Row clicks: 1")
				'click:@option:Banana'
				(says "Row clicks: 2")
				'key:down'
				(says "Row clicks: 2")
				'hold:mod'
				'click:@option:Mango'
				'hold:'
				(says "Row clicks: 2")
				'sclick:@option:Cherry'
				(says "Row clicks: 2")
			])
		}
		{
			id: "CO-018"
			rule: "Ctrl+click on macOS opens the context menu (does not toggle selection); win/linux: Ctrl+click toggles."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with its context menu"
			steps: (steps [
				'platform:mac'
				'click:@option:Kiwi'
				'hold:ctrl'
				'click:@option:Kiwi'
				'hold:'
				'expect:menuitem'
				'key:esc'
				(fsel "Kiwi")
				'platform:windows'
				'hold:ctrl'
				'click:@option:Melon'
				'hold:'
				(fsel "Melon")
				(sel "Kiwi")
				'hold:ctrl'
				'click:@option:Melon'
				'hold:'
				(unsel "Melon")
				(sel "Kiwi")
			])
		}
		{
			id: "CO-019"
			rule: "Selection changes caused by click report a single change event per gesture, not one per frame."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'idle'
				(says "Changes: 1")
				'click:@option:Cherry'
				'idle'
				(says "Changes: 2")
			])
		}
		{
			id: "CO-020"
			rule: "The selected row shows the accent color while the list has focus and a neutral gray when the list is unfocused (source-list style)."
			app: "co-001"
			manual: "Click a row in the Fruits list: the selected row is blue (accent). Click the Start button: the selected row turns neutral gray. Colour only, so look at it."
		}
		{
			id: "CO-021"
			rule: "Clicking a control inside a row (button, checkbox, disclosure arrow) activates that control and does not change row selection unless specified."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with a checkbox in each row"
			steps: (steps [
				'display:full-keyboard-access=on'
				'click:@option:Melon'
				'click:@checkbox:Star Kiwi'
				'expect:checkbox "Star Kiwi" focused checked'
				(sel "Melon")
				(unsel "Kiwi")
			])
		}
		{
			id: "CO-022"
			rule: "Clicking a row that holds a button on Enter/Space clicks the button when it has focus, rather than the list handling the key."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with a button in each row"
			steps: (steps [
				'display:full-keyboard-access=on'
				'click:@option:Melon'
				'click:@button:Info Kiwi'
				'key:enter'
				'expect:button "Info Kiwi (2)"'
				(sel "Melon")
			])
		}
		{
			id: "CO-023"
			rule: "Hover highlight shows on rows under the pointer without changing selection, and disappears while scrolling with a held drag."
			app: "co-001"
			steps: (steps [
				# the hover fill and its removal during a scroll are visual only
				'hover:@option:Banana'
				'idle'
				(sel "Apple")
				(unsel "Banana")
			])
		}
		{
			id: "CO-024"
			rule: "A press on a row shows a pressed state without selecting when selection happens on release."
			app: "co-001"
			manual: "On the Lists page, press and hold a row in a list that selects on release (not one that selects on press). It shows a pressed look and its selection does not change until you let go."
		}
		{
			id: "CO-025"
			rule: "Down moves the cursor to the next row and, in a selecting list, selects it, replacing the selection; the new row is scrolled into view."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				(walk ["Banana" "Blueberry" "Cherry" "Grape" "Lemon" "Mango" "Orange" "Peach" "Pear" "Plum" "Strawberry"])
				(unsel "Apple")
			])
		}
		{
			id: "CO-026"
			rule: "Up moves the cursor to the previous row; Up on the first row does nothing and does not wrap."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'key:up'
				(fsel "Apple")
				(unsel "Strawberry")
			])
		}
		{
			id: "CO-027"
			rule: "Down on the last row keeps it selected and scrolls it fully into view (no change otherwise)."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'key:end'
				'key:down'
				(fsel "Strawberry")
				'expect-visible:@option:Strawberry'
			])
		}
		{
			id: "CO-028"
			rule: "Home selects the first row and scrolls it to the top edge; End selects the last and scrolls it to the bottom edge."
			app: "co-001"
			steps: (steps [
				'click:@option:Mango'
				'key:home'
				(fsel "Apple")
				'expect-visible:@option:Apple'
				'key:end'
				(fsel "Strawberry")
				'expect-visible:@option:Strawberry'
			])
		}
		{
			id: "CO-029"
			rule: "Cmd+Up goes to the first row and Cmd+Down to the last (macOS equivalent of Home/End on laptops); fn+Up/Down is Page Up/Down."
			app: "co-001"
			steps: (steps [
				'platform:mac' 'click:@option:Banana'
				'key:cmd+down'
				(fsel "Strawberry")
				'key:cmd+up'
				(fsel "Apple")
			])
		}
		{
			id: "CO-030"
			later: "The Windows and Linux rule; on macOS Page Up/Down only scroll (CO-033)"
			rule: "Page Down moves the cursor by about one visible page, keeping the cursor at the same visual offset, and clamps to the last row."
			app: "co-001"
			steps: (steps [
				# macOS Page Up/Down only scroll (CO-033), so this runs with win/linux rules
				'platform:windows'
				'click:@option:Apple'
				'key:pagedown'
				(nofoc "Apple")
				'key:pagedown'
				'key:pagedown'
				(fsel "Strawberry")
			])
		}
		{
			id: "CO-031"
			later: "The Windows and Linux rule; on macOS Page Up/Down only scroll (CO-033)"
			rule: "Page Up mirrors Page Down and clamps to the first row."
			app: "co-001"
			steps: (steps [
				# macOS Page Up/Down only scroll (CO-033), so this runs with win/linux rules
				'platform:windows'
				'click:@option:Apple'
				'key:end'
				'key:pageup'
				'key:pageup'
				(fsel "Apple")
				(unsel "Strawberry")
			])
		}
		{
			id: "CO-032"
			later: "The Windows and Linux rule; on macOS Page Up/Down only scroll (CO-033)"
			rule: "Page Up/Down with variable row heights move by visible rows, not a fixed count."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with rows of different heights; option rows are one fixed height"
			steps: (steps [
				# macOS Page Up/Down only scroll (CO-033), so this runs with win/linux rules
				'platform:windows'
				'click:@option:Kiwi'
				'key:pagedown'
				(nofoc "Kiwi")
				'expect-hidden:@option:Ugli'
			])
		}
		{
			id: "CO-033"
			rule: "On macOS Page Up/Down in a list scroll only (do not move selection); win/linux: they move and select."
			app: "co-001"
			steps: (steps [
				'platform:mac'
				'click:@option:Apple'
				'key:pagedown'
				(fsel "Apple")
				'expect-hidden:@option:Apple'
				'platform:windows'
				'key:pagedown'
				(unsel "Apple")
			])
		}
		{
			id: "CO-034"
			rule: "Shift+Down extends the selection one row from the anchor, keeping the anchor; Shift+Up back over the anchor shrinks then flips direction."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Melon'
				'key:shift+down'
				'key:shift+down'
				(fsel "Fig")
				(sel "Melon")
				(sel "Papaya")
				(unsel "Kiwi")
				'key:shift+up'
				'key:shift+up'
				(fsel "Melon")
				(unsel "Papaya")
				(unsel "Fig")
				'key:shift+up'
				(fsel "Kiwi")
				(sel "Melon")
				(unsel "Papaya")
			])
		}
		{
			id: "CO-035"
			rule: "Shift+Home extends from the anchor to the first row; Shift+End to the last."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Melon'
				'key:shift+end'
				(fsel "Ugli")
				(unsel "Kiwi")
				(sel "Lime")
				'key:shift+home'
				(fsel "Kiwi")
				(sel "Melon")
				(unsel "Lime")
			])
		}
		{
			id: "CO-036"
			rule: "Shift+Page Down/Up extends the selection by a page from the anchor."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'key:shift+pagedown'
				(sel "Kiwi")
				(sel "Melon")
				(unsel "Ugli")
				'key:shift+pageup'
				(fsel "Kiwi")
				(unsel "Melon")
				(unsel "Lime")
			])
		}
		{
			id: "CO-037"
			rule: "Shift+Down at the last row does nothing and keeps the range."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'key:shift+end'
				(fsel "Ugli")
				'key:shift+down'
				(fsel "Ugli")
				(sel "Kiwi")
				(sel "Raisin")
			])
		}
		{
			id: "CO-038"
			rule: "Shift+arrow after a click uses the clicked row as anchor, even after a rebuild/re-render of the list."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Fig'
				'wait:500'
				'key:shift+down'
				(fsel "Date")
				(sel "Fig")
				(unsel "Kiwi")
			])
		}
		{
			id: "CO-039"
			rule: "Down after Shift extension collapses the selection to the single row below the cursor."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'click:@option:Kiwi'
				'sclick:@option:Date'
				'key:down'
				(fsel "Lime")
				(unsel "Kiwi")
				(unsel "Date")
				(unsel "Melon")
			])
		}
		{
			id: "CO-040"
			rule: "Cmd+A selects all rows in a multi-select list; in single-select it does nothing."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits); the second half checks Fruits"
			steps: (steps [
				'click:@option:Kiwi'
				'key:mod+a'
				(fsel "Kiwi")
				(sel "Ugli")
				(sel "Raisin")
				'click:@option:Banana'
				'key:mod+a'
				(fsel "Banana")
				(unsel "Apple")
				(unsel "Mango")
			])
		}
		{
			id: "CO-041"
			rule: "Cmd+A selects all, including off-screen rows, without building them."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits). The unbuilt-rows part is not observable from the dump"
			steps: (steps [
				'click:@option:Kiwi'
				'key:mod+a'
				(sel "Ugli")
				'expect-hidden:@option:Ugli'
			])
		}
		{
			id: "CO-042"
			rule: "Escape clears the selection in a multi-select list when no popup/drag/edit is active; in single-select it does nothing."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits); the second half checks Fruits"
			steps: (steps [
				'click:@option:Kiwi'
				'sclick:@option:Date'
				'key:esc'
				(unsel "Kiwi")
				(unsel "Date")
				'click:@option:Banana'
				'key:esc'
				(fsel "Banana")
			])
		}
		{
			id: "CO-043"
			rule: "Escape does not clear the selection while a drag, rename, menu, or type-select search is active; it cancels that first."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with a row context menu; the last half checks type-select in Fruits"
			steps: (steps [
				'click:@option:Kiwi'
				'sclick:@option:Date'
				'rclick:@option:Fig'
				'expect:menuitem'
				'key:esc'
				'expect-not:menuitem'
				(sel "Kiwi")
				(fsel "Date")
				'key:esc'
				(unsel "Kiwi")
				(unsel "Date")
				'click:@option:Banana'
				'type:c'
				'key:esc'
				(fsel "Cherry")
			])
		}
		{
			id: "CO-044"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Ctrl+Up/Down moves the cursor without changing selection; Ctrl+Space toggles the cursor row."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'platform:windows'
				'click:@option:Kiwi'
				'key:ctrl+down'
				(foc "Melon")
				(unsel "Melon")
				(sel "Kiwi")
				'key:ctrl+space'
				(fsel "Melon")
			])
		}
		{
			id: "CO-045"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: Ctrl+Shift+Up/Down moves the cursor and extends selection."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'platform:windows'
				'click:@option:Kiwi'
				'key:ctrl+shift+down'
				'key:ctrl+shift+down'
				(fsel "Papaya")
				(sel "Kiwi")
				(sel "Melon")
				(unsel "Fig")
			])
		}
		{
			id: "CO-046"
			rule: "Space on a macOS list does not change selection (it opens Quick Look in Finder-style apps); in focus-and-select-separate lists (APG multi-select) Space toggles the cursor row."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'platform:mac'
				'click:@option:Kiwi'
				'key:space'
				(fsel "Kiwi")
				(unsel "Melon")
				'platform:windows'
				'key:ctrl+down'
				'key:space'
				(fsel "Melon")
				(sel "Kiwi")
			])
		}
		{
			id: "CO-047"
			rule: 'Enter on the selected row(s) triggers the "open/submit" action once per press.'
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:enter'
				(says "Opened: 1")
				'key:enter'
				(says "Opened: 2")
			])
		}
		{
			id: "CO-048"
			rule: "Enter with an empty selection does nothing."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:tab'
				(foc "Red")
				'key:enter'
				(says "Opened: 0")
				(unsel "Red")
			])
		}
		{
			id: "CO-049"
			rule: "Key auto-repeat of Down moves one row per repeat and keeps the cursor row visible every frame."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'repeat:6|key:down'
				(fsel "Mango")
				'expect-visible:@option:Mango'
				'repeat:5|key:down'
				(fsel "Strawberry")
				'expect-visible:@option:Strawberry'
			])
		}
		{
			id: "CO-050"
			rule: "The cursor row (focus ring/indicator) and the selected set are distinct; with Cmd+arrow-style navigation (win/linux Ctrl+arrow) the cursor can sit on an unselected row and shows a focus ring."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits)"
			steps: (steps [
				'platform:mac'
				'click:@option:Kiwi'
				'key:cmd+down'
				(foc "Ugli")
				(unsel "Ugli")
				(sel "Kiwi")
				'platform:windows'
				'key:ctrl+up'
				(foc "Tangerine")
				(sel "Kiwi")
			])
		}
		{
			id: "CO-051"
			rule: "Tab enters the collection as a single tab stop, landing on the last-focused/selected row (else the first); Tab again leaves it."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:tab'
				(nofoc "Banana")
				'key:shift+tab'
				(foc "Banana")
				'key:tab'
				(nofoc "Banana")
			])
		}
		{
			id: "CO-052"
			rule: "Shift+Tab into the collection lands on the same remembered row as Tab does."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:down'
				'key:tab'
				(nofoc "Blueberry")
				'key:shift+tab'
				(foc "Blueberry")
			])
		}
		{
			id: "CO-053"
			rule: "Focusing the collection by Tab with no selection does not change the selection (focus lands on the first row but does not select it)."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:tab'
				(foc "Red")
				(unsel "Red")
				(unsel "Green")
				(unsel "Blue")
			])
		}
		{
			id: "CO-054"
			rule: "Focusing by Tab on a single-select list with focus-follows-selection selects the focused row only if the app opts in; default leaves selection alone."
			app: "co-001"
			steps: (steps [
				# the opt-in has no app setting; only the default is checked
				'click:@option:Banana'
				'key:tab'
				(foc "Red")
				(unsel "Red")
				(sel "Banana")
			])
		}
		{
			id: "CO-055"
			rule: "Arrow keys are ignored (and left for scrolling or parents) when a modifier combination like Cmd+Option is not defined."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:mod+alt+down'
				(fsel "Banana")
				(unsel "Blueberry")
			])
		}
		{
			id: "CO-056"
			rule: "Typing a printable character moves the cursor (and selects) to the first row whose label starts with it, case-insensitively."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:M'
				(fsel "Mango")
			])
		}
		{
			id: "CO-057"
			rule: "Typing the same character again moves to the next row that starts with that character, wrapping around."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:b'
				(fsel "Banana")
				'type:b'
				(fsel "Blueberry")
				'type:b'
				(fsel "Banana")
			])
		}
		{
			id: "CO-058"
			rule: "Typing several characters within the pause window matches the first row starting with the whole string."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:b'
				'type:l'
				(fsel "Blueberry")
			])
		}
		{
			id: "CO-059"
			rule: "After a pause of about 1 second the typed string resets and the next character starts a new search."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:b'
				'wait:1500'
				'type:l'
				(fsel "Lemon")
			])
		}
		{
			id: "CO-060"
			rule: "Each typed character restarts the pause timer (the window measures from the last keystroke)."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:b'
				'wait:500'
				'type:l'
				'wait:600'
				'type:a'
				(fsel "Blueberry")
			])
		}
		{
			id: "CO-061"
			rule: "A space is part of the typed string only once a character was typed; a leading space is not type-select (Space acts as select/toggle)."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'key:tab'
				'key:space'
				(fsel "Red")
				'type:g'
				(fsel "Green")
			])
		}
		{
			id: "CO-062"
			rule: "Type-select ignores keys pressed with Cmd or Ctrl (shortcuts), but accepts Shift for capital letters."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'key:mod+b'
				(fsel "Apple")
				'type:B'
				(fsel "Banana")
			])
		}
		{
			id: "CO-063"
			rule: "Type-select searches search all rows, including off-screen rows in a virtualized list, using the accessible label."
			app: "co-001"
			steps: (steps [
				'click:@option:Apple'
				'type:s'
				(fsel "Strawberry")
				'expect-visible:@option:Strawberry'
			])
		}
		{
			id: "CO-064"
			rule: "Type-select with no match leaves the cursor and selection unchanged."
			app: "co-001"
			steps: (steps [
				'click:@option:Banana'
				'type:x'
				(fsel "Banana")
			])
		}
		{
			id: "CO-065"
			rule: "In a tree, type-select considers only visible rows (children of collapsed nodes are skipped)."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Src'
				'type:v'
				'expect:treeitem "Src" focused'
				'expect-not:treeitem "view.odin"'
			])
		}
		{
			id: "CO-066"
			rule: "Type-select compares by locale-aware collation (accents, case folded)."
			app: "co-001"
			manual: "On a list with accented rows (for example Élan and Eel), type e and then the accented letter. Typing e should match Élan and Eel the way the locale collates them."
		}
		{
			id: "CO-067"
			rule: "Type-select works while rows hold a custom label only if the row exposes one; rows with button content use their declared label."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) whose rows hold a button and a declared label"
			steps: (steps [
				'click:@option:Melon'
				'type:ki'
				(fsel "Kiwi")
			])
		}
		{
			id: "CO-068"
			rule: "Type-select does not start while a text input/rename field in the collection has focus."
			app: "co-001"
			needs: "multi-select listbox (Multi fruits) with an editable row"
			steps: (steps [
				'click:@option:Kiwi'
				'click:@textbox:Rename Kiwi'
				'type:me'
				'expect:textbox "Rename Kiwi" value="me"'
				(unsel "Melon")
			])
		}
		{
			id: "CO-069"
			rule: "Right on a collapsed branch expands it and keeps the cursor on it."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Docs'
				'key:right'
				'expect:treeitem "readme.md"'
				'expect:treeitem "Docs" focused'
			])
		}
		{
			id: "CO-070"
			rule: "Right on an expanded branch moves the cursor to its first child."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Docs'
				'key:right'
				'key:right'
				'expect:treeitem "readme.md" focused'
			])
		}
		{
			id: "CO-071"
			rule: "Right on a leaf does nothing."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:util.odin'
				'key:right'
				'expect:treeitem "util.odin" focused'
			])
		}
		{
			id: "CO-072"
			rule: "Left on an expanded branch collapses it and keeps the cursor on it."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Src'
				'key:left'
				'expect-not:treeitem "util.odin"'
				'expect:treeitem "Src" focused'
			])
		}
		{
			id: "CO-073"
			rule: "Left on a collapsed branch or a leaf moves the cursor to its parent."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:app'
				'key:left'
				'expect:treeitem "Src" focused'
				'click:@treeitem:util.odin'
				'key:left'
				'expect:treeitem "Src" focused'
			])
		}
		{
			id: "CO-074"
			rule: "Left on a top-level collapsed row does nothing."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Docs'
				'key:left'
				'expect:treeitem "Docs" focused'
				'expect-not:treeitem "readme.md"'
			])
		}
		{
			id: "CO-075"
			rule: "RTL: Left expands/goes to first child and Right collapses/goes to parent."
			app: "co-001"
			needs: "tree widget (treeitem rows) and the rtl:on step (proposed, not in dui yet)"
			steps: (steps [
				'rtl:on'
				'click:@treeitem:Docs'
				'key:left'
				'expect:treeitem "readme.md"'
				'key:left'
				'expect:treeitem "readme.md" focused'
				'key:right'
				'expect:treeitem "Docs" focused'
				'key:right'
				'expect-not:treeitem "readme.md"'
			])
		}
		{
			id: "CO-076"
			rule: "Down/Up in a tree move through visible rows only, in display order, crossing depth levels."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Src'
				'key:down'
				'expect:treeitem "app" focused'
				'key:down'
				'expect:treeitem "util.odin" focused'
				'key:down'
				'expect:treeitem "Docs" focused'
				'key:up'
				'expect:treeitem "util.odin" focused'
			])
		}
		{
			id: "CO-077"
			rule: "Home/End move to the first/last visible row."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:util.odin'
				'key:home'
				'expect:treeitem "Src" focused'
				'key:end'
				'expect:treeitem "Notes" focused'
			])
		}
		{
			id: "CO-078"
			rule: "Collapsing a branch that contains the cursor or selected descendants moves the cursor to the collapsed branch."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:util.odin'
				'click:@treeitem:Src^+8'
				'expect:treeitem "Src" focused'
				'expect-not:treeitem "util.odin"'
			])
		}
		{
			id: "CO-079"
			rule: "Collapsing a branch keeps hidden selected descendants selected (AppKit) or deselects them (Finder list); decide and apply consistently."
			app: "co-001"
			manual: "Select util.odin in the Project tree, collapse Src with its arrow, then expand it again. Decide which rule the app follows (still selected, as in AppKit, or deselected, as in the Finder list) and check that it holds every time."
		}
		{
			id: "CO-080"
			rule: "Option+click on a disclosure arrow expands or collapses the branch and all its descendants (macOS); win/linux: Shift+click is not defined."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'platform:mac'
				'aclick:@treeitem:Src^+8'
				'expect-not:treeitem "util.odin"'
				'aclick:@treeitem:Src^+8'
				'expect:treeitem "view.odin"'
			])
		}
		{
			id: "CO-081"
			rule: "Option+Right expands a branch and all its descendants; Option+Left collapses it and all descendants (Finder list view)."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Src'
				'key:alt+left'
				'expect-not:treeitem "util.odin"'
				'key:alt+right'
				'expect:treeitem "view.odin"'
			])
		}
		{
			id: "CO-082"
			rule: "`*` (asterisk) expands all siblings at the same level as the cursor row."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Docs'
				'type:*'
				'expect:treeitem "readme.md"'
			])
		}
		{
			id: "CO-083"
			rule: "Clicking the disclosure arrow toggles expansion without changing the selection or taking focus away from the cursor row."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:util.odin'
				'click:@treeitem:Docs^+8'
				'expect:treeitem "readme.md"'
				'expect:treeitem "util.odin" focused selected'
			])
		}
		{
			id: "CO-084"
			rule: "Double click on a branch row opens/toggles it per app convention (Finder list: opens the item, does not toggle)."
			app: "co-001"
			manual: "Double-click the Docs row in the Project tree. Check that it follows the app's convention (Finder list: the item opens and the branch does not toggle) and do the same on every double click."
		}
		{
			id: "CO-085"
			rule: "Click on a branch row's label selects it and does not toggle expansion (except in sidebars, where section titles toggle)."
			app: "co-001"
			needs: "tree widget (treeitem rows)"
			steps: (steps [
				'click:@treeitem:Docs'
				'expect:treeitem "Docs" focused'
				'expect-not:treeitem "readme.md"'
			])
		}
	]
}
