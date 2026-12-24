# Behaviour tests

One end-to-end test per item in [BEHAVIOURS.md](BEHAVIOURS.md). Every app is in one program, [tests/apps](../apps/main.odin), built with `-define:DUI_TEST=true`; `--app=NAME` picks one. Each test runs its app with real SDL events from `--dui-do` steps.

```
mise run e2e:behaviours            # all, automatically choosing headless or rendered per test
mise run e2e:behaviours --headless-only  # just the tests that can skip the display and GPU
tests/behaviours.nu --rendered      # force native windows and GPU painting
tests/behaviours.nu --headless-only --rendered  # same headless selection, rendered for comparison
mise run e2e:behaviours TK-00 FO   # ID prefixes
tests/behaviours.nu --file tk-001  # one file
tests/behaviours.nu --steps        # steps the harness lacks
tests/behaviours.nu --all-platforms  # also run the Windows checks, and on macOS the Linux ones
tests/behaviours.nu --changed       # only new or edited tests, tests whose app changed, and last run's failures
tests/behaviours.nu --clock real    # every test on the real clock
tests/behaviours.nu --fresh         # every test in its own process
mise run e2e:behaviours:linux TK-00 # on Linux, in Docker (tests/linux)
```

Tests run on the virtual clock (see Clock), longest first by the last run's times. Results go to `build/behaviours/results.json`, with one log per ID in `build/behaviours/logs/`.

## Headless and rendered tests

The default run keeps every selected test. For eligible scripts the runner passes `--dui-no-gpu`, which uses SDL dummy video and the normal CPU font shaper. The app still builds frames, handles SDL events, lays out text, hit-tests and builds its accessibility tree. The runner requires the script to finish with zero paints. On Linux these batches also skip their individual X or Wayland displays.

Only virtual-clock scripts with steps in [the shared list](../../dui/sdl_script_no_gpu.txt) qualify. Real clipboard shortcuts, OS-specific tests, visible windows, pixel checks and unknown steps stay rendered. The `paste:` step injects text directly. Set `rendered: true` on an item whose app needs images, an extra window or GPU callbacks. The headless host fails if it encounters these at runtime.

The result for each executed item records its `mode`. Switching modes or changing `--fresh` invalidates that item's `--changed` result. Use `--headless-only --list` to see the eligible IDs. To check a change to the shared list, run the same selection with and without `--rendered` and compare the `ok` lines per ID.

CI checks a sample from the gallery on Linux and Windows, headless and rendered, and compares assertions. On macOS run `mise run e2e:behaviours:fast` yourself. To run the full suite on Windows, select **Run the full Windows behaviour suite** when starting CI manually. This uses the default mix of headless and rendered tests.

## Format

Each `*.nu` file here exports `items`, a list of records:

```nu
{id: "TK-001", rule: "Left/Right move the caret one character", steps: "idle;click:@textbox:Name;paste:abc;key:left;expect-sel:@textbox:Name|2,2"}
{id: "FO-050", rule: "...", app: "focus", steps: "..."}   # examples/focus or apps/focus
{id: "SY-010", rule: "...", size: "500x400", steps: "..."} # window size
{id: "SY-286", rule: "...", app: "sy-214", bundle: true, steps: "..."} # run from a .app
{id: "AX-187", rule: "...", app: "canvas", rendered: true, steps: "idle;expect:group \"Canvas\""} # custom GPU drawing
{id: "AX-200", rule: "...", manual: "Turn on VoiceOver, ..."} # needs a person
{id: "CO-183", rule: "...", needs: "table widget", steps: "..."} # why it can't pass yet
{id: "TK-007", rule: "...", later: "Windows and Linux only", steps: "..."} # skipped for now
{id: "SY-163", rule: "...", clock: "real", steps: "..."} # on the real clock
{id: "AX-002", rule: "...", only: "mac", steps: "..."} # about macOS itself
{id: "SY-108", rule: "...", not_vm: "why", steps: "..."} # fails only in tests/mac/vm.nu's VM
{id: "SY-122", rule: "...", not_wayland: "why", steps: "..."} # can't pass under Wayland (linux.nu --wayland)
```

