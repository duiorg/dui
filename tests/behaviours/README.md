# Behaviour tests

One end-to-end test per item in [BEHAVIOURS.md](BEHAVIOURS.md). Each test runs an app with real SDL events from `DUI_DO` steps.

```
mise run e2e:behaviours            # all
mise run e2e:behaviours TK-00 FO   # ID prefixes
tests/behaviours.nu --file tk-001  # one file
tests/behaviours.nu --steps        # steps the harness lacks
tests/behaviours.nu --all-platforms  # also run the Windows and Linux checks
```

A full run takes about 10 minutes on 8 threads. Results go to `build/behaviours/results.json`, with one log per ID in `build/behaviours/logs/`.

## Format

Each `*.nu` file here exports `items`, a list of records:

```nu
{id: "TK-001", rule: "Left/Right move the caret one character", steps: "idle;click:@textbox:Name;paste:abc;key:left;expect-sel:@textbox:Name|2,2"}
{id: "FO-050", rule: "...", app: "focus", steps: "..."}   # examples/focus or apps/focus
{id: "SY-010", rule: "...", size: "500x400", steps: "..."} # window size
{id: "SY-286", rule: "...", app: "sy-214", bundle: true, steps: "..."} # run from a .app
{id: "AX-200", rule: "...", manual: "Turn on VoiceOver, ..."} # needs a person
{id: "CO-183", rule: "...", needs: "table widget", steps: "..."} # why it can't pass yet
{id: "TK-007", rule: "...", later: "Windows and Linux only", steps: "..."} # skipped for now
```

`app` defaults to `gallery`. It can name an example in `examples/`, or a test app in `apps/<name>/main.odin`. Tests for widgets dui doesn't have target the role and label a real one would expose, so they fail with `not found`.

dui targets macOS for now. Tests marked `later` are skipped and counted apart. In other tests, steps from `platform:windows` or `platform:linux` up to the next `platform:mac` are dropped; `--all-platforms` runs everything.

`bundle: true` runs the app from a signed `.app` with the `Info.plist` in its folder, registered with Launch Services, for notifications and document types. A bundle's tests run one at a time, since they share its OS state; the bundle is unregistered and removed after the run.

## Steps

Steps are separated by `;`. Targets are `@label` or `@role:label` (exact label, else prefix), or `x,y`. Add `^` for the left/top edge or `~` for the right/bottom edge, with an optional x offset (`@textbox:Name^+12`).

