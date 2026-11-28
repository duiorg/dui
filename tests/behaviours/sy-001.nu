# SY-001..SY-107: appearance and colour, input timing, locale, window activation and window management.

const FORMS = "click:@option:Forms;idle;"
const TEXT = "click:@option:Text;idle;"
const NAME = "@textbox:Name"
const NOTES = "@textbox:Notes"
const SWITCH = "@switch:Email notifications"
const CHECK = "@checkbox:I agree to the terms"
const ACCENTS = ["blue" "purple" "pink" "red" "orange" "yellow" "green" "graphite"]

def accent_loop []: nothing -> string {
	$ACCENTS | each {|a| $"display:accent=($a);display:highlight=($a);idle;expect-display:accent=($a);expect-hue:($SWITCH)|($a);expect-hue:($NAME)|($a)" } | str join ";"
}

def clear_checks []: nothing -> string {
	[
		"expect-clear:@text:Name|@textbox:Name"
		"expect-clear:@text:Email|@textbox:Email"
		"expect-clear:@text:Password|@password:Password"
		"expect-clear:@radio:Free|@radio:Pro"
		"expect-clear:@radio:Pro|@radio:Team"
		"expect-clear:@checkbox:I agree to the terms|@switch:Email notifications"
		"expect-clear:@slider:Volume|@text:40"
	] | str join ";"
}