`app` defaults to `gallery`. It can name an example in `examples/`, or a test app in `apps/<name>/main.odin`. Add a new one to [tests/apps/main.odin](../apps/main.odin). Tests for widgets dui doesn't have target the role and label a real one would expose, so they fail with `not found`.

Tests marked `later` are skipped and counted apart. Steps from a `platform:windows` or `platform:linux` step up to the next `platform:` step run only on that OS (on macOS, `platform:linux` ones are dropped; on Linux, they run and a `later` test with them is enabled); `--all-platforms` runs everything. Steps before any `platform:` step use the native rules, so they must hold on every OS: use `mod`, `word`, `top`, `line-start` and the like. `platform:` switches dui's rules, not the OS, so a `platform:mac` section also runs on Linux. Steps from `platform:!windows` (or `!mac`, `!linux`) up to the next `platform:` step run on every OS but that one, under the rules in force; that OS's own section says what it does instead.

Tests run on macOS and Linux unless they say `only: "mac"` (or `bundle: true`): those check macOS itself (Accessibility, the menu bar, the Dock, panels, Launch Services) and count as "other OS" on Linux. A step only macOS has fails there with `macOS only`.

`bundle: true` runs the app from a signed `.app` with the `Info.plist` in its folder, registered with Launch Services, for document types. A bundle's tests run one at a time, since they share its OS state; the bundle is unregistered and removed after the run.

## Clock

The runner passes `--dui-clock=virtual`: when the app would sleep, its clock jumps ahead instead, so step gaps, `wait:`, `idle`, timers and animations take no real time. Waits on the OS stay real (window changes, Apple events, AX notifications, panels, `wait-real:`), and so does time while the app's busy hook is true, the renderer waits on glyphs or images, momentum runs or a recording runs. Time a busy machine adds, slow frames and late wakeups past 50 ms a loop, doesn't count, so time limits in dui (the scroll latch, a double click) hold under load. Tests that measure the frame loop itself have `clock: "real"`.

## Serve

Most tests share a process: the runner hands each app a batch with `--dui-serve=FILE`, and the app runs `main` again for each test, with the harness state reset as a fresh process has it (see `dui/sdl_script_serve.odin`). That saves a launch per test, the main cost of a test. Tests that show the window, quit, relaunch, watch AX notifications, open panels or documents, or use the real clock still get their own process. A test that fails or doesn't finish in a batch runs again alone, and that result counts; the summary names it. `--fresh` gives every test its own process; run it now and then and compare, to catch state that leaks between tests.

Tests that show the window run one at a time, since they share the front app, focus and Spaces. A test that still fails runs once more at the end, alone; if it passes, the run passes and the summary counts it as flaky. Look into a test that keeps showing up there.

An app run this way keeps its per-run state in `main`, not in globals or `@(static)`s.

## Steps

Steps are separated by `;`. Targets are `@label` or `@role:label` (exact label, else prefix), or `x,y`. Add `^` for the left/top edge or `~` for the right/bottom edge, with an optional x offset and then y offset (`@textbox:Name^+12`, `@scrollarea:Bars~-2-30`). In a field, `^cN` is where the caret sits at byte offset N (`@textbox:Mono^c7`, `^c4+2`), and `^aN` the same placed by the text after N, which differs at the ends of a bidi run. Point at text this way, not with pixel offsets, so a test holds with any font (Linux has other fonts than macOS).