| Step | Does |
|---|---|
| `idle` | wait until animations settle |
| `wait:ms` | wait |
| `click:` `dbl:` `tpl:` `sclick:` `rclick:` `hover:` `move:` | pointer at a target (`sclick` is Shift+click) |
| `drag:a>b` `mdrag:a>b` | left or middle drag |
| `wheel:target\|dy` `zoom:target\|scale` | wheel and pinch |
| `sweep:@label\|seconds\|period` | drag a scrollbar up and down |
| `press:target` `release` | button down and keep it down; button up where the pointer is |
| `hold:mods` `hold:` | hold modifiers (`cmd`, `shift+alt`...) for the steps that follow; bare `hold:` releases them |
| `mclick:` `aclick:` `bclick:N\|target` | middle click, Option+click, button N click (4 back, 5 forward) |
| `leave` `glide:a>b` | pointer leaves the window; move from a to b in small steps, no button |
| `dragesc:a>b` `ddrag:a>b` `tdrag:a>b` `drag-out:@a>desktop` | drag cancelled by Escape before release; drag after a double or triple press; drag out of the window |
| `hwheel:target\|dx` `ctrlwheel:target\|dy` `flood:N\|step` | horizontal wheel; wheel with Ctrl; N copies of a `move:` or `wheel:` step in one frame |
| `pan-start:target` `pan-by:dx\|dy` `pan-end:vx\|vy` `swipe:target\|dx` | trackpad pan as pixel wheel deltas; `pan-end` with a velocity sends OS momentum, which a new touch, press or pan stops |
| `pinch-begin:` `pinch-end:` `pinch-cancel:` | pinch phases around `zoom:`; SDL has no cancel phase, so cancel sends AppKit a cancelled magnify event |
| `touch:target` `finger:a>b` `finger-hold:target\|ms` `pen:target` | touch events only, no mouse emulation; pen events plus the mouse events SDL makes from them |
| `autoclick:@label` | automation press; rejected with no input when the node isn't topmost at its centre |
| `expect-cursor:name` `expect-pointer:shown\|hidden` | cursor dui asks for (`default pointer text grab grabbing move resize_ew resize_ns not_allowed`); system pointer visible |
| `drop-text:text@target` `drop-file:path@target` `drop-files:a\|b@target` | SDL drop events, as from another app's drag (`@window` is the window centre) |
| `drag-over:text\|file\|target` `drag-leave` `expect-drop-cursor:none\|copy\|move\|link` | another app's drag enters or leaves the window, as AppKit hands it over (held `alt` narrows it to copy); the cursor is the window's answer |
| `expect-drag:none\|in-window\|os` `expect-drag-end:none\|copy\|move` `expect-drag-types:type` `expect-drag-image:shown` | the app's text drags; types and image are those of the items dui gives the OS once a drag leaves the window, which tests don't start for real so the user's pointer stays free |
| `pointer-cancel` `expect-drop-caret:` | the system takes the pointer mid-press; the caret a text drop would land at |
| `type:text` | one text event per character |
| `paste:text` | one text event with all of it, not the clipboard |
| `compose:text` | IME preedit |
| `key:mods+key` | mods `cmd`, `mod` (Cmd on Mac, Ctrl elsewhere), `shift`, `alt`/`opt`, `ctrl`, `word` (Option); keys `left right up down home end pageup pagedown enter esc tab backspace delete insert space top bottom f1`…`f12 kp0`…`kp9 kpenter menu` or one character |
| `keydown:key` `keyup:key` `keyrepeat:key` | key down only, key up only, or a down with the repeat flag |
| `keytext:key\|text` `tap:alt` | a key with the text the OS types for it; a lone modifier press (`alt shift ctrl cmd`) |
| `repeat:N\|spec` `burst:spec\|spec` | a `key:`/`type:`/`paste:` spec N times 33 ms apart, or several in one frame |
| `dead:acute` | Option dead key (`acute grave circumflex tilde umlaut`); a following `key:e` commits `é` |
| `capslock:on\|off` `numlock:` `fn:` | lock bits on later key events (`fn` changes nothing: SDL has no Fn modifier) |
| `input-source:name` | `ABC` `Russian` `German` `French`: sets the scancodes key events carry for that layout |
| `expect-last-key:key=k` | dui's last key down (`code=` and `location=` fail: dui keys have neither) |
| `expect-text-input:on\|off` `expect-secure-input:on\|off` `expect-hotkey-free:combo` | SDL text input, macOS secure input, combo free for a global hot key; `global-key:` fails (no API) |
| `clip:text` / `expect-clip:text` | set or check the clipboard (`\n`, `\t`, `\r` escapes; `*` prefix match) |
| `expect:text` / `expect-not:text` | substring of the accessibility dump, lines like `textbox "Name" value="Ada" focused` |
| `expect-sel:@label\|lo,hi` | selection in UTF-8 bytes; `none`, `+` (non-empty) or `*` for either end |
| `expect-anchor:@label\|n` `expect-marked:@label\|text` `expect-placeholder:@label\|text` | field selection anchor, composition text, drawn placeholder (`none` when absent) |
| `expect-caret:@label\|shown` `expect-caret-row:@label\|n` `expect-caret-in-view:@label` `expect-caret-centred:@label` | caret drawn this frame (or `hidden`), its visual row, inside the visible area, vertically centred |
| `clip-other:` `clip-html:` `clip-hex:` `clip-size:MB` `clip-files:a\|b` `clip-image:path` | write the clipboard as another app: plain text, HTML only, raw bytes, a big text, file URLs, PNG and TIFF |
| `clip-fail:on\|off` | the app's clipboard writes are refused |
| `expect-pasteboard:type` `expect-pasteboard-not:type` | the clipboard offers a type (UTI or mime name) |
| `expect-clip-reads:n` `expect-clip-safe:text` | clipboard reads by the app; the clipboard lacks the text or is concealed |
| `expect-clip-persisted:text` | the clipboard holds text after the app exits (checked by the runner) |
| `expect-visible:@label` / `expect-hidden:@label` | partly drawn, or clipped away by the window or any clipping ancestor |
| `expect-view:@label\|visible\|hidden` | fully inside every clipping ancestor, or not |
| `expect-offset:@label\|x,y` `expect-at:@label\|x,y` | scroll offset of a container, or a node's centre; each axis `N` (±0.5), `lo..hi` or `*` |
| `expect-scroll:@field\|start\|middle\|end` | field scroll (y if multiline, else x) |
| `expect-bar:@label\|shown\|hidden` | scroll area or text area draws its scrollbar thumb |
| `remember:@label` / `expect-moved:@label\|px` / `expect-still:@label\|px` | top edge moved px (±2), or at most px, since remember |
| `expect-moving:@label` / `expect-still:@label` | node or its children change rect over 50 ms |
| `expect-pos:@a\|@b\|rel` | `above below left right` (centred within 2 px), `apart near inside same-width`; b may be `window` |
| `expect-order:@a\|@b` `expect-below:@a\|@b` `expect-near:@a\|@b\|px` | tree order and above or left; a under b; a hidden or within px of b |
| `expect-clear:@a\|@b` | drawn rects don't overlap (passes if either is absent) |
| `expect-size:@label\|W,H` | drawn rect at least W by H, `=W,H` exact |
| `expect-top:@label\|px` | layout top is px (±2) below its scroll area's top |
| `expect-pixel-aligned:@label` `expect-align:@text\|left\|right` | edges on device pixels; text lines at that edge |
| `rtl:on\|off` | fails: dui has no layout direction |
| `a11y:press\|@label` | accessibility action: `press focus inc dec set` (`set` takes `\|value`) |
| `platform:mac\|windows\|linux` | switch platform rules |
| `prefers-dark:on\|off` `motion:0..1` `size:WxH` | system and window settings |
| `display:name=value` / `expect-display:name=value` | feed or check an OS display setting: `appearance=light\|dark`, `motion=reduce\|full`, `scale=N`, `scrollbars=automatic\|when-scrolling\|always`, `paging=page\|spot`, `mouse=none\|connected`; `display:changed` sends a display-changed event. Options dui doesn't read fail |
| `expect-scheme:dark\|light` `expect-scale:N` `expect-layer:match` | rendered background, draw scale, GPU target size against window pixels |
| `expect-hue:@label\|name` `expect-contrast:text\|ui\|placeholder\|@label\|ratio` `expect-opaque:@label\|yes\|no` `expect-focus-ring:px\|ratio` | read from the rendered frame: accent hue or `graphite`, WCAG contrast, alpha, the focused node's ring |
| `expect-weight:@label\|bold\|regular` | font weight of the node's text |
| `frames:mark` `expect-frames:lo..hi` `expect-paints:N\|*` `expect-paint:ms` | paints since a mark, since the last expect-paints, or how recently |
| `textures-mark:name` `expect-textures:name` | live GPU texture count |
| `gpu:oom` | GPU texture allocation fails for the next frame (`gpu:lose` fails: dui has no device-loss recovery) |
| `snapshot` `focus` `log:text` `shot:path.png` `quit` | debug output |
| `window:blur\|focus\|close` | send the SDL window focus or close event |
| `window:fullscreen\|windowed\|maximize\|minimize\|restore\|float` `window:move\|x,y` | change the real window state and wait for it |
| `window:min\|W,H` `window:max\|W,H` `window:aspect\|W:H` `window:increments\|W,H` `resizelive:WxH` | resize limits, and a resize as a user drag would apply them |
| `expect-window:W,H` `expect-window-px:` `expect-window-pos:X,Y` `expect-window-ratio:W:H` | size in DIPs or pixels, position; values `N`, `N..M`, `>=N`, `<=N`, `*` |
| `expect-window-state:normal\|maximized\|minimized\|fullscreen\|hidden` `expect-window-on-screen` `expect-key-window` `expect-windows:n` | window state; key is as dui sees it |
| `relaunch` `kill` `launch-again:args` `expect-app:running\|quit` `expect-processes:n` | process steps; the runner reruns the app after `relaunch`/`kill` and checks steps left after a quit |
| `menu:Title[\|Item]` `expect-menu-item:Title\|Item[\|state]` `expect-menubar:a,b` `expect-open-menu:Title` | native menu bar (`App` is the app menu); `menu:Title` opens the in-window menu bar |
| `open-file:path\|path` `open-url:url` `dock:reopen\|drop\|menu` `system:shutdown\|logout` | Apple events the Finder, Dock or loginwindow send |
| `app:hide\|show` `expect-dock:badge=n` `expect-edited:on\|off` | app hiding, Dock badge, document-edited dot |
| `file-write:path\|text` `file-move:a\|b` `expect-file:path\|text` `expect-state-file:none\|present` | files from outside the app; the state dir is `DUI_STATE` |
| `panel-pick:path` `panel-cancel` `expect-panel:` `expect-panel-option:` `expect-open-with:.ext` `expect-default-app:.ext` | open panels (`panel-pick` selects the file in the panel and presses Open, through accessibility), Launch Services (needs `bundle: true`) |
| `expect-notification:Title\|body` `expect-notification:none` `notify-click:Title` `notify-remove:id` `notify-clear:all` `expect-banner:none\|shown` | the app's delivered notifications (needs `bundle: true`; each run's are cleared at exit); a click as the OS reports it; the banner the app's delegate asks for while focused |
| `permission:notifications\|files=deny\|allow` `expect-prompt:none\|notifications` | answer for the user (a test can't answer the OS prompt); what dui asked the OS for |
| `status:click\|Title` `state:clear` | menu bar status item; forget saved state |

The test window stays hidden unless a step needs a real one (window state, position, menus, Dock, `app:`); it is then shown without activating the app.
| `expect-state:@label\|word` / `expect-not-state:` | a dump state, or `hovered` `held` (press captured) `armed` (held with the pointer over it) `focus-visible` `dimmed` `underlined` |
| `expect-attr:@label\|name=value` / `expect-attr-cmp:` | attribute of dui's tree (`role value expanded expandable checked parent count posinset setsize offscreen activedescendant`...); `expect-attr-cmp` also takes `!=` `~` `!~` `>` `<`, plus `Actions` and the native text queries `LineForIndex(n)` `RangeForLine(n)` `StringForRange(a,b)` `BoundsForRange(a,b).h` `ComposedRange(n)` |
| `expect-ax-attr:target\|AXName=value` | macOS AX attribute of `window`, `app` or `@label`, read in-process from AccessKit; `*` globs, `none` for no value |
| `expect-num:@label\|min,max,now` | slider range; each is `N`, `N..M`, `>N`, `<N`, `none` or `*` |
| `expect-set:@label\|pos/size` `expect-shortcut:@label\|text` `expect-desc:@label\|text` `expect-count:role\|n` | set place among same-role siblings, shortcut, description, nodes of a role |
| `expect-ax:rule` | tree check, prints each failing node: `unique-ids tree named actionable targets bounds tab-reachable roles relations required-context ranges sets set-consecutive one-focus radio-tab landmarks dialogs headings label-in-name disabled-tab hidden-subtree actions` |
| `audit:rule` / `expect-audit:rule` | no violations / some violation of `unnamed id-names name-repeat roles headings dangling landmarks` |
| `at:on` | attach as VoiceOver does (activates AccessKit) |
| `ax-watch:AXName` `expect-ax-count:AXName[/detail]\|n` `expect-ax-notified:AXName\|@label` | observe macOS AX notifications on this process; `*` only resets the count |
| `id-mark:@label\|name` `expect-id:@label\|name` `tree-mark:name` `expect-tree:name` | save and compare a node ID, or the whole tree (on a fresh frame, focus left out) |
| `expect-announced:text` `expect-announced-count:text\|n` `expect-announce:text\|none` | `dui.announce` calls since start, or this frame |
| `expect-described:n` `expect-focus-log:text` | tree pushes to an AT; focus log like `lost textbox "Name", gained button "OK"` |
| `expect-state-shape:@label` | flips the checked, selected or expanded state by AT press and checks the grayscale edges change |

Roles in the dump: `group button link checkbox switch radio radiogroup slider textbox textarea password text`, and others by name. States: `focused selected checked mixed expanded collapsed disabled haspopup hasmenu modal readonly multiline invalid`.

In tests the clipboard is a private macOS pasteboard per run, not the system one.

`expect-clip-provider:n` counts the calls to the provider of the app's last copy, which promises its data; `clip-fail-provider:on|off` makes the provider give nothing.

Unknown steps, keys and `a11y:` actions fail. `tests/behaviours.nu --steps` lists steps tests use that the harness lacks.
