# WP-099..WP-193: switch, slider, range slider, spin button, select, combobox, menu button.

const SLIDER_APP = "wp-099-sliders"
const SELECT_APP = "wp-099-select"
const NO_RANGE = "no range slider in dui; assumes Minimum and Maximum thumbs on 0..100 starting at 20 and 80"
const NO_SPIN = "no spin button in dui; assumes a spinbutton Quantity 0..100 step 1 starting at 5, Increase and Decrease buttons, after a textbox Name"

def sj [lines: list<string>]: nothing -> string {
	$lines | str join ";"
}

def rep [step: string, n: int]: nothing -> list<string> {
	1..$n | each { $step }
}

export def items [] {
	[
		{
			id: "WP-099"
			rule: 'A switch takes effect at once with no Apply, and Enter in a text field does not toggle it'
			steps: (sj [
				'display:full-keyboard-access=on'
				'idle'
				'click:@option:Forms'
				'idle'
				'click:@textbox:Name'
				'key:enter'
				'wait:100'
				'expect-not:switch "Email notifications" checked'
				'expect-not:switch "Email notifications" focused'
				'click:@switch:Email notifications'
				'wait:300'
				'expect:switch "Email notifications" focused checked'
			])
		}
		{
			id: "WP-100"
			rule: 'Right/Up arrow increases by one step; Left/Down decreases by one step'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'expect:slider "Volume" value="0"'
				'key:right'
				'expect:slider "Volume" value="1"'
				'key:up'
				'expect:slider "Volume" value="2"'
				'key:left'
				'expect:slider "Volume" value="1"'
				'key:down'
				'expect:slider "Volume" value="0"'
			])
		}
		{
			id: "WP-101"
			rule: 'Home sets the minimum and End sets the maximum'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:end'
				'expect:slider "Volume" value="100"'
				'key:home'
				'expect:slider "Volume" value="0"'
			])
		}
		{
			id: "WP-102"
			rule: 'Page Up/Down change by a larger step (10% of the range or 10 steps)'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'key:pageup'
				'expect:slider "Volume" value="10"'
				'key:pagedown'
				'expect:slider "Volume" value="0"'
				'key:pageup'
				'key:pageup'
				'expect:slider "Volume" value="20"'
			])
		}
		{
			id: "WP-103"
			rule: 'Shift+Arrow changes the value by the large step'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'key:shift+right'
				'expect:slider "Volume" value="10"'
				'key:shift+left'
				'expect:slider "Volume" value="0"'
			])
		}
		{
			id: "WP-104"
			rule: 'Values clamp to min and max and snap to step multiples relative to min'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Level^'
				'key:home'
				'expect:slider "Level" value="5"'
				'key:left'
				'expect:slider "Level" value="5"'
				'key:right'
				'expect:slider "Level" value="15"'
				'key:end'
				'expect:slider "Level" value="95"'
				'key:right'
				'expect:slider "Level" value="95"'
			])
		}
		{
			id: "WP-105"
			rule: 'Dragging the thumb keeps the initial grab offset, with no jump to the pointer centre'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'expect:slider "Volume" value="0"'
				'click:@slider:Volume^+11'
				'expect:slider "Volume" value="0"'
				'drag:@slider:Volume^+11>@slider:Volume^+71'
				'expect:slider "Volume" value="21"'
			])
		}
		{
			id: "WP-106"
			rule: 'Pressing on the track jumps the thumb there, then continues as a drag if the pointer moves'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume'
				'expect:slider "Volume" value="50"'
				'drag:@slider:Volume>@slider:Volume~'
				'expect:slider "Volume" value="100"'
			])
		}
		{
			id: "WP-107"
			rule: 'Track click: macOS jumps the thumb under the pointer; Windows pages by a large step toward it'
			app: $SLIDER_APP
			steps: (sj [
				'platform:mac'
				'idle'
				'click:@slider:Volume'
				'expect:slider "Volume" value="50"'
				'key:home'
				'platform:windows'
				'click:@slider:Volume'
				'expect:slider "Volume" value="10"'
			])
		}
		{
			id: "WP-108"
			rule: 'Drag keeps tracking when the pointer leaves the track perpendicular to its axis'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'platform:mac'
				'drag:@slider:Volume^>@textbox:Name'
				'expect:slider "Volume" value="50"'
				'platform:linux'
				'key:end'
				'drag:@slider:Volume^>@textbox:Name'
				'expect:slider "Volume" value="50"'
				'platform:windows'
				'key:home'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'expect:slider "Volume" value="50"'
				'drag:@slider:Volume>@textbox:Name^'
				'expect:slider "Volume" value="0"'
			])
		}
		{
			id: "WP-109"
			rule: 'Drag snaps to the nearest tick; keyboard steps follow the ticks'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'platform:mac'
				'click:@slider:Ticks^+145'
				'expect:slider "Ticks" value="75"'
				'key:home'
				'key:right'
				'expect:slider "Ticks" value="25"'
				'key:right'
				'expect:slider "Ticks" value="50"'
				'platform:linux'
				'key:home'
				'click:@slider:Ticks^+145'
				'expect:slider "Ticks" value="75"'
				'key:home'
				'key:right'
				'expect:slider "Ticks" value="25"'
				'key:right'
				'expect:slider "Ticks" value="50"'
				'platform:windows'
				'key:home'
				'drag:@slider:Ticks^>@slider:Ticks^+145'
				'expect:slider "Ticks" value="75"'
				'key:home'
				'key:right'
				'expect:slider "Ticks" value="25"'
				'key:right'
				'expect:slider "Ticks" value="50"'
			])
		}
		{
			id: "WP-110"
			rule: 'Escape during a thumb drag restores the value from before the drag'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume'
				'expect:slider "Volume" value="50"'
				'press:@slider:Volume'
				'move:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'key:esc'
				'expect:slider "Volume" value="50"'
				'release'
				'expect:slider "Volume" value="50"'
			])
		}
		{
			id: "WP-111"
			rule: 'The value changes continuously during a drag; the single commit on release is not checked here'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'platform:mac'
				'press:@slider:Volume'
				'move:@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'move:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'release'
				'expect:slider "Volume" value="100"'
				'platform:linux'
				'press:@slider:Volume'
				'move:@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'move:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'release'
				'expect:slider "Volume" value="100"'
				'platform:windows'
				'key:home'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'expect:slider "Volume" value="50"'
				'press:@slider:Volume'
				'move:@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'move:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'release'
				'expect:slider "Volume" value="100"'
			])
		}
		{
			id: "WP-112"
			rule: 'The thumb is the focusable element with role slider and its value'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@textbox:Name'
				'key:tab'
				'expect:slider "Volume" value="40" focused'
			])
		}
		{
			id: "WP-113"
			rule: 'A wheel over a focused slider does not change its value by default'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'wheel:@slider:Volume|-120'
				'wait:200'
				'expect:slider "Volume" value="0"'
			])
		}
		{
			id: "WP-114"
			rule: 'Up increases and Down decreases; a vertical slider keeps that, and RTL flips the horizontal axis'
			app: $SLIDER_APP
			needs: "dui has no layout direction, so the RTL part is not checked"
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'key:up'
				'expect:slider "Volume" value="1"'
				'key:down'
				'expect:slider "Volume" value="0"'
				'a11y:focus|@slider:Height'
				'key:home'
				'key:up'
				'expect:slider "Height" value="1"'
				'key:down'
				'expect:slider "Height" value="0"'
				'expect-state:@slider:Height|vertical'
			])
		}
		{
			id: "WP-115"
			rule: 'A value label shows while dragging or adjusting by keyboard, follows the thumb, and hides on blur'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume'
				'key:right'
				'expect:tooltip "51"'
				'key:tab'
				'expect-not:tooltip "51"'
			])
		}
		{
			id: "WP-116"
			rule: 'A disabled slider ignores pointer and keyboard, is dimmed and takes no focus'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Muted'
				'key:right'
				'expect:slider "Muted" value="30" disabled'
			])
		}
		{
			id: "WP-117"
			rule: 'The thumb hit area reaches past the track ends, so min and max are reachable with the pointer'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'platform:mac'
				'click:@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'click:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'platform:linux'
				'click:@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'click:@slider:Volume~'
				'expect:slider "Volume" value="100"'
				'platform:windows'
				'key:home'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'key:pageup'
				'expect:slider "Volume" value="50"'
				'drag:@slider:Volume>@slider:Volume^'
				'expect:slider "Volume" value="0"'
				'drag:@slider:Volume^>@slider:Volume~'
				'expect:slider "Volume" value="100"'
			])
		}
		{
			id: "WP-118"
			rule: 'Double-click on the thumb resets the slider to its default value'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@slider:Volume^'
				'key:home'
				'dbl:@slider:Volume^+11'
				'expect:slider "Volume" value="40"'
			])
		}
		{
			id: "WP-119"
			rule: 'Min and max icons or labels at the slider ends are decorative and not hit targets unless specified'
			manual: "Use a slider with icons at its ends, such as a macOS volume control. Click each end icon. The value must not change unless the design says that icon steps to min or max, and the icon must not get a thumb-style pressed look."
		}
		{
			id: "WP-120"
			rule: 'Float steps do not drift: ten steps of 0.1 from 0 give 1, not 0.99999994'
			app: $SLIDER_APP
			steps: (sj ([
				'idle'
				'click:@slider:Fine^'
				'key:home'
			] ++ (rep 'key:right' 10) ++ [
				'expect:slider "Fine" value="1"'
			]))
		}
		{
			id: "WP-121"
			rule: 'Pressing the track while focus is elsewhere moves focus to the thumb'
			app: $SLIDER_APP
			steps: (sj [
				'idle'
				'click:@textbox:Name'
				'click:@slider:Volume'
				'expect:slider "Volume" value="50" focused'
			])
		}
		{
			id: "WP-122"
			rule: 'Two thumbs, each a Tab stop; arrows and Home/End move only that thumb'
			needs: NO_RANGE
			steps: (sj [
				'idle'
				'click:@slider:Minimum'
				'key:home'
				'key:right'
				'expect:slider "Minimum" value="1"'
				'expect:slider "Maximum" value="80"'
				'key:tab'
				'key:left'
				'expect:slider "Maximum" value="79"'
				'expect:slider "Minimum" value="1"'
			])
		}
		{
			id: "WP-123"
			rule: 'Thumbs cannot cross: the lower thumb is limited by the upper one, and the reverse'
			needs: NO_RANGE
			steps: (sj [
				'idle'
				'click:@slider:Minimum'
				'key:end'
				'expect:slider "Minimum" value="80"'
				'key:right'
				'expect:slider "Minimum" value="80"'
				'key:tab'
				'key:left'
				'expect:slider "Maximum" value="80"'
			])
		}
		{
			id: "WP-124"
			rule: 'Home and End on a thumb go to its allowed bound, the min or the other thumb'
			needs: NO_RANGE
			steps: (sj [
				'idle'
				'click:@slider:Minimum'
				'key:end'
				'expect:slider "Minimum" value="80"'
				'key:tab'
				'key:end'
				'expect:slider "Maximum" value="100"'
			])
		}
		{
			id: "WP-125"
			rule: 'Click on the range track moves the nearest thumb; ties go to the thumb that can move that way'
			manual: "Make a range slider with thumbs at 20 and 80. Click at the midpoint 50: one thumb moves and the other stays. Then click near 25 and near 75: the nearest thumb moves each time. For the midpoint tie, the thumb that can move toward the click should move."
		}
		{
			id: "WP-126"
			rule: 'When both thumbs share the end of the range, the one that can still move away is drawn on top'
			manual: "Drag both thumbs of a range slider to the maximum so they overlap at the end. The thumb drawn on top must be the one that can move back down. Drag it and confirm the other thumb is not stuck under it."
		}
		{
			id: "WP-127"
			rule: 'Dragging the bar between the thumbs moves both and keeps their width, if the widget supports it'
			manual: "On a range slider that supports dragging its bar, press on the bar between the thumbs and drag. Both thumbs must move together with the gap unchanged. If the widget has no bar drag, record it as not supported."
		}
		{
			id: "WP-128"
			rule: 'Each thumb has its own accessible name (Minimum or Maximum) and value'
			needs: NO_RANGE
			steps: (sj [
				'idle'
				'expect:slider "Minimum" value="20"'
				'expect:slider "Maximum" value="80"'
			])
		}
		{
			id: "WP-129"
			rule: 'Up increases by a step and Down decreases; Page Up/Down step more; Home and End go to min and max'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:up'
				'expect:spinbutton "Quantity" value="6"'
				'key:down'
				'key:down'
				'expect:spinbutton "Quantity" value="4"'
				'key:pageup'
				'expect:spinbutton "Quantity" value="14"'
				'key:pagedown'
				'expect:spinbutton "Quantity" value="4"'
				'key:home'
				'expect:spinbutton "Quantity" value="0"'
				'key:end'
				'expect:spinbutton "Quantity" value="100"'
			])
		}
		{
			id: "WP-130"
			rule: 'Up and Down are used as steps and do not move the caret vertically through the text'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:right' 'key:right'
				'expect-sel:@spinbutton:Quantity|1,1'
				'key:up'
				'expect:spinbutton "Quantity" value="6"'
				'expect-sel:@spinbutton:Quantity|1,1'
			])
		}
		{
			id: "WP-131"
			rule: 'Shift+Arrow steps by 10x and Alt/Option+Arrow steps by 0.1x'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:shift+up'
				'expect:spinbutton "Quantity" value="15"'
				'key:alt+up'
				'expect:spinbutton "Quantity" value="15.1"'
			])
		}
		{
			id: "WP-132"
			rule: 'Holding a stepper arrow steps at once, then repeats while held'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'press:@button:Increase'
				'wait:50'
				'expect:spinbutton "Quantity" value="6"'
				'wait:1200'
				'expect-not:spinbutton "Quantity" value="6"'
				'release'
			])
		}
		{
			id: "WP-133"
			rule: 'Moving off a pressed stepper arrow pauses the repeat; moving back resumes it'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'press:@button:Increase'
				'wait:50'
				'move:0,0'
				'wait:1000'
				'expect:spinbutton "Quantity" value="6"'
				'move:@button:Increase'
				'wait:1000'
				'expect-not:spinbutton "Quantity" value="6"'
				'release'
			])
		}
		{
			id: "WP-134"
			rule: 'Releasing the pointer outside the arrow stops the repeat and leaves no timer running'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'press:@button:Increase'
				'wait:50'
				'move:0,0'
				'release'
				'move:@button:Increase'
				'wait:1000'
				'expect:spinbutton "Quantity" value="6"'
			])
		}
		{
			id: "WP-135"
			rule: 'Stepper arrows are not Tab stops; clicking one focuses the field and keeps its text selected'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@textbox:Name'
				'key:tab'
				'expect:spinbutton "Quantity" value="5" focused'
				'key:tab'
				'expect-not:button "Increase" focused'
				'click:@spinbutton:Quantity'
				'key:mod+a'
				'click:@button:Increase'
				'expect:spinbutton "Quantity" value="6" focused'
				'expect-sel:@spinbutton:Quantity|0,1'
			])
		}
		{
			id: "WP-136"
			rule: 'When the value equals max, the up arrow is disabled and the repeat stops'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:end'
				'expect:spinbutton "Quantity" value="100"'
				'expect:button "Increase" disabled'
				'key:up'
				'expect:spinbutton "Quantity" value="100"'
			])
		}
		{
			id: "WP-137"
			rule: 'Typed text is validated on commit; invalid text reverts to the last valid value on blur'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:mod+a'
				'type:abc'
				'key:tab'
				'expect:spinbutton "Quantity" value="5"'
			])
		}
		{
			id: "WP-138"
			rule: 'Enter commits the typed value and keeps focus; Escape reverts to the last committed value'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:mod+a'
				'type:42'
				'key:enter'
				'expect:spinbutton "Quantity" value="42" focused'
				'key:mod+a'
				'type:7'
				'key:esc'
				'expect:spinbutton "Quantity" value="42"'
			])
		}
		{
			id: "WP-139"
			rule: 'A committed value is clamped to min and max and snapped to the step'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:mod+a'
				'type:500'
				'key:enter'
				'expect:spinbutton "Quantity" value="100"'
				'key:mod+a'
				'type:7.4'
				'key:enter'
				'expect:spinbutton "Quantity" value="7"'
			])
		}
		{
			id: "WP-140"
			rule: 'Locale-aware parsing: a decimal comma is accepted in comma locales'
			manual: "Set the macOS region to a comma-decimal locale such as German. In a number field type 2,5 and press Enter. It must be accepted and read as 2.5 (shown as 2,5). Then check a group separator such as 1.000 is handled."
		}
		{
			id: "WP-141"
			rule: 'Typed math expressions such as 10+5*2 are evaluated on commit, and invalid ones revert'
			manual: "In a number field type 10+5*2 and press Enter. Optional feature: if it evaluates, the field shows 20. Type 5** and press Enter: the value must revert to the last valid number. If the widget does not evaluate expressions, record it as not supported."
		}
		{
			id: "WP-142"
			rule: 'A wheel over a focused number field steps it by one, up increases; never when unfocused'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'wheel:@spinbutton:Quantity|120'
				'wait:100'
				'expect:spinbutton "Quantity" value="5"'
				'click:@spinbutton:Quantity'
				'wheel:@spinbutton:Quantity|120'
				'wait:100'
				'expect:spinbutton "Quantity" value="6"'
			])
		}
		{
			id: "WP-143"
			rule: 'Dragging the label scrubs the value horizontally'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'drag:@text:Quantity>@text:Quantity~+40'
				'expect-not:spinbutton "Quantity" value="5"'
			])
		}
		{
			id: "WP-144"
			rule: 'A scrub drag shows no text selection, and undo does not take it back: the new value drops the field''s text history'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'drag:@text:Quantity>@text:Quantity~+40'
				'expect-sel:@spinbutton:Quantity|none'
				'key:mod+z'
				'expect-not:spinbutton "Quantity" value="5"'
			])
		}
		{
			id: "WP-145"
			rule: 'A click on the label without dragging focuses the field and selects its content'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@text:Quantity'
				'expect:spinbutton "Quantity" value="5" focused'
				'expect-sel:@spinbutton:Quantity|0,1'
			])
		}
		{
			id: "WP-146"
			rule: 'Tab into a number field selects all its text, and typing replaces it'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@textbox:Name'
				'key:tab'
				'expect-sel:@spinbutton:Quantity|0,1'
				'type:9'
				'expect:spinbutton "Quantity" value="9"'
			])
		}
		{
			id: "WP-147"
			rule: 'Increment and decrement keep the unit suffix, such as 12 px'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Width'
				'expect:spinbutton "Width" value="12 px"'
				'key:up'
				'expect:spinbutton "Width" value="13 px"'
			])
		}
		{
			id: "WP-148"
			rule: 'From an empty field, Up starts at min or 0 (or the step)'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'key:mod+a'
				'key:backspace'
				'key:up'
				'expect:spinbutton "Quantity" value="0"'
			])
		}
		{
			id: "WP-149"
			rule: 'The value is exposed as the aria value; the value is omitted when the field is empty'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'expect:spinbutton "Quantity" value="5"'
				'key:mod+a'
				'key:backspace'
				'expect-not:spinbutton "Quantity" value='
			])
		}
		{
			id: "WP-150"
			rule: 'A read-only field allows selecting and copying, but arrows and the wheel do not change it'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Locked'
				'key:mod+a'
				'expect-sel:@spinbutton:Locked|0,1'
				'key:up'
				'expect:spinbutton "Locked" value="5"'
				'wheel:@spinbutton:Locked|120'
				'expect:spinbutton "Locked" value="5"'
				'key:mod+c'
				'expect-clip:5'
			])
		}
		{
			id: "WP-151"
			rule: 'Press-and-hold on a stepper does not start a text selection drag'
			needs: NO_SPIN
			steps: (sj [
				'idle'
				'click:@spinbutton:Quantity'
				'press:@button:Increase'
				'move:@spinbutton:Quantity~'
				'move:@spinbutton:Quantity^'
				'release'
				'expect-sel:@spinbutton:Quantity|none'
			])
		}
		{
			id: "WP-152"
			rule: 'A macOS popup opens with the current item highlighted over the button; the position is not checked'
			app: $SELECT_APP
			steps: (sj [
				'platform:mac'
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:down'
				'key:down'
				'key:enter'
				'click:@combobox:Fruit'
				'expect:option "Banana" focused selected'
			])
		}
		{
			id: "WP-153"
			rule: 'A pull-down menu button opens below with a title item and shows no selected state'
			steps: (sj [
				'idle'
				'click:@option:Menus'
				'idle'
				'click:@Actions'
				'expect:My account'
				'expect:menuitem "Profile"'
				'expect-not:menuitem "Profile" selected'
			])
		}
		{
			id: "WP-154"
			rule: 'Enter, Space, Up or Down on a focused closed select opens it'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'expect:listbox "Fruit"'
				'key:esc'
				'expect-not:listbox "Fruit"'
				'a11y:focus|@combobox:Fruit'
				'key:space'
				'expect:listbox "Fruit"'
				'key:esc'
				'a11y:focus|@combobox:Fruit'
				'key:up'
				'expect:listbox "Fruit"'
				'key:esc'
				'a11y:focus|@combobox:Fruit'
				'key:down'
				'expect:listbox "Fruit"'
				'key:esc'
				'expect-not:listbox "Fruit"'
			])
		}
		{
			id: "WP-155"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: 'Alt+Down opens and Alt+Up closes and commits the highlighted option on Windows and Linux'
			app: $SELECT_APP
			steps: (sj [
				'platform:windows'
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:alt+down'
				'expect:listbox "Fruit"'
				'key:down'
				'key:alt+up'
				'expect-not:listbox "Fruit"'
				'expect:combobox "Fruit" value="Banana"'
			])
		}
		{
			id: "WP-156"
			rule: 'Opening by keyboard highlights the current choice, or the first with Down or the last with Up when none'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:up'
				'expect:option "Strawberry" focused'
				'key:esc'
				'a11y:focus|@combobox:Fruit'
				'key:down'
				'expect:option "Apple" focused'
				'key:down'
				'key:enter'
				'a11y:focus|@combobox:Fruit'
				'key:down'
				'expect:option "Banana" focused'
			])
		}
		{
			id: "WP-157"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: 'Typeahead on a closed select changes the value directly on Windows'
			app: $SELECT_APP
			steps: (sj [
				'platform:windows'
				'idle'
				'a11y:focus|@combobox:Fruit'
				'type:b'
				'expect:combobox "Fruit" value="Banana"'
				'expect-not:listbox "Fruit"'
			])
		}
		{
			id: "WP-158"
			rule: 'Typeahead in the open list matches the typed prefix; repeating the same letter cycles matches'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'type:b'
				'type:l'
				'expect:option "Blueberry" focused'
				'key:esc'
				'wait:1200'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'type:b'
				'expect:option "Banana" focused'
				'type:b'
				'expect:option "Blueberry" focused'
			])
		}
		{
			id: "WP-159"
			rule: 'Press on the trigger, drag onto an item and release chooses it; a quick click keeps the list open'
			app: $SELECT_APP
			steps: (sj [
				'platform:mac'
				'idle'
				'click:@combobox:Fruit'
				'expect:listbox "Fruit"'
				'key:esc'
				'press:@combobox:Fruit'
				'wait:100'
				'move:@option:Banana'
				'release'
				'expect:combobox "Fruit" value="Banana"'
				'expect-not:listbox "Fruit"'
			])
		}
		{
			id: "WP-160"
			rule: 'Release over the trigger after a long hold closes without choosing; a quick release keeps the list open'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'press:@combobox:Fruit'
				'wait:50'
				'release'
				'expect:listbox "Fruit"'
				'key:esc'
				'press:@combobox:Fruit'
				'wait:400'
				'release'
				'expect-not:listbox "Fruit"'
				'expect:combobox "Fruit" value="Pick a fruit"'
			])
		}
		{
			id: "WP-161"
			rule: 'Arrows move the highlight, Home and End go to the first and last option, Page Down moves a page'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'expect:option "Banana" focused'
				'key:end'
				'expect:option "Strawberry" focused'
				'key:home'
				'expect:option "Apple" focused'
				'key:pagedown'
				'expect-not:option "Apple" focused'
			])
		}
		{
			id: "WP-162"
			rule: 'Enter or Space chooses the highlighted option, closes, and returns focus to the trigger'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'key:enter'
				'expect:combobox "Fruit" value="Banana" focused'
				'expect-not:listbox "Fruit"'
				'key:space'
				'key:down'
				'key:space'
				'expect:combobox "Fruit" value="Blueberry"'
			])
		}
		{
			id: "WP-163"
			rule: 'Escape closes the list without changing the value and returns focus to the trigger'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'key:esc'
				'expect-not:listbox "Fruit"'
				'expect:combobox "Fruit" value="Pick a fruit" focused'
			])
		}
		{
			id: "WP-164"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: 'Tab in the open list chooses the highlighted option on Windows'
			app: $SELECT_APP
			steps: (sj [
				'platform:windows'
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'key:tab'
				'expect:combobox "Fruit" value="Banana"'
			])
		}
		{
			id: "WP-165"
			rule: 'Disabled options are skipped by the arrows, ignore click and are shown dimmed'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Size'
				'key:enter'
				'key:down'
				'key:down'
				'expect:option "XL" focused'
				'expect:option "Large" disabled'
			])
		}
		{
			id: "WP-166"
			rule: 'Hover highlights an item and takes the highlight from the keyboard until a key is used again'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:Fruit'
				'key:home'
				'expect:option "Apple" focused'
				'hover:@option:Blueberry'
				'wait:50'
				'expect:option "Blueberry" focused'
				'key:up'
				'expect:option "Banana" focused'
			])
		}
		{
			id: "WP-167"
			rule: 'Mouse leaving the list leaves the last highlight; a click outside closes without choosing'
			app: $SELECT_APP
			steps: (sj [
				'display:full-keyboard-access=on'
				'idle'
				'click:@combobox:Fruit'
				'hover:@option:Banana'
				'wait:50'
				'move:0,0'
				'wait:100'
				'expect:option "Banana" focused'
				'click:@textbox:Name'
				'expect-not:listbox "Fruit"'
				'expect:combobox "Fruit" value="Pick a fruit"'
			])
		}
		{
			id: "WP-168"
			rule: 'Clicking the trigger while the list is open closes it'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:Fruit'
				'expect:listbox "Fruit"'
				'click:@combobox:Fruit'
				'expect-not:listbox "Fruit"'
			])
		}
		{
			id: "WP-169"
			rule: 'The selected option is marked in the list and the trigger shows its label'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'key:enter'
				'expect:combobox "Fruit" value="Banana"'
				'click:@combobox:Fruit'
				'expect:option "Banana" focused selected'
				'key:esc'
			])
		}
		{
			id: "WP-170"
			rule: 'An open list that is taller than the space stays on screen and scrolls with the arrows'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'size:300x220'
				'wait:200'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:end'
				'wait:100'
				'expect:option "Strawberry" focused'
			])
		}
		{
			id: "WP-171"
			rule: 'A wheel inside the open list scrolls the list, never the page behind it'
			manual: "Open a select with more options than fit, such as the Fruit select on the Forms page. Put the pointer over the open list and scroll the wheel: the list must scroll. The content behind it must stay still."
		}
		{
			id: "WP-172"
			rule: 'A disabled select neither opens nor takes focus; a read-only select is focusable but does not open'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:Locked fruit'
				'expect-not:listbox "Locked fruit"'
				'a11y:focus|@combobox:Locked fruit'
				'expect:combobox "Locked fruit" value="Pick a fruit" disabled'
				'click:@combobox:Read only fruit'
				'key:enter'
				'expect:combobox "Read only fruit" value="Pick a fruit" focused'
				'expect-not:listbox "Read only fruit"'
			])
			needs: "no read-only select in dui (only disabled); the read-only part cannot pass"
		}
		{
			id: "WP-173"
			rule: 'Choosing the same value closes the list without a change'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:down'
				'key:enter'
				'expect:Changes: 1'
				'a11y:focus|@combobox:Fruit'
				'key:enter'
				'key:enter'
				'expect-not:listbox "Fruit"'
				'expect:Changes: 1'
				'expect:combobox "Fruit" value="Banana"'
			])
		}
		{
			id: "WP-174"
			rule: 'Typing filters the list and opens it; focus stays in the input'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'expect:combobox "City" value="ber" focused'
				'expect:option "Berlin" selected'
				'expect-not:option "Amsterdam"'
			])
		}
		{
			id: "WP-175"
			rule: 'Down opens the list and highlights the first item; Up opens it with the last highlighted'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:City'
				'key:down'
				'expect:option "Amsterdam" selected'
				'expect:option "Berlin"'
				'key:esc'
				'a11y:focus|@combobox:City'
				'key:up'
				'expect:option "Vienna" selected'
			])
		}
		{
			id: "WP-176"
			rule: 'Alt+Down opens the list without moving focus; Alt+Up closes it'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'a11y:focus|@combobox:City'
				'key:alt+down'
				'expect:listbox "City"'
				'expect:combobox "City" focused'
				'key:alt+up'
				'expect-not:listbox "City"'
				'expect:combobox "City" focused'
			])
		}
		{
			id: "WP-177"
			rule: 'Enter chooses the highlighted option, sets the input and closes the list'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'key:enter'
				'expect:value="Berlin"'
				'expect-not:listbox "City"'
			])
		}
		{
			id: "WP-178"
			rule: 'Escape closes the list; a second Escape clears the input when it is clearable'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'key:esc'
				'expect-not:listbox "City"'
				'expect:value="ber"'
				'key:esc'
				'expect-not:value="ber"'
			])
		}
		{
			id: "WP-179"
			rule: 'Home and End in the input move the caret while focus is in the text field'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:Berlin'
				'key:home'
				'expect-sel:@combobox:City|0,0'
				'key:end'
				'expect-sel:@combobox:City|6,6'
			])
		}
		{
			id: "WP-180"
			rule: 'Left and Right move the caret only and never change the highlight'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'expect:option "Berlin" selected'
				'key:left'
				'key:left'
				'expect-sel:@combobox:City|1,1'
				'expect:option "Berlin" selected'
				'key:right'
				'expect-sel:@combobox:City|2,2'
				'expect:option "Berlin" selected'
			])
		}
		{
			id: "WP-181"
			rule: 'Click on an option selects it and closes the list'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'click:@option:Berlin'
				'expect:value="Berlin"'
				'expect-not:listbox "City"'
			])
		}
		{
			id: "WP-182"
			rule: 'Click on the input shows all options and selects the existing choice text for replacement'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'key:enter'
				'expect:value="Berlin"'
				'click:@combobox:City'
				'expect:option "Amsterdam"'
				'expect-sel:@combobox:City|0,6'
			])
		}
		{
			id: "WP-183"
			rule: 'Click on the toggle chevron opens and closes the list without losing input focus'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@button:Show City options'
				'expect:listbox "City"'
				'expect:combobox "City" focused'
				'click:@button:Show City options'
				'expect-not:listbox "City"'
				'expect:combobox "City" focused'
			])
		}
		{
			id: "WP-184"
			rule: 'Inline autocomplete is accepted by Tab and cancelled by Backspace'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:Town'
				'type:Ber'
				'expect-sel:@combobox:Town|3,6'
				'key:tab'
				'expect:value="Berlin"'
				'click:@combobox:Town'
				'key:mod+a'
				'type:Ber'
				'key:backspace'
				'expect:value="Ber"'
			])
		}
		{
			id: "WP-185"
			rule: 'Filter matches prefix before substring; an empty result shows No results'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:r'
				'expect:option "Rome" selected'
				'key:mod+a'
				'type:zzz'
				'expect:No results'
			])
		}
		{
			id: "WP-186"
			rule: 'The highlight resets to the first match when the filter text changes'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'key:down'
				'key:down'
				'key:down'
				'type:to'
				'expect:option "Tokyo" selected'
			])
		}
		{
			id: "WP-187"
			rule: 'Blur in strict mode reverts the text to the last valid value'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:ber'
				'key:enter'
				'expect:value="Berlin"'
				'click:@combobox:City'
				'key:mod+a'
				'type:Xyz'
				'click:@textbox:Name'
				'expect:value="Berlin"'
			])
		}
		{
			id: "WP-188"
			rule: 'Hover highlights an option but does not change the input text until it is chosen'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'type:b'
				'hover:@option:Berlin'
				'wait:50'
				'expect:value="b"'
				'expect:option "Berlin" selected'
			])
		}
		{
			id: "WP-189"
			rule: 'Disabled items are skipped by Up and Down and cannot be clicked'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'key:down'
				'expect:option "Locked" disabled'
				'key:down'
				'expect-not:option "Locked" selected'
				'click:@option:Locked'
				'expect-not:value="Locked"'
			])
		}
		{
			id: "WP-190"
			rule: 'Tab closes the list and moves focus; with autocomplete it accepts the completion first'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:Town'
				'type:ber'
				'key:tab'
				'expect-not:listbox "Town"'
				'expect:combobox "Town" value="Berlin" haspopup'
			])
		}
		{
			id: "WP-191"
			rule: 'Search field: Escape clears the text, a clear button shows when non-empty, and Enter submits'
			steps: (sj [
				'idle'
				'click:@option:Document'
				'idle'
				'click:@searchbox:Search notes'
				'expect-not:button "Clear search"'
				'type:abc'
				'expect:button "Clear search"'
				'key:esc'
				'expect-not:value="abc"'
				'type:abc'
				'key:enter'
				'expect:Results for abc'
			])
		}
		{
			id: "WP-192"
			rule: 'IME: Enter during composition commits the composition, not the highlighted option'
			app: $SELECT_APP
			steps: (sj [
				'idle'
				'click:@combobox:City'
				'compose:ber'
				'key:enter'
				'expect-not:value="Berlin"'
			])
		}
		{
			id: "WP-193"
			rule: 'Pointer down on a menu button opens the menu; releasing over an item after a drag chooses it'
			steps: (sj [
				'idle'
				'click:@option:Menus'
				'idle'
				'press:@Actions'
				'wait:100'
				'expect:menuitem "Profile"'
				'move:@menuitem:Settings'
				'release'
				'expect:Last action: Settings'
			])
		}
	]
}
