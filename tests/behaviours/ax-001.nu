# AX-001..AX-083: accessible names, roles, descriptions, states, values and relations, part 1.

const PAGES = ["Buttons" "Forms" "Overlays" "Menus" "Lists" "Text" "Layout" "Todo" "Motion" "Document" "Images" "Icons"]

# Visits every gallery page and runs a step on each.
def tour [step: string]: nothing -> string {
	$PAGES
		| each {|page| $"click:@option:($page);idle;($step)" }
		| str join ";"
}

export def items [] {
	[
		{
			id: "AX-001"
			rule: "Every focusable or clickable node has a non-empty accessible name; icon-only buttons take it from an explicit label"
			rendered: true
			steps: (tour "audit:unnamed")
		}
		{
			id: "AX-002"
			rule: "A button, link, tab, menu item or heading with visible text is named by that text with no extra label needed"
			steps: 'idle;click:@option:Buttons;idle;expect:button "Primary";expect:link "A link";click:@option:Forms;idle;expect:heading "Forms";click:@option:Lists;idle;expect:tab "Account";click:@option:Menus;idle;expect:menuitem "File"'
		}
		{
			id: "AX-003"
			only: "mac"
			rule: "An input with a separate visible caption is named by that caption via a labelled-by relation, and clicking the caption focuses the input"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@textbox:Name|AXTitleUIElement=Name;click:@text:Name;idle;expect:textbox "Name" focused'
		}
		{
			id: "AX-004"
			rule: "A form field's visible label names its control automatically when built through the field helper"
			steps: 'idle;click:@option:Forms;idle;expect:textbox "Name";expect:textbox "Email";expect:password "Password";expect:textarea "Bio"'
		}
		{
			id: "AX-005"
			rule: "The accessible name contains the visible label text verbatim; a longer name starts with or includes the visible text"
			steps: 'idle;click:@option:Buttons;idle;expect:button "Delete";click:@option:Motion;idle;expect:button "Save"'
		}
		{
			id: "AX-006"
			rule: "Names are the stored name, never a debug identifier like save_button"
			rendered: true
			steps: (tour "audit:id-names")
		}
		{
			id: "AX-007"
			rule: "A name is not duplicated in the node's value or description unnecessarily"
			rendered: true
			steps: (tour "audit:name-repeat")
		}
		{
			id: "AX-008"
			rule: "Text that is inert, fading out or hidden from AT contributes nothing to the name of the element around it"
			app: "ax-001"
			steps: 'idle;expect:button "Go";expect-not:Fading'
		}
		{
			id: "AX-009"
			rule: "A name computed from content concatenates only the children's text, with single spaces between parts"
			app: "ax-001"
			steps: 'idle;expect:button "Save draft";expect-not:button "Save"'
		}
		{
			id: "AX-010"
			rule: "A container with a label and a name-from-content child (a column header holding a sort button) keeps the child's own node"
			app: "ax-001"
			steps: 'idle;expect:group "Name";expect:button "Sort"'
		}
		{
			id: "AX-011"
			rule: "A name changes only when the visible text changes; a counter inside a button keeps the same node"
			app: "ax-001"
			steps: 'idle;expect:button "Count 0";click:@button:Count 0;idle;expect:button "Count 1" focused'
		}
		{
			id: "AX-012"
			only: "mac"
			rule: "Two controls with the same name are disambiguated by a labelled-by or described-by naming their row, or by the row's group name"
			app: "a11y"
			steps: 'idle;expect:product "Desk lamp, 49 euros";expect-ax-attr:@button:Add to cart|AXParent=Desk lamp, 49 euros'
		}
		{
			id: "AX-013"
			rule: "Localized visible strings and accessible names come from the same source so the language never differs"
			app: "ax-001"
			steps: 'idle;expect:button "Économiser"'
		}
		{
			id: "AX-014"
			only: "mac"
			rule: "Placeholder text is exposed as the placeholder attribute, not as the name, and a field with only a placeholder is flagged as unnamed"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@textbox:Email|AXPlaceholderValue=ada@example.com;expect-not:textbox "ada@example.com";expect-audit:unnamed'
		}
		{
			id: "AX-015"
			only: "mac"
			rule: "Each built-in widget maps to the correct native role: button, link, checkbox, switch, radio, slider, text field, text area, combo box, popup button, tab, progress, meter, stepper"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@button:Submit|AXRole=AXButton;expect-ax-attr:@checkbox:I agree to the terms|AXRole=AXCheckBox;expect-ax-attr:@switch:Email notifications|AXRole=AXCheckBox;expect-ax-attr:@switch:Email notifications|AXSubrole=AXSwitch;expect-ax-attr:@radio:Team|AXRole=AXRadioButton;expect-ax-attr:@slider:Volume|AXRole=AXSlider;expect-ax-attr:@textbox:Name|AXRole=AXTextField;expect-ax-attr:@textarea:Bio|AXRole=AXTextArea;expect-ax-attr:@combobox:City|AXRole=AXComboBox;expect-ax-attr:@combobox:Fruit|AXRole=AXPopUpButton;click:@option:Buttons;idle;expect-ax-attr:@link:A link|AXRole=AXLink;expect-ax-attr:@progressbar:Progress|AXRole=AXProgressIndicator'
			needs: "no meter or stepper widget; progress is a slider role"
		}
		{
			id: "AX-016"
			only: "mac"
			rule: "A custom-drawn element can be given an explicit role override and it reaches the platform"
			app: "ax-001"
			steps: 'idle;expect:switch "Dark mode";expect-ax-attr:@switch:Dark mode|AXRole=AXCheckBox;expect-ax-attr:@switch:Dark mode|AXSubrole=AXSwitch'
		}
		{
			id: "AX-017"
			rule: "Elements with no explicit role infer one from behaviour: clickable and focusable is a button, a labelled or focusable element is a group"
			app: "ax-001"
			steps: 'idle;expect:button "Open";expect:group "Panel"'
		}
		{
			id: "AX-018"
			rule: "A none or presentation role removes the node but keeps its children in the tree"
			app: "ax-001"
			steps: 'idle;expect:button "Inside none";expect-not:none "'
		}
		{
			id: "AX-019"
			rule: "The window root has the window role; dialogs, popovers and menus are children of the window with their own roles"
			steps: 'idle;click:@option:Overlays;idle;click:@button:Open popover;idle;expect:popover "Dimensions";key:esc;idle;click:@button:Edit profile;idle;expect:dialog "Edit profile";expect:window'
			needs: "no window role; the dump has no window root"
		}
		{
			id: "AX-020"
			only: "mac"
			rule: "A modal dialog node contains its buttons as descendants (parent chain reaches the dialog)"
			steps: 'idle;click:@option:Overlays;idle;click:@button:Edit profile;idle;expect:dialog "Edit profile" modal;expect-ax-attr:@button:Save changes|AXAncestors=Edit profile;expect-ax-attr:@button:Close|AXAncestors=Edit profile'
		}
		{
			id: "AX-021"
			rule: "Menu and menu bar items use menu, menubar, menuitem, menuitemcheckbox and menuitemradio roles"
			manual: "Conflicts with SY-108, which expects menuitem \"Show grid\" checked. Native macOS has no check-item role: a check item is an AXMenuItem with a mark character, so dui follows that. Open Menus > View with Accessibility Inspector and check that Grid is an AXMenuItem whose AXMenuItemMarkChar is a check mark when on."
		}
		{
			id: "AX-022"
			only: "mac"
			rule: "Role description overrides reach the platform role description"
			app: "a11y"
			steps: 'idle;expect:product "Desk lamp, 49 euros";expect-ax-attr:@product:Desk lamp|AXRoleDescription=product'
		}
		{
			id: "AX-023"
			rule: "Only roles from the platform-mappable set are emitted; an unmapped role falls back to group, never to an invalid value"
			rendered: true
			steps: (tour "audit:roles")
		}
		{
			id: "AX-024"
			only: "mac"
			rule: "Heading nodes carry a level 1-6; a heading without a level is flagged"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@heading:Forms|AXHeadingLevel=1;audit:headings'
			needs: "dui headings have no level option"
		}
		{
			id: "AX-025"
			rule: "Heading levels do not skip downwards by more than one inside a window (manual review lint, warning)"
			manual: "Open each gallery page and read the heading levels in the accessibility inspector or the snapshot dump. No heading should be more than one level deeper than the heading before it. Headings have no level yet, so this is a review step."
		}
		{
			id: "AX-026"
			only: "mac"
			rule: "A help text or description is exposed separately from the name and read after the name and value"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@textbox:Name|AXHelp=*'
			needs: "fields and buttons have no help text option"
		}
		{
			id: "AX-027"
			only: "mac"
			rule: "A tooltip's text is exposed as the description of its trigger, not as a separate node in reading order"
			steps: 'idle;click:@option:Buttons;idle;expect-ax-attr:@button:Add|AXHelp=Add an item;hover:@button:Add;wait:800;expect:tooltip "Add an item";expect-ax-attr:@tooltip:Add an item|AXRole=none'
		}
		{
			id: "AX-028"
			only: "mac"
			rule: "A described-by relation resolves to a visible or hidden node and its text is read after the control's name and value"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@textbox:Email|AXDescribedBy=*'
			needs: "no described-by relation in the API"
		}
		{
			id: "AX-029"
			only: "mac"
			rule: "A described-by target hidden from AT still contributes its text as the description"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@textbox:Email|AXHelp=*'
			needs: "no described-by relation or hidden-from-AT option in the API"
		}
		{
			id: "AX-030"
			only: "mac"
			rule: "A described-by target that no longer exists in the frame is dropped silently without leaving an empty description"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@textbox:Email|AXDescribedBy=*;expect:textbox "Email"'
			needs: "no described-by relation in the API, so a dropped target cannot be set up"
		}
		{
			id: "AX-031"
			only: "mac"
			rule: "A disabled but focusable control's explanatory description is read with it"
			app: "ax-001"
			steps: 'idle;a11y:focus|@button:Submit;expect-ax-attr:@button:Submit|AXHelp=*'
			needs: "no description option on buttons"
		}
		{
			id: "AX-032"
			only: "mac"
			rule: "Checkbox, switch, radio and toggle report checked true or false; a partially checked box reports mixed"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@checkbox:Agree|AXValue=0;click:@checkbox:Agree;idle;expect:checkbox "Agree" focused checked;expect:checkbox "Select all" mixed'
		}
		{
			id: "AX-033"
			rule: "Toggle buttons report pressed state, not checked, where the platform distinguishes them"
			app: "ax-001"
			steps: 'idle;expect-not-state:@button:Bold|pressed;click:@button:Bold;idle;expect-state:@button:Bold|pressed;expect-not-state:@button:Bold|checked'
		}
		{
			id: "AX-034"
			rule: "Selected tab, row, option, cell or tree item reports selected"
			steps: 'idle;click:@option:Lists;idle;expect:tab "Account" selected;expect:option "Apple" selected;click:@option:Banana;idle;expect:option "Banana" focused selected'
		}
		{
			id: "AX-035"
			rule: "A selection shown by custom styling is still exposed as selected without needing the accent paint"
			steps: 'idle;click:@option:Lists;idle;expect:tab "Account" selected;prefers-dark:on;idle;expect:tab "Account" selected;prefers-dark:off'
		}
		{
			id: "AX-036"
			rule: "A selected cell is read as selected after its name on VoiceOver, and a cell selected away from focus is announced"
			manual: "Turn on VoiceOver and move through a grid or table with a selected cell. VoiceOver should say selected after the cell name. Then select a cell while focus is elsewhere; VoiceOver should announce it. The gallery has no table yet, so check this on the widget once it exists."
		}
		{
			id: "AX-037"
			only: "mac"
			rule: "Multiselectable containers set the multiselectable flag and expose the selected rows or cells"
			steps: 'idle;click:@option:Lists;idle;expect-ax-attr:@listbox:Fruits|AXMultiSelectable=true'
			needs: "listbox has no multi-select option"
		}
		{
			id: "AX-038"
			rule: "An expandable node reports expanded true or false; a non-expandable node reports no expanded state at all"
			steps: 'idle;click:@option:Lists;idle;expect:button "Advanced settings" collapsed;click:@button:Advanced settings;idle;expect:button "Advanced settings" focused expanded;expect-not:tab "Account" expanded;expect-not:tab "Account" collapsed'
		}
		{
			id: "AX-039"
			only: "mac"
			rule: "A disclosure button reports expanded and has a controls relation to the region it opens"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;idle;expect:button "Advanced settings" focused expanded;expect-ax-attr:@button:Advanced settings|AXLinkedUIElements=*'
		}
		{
			id: "AX-040"
			only: "mac"
			rule: "Disabled elements report AXEnabled false, leave the Tab order, and cannot be pressed by AT"
			steps: 'idle;click:@option:Forms;idle;expect:button "Submit" disabled;expect-ax-attr:@button:Submit|AXEnabled=false;a11y:press|@button:Submit;idle;expect-not:Submitted'
		}
		{
			id: "AX-041"
			only: "mac"
			rule: "An aria-disabled but focusable control reports disabled, stays focusable and in the Tab order, and AT press is refused"
			app: "ax-001"
			steps: 'idle;a11y:focus|@button:Submit;expect:button "Submit" focused disabled;expect-ax-attr:@button:Submit|AXEnabled=false;a11y:press|@button:Submit;expect:Hits 0'
		}
		{
			id: "AX-042"
			rule: "The disabled flag propagates to all descendants of a disabled container"
			app: "ax-001"
			steps: 'idle;expect:button "Inside disabled" disabled'
		}
		{
			id: "AX-043"
			rule: "Read-only reports on text fields and other controls, and AT set-value is refused on read-only nodes"
			app: "ax-001"
			steps: 'idle;expect:textbox "Locked" value="Locked text" readonly;a11y:set|@textbox:Locked|Changed;expect:textbox "Locked" value="Locked text"'
		}
		{
			id: "AX-044"
			rule: "A disabled text field is distinct from read-only: read-only text stays focusable, selectable and copyable"
			app: "ax-001"
			steps: 'idle;expect:textbox "Code" disabled;click:@textbox:Code;idle;expect-not:textbox "Code" focused;click:@textbox:Locked;key:mod+a;expect-sel:@textbox:Locked|0,11;key:mod+c;expect-clip:Locked text'
		}
		{
			id: "AX-045"
			only: "mac"
			rule: "A required field exposes required, not only a visible asterisk"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@textbox:Email|AXRequired=true'
			needs: "fields have no required option"
		}
		{
			id: "AX-046"
			rule: "An invalid field exposes invalid independently of any error message"
			app: "ax-001"
			steps: 'idle;expect:textbox "Email" invalid'
		}
		{
			id: "AX-047"
			only: "mac"
			rule: "An invalid control with an error-message relation reads the error text first; a valid control with the relation reads nothing"
			app: "ax-001"
			steps: 'idle;click:@button:Send;idle;expect-ax-attr:@textbox:Email|AXErrorMessage=Enter an email address'
			needs: "no error-message relation in the API"
		}
		{
			id: "AX-048"
			rule: "The error-message element is reachable in the tree and, when it appears after submit, is announced"
			app: "ax-001"
			steps: 'idle;click:@button:Send;idle;expect:text "Enter an email address";expect-announced:Enter an email address'
		}
		{
			id: "AX-049"
			only: "mac"
			rule: "Busy is exposed on regions whose content is loading; a loading placeholder carries a status label"
			app: "ax-001"
			steps: 'idle;expect:status "Loading";expect-ax-attr:@status:Loading|AXElementBusy=true'
			needs: "no busy option on boxes"
		}
		{
			id: "AX-050"
			only: "mac"
			rule: "Current (page, step, location, date, time, item) is exposed on the active nav link, step or date"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@option:Forms|AXARIACurrent=page'
			needs: "no current option on list options"
		}
		{
			id: "AX-051"
			rule: "An element with no role and no label but with busy or current set still appears in the tree as a group"
			app: "ax-001"
			steps: 'idle;expect:group busy'
		}
		{
			id: "AX-052"
			rule: "Popup indicator (menu, listbox, tree, grid, dialog) is exposed on triggers; a trigger of a popup with no kind set is not tagged"
			steps: 'idle;click:@option:Buttons;idle;expect-not:button "Medium" haspopup;click:@option:Menus;idle;expect:button "Actions" haspopup'
		}
		{
			id: "AX-053"
			only: "mac"
			rule: "Autocomplete kind (list, inline, both) is exposed on text inputs with suggestions"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@combobox:City|AXAutocompleteValue=list'
		}
		{
			id: "AX-054"
			only: "mac"
			rule: "Sort direction is exposed on the sorted column header only, and a header with sorting is a sort button"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@columnheader:Name|AXSortDirection=AXAscendingSortDirection;expect-ax-attr:@columnheader:Size|AXSortDirection=none'
			needs: "no table or sortable header in dui"
		}
		{
			id: "AX-055"
			only: "mac"
			rule: "Orientation is exposed on sliders, separators, scroll bars, toolbars, tab lists and menus"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@slider:Volume|AXOrientation=AXHorizontalOrientation;click:@option:Lists;idle;expect-ax-attr:@tablist:Settings|AXOrientation=AXHorizontalOrientation;click:@option:Text;idle;expect-ax-attr:@separator:|AXOrientation=AXHorizontalOrientation'
		}
		{
			id: "AX-056"
			rule: "Multiline is exposed on text areas and single-line on text fields"
			steps: 'idle;click:@option:Forms;idle;expect:textarea "Bio" multiline;expect-not:textbox "Name" multiline'
		}
		{
			id: "AX-057"
			only: "mac"
			rule: "Password fields are exposed as secure text fields, and the value is never exposed in clear"
			steps: 'idle;click:@option:Forms;idle;click:@password:Password;idle;paste:hunter2;idle;expect-not:hunter2;expect:password "Password";expect-ax-attr:@password:Password|AXSubrole=AXSecureTextField'
		}
		{
			id: "AX-058"
			only: "mac"
			rule: "Search fields expose the search subrole"
			steps: 'idle;click:@option:Document;idle;expect-ax-attr:@searchbox:Search notes|AXSubrole=AXSearchField'
		}
		{
			id: "AX-059"
			only: "mac"
			rule: "State changes post the corresponding notification on the same node, not a whole-tree replacement"
			app: "ax-001"
			steps: 'idle;ax-watch:AXValueChanged;at:on;click:@checkbox:Agree;idle;expect-ax-notified:AXValueChanged|@checkbox:Agree'
			needs: "needs the notification probe as ax-watch and expect-ax-notified"
		}
		{
			id: "AX-060"
			only: "mac"
			rule: "A false state and a not-applicable state are distinguishable"
			app: "ax-001"
			steps: 'idle;expect-ax-attr:@checkbox:Agree|AXValue=0;expect-ax-attr:@button:Count 0|AXValue=none'
		}
		{
			id: "AX-061"
			rule: "A visually dimmed control that is interactive is not marked disabled, and a disabled one is not painted as enabled"
			app: "ax-001"
			steps: 'idle;expect-not:button "Dimmed" disabled;click:@button:Dimmed;idle;expect:Dimmed clicks 1;expect:button "Disabled" disabled'
		}
		{
			id: "AX-062"
			only: "mac"
			rule: "Sliders, progress bars, meters and steppers expose min, max, value and step"
			steps: 'idle;click:@option:Forms;idle;expect-num:@slider:Volume|0,100,40;expect-ax-attr:@slider:Volume|AXValueIncrement=1'
			needs: "step is not exposed"
		}
		{
			id: "AX-063"
			only: "mac"
			rule: "A slider with a human-readable value exposes value text in addition to the number"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@slider:Volume|AXValueDescription=*'
			needs: "slider has no value text option"
		}
		{
			id: "AX-064"
			rule: "An indeterminate progress bar exposes no numeric value (value below min or none), not 0"
			steps: 'idle;click:@option:Buttons;idle;expect-num:@progressbar:Loading|0,1,none'
			needs: "dui has no indeterminate progress"
		}
		{
			id: "AX-065"
			rule: "Pop-up and select buttons expose the current choice as value while the name stays the field label"
			steps: 'idle;click:@option:Forms;idle;click:@combobox:Fruit;idle;click:@option:Banana;idle;expect:combobox "Fruit" value="Banana";expect:combobox "Fruit" value="Banana" focused'
		}
		{
			id: "AX-066"
			only: "mac"
			rule: "Text fields expose value (the full text), not the name; empty fields expose an empty value plus placeholder"
			steps: 'idle;click:@option:Forms;idle;expect-ax-attr:@textbox:Email|AXValue=;expect-ax-attr:@textbox:Email|AXPlaceholderValue=ada@example.com;click:@textbox:Name;paste:Ada;idle;expect:textbox "Name" value="Ada"'
		}
		{
			id: "AX-067"
			rule: "Number inputs and steppers expose the numeric value updated on each change, without waiting for blur"
			steps: 'idle;click:@option:Forms;idle;a11y:focus|@slider:Volume;key:right;idle;expect:slider "Volume" value="41";a11y:inc|@slider:Volume;idle;expect:slider "Volume" value="42"'
		}
		{
			id: "AX-068"
			rule: "A slider value changing during a drag posts throttled value-changed notifications, so VoiceOver speaks the final value"
			manual: "Turn on VoiceOver. On the gallery Forms page, drag the Volume slider slowly across its range. VoiceOver should speak the final value, not every intermediate value."
		}
		{
			id: "AX-069"
			rule: "An increment action on a slider moves exactly one step, and decrement the reverse, clamped at min and max"
			steps: 'idle;click:@option:Forms;idle;a11y:set|@slider:Volume|100;a11y:inc|@slider:Volume;idle;expect-num:@slider:Volume|0,100,100;a11y:set|@slider:Volume|50;a11y:dec|@slider:Volume;idle;expect-num:@slider:Volume|0,100,49'
		}
		{
			id: "AX-070"
			only: "mac"
			rule: "Date and time pickers expose a value a screen reader can read as a date, and segments are individually named"
			steps: 'idle;click:@option:Forms;idle;expect:group "Due date";expect-ax-attr:@group:Due date|AXValue=2026-11-27;expect:spinbutton "Day";expect:spinbutton "Month";expect:spinbutton "Year"'
			needs: "no date picker in dui"
		}
		{
			id: "AX-071"
			rule: "Labelled-by, described-by, controls, owns, flow-to, error-message and active-descendant relations point only to node IDs present in the same frame"
			rendered: true
			steps: (tour "audit:dangling")
		}
		{
			id: "AX-072"
			only: "mac"
			rule: "The controls relation is exposed to AT and lets VoiceOver jump to the controlled element (VO-J)"
			steps: 'idle;click:@option:Lists;idle;click:@button:Advanced settings;idle;expect-ax-attr:@button:Advanced settings|AXLinkedUIElements=*'
			needs: "no controls relation in the API; the VO-J jump is manual"
		}
		{
			id: "AX-073"
			only: "mac"
			rule: "A tab controls its tab panel and the tab panel is named after its tab"
			steps: 'idle;click:@option:Lists;idle;expect:tabpanel "Account";expect-ax-attr:@tab:Account|AXLinkedUIElements=Account'
			needs: "no controls relation on tabs"
		}
		{
			id: "AX-074"
			only: "mac"
			rule: "Popups drawn outside the parent geometry that belong to it are linked with an owns relation or parented to the trigger"
			steps: 'idle;click:@option:Menus;idle;click:@button:Actions;idle;expect-ax-attr:@menu:|AXParent=Actions'
			needs: "popup menus are children of the scroll area, not of the trigger"
		}
		{
			id: "AX-075"
			rule: "Where reading order differs from visual order, the flow-to relation is exposed (lint)"
			manual: "Turn on VoiceOver. Find a layout where reading order differs from visual order and check that VoiceOver follows the intended order. The gallery has no such layout, and flow-to is not in the API yet."
		}
		{
			id: "AX-076"
			only: "mac"
			rule: "A combobox that keeps keyboard focus points its active descendant at the highlighted option"
			steps: 'idle;click:@option:Forms;idle;click:@combobox:City;idle;type:Ber;key:down;idle;expect:combobox "City" value="Ber" focused;expect-ax-attr:@combobox:City|AXActiveDescendant=Berlin'
		}
		{
			id: "AX-077"
			only: "mac"
			rule: "Active-descendant changes post a focus or selection notification so VoiceOver reads the new option while focus stays on the input"
			steps: 'idle;click:@option:Forms;idle;click:@combobox:City;idle;type:B;idle;ax-watch:AXFocusedUIElementChanged;at:on;key:down;idle;expect-ax-notified:AXFocusedUIElementChanged|@option:Berlin'
			needs: "needs the notification probe as ax-watch and expect-ax-notified"
		}
		{
			id: "AX-078"
			only: "mac"
			rule: "Relations survive across frames by node ID; if either endpoint is recreated the relation is re-established in the same frame"
			steps: 'idle;click:@option:Forms;idle;click:@combobox:City;idle;type:B;key:down;type:e;idle;expect-ax-attr:@combobox:City|AXActiveDescendant=Berlin'
			needs: "active descendant is the only relation exposed"
		}
		{
			id: "AX-079"
			rule: "A window exposes at most one main landmark, one banner and one contentinfo; the harness flags duplicates"
			app: "a11y"
			steps: 'idle;audit:landmarks;expect:banner "Lamp shop";expect:main'
			needs: "no main or contentinfo role"
		}
		{
			id: "AX-080"
			rule: "Region and form landmarks exist only when labelled; unlabelled, they are plain groups"
			steps: 'idle;click:@option:Document;idle;expect:region "Aside";expect-not:region "Article"'
			needs: "no region or form role"
		}
		{
			id: "AX-081"
			rule: "Multiple landmarks of the same role (navigation, complementary, region, search) each have a unique name"
			steps: 'idle;click:@option:Document;idle;audit:landmarks;expect:search "Search notes"'
			needs: "no landmark roles"
		}
		{
			id: "AX-082"
			rule: "Landmarks (main, navigation, search, banner, complementary, contentinfo, form, region) are listed in the VoiceOver rotor and jumpable"
			manual: "Turn on VoiceOver and open the rotor (VO-U), then choose Landmarks. Each landmark of the page should be listed, and VO-Left and VO-Right should jump between them. The gallery has no landmarks yet."
		}
		{
			id: "AX-083"
			rule: "Navigation (breadcrumbs, nav bars, sidebars of links) uses the navigation role with a label"
			steps: 'idle;expect:navigation "Pages"'
			needs: "no navigation role; the gallery sidebar is a listbox"
		}
	]
}