| Step | Does |
|---|---|
| `idle` `idle:s` | wait until animations settle and the app isn't busy, at most 3 s or s, then up to 20 s more for glyphs and images still being drawn |
| `wait:ms` `wait-real:ms` | wait; wait real time, with a recording and its clock paused |
| `click:` `dbl:` `tpl:` `sclick:` `rclick:` `hover:` `move:` | pointer at a target (`sclick` is Shift+click) |
| `drag:a>b` `mdrag:a>b` | left or middle drag |
| `wheel:target\|dy[\|dx]` `zoom:target\|scale` | wheel and pinch |
| `sweep:@label\|seconds\|period` | drag a scrollbar up and down |
| `press:target` `release` | button down and keep it down; button up where the pointer is |
| `hold:mods` `hold:` | hold modifiers (`cmd`, `shift+alt`...) for the steps that follow; bare `hold:` releases them |
| `mclick:` `aclick:` `bclick:N\|target` | middle click, Option+click, button N click (4 back, 5 forward) |
| `leave` `glide:a>b` `glide:target[\|ms]` | pointer leaves the window; move from a to b in small steps, no button; ease from the pointer to a target over ms (400) |
| `dragesc:a>b` `ddrag:a>b` `tdrag:a>b` `drag-out:@a>desktop` | drag cancelled by Escape before release; drag after a double or triple press; drag out of the window |
| `hwheel:target\|dx` `ctrlwheel:target\|dy` `cmdwheel:target\|dy` `flood:N\|step` | horizontal wheel; wheel with Ctrl or Cmd; N copies of a `move:` or `wheel:` step in one frame |
| `notch:target\|n[\|cmd]` | n notches of a mouse wheel (down when negative), with Cmd too |
| `pan-start:target` `pan-by:dx\|dy[\|ms]` `pan-end:vx\|vy` `swipe:target\|dx` | trackpad pan as pixel wheel deltas; `pan-end` with a velocity sends OS momentum, which a new touch, press or pan stops |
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
| `key:mods+key` | mods `cmd`, `mod` (Cmd on Mac, Ctrl elsewhere), `shift`, `alt`/`opt`, `ctrl`, `word` (Option on Mac, Ctrl elsewhere); keys `left right up down home end pageup pagedown enter esc tab backspace delete insert space top bottom line-start line-end rename f1`…`f12 kp0`…`kp9 kpenter menu` or one character (`top`/`bottom` are Cmd+Up/Down on Mac, Ctrl+Home/End elsewhere; `line-start`/`line-end` Cmd+Left/Right on Mac, Home/End elsewhere; `rename` Enter on Mac, F2 elsewhere) |
| `keydown:key` `keyup:key` `keyrepeat:key` | key down only, key up only, or a down with the repeat flag |
| `keytext:key\|text` `tap:alt` | a key with the text the OS types for it; a lone modifier press (`alt shift ctrl cmd`) |
| `repeat:N\|spec` `burst:spec\|spec` | a `key:`/`type:`/`paste:` spec N times 33 ms apart, or several in one frame |
| `dead:acute` | Option dead key (`acute grave circumflex tilde umlaut`); a following `key:e` commits `é` |
| `capslock:on\|off` `numlock:` `fn:` | lock bits on later key events (`fn` changes nothing: SDL has no Fn modifier) |
| `input-source:name` | `ABC` `Russian` `German` `French`: sets the scancodes key events carry for that layout |
| `expect-last-key:key=k` | dui's last key down (`code=` and `location=` fail: dui keys have neither) |
| `expect-text-input:on\|off` `expect-secure-input:on\|off` | SDL text input, macOS secure input |
| `clip:text` / `expect-clip:text` | set or check the clipboard (`\n`, `\t`, `\r` escapes; `*` prefix match) |
| `expect:text` / `expect-not:text` | substring of the accessibility dump, lines like `textbox "Name" value="Ada" focused` |
| `expect-sel:@label\|lo,hi` | selection in UTF-8 bytes; `none`, `+` (non-empty) or `*` for either end; `row-start` / `row-end`: a caret at the start or end of its visual row |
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
| `display:name=value` / `expect-display:name=value` | feed or check an OS display setting: `appearance=light\|dark`, `motion=reduce\|full`, `scale=N`, `scrollbars=automatic\|when-scrolling\|always`, `paging=page\|spot`, `mouse=none\|connected`, `wheel-lines=N\|page` (Windows); `display:changed` sends a display-changed event. Options dui doesn't read fail |
| `expect-scheme:dark\|light` `expect-scale:N` `expect-layer:match` | rendered background, draw scale, GPU target size against window pixels |
| `expect-hue:@label\|name` `expect-contrast:text\|ui\|placeholder\|@label\|ratio` `expect-opaque:@label\|yes\|no` `expect-focus-ring:px\|ratio` | read from the rendered frame: accent hue or `graphite`, WCAG contrast, alpha, the focused node's ring |
| `expect-weight:@label\|bold\|regular` | font weight of the node's text |
| `frames:mark` `expect-frames:lo..hi` `expect-paints:N\|*` `expect-paint:ms` `expect-frame-ms:N` | paints since a mark, since the last expect-paints, or how recently; the slowest frame since the mark, in wall time on either clock |
| `textures-mark:name` `expect-textures:name` | live GPU texture count |
| `gpu:oom` | GPU texture allocation fails for the next frame (`gpu:lose` fails: dui has no device-loss recovery) |
| `snapshot` `focus` `log:text` `shot:path.png` `quit` | debug output |
| `record:path.mp4` `record-stop` `caption:text` `ticker:on\|off` `note:text` | record a video, see below |
| `window:blur\|focus\|close` | send the SDL window focus or close event |
| `window:fullscreen\|windowed\|maximize\|minimize\|restore\|float` `window:move\|x,y` | change the real window state and wait for it |
| `window:min\|W,H` `window:max\|W,H` `window:aspect\|W:H` `window:increments\|W,H` `resizelive:WxH` | resize limits, and a resize as a user drag would apply them |
| `expect-window:W,H` `expect-window-px:` `expect-window-pos:X,Y` `expect-window-ratio:W:H` | size in DIPs or pixels, position; values `N`, `N..M`, `>=N`, `<=N`, `*` |
| `expect-window-state:normal\|maximized\|minimized\|fullscreen\|hidden` `expect-window-on-screen` `expect-key-window` `expect-windows:n` | window state; key is as dui sees it |
| `relaunch` `kill` `expect-app:running\|quit` `expect-processes:n` | process steps; the runner reruns the app after `relaunch`/`kill` and checks steps left after a quit |
| `menu:Title[\|Item]` `expect-menu-item:Title\|Item[\|state]` `expect-menubar:a,b` `expect-open-menu:Title` | native menu bar (`App` is the app menu); `menu:Title` opens the in-window menu bar |
| `open-file:path\|path` `open-url:url` `dock:reopen\|drop` `system:shutdown\|logout` | Apple events the Finder, Dock or loginwindow send |
| `app:hide\|show` `expect-edited:on\|off` | app hiding, document-edited dot |
| `file-write:path\|text` `file-move:a\|b` `expect-file:path\|text` `expect-state-file:none\|present` | files from outside the app; the state dir is `--dui-state` |
| `panel-pick:path` `panel-cancel` `expect-panel:` `expect-panel-option:` `expect-open-with:.ext` `expect-default-app:.ext` | open panels (`panel-pick` selects the file in the panel and presses Open, through accessibility), Launch Services (needs `bundle: true`) |
| `permission:files=deny\|allow` `state:clear` | answer for the user (a test can't answer the OS prompt); forget saved state |

The test window stays hidden unless a step needs a real one (window state, position, menus, Dock, `app:`); it is then shown without activating the app.

On macOS a hidden run makes no OS window at all unless a step drives or reads AppKit (`script_step_native` in `dui/sdl_script_app.odin`: native accessibility, menus, panels and drags): SDL runs on its dummy driver, nothing connects to the window server, and frames are painted by Metal into a texture at scale 2. Such a step given later, by `script_run`, fails and says so.
| `expect-state:@label\|word` / `expect-not-state:` | a dump state, or `hovered` `held` (press captured) `armed` (held with the pointer over it) `focus-visible` `dimmed` `underlined` |
| `expect-attr:@label\|name=value` / `expect-attr-cmp:` | attribute of dui's tree (`role value expanded expandable checked parent count posinset setsize offscreen activedescendant`...); `expect-attr-cmp` also takes `!=` `~` `!~` `>` `<`, plus `Actions` and the native text queries `LineForIndex(n)` `RangeForLine(n)` `StringForRange(a,b)` `BoundsForRange(a,b).h` `ComposedRange(n)` |
| `expect-ax-attr:target\|AXName=value` | macOS AX attribute of `window`, `app` or `@label`, read in-process from AccessKit; `*` globs, `none` for no value |
| `expect-num:@label\|min,max,now` | slider range; each is `N`, `N..M`, `>N`, `<N`, `none` or `*` |
| `expect-set:@label\|pos/size` `expect-shortcut:@label\|text` `expect-desc:@label\|text` `expect-count:role\|n` | set place among same-role siblings, shortcut, description, nodes of a role |
| `expect-ax:rule` | tree check, prints each failing node: `unique-ids tree named actionable targets bounds tab-reachable roles relations required-context ranges sets set-consecutive one-focus radio-tab landmarks dialogs headings label-in-name disabled-tab hidden-subtree actions` |
| `audit:rule` / `expect-audit:rule` | no violations / some violation of `unnamed id-names name-repeat roles headings dangling landmarks` |
| `at:on` | attach as VoiceOver does (activates AccessKit) |
| `ax-watch:AXName` `expect-ax-count:AXName[/detail]\|n` `expect-ax-notified:AXName\|@label` | observe macOS AX notifications on this process; a count short of `n` is read again for up to 2 s; `*` only resets the count |
| `id-mark:@label\|name` `expect-id:@label\|name` `tree-mark:name` `expect-tree:name` | save and compare a node ID, or the whole tree (on a fresh frame, focus left out) |
| `expect-announced:text` `expect-announced-count:text\|n` `expect-announce:text\|none` | `dui.announce` calls since start, or this frame |
| `expect-described:n` `expect-focus-log:text` | tree pushes to an AT; focus log like `lost textbox "Name", gained button "OK"` |
| `expect-state-shape:@label` | flips the checked, selected or expanded state by AT press and checks the grayscale edges change |

Roles in the dump: `group button link checkbox switch radio radiogroup slider textbox textarea password text`, and others by name. States: `focused selected checked mixed expanded collapsed disabled haspopup hasmenu modal readonly multiline invalid`.

In tests the clipboard is a private macOS pasteboard per run, not the system one.

`expect-clip-provider:n` counts the calls to the provider of the app's last copy, which promises its data; `clip-fail-provider:on|off` makes the provider give nothing.

Unknown steps, keys and `a11y:` actions fail. `tests/behaviours.nu --steps` lists steps tests use that the harness lacks.

`--dui-do=@path` reads the steps from a file, one per line or `;` apart.

## Recording

`record:path.mp4` records until `record-stop` or the end of the script (needs `ffmpeg`). The app runs on the video's clock, a frame per 1/30 s however long a frame takes, so animations and waits keep their pace; frames still waiting on glyphs or images are left out. The pointer glides to where a step presses, and a dot shows it. `caption:text` shows a caption (`caption:` clears it); the last steps show at the bottom unless `ticker:off`. Beside the video go `path.log` (each step and `note:` at its time in the video) and `path-sheet.png`, 12 frames to look it over without watching it.

## App steps

An app adds its own steps, targets and busy check before `dui.run`; [apps/harness-ext](apps/harness-ext/main.odin) does, driven by `tests/e2e.nu`.

```odin
step_select :: proc(ui: ^dui.UI, arg: string, data: rawptr) -> dui.Script_Result {
	if !select_named((^State)(data), arg) do dui.script_fail(ui, "select: no %q", arg)
	return .Next // .Again: run it again next frame; .Settle: the next step waits for idle
}

dui.script_extend({
	steps   = STEPS[:], // [?]dui.Script_Step{{"select", step_select}}
	targets = targets,  // appends dui.Script_Target{role, label, rect} for what isn't in the tree
	busy    = busy,     // idle waits while it returns true
})
```

App steps run before dui's, so one of the same name shadows dui's. Inside a step: `script_fail` `script_pass` `script_say` `script_later` (run a step next) `script_wait` `script_stop` `script_point` (read a target). App targets work in every pointer step, `expect-visible`/`expect-hidden` and `snapshot`, with `#n` for the nth match.