export def items [] {
	[
		{
			id: "SY-001"
			rule: "The first frame is drawn in the system appearance at launch, with no light flash before dark"
			manual: "Set System Settings > Appearance to Dark. Quit the gallery, launch it again and watch the window from its first frame: it must never flash white. Repeat with Light: the first frame must be light."
		}
		{
			id: "SY-002"
			rule: "Flipping the system appearance while running repaints every window in the new scheme within one frame, with no restart"
			steps: ($FORMS + "expect-scheme:light;display:appearance=dark;expect-scheme:dark;expect:Light mode;display:appearance=light;expect-scheme:light;expect:Dark mode")
		}
		{
			id: "SY-003"
			rule: "Auto appearance flips a running app with no input, even when the app is idle and not focused"
			steps: ($FORMS + "window:blur;idle;display:appearance=dark;idle;expect-scheme:dark;window:focus;display:appearance=light;idle;expect-scheme:light")
		}
		{
			id: "SY-004"
			rule: "An app-level Light, Dark or System override applies to all windows and menus, and System restores following the OS"
			needs: "the gallery Dark mode button is a two-state toggle with no System option, so the last steps fail as not found; menus are not checked"
			steps: ($FORMS + "click:@button:Dark mode;idle;expect-scheme:dark;display:appearance=light;idle;expect-scheme:dark;expect:Light mode;click:@button:Light mode;idle;expect-scheme:light;display:appearance=dark;idle;expect-scheme:light;click:@radio:System;idle;expect-scheme:dark")
		}
		{
			id: "SY-005"
			rule: "Dark-mode colours are semantic tokens resolved per frame; cached icons and images are invalidated on a scheme switch"
			steps: ("click:@option:Icons;idle;display:appearance=dark;idle;expect-scheme:dark;expect-contrast:ui|3;display:appearance=light;idle;expect-scheme:light;expect-contrast:ui|3")
		}
		{
			id: "SY-006"
			rule: "Template and monochrome icons tint to the current text colour in both schemes"
			steps: ($FORMS + "expect-hue:@button:Dark mode|graphite;expect-contrast:@button:Dark mode|3;display:appearance=dark;idle;expect-hue:@button:Light mode|graphite;expect-contrast:@button:Light mode|3;display:appearance=light;idle")
		}
		{
			id: "SY-007"
			rule: "The system accent (blue, purple, pink, red, orange, yellow, green, graphite) drives selection, focus, default button and toggles"
			steps: ($FORMS + "click:" + $SWITCH + ";click:" + $NAME + ";paste:abc;key:cmd+a;" + (accent_loop))
		}
		{
			id: "SY-008"
			rule: "Changing the accent at runtime updates every accent-coloured widget within one frame"
			steps: ($FORMS + "click:" + $SWITCH + ";display:accent=pink;expect-hue:" + $SWITCH + "|pink;display:accent=blue;expect-hue:" + $SWITCH + "|blue")
		}
		{
			id: "SY-009"
			rule: "The accent is converted to sRGB in the app's effective colour space, not the process default"
			manual: "Set the display to a wide-gamut profile (Display P3). Set System Settings > Appearance > Accent colour to Pink and compare the on-state of the Email notifications switch on the gallery Forms page with the sRGB pink in Digital Colour Meter. It must not look more saturated."
		}
		{
			id: "SY-010"
			rule: "Graphite accent makes controls render neutral gray, and the selection colour follows the separate highlight setting"
			steps: ($FORMS + "display:accent=graphite;click:" + $CHECK + ";expect-hue:" + $CHECK + "|graphite;display:highlight=purple;click:" + $NAME + ";paste:abc;key:cmd+a;expect-hue:" + $NAME + "|purple")
		}
		{
			id: "SY-011"
			rule: "Selected text uses the system highlight colour, and the inactive variant when the window is not key"
			steps: ($FORMS + "display:highlight=blue;click:" + $NAME + ";paste:abc;key:cmd+a;idle;expect-hue:" + $NAME + "|blue;window:blur;idle;expect-hue:" + $NAME + "|graphite;window:focus")
		}
		{
			id: "SY-012"
			rule: "Changing system colours under the app does not break layout or contrast (wallpaper tinting is optional)"
			steps: ($FORMS + "display:accent=green;idle;display:accent=graphite;idle;display:accent=red;idle;expect-visible:" + $NAME + ";expect:Submit;expect-display:accent=red")
		}
		{
			id: "SY-013"
			rule: "Reduce Motion is read live: slides, zooms, springs and auto-playing motion become fades or instant changes within one frame"
			steps: "click:@option:Motion;idle;display:motion=full;click:@button:Shuffle;wait:60;expect-moving:@text:1;idle;display:motion=reduce;click:@button:Shuffle;wait:60;expect-still:@text:1"
		}
		{
			id: "SY-014"
			rule: "Reduce Motion never removes information: a state change still shows as a crossfade or an instant change"
			needs: "the crossfade itself is not checked, only that the new state is reported at once and nothing moves"
			steps: ($FORMS + "display:motion=reduce;click:" + $SWITCH + ";expect-state:" + $SWITCH + "|checked;expect-still:" + $SWITCH)
		}
		{
			id: "SY-015"
			rule: "Reduce Transparency is read live: vibrancy, blur and translucent sidebars switch to opaque solid colours"
			needs: "the gallery sidebar has no translucent material, so the normal-transparency check fails"
			steps: ($FORMS + "display:transparency=normal;idle;expect-opaque:@listbox:Pages|no;display:transparency=reduce;idle;expect-opaque:@listbox:Pages|yes")
		}
		{
			id: "SY-016"
			rule: "Increase Contrast is read live: borders thicken, separators show, low-contrast grays darken and focus rings strengthen"
			steps: ($FORMS + "click:" + $NAME + ";key:tab;display:contrast=more;idle;expect-display:contrast=more;expect-focus-ring:3|4.5;expect-contrast:ui|3")
		}
		{
			id: "SY-017"
			rule: "Differentiate Without Colour: checked, selected and on/off states add an icon, shape or text beyond colour"
			steps: ($FORMS + "display:differentiate=on;click:" + $CHECK + ";click:" + $SWITCH + ";expect-state-shape:" + $CHECK + ";expect-state-shape:" + $SWITCH)
		}
		{
			id: "SY-018"
			rule: "The text size setting scales text live without clipping, and neighbouring controls do not overlap"
			steps: ($FORMS + "display:text-scale=1.5;idle;" + (clear_checks) + ";wheel:@scrollarea:Content|-2000;idle;expect-visible:@button:Submit;display:text-scale=1")
		}
		{
			id: "SY-019"
			rule: "Text scaling at 100%, 150% and 200% never overlaps neighbours; containers grow or scroll"
			steps: ($FORMS + "display:text-scale=1.5;idle;" + (clear_checks) + ";display:text-scale=2;idle;" + (clear_checks) + ";display:text-scale=1;idle;" + (clear_checks))
		}
		{
			id: "SY-020"
			rule: "The bold text setting bumps the font weight where the platform supports it"
			steps: ($FORMS + "display:bold-text=on;idle;expect-display:bold-text=on;expect-weight:@text:Name|bold;display:bold-text=off;idle;expect-weight:@text:Name|regular")
		}
		{
			id: "SY-021"
			rule: "Invert colours does not crash or render text illegibly, and images are not inverted twice when opted out"
			manual: "Turn on System Settings > Accessibility > Display > Invert colours. Open the gallery Text and Images pages: text and icons must stay legible, and an image that opts out must match its original colours (not double inverted)."
		}
		{
			id: "SY-022"
			rule: "Reduce Motion, Transparency and Contrast change notifications are coalesced into a single redraw"
			needs: "delivery on the main thread is not checked"
			steps: ($FORMS + "idle;expect-paints:*;display:motion=reduce;display:transparency=reduce;display:contrast=more;idle;expect-paints:1")
		}
		{
			id: "SY-023"
			rule: "Preferences are read when asked and when notified, never polled per frame"
			manual: "Idle the gallery for 10 seconds with a counter on the system preference reads (Instruments, or a temporary log in dui/system_darwin.odin). Reads must happen at launch and on system notifications only, never once per frame."
		}
		{
			id: "SY-024"
			rule: "Font smoothing matches the system on retina and non-retina; grayscale AA is used on transparent or vibrant backgrounds"
			manual: "Compare the gallery Text page with a native NSTextField on a retina and a non-retina display: weight and anti-aliasing must match. Over a translucent background there must be no subpixel colour fringes."
		}
		{
			id: "SY-025"
			rule: "sRGB assets are not oversaturated on P3 displays, and the layer declares its colour space"
			manual: "On a Display P3 screen, compare an sRGB image on the gallery Images page with the same image in Preview. Colours must match, not look more saturated."
		}
		{
			id: "SY-026"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "Forced colours on Windows: the app maps its colours to the system contrast theme colours"
			steps: ("platform:windows;" + $FORMS + "display:forced-colors=on;idle;expect-display:forced-colors=on;expect-contrast:text|7;expect-contrast:ui|3;expect-hue:" + $NAME + "|graphite")
		}
		{
			id: "SY-030"
			rule: "The double-click interval comes from the system, not a fixed 500 ms"
			steps: ($TEXT + "display:double-click=1500;click:" + $NOTES + ";paste:one two;click:" + $NOTES + "^+15;wait:900;click:" + $NOTES + "^+15;expect-sel:" + $NOTES + "|0,3")
		}
		{
			id: "SY-031"
			rule: "Double-click distance tolerance: a second click beyond a few pixels is a new single click"
			steps: ($TEXT + "click:" + $NOTES + ";paste:one two;click:" + $NOTES + "^+15;click:" + $NOTES + "^+45;expect-sel:" + $NOTES + "|none")
		}
		{
			id: "SY-032"
			rule: "A live change to the double-click speed applies on the next click"
			steps: ($TEXT + "display:double-click=1500;click:" + $NOTES + ";paste:one two;click:" + $NOTES + "^+15;wait:900;click:" + $NOTES + "^+15;expect-sel:" + $NOTES + "|0,3;wait:600;display:double-click=300;click:" + $NOTES + "^+15;wait:500;click:" + $NOTES + "^+15;expect-sel:" + $NOTES + "|none")
		}
		{
			id: "SY-033"
			rule: "Key repeat follows the system; with Key Repeat off in the OS the app generates no repeats of its own"
			steps: ($FORMS + "click:" + $NAME + ";paste:abcdef;display:key-repeat=off;keydown:left;wait:800;keyup:left;expect-sel:" + $NAME + "|5,5;display:key-repeat=on;keydown:left;keyrepeat:left;keyrepeat:left;keyup:left;expect-sel:" + $NAME + "|2,2")
		}
		{
			id: "SY-034"
			rule: "Press and hold on a letter shows the accent picker in text fields unless the app disables it, and the choice is deliberate"
			manual: "With System Settings > Keyboard > Press and hold for keys on (the macOS default), hold the letter e in the gallery Text page Notes field for one second. The accent picker must appear. Confirm in the source that the app leaves SDL_HINT_MAC_PRESS_AND_HOLD on, or disables it on purpose and says so."
		}
		{
			id: "SY-035"
			rule: "Press and hold never inserts a repeated letter after the picker chooses an accent"
			manual: "In the gallery Text page Notes field, hold e until the accent picker shows, then choose é with the 2 key. The field must contain exactly one é, not e followed by é."
		}
		{
			id: "SY-036"
			rule: "The caret blink follows the system period (0 means never blink), and the caret stays solid while typing or moving"
			needs: "the blink period length is not checked, only that a caret with blink off stays shown and a caret is solid right after typing"
			steps: ($FORMS + "display:caret-blink=off;click:" + $NAME + ";paste:abc;wait:300;expect-caret:" + $NAME + "|shown;wait:300;expect-caret:" + $NAME + "|shown;display:caret-blink=on;type:d;expect-caret:" + $NAME + "|shown")
		}
		{
			id: "SY-037"
			rule: "The caret is steady and no timer runs while the window is inactive; blink wakeups do not keep the CPU awake when not focused"
			manual: "Focus the gallery Forms page Name field with text in it, then switch to another app. Watch Activity Monitor (Idle Wake Ups for dui) for 30 seconds: there must be no caret blink wakeups while inactive. Switch back and check the caret blinks again."
		}
		{
			id: "SY-038"
			rule: "Natural scrolling is respected: wheel and trackpad deltas are used as delivered with the direction flag, not inverted by the app"
			manual: "Turn on System Settings > Trackpad > Scroll direction: natural. On the gallery Layout page, swipe up on a trackpad (fingers move up): the Log content must move up with the fingers. Turn the setting off and the direction must flip."
		}
		{
			id: "SY-039"
			rule: "Mouse wheel steps are lines times the system line height, and trackpad deltas are pixel precise and scale differently"
			manual: "Scroll one notch of a mouse wheel on the gallery Layout page Log, then a trackpad swipe of the same visual distance. The wheel distance must be a whole number of system lines, and the trackpad distance must follow the finger movement exactly."
		}
		{
			id: "SY-040"
			rule: "Momentum after a trackpad flick continues after the fingers lift, and stops on a click"
			steps: ("click:@option:Layout;idle;pan-start:@scrollarea:Log;pan-by:0|-20;pan-end:0|-1500;wait:100;expect-moving:@text:Log line 10: something happened;click:@scrollarea:Log;wait:200;expect-still:@text:Log line 10: something happened")
		}
		{
			id: "SY-041"
			rule: "Overlay scrollbars appear on scroll and hide after about a second; legacy scrollbars are always visible"
			steps: ("click:@option:Layout;idle;display:scrollbars=when-scrolling;idle;expect-bar:@scrollarea:Log|hidden;wheel:@scrollarea:Log|-48;expect-bar:@scrollarea:Log|shown;wait:1500;expect-bar:@scrollarea:Log|hidden;display:scrollbars=always;expect-bar:@scrollarea:Log|shown")
		}
		{
			id: "SY-042"
			rule: "The Automatic scrollbar style switches to always visible live when a mouse connects"
			steps: ("click:@option:Layout;idle;display:mouse=none;display:scrollbars=automatic;idle;expect-bar:@scrollarea:Log|hidden;display:mouse=connected;idle;expect-bar:@scrollarea:Log|shown")
		}
		{
			id: "SY-043"
			rule: "A click in the scroll bar track follows the Jump to the next page or Jump to the spot that's clicked setting"
			manual: "Set System Settings > Appearance > Click in the scroll bar to Jump to the next page. Click the Layout Log track below the thumb: it moves one page. Switch to Jump to the spot that's clicked: the same click moves the thumb to the clicked spot."
		}
		{
			id: "SY-044"
			rule: "Option-click flips the track-click behaviour between page and jump"
			manual: "With Jump to the next page set, Option-click the gallery Layout Log track below the thumb: the thumb must jump to the clicked spot. Without Option, a plain click moves one page."
		}
		{
			id: "SY-045"
			rule: "Scroll speed and tracking speed are applied by the OS, not re-scaled by the app"
			manual: "Set System Settings > Trackpad > Tracking speed to the fastest, then the slowest. Swipe the gallery Layout Log each time and compare how far it moves with TextEdit under the same swipe."
		}
		{
			id: "SY-046"
			rule: "With Full Keyboard Access on, Tab reaches buttons, checkboxes and pop-ups; off, Tab reaches only text fields and lists"
			steps: ($TEXT + "display:full-keyboard-access=off;click:" + $NOTES + ";key:tab;expect-state:@textbox:Right to left|focused;display:full-keyboard-access=on;click:" + $NOTES + ";key:tab;expect-state:@checkbox:Lock notes|focused")
		}
		{
			id: "SY-047"
			rule: "Full Keyboard Access changes take effect without a restart"
			steps: ($TEXT + "click:" + $NOTES + ";display:full-keyboard-access=on;key:tab;expect-state:@checkbox:Lock notes|focused;display:full-keyboard-access=off;click:" + $NOTES + ";key:tab;expect-state:@textbox:Right to left|focused")
		}
		{
			id: "SY-048"
			rule: "The focus ring shows for keyboard focus and hides for mouse focus, and Full Keyboard Access forces it"
			manual: "Conflicts with FO-037 (text inputs show their focus ring on pointer focus, as NSTextField does) and FO-036 (a clicked button shows no ring; the script default has Full Keyboard Access on so Tab reaches buttons). On macOS, click the gallery Forms page Name field: the ring shows. Press Tab: Email shows the ring. Click the checkbox: no ring. Turn on Keyboard navigation in System Settings and click the switch: macOS draws no ring for mouse focus either."
		}
		{
			id: "SY-049"
			rule: "Hide-while-typing: the pointer hides on typing and returns on movement, and the app does not defeat the system behaviour"
			manual: "Focus the gallery Forms page Name field and type a few letters without moving the mouse. The pointer must hide. Move the mouse: it must reappear. Check the source does not call a cursor show or hide API that overrides this."
		}
		{
			id: "SY-050"
			rule: "Tap-to-click, three-finger drag and Force Click are handled by the OS and not misreported as extra events"
			manual: "On a trackpad, tap a gallery Buttons page button, three-finger drag a text selection, and Force Click a button. Each must give one click or one drag, with no extra click from the tap or the drag."
		}
		{
			id: "SY-051"
			rule: "Pressure or force touch events do not create duplicate clicks"
			manual: "On a Force Touch trackpad, press hard on the gallery Buttons page Primary button. It must count as exactly one click, so the Clicked counter goes up by one."
		}
		{
			id: "SY-060"
			rule: "The preferred languages are read in the global order and the first supported one is used"
			needs: "dui has no localised strings; this checks only the language dui reports for the first supported preference"
			steps: "locale:zz-ZZ,de-DE;expect-display:language=de-DE"
		}
		{
			id: "SY-061"
			rule: "A per-app language overrides the system language and takes effect at the next launch"
			manual: "In System Settings > Apps, set the gallery language to French. Change the app's language, then quit and relaunch it. The next launch must use French, and the running app must not change until then."
		}
		{
			id: "SY-062"
			rule: "Number formatting follows the locale: 1,234.5 in English and 1.234,5 in German"
			needs: "the examples have no number field; a spin button with value 1234.5 would show it"
			steps: 'locale:de-DE;expect:value="1.234,5"'
		}
		{
			id: "SY-063"
			rule: "Date, time and relative-time formats follow the locale and the region override, not only the language"
			needs: "the examples have no date or relative-time widget"
			steps: 'click:@option:Forms;idle;locale:de-DE;expect:value="04.03.2026"'
		}
		{
			id: "SY-064"
			rule: "The 12 or 24 hour clock follows the system setting, also live"
			needs: "the examples have no time widget"
			steps: 'display:hour-cycle=12;expect:value="2:05 PM";display:hour-cycle=24;expect:value="14:05"'
		}
		{
			id: "SY-065"
			rule: "The first day of the week follows the calendar setting, and date pickers start on it"
			needs: "the examples have no date picker"
			steps: "click:@option:Forms;idle;locale:de-DE;click:@group:Due date;expect-order:@text:Mo|@text:So;locale:en-US;expect-order:@text:Su|@text:Mo"
		}
		{
			id: "SY-066"
			rule: "A locale change while running refreshes visible formatted text within one frame"
			needs: "the examples have no formatted text to refresh"
			steps: 'click:@option:Forms;idle;locale:de-DE;expect:value="04.03.2026";locale:en-US;expect:value="3/4/2026"'
		}
		{
			id: "SY-067"
			rule: "Right-to-left mirrors the layout: leading and trailing swap and rows run right to left"
			steps: ($FORMS + "rtl:on;expect-pos:@radio:Free|@radio:Pro|right;expect-pos:@radio:Pro|@radio:Team|right;rtl:off;expect-pos:@radio:Free|@radio:Pro|left")
		}
		{
			id: "SY-068"
			rule: "Text direction is per paragraph, independent of UI direction, and selection works across mixed runs"
			needs: "the visual caret and selection shape are not checked, only the logical selection"
			steps: ($TEXT + "rtl:on;click:" + $NOTES + ";paste:abc مرحبا;key:cmd+a;expect-sel:" + $NOTES + "|0,14;rtl:off")
		}
		{
			id: "SY-069"
			rule: "Natural alignment resolves to right for RTL paragraphs and left for LTR paragraphs"
			steps: ($TEXT + "expect-align:@text:العربية|right;expect-align:@text:Right to left|left")
		}
		{
			id: "SY-070"
			rule: "Arrow key navigation in RTL lists and tabs matches the mirrored layout"
			steps: "click:@option:Lists;idle;rtl:on;click:@tab:Account;key:left;expect-state:@tab:Password|focused;key:right;expect-state:@tab:Account|focused;rtl:off"
		}
		{
			id: "SY-071"
			rule: "Sorting uses locale collation (Swedish puts Z before Ö), not byte order"
			needs: "the examples have no sortable list with accented names; the expected order is the Swedish one"
			steps: "locale:sv-SE;click:@option:Lists;idle;expect-order:@option:Zebra|@option:Örebro"
		}
		{
			id: "SY-072"
			rule: "Long translations, about 40% longer, do not clip or overlap UI; the pseudo-localisation check passes"
			needs: "en-XA pseudo-locale is a proposed locale that expands text by 40%"
			steps: ($FORMS + "locale:en-XA;idle;" + (clear_checks) + ";expect-visible:@button:Submit")
		}
		{
			id: "SY-073"
			rule: "Measurement units and currency follow the locale"
			needs: "the examples have no distance or currency widget"
			steps: "locale:de-DE;expect:12,5 km"
		}
		{
			id: "SY-074"
			rule: "Spellcheck language and input method follow the locale and per-field overrides"
			manual: "Enable Spelling checks and a language in System Settings > Keyboard. Type a misspelt word such as helo in the gallery Text page Notes field: a red spelling underline must appear, and it must follow the system language. Repeat with a per-field language override if the field offers one."
		}
		{
			id: "SY-080"
			rule: "A window draws active only while key: losing key dims selection and accent colours to gray"
			steps: ($FORMS + "display:accent=blue;display:highlight=blue;click:" + $SWITCH + ";click:" + $NAME + ";paste:abc;key:cmd+a;expect-hue:" + $SWITCH + "|blue;expect-hue:" + $NAME + "|blue;window:blur;idle;expect-hue:" + $SWITCH + "|graphite;expect-hue:" + $NAME + "|graphite;window:focus;idle;expect-hue:" + $SWITCH + "|blue")
		}
		{
			id: "SY-081"
			rule: "Active state is separate from keyboard focus: focus moving to a flyout or popover inside the window leaves the window active"
			steps: ($FORMS + "display:accent=blue;click:" + $SWITCH + ";click:@combobox:City;type:a;idle;expect:listbox;expect-hue:" + $SWITCH + "|blue;key:esc")
		}
		{
			id: "SY-082"
			rule: "An active-state change requests a frame only for views that read it, and none for views that do not"
			needs: "only the frame count after a blur is checked; a page with no active-reading views is needed for the none half"
			steps: ($FORMS + "idle;expect-paints:*;window:blur;idle;expect-paints:1")
		}
		{
			id: "SY-083"
			rule: "An active-state change keeps the layout identical: no reflow, only colours change"
			steps: ($FORMS + "remember:" + $NAME + ";window:blur;idle;expect-still:" + $NAME + "|2;window:focus;idle;expect-still:" + $NAME + "|2")
		}
		{
			id: "SY-084"
			rule: "A non-key main window keeps the active title treatment while a floating panel or sheet is key"
			manual: "Open a floating panel from the app (the examples have none; a dui.Window with a panel is needed). Make the panel key: the main window's title must stay in the active treatment because it is still the main window. Clicking the main window must make it key again."
		}
		{
			id: "SY-085"
			rule: "Floating panels and popovers draw active while the app is active and do not steal main window status"
			manual: "Open a floating panel or inspector panel next to a document window (a dui.Window panel is needed). While the app is active the panel must draw in its active colours, and the document window must remain the main window in Window > (menu) state."
		}
		{
			id: "SY-086"
			rule: "Cmd-Tab away makes all windows inactive; coming back restores them and the previously focused widget is focused again"
			steps: ($FORMS + "display:accent=blue;click:" + $SWITCH + ";click:" + $NAME + ";window:blur;idle;expect-hue:" + $SWITCH + "|graphite;window:focus;idle;expect-hue:" + $SWITCH + "|blue;expect-state:" + $NAME + "|focused")
		}
		{
			id: "SY-087"
			rule: "First mouse: clicking an inactive window activates it and delivers the click to buttons, but does not start a text selection"
			steps: ($FORMS + "click:" + $NAME + ";paste:abcdef;window:blur;idle;click:" + $CHECK + ";idle;expect-state:" + $CHECK + "|checked;window:blur;idle;drag:" + $NAME + "^+10>" + $NAME + "~-10;expect-sel:" + $NAME + "|none")
		}
		{
			id: "SY-088"
			rule: "Clicking a background region to activate the window does not trigger a content action"
			steps: "click:@option:Buttons;idle;window:blur;idle;click:@button:Primary^-6;idle;expect:Clicked 0 times"
		}
		{
			id: "SY-089"
			rule: "Hover states and tooltips do not show in an inactive window"
			steps: ("click:@option:Overlays;idle;window:blur;idle;hover:@button:Edit profile;wait:1500;expect-not:Opens a modal dialog;expect-not-state:@button:Edit profile|hovered;window:focus;idle")
		}
		{
			id: "SY-090"
			rule: "Tooltips appear after the system delay and hide on mouse down, on a key press, or when the pointer exits"
			steps: "click:@option:Overlays;idle;hover:@button:Edit profile;expect-not:Opens a modal dialog;wait:1500;expect:Opens a modal dialog;key:tab;expect-not:Opens a modal dialog;leave;idle;hover:@button:Edit profile;wait:1500;expect:Opens a modal dialog;press:@button:Edit profile;expect-not:Opens a modal dialog;release;key:esc;idle"
		}
		{
			id: "SY-091"
			rule: "Focus ring and caret hide when the window loses key; on return the same widget, content and selection are kept"
			steps: ($FORMS + "click:" + $NAME + ";paste:abc;key:cmd+a;window:blur;idle;expect-not-state:" + $NAME + "|focus-visible;expect-caret:" + $NAME + "|hidden;expect-sel:" + $NAME + "|0,3;window:focus;idle;expect-state:" + $NAME + "|focused;expect-sel:" + $NAME + "|0,3")
		}
		{
			id: "SY-092"
			rule: "Hiding the app (Cmd-H) acts as deactivation and closes transient UI such as open menus"
			steps: "click:@option:Menus;idle;click:@menuitem:File;idle;expect:New file;app:hide;idle;expect-not:New file;app:show;idle;expect-not:New file"
		}
		{
			id: "SY-093"
			rule: "Losing focus during a press ends the press cleanly: no stuck pressed state and no click"
			steps: "click:@option:Buttons;idle;press:@button:Primary;window:blur;idle;expect-not-state:@button:Primary|held;release;idle;expect:Clicked 0 times"
		}
		{
			id: "SY-094"
			rule: "A system-cancelled press delivers a cancel, not a click, to the pressed control"
			steps: "click:@option:Buttons;idle;press:@button:Primary;pointer-cancel;idle;expect-not-state:@button:Primary|held;expect:Clicked 0 times"
		}
		{
			id: "SY-095"
			rule: "Modifier keys held when focus is lost are cleared, so no key stays pressed after returning"
			steps: ($FORMS + "click:" + $NAME + ";paste:abcdef;key:cmd+left;hold:shift;window:blur;window:focus;hold:;click:" + $NAME + "^+200;expect-sel:" + $NAME + "|none")
		}
		{
			id: "SY-096"
			rule: "A mouse-up outside the window while a button is held still reaches the widget that was pressed"
			steps: "click:@option:Buttons;idle;press:@button:Primary;move:-40,-40;release;idle;expect-not-state:@button:Primary|held"
		}
		{
			id: "SY-097"
			rule: "A drag that leaves the window keeps updating the selection until the button is released"
			steps: ($TEXT + "click:" + $NOTES + ";paste:one two three four;drag:" + $NOTES + "^+60>" + $NOTES + "~+1500;expect-sel:" + $NOTES + "|*,18")
		}
		{
			id: "SY-100"
			rule: "Title bar double-click performs the system action from the Double-click setting: Zoom, Minimise or None"
			manual: "Set System Settings > Desktop & Dock > Double-click a window's title bar to Zoom, then Minimise, then Do nothing. Double-click the gallery title bar after each change: the window must zoom, minimise or do nothing accordingly."
		}
		{
			id: "SY-101"
			rule: "Custom title bars honour the same double-click setting, and controls inside them do not start a window drag"
			manual: "In an app with a custom title bar, set the double-click setting to Minimise and double-click the bar's drag area: the window minimises. Double-click a button in the same bar: the window must not minimise and the button must fire."
		}
		{
			id: "SY-102"
			rule: "Window drag regions work on the first click even when the window is inactive, and exclude buttons, text fields and tabs"
			manual: "Make the window inactive, then press and drag an empty drag-region area of the custom title bar: the window must move at once. Drag from a button, a text field or a tab in the same bar: the window must not move."
		}
		{
			id: "SY-103"
			rule: "Traffic lights are native, positioned correctly in custom title bars, and show the active or inactive grayscale state"
			manual: "Check the close, minimise and zoom buttons sit at the native positions in the custom title bar. Click another app: they must turn gray. Click back: they must return to colour."
		}
		{
			id: "SY-104"
			rule: "Hovering the traffic lights shows glyphs; Option-hover on green changes it to full-size zoom; a dirty document shows a dot in the close button"
			manual: "Hover the traffic lights: glyphs appear on all three. Option-hover the green button: its glyph changes to the full-size zoom glyph. Type in the gallery Text page Notes field: the close button must show the dirty dot."
		}
		{
			id: "SY-105"
			rule: "Minimise to the Dock and restore animate, and the app draws again with no black frame on restore"
			manual: "Minimise the gallery with the yellow button or Cmd-M and watch the Dock animation. Restore it from the Dock: the first frame must show the content, with no black or empty flash."
		}
		{
			id: "SY-106"
			rule: "The zoom button shows the tiling options menu on hover (macOS 15+); clicking it fills or enters full screen per the user setting"
			manual: "Hover the green zoom button and wait: the tiling options menu must appear on macOS 15 or later. Click it: the window must fill the screen or enter full screen, as set in System Settings."
		}
		{
			id: "SY-107"
			rule: "Full screen enters via the green button or Ctrl-Cmd-F, uses its own Space, and the menu bar auto-hides and slides down at the top edge"
			manual: "Enter full screen with the green button, then with Ctrl-Cmd-F. The window must get its own Space and the menu bar must hide. Move the pointer to the top edge: the menu bar must slide down."
		}
	]
}
