# doui

Immediate-mode UI library for Odin. It works like the web: focus, Tab order, text selection, IME, menus, dialogs, drag and drop, and accessibility. The core makes no draw calls; it produces draw commands that a host draws.

## Layout

- `doui/` holds the core, with no platform code.
- `doui/testing/` is a headless harness for tests.
- `hosts/sdl3/` is the native host, macOS only for now: window, input, clipboard, IME, screen readers through [AccessKit](https://accesskit.dev) and `DOUI_DO` scripting.
- `hosts/gpu/` draws for it with SDL_GPU on Metal, HarfBuzz, FreeType and ImageIO. `mise run libs` builds its libraries into `build/lib`; their bindings are the packages in `libs/` (`harfbuzz`, `freetype`, `sheenbidi`, `unibreak`, `resvg`).
- `hosts/web/` runs an app in the browser: Odin compiled to wasm, drawn on a Canvas 2D, text measured by the browser. `mise run web:t3` builds and serves the T3 example on port 8080; `mise run web:deploy` puts it on Cloudflare.
- `examples/gallery/` shows every widget.
- `examples/t3/` is a T3 Code style chat app: sidebar, streaming replies, markdown, a diff panel and a composer.
- `examples/7guis/` implements the [7GUIs](https://7guis.github.io/7guis/) tasks, with line counts next to other toolkits.
- `examples/spec/` renders the whole WHATWG HTML Standard with its styles, with frame timings. `convert.py` turns the page into blocks and styled spans.

## Use

```odin
app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^State)(data)
	if doui.column(ui, {padding = doui.all(16), gap = 8}) {
		doui.field(ui, &s.name, {label = "Name"})
		if doui.button(ui, "Save", {variant = .Primary}).clicked do save(s)
		if doui.popover(ui, &s.open) {
			doui.text(ui, "Saved")
		}
	}
}

main :: proc() {
	host.run({title = "app", size = {800, 600}}, app, &state)
}
```

Containers are `if` blocks that close themselves at the end of the `if`, so `if !doui.row(...) do return` closes the row straight away. Ids come from the call site plus the scope; inside loops, pass `key`.

Off-screen content is skipped automatically. A `box`, `row`, `column`, `grid` or non-selectable `text` that was more than a screen away from view last frame returns `false` and keeps its last size, so its body does not run. Widget state inside it is kept. Tab, `reveal` and resizes rebuild what they need. Set `ui.cull_disabled` to build everything.

Set `select_text = true` on a box to make every `text` and `rich_text` inside it selectable as one document: drag across paragraphs, double-click a word, triple-click a paragraph, Shift+click or Shift+arrow keys to extend, Cmd/Ctrl+C, Cmd/Ctrl+A and a context menu. Copy and select all include skipped content. Copy puts tabs between items on one row and a blank line where items are spaced apart. Only one selection shows at a time: clicking elsewhere or focusing a field clears it.

A `scroll` takes arrow keys, Page Up/Down, Space and Home/End when the focused widget doesn't use them. Without focus, keys go to the scroll box last clicked, else the one under the pointer, else the largest one.

**Right-to-left text.** Arabic, Hebrew and mixed text follow the Unicode bidi algorithm in the core (`doui/bidi.odin`), so every host behaves the same. Each paragraph takes its direction from its first strong letter; `dir = .LTR` or `.RTL` on `text`, `rich_text`, `field` or a box's `text` style overrides it. RTL paragraphs align right under `.Start`. Carets, selection and clicks use logical offsets; Left/Right move visually, as in macOS text fields. Pure left-to-right text skips all of this.

`max_len` on a field counts characters (grapheme clusters), not bytes. A `text_area` with `max_rows` grows from `rows` up to `max_rows` lines, then scrolls. Enter and Shift+Enter add a new line. To send on Enter like a chat box, check the key before the field, as on the web with `isComposing`:

```odin
if focused && !doui.composing(ui) && doui.key_pressed(ui, .Enter) do send()
doui.text_area(ui, &draft, {rows = 2, max_rows = 10})
```

**Images.** `doui.image(ui, src, {width = doui.fixed(120), fit = .Cover, alt = "Avatar"})` draws an image at its own size, or keeps its aspect ratio when only one side is set, and shrinks to fit a narrower parent. Any box can show one with `image` and `fit` (`.Cover`, `.Contain`, `.Fill`), drawn above `fill` and below `border`. In `custom`, call `draw_image(ui, rect, src, fit, radius)`. `image_info(ui, src)` says whether it is loading, ready or failed, to draw a placeholder. The host loads `src`: a URL on the web, a file path on SDL unless `Config.image_source` returns the bytes. Call `wake_from_thread(ui)` from another thread to redraw once your data is ready.

**SVG.** `doui.svg(ui, markup, {width = doui.fixed(16), alt = "Search"})` draws SVG markup at the size its root `<svg>` gives, or keeps that aspect ratio when only one side is set. `currentColor` is the text color, so icons follow their button's hover color; `color` overrides it. Without `alt` it is decorative. Any box can show one with `svg`; in `custom`, call `draw_svg(ui, rect, markup, color)`. On the GPU host, single-color SVGs (only `currentColor`) are rasterised once per size and tinted, so color changes are free. The gallery's icons are from [Lucide](https://lucide.dev) (ISC, `libs/licenses/lucide-LICENSE.txt`).

**Regions.** `doui.region(ui, box, draw, data)` is a box you draw yourself, like an infinite canvas. It returns `pointer`, `delta`, `held`/`went_down`/`went_up` per button, `wheel` and pinch `zoom`, in local coordinates. After a press it keeps getting input outside its rect until release, and `held` stays true on the release frame so a drag gets its last movement, and it takes the wheel before any scroll box around it. Hosts can draw into it through the `.Host` command (SDL: `Config.draw_host`), and doui draws `draw` on top. When only what the host draws changed, call `doui.repaint(ui)` so the frame is presented.

**Motion.** Pass different values and the box eases to them. Boxes with `hover`, `pressed` or `focus` looks use `theme.transition`. Any other box animates once it has a `transition`:

```odin
if doui.box(ui, {
	fill = fill,
	hover = {translate = {0, -2}, shadow = lifted},
	transition = {
		duration = 0.2,
		properties = {.Colors, .Shadow, .Translate},
		translate = {ease = doui.Spring{stiffness = 300, damping = 20}},
	},
}) {
	doui.text(ui, "Card")
}
```

- `properties` picks what animates. Default: `.Colors`, `.Opacity`, `.Shadow`, `.Shape`. Opt in: `.Translate`, `.Size`, `.Position`.
- Each property group can have its own `Timing`. Empty fields fall back to the transition, then the theme.
- `ease` is a `Cubic_Bezier` (`EASE`, `EASE_IN`, `EASE_OUT`, `EASE_IN_OUT`, `LINEAR`, or your own), a `Spring`, or any `proc(progress: f32) -> f32`.
- `.Size` and `.Position` animate the rect that layout picks, so a box can glide to a new size or a new place in a list.
- `presence(ui, open, {from = {translate = {0, 8}}})` is a box that fades in, and keeps drawing (inert) while it fades out.
- `tween(ui, target, timing)` returns the in-between `f32`, `Vec2` or `Color` for custom drawing.
- `theme.motion` scales every duration: 0 turns animation off. The SDL host turns it off when macOS asks for reduced motion.

**Widgets:**
- Basics: `button`, `icon_button`, `link`, `text`, `rich_text` (styled spans that wrap together), `heading`, `label`, `muted`, `badge`, `kbd`, `card`, `divider`.
- Inputs: `field`, `text_area`, `selectable_text`, `checkbox`, `toggle_switch`, `radio_group`, `slider`, `progress`.
- Lists: `listbox`/`option`, `select`, `combobox`, `tabs`, `disclosure`.
- Overlays: `popover`, `dialog`, `tooltip`.
- Menus: `menu`/`menu_button`, `menu_item`, `menu_check`, `submenu`, `context_menu`, `menubar`.
- Layout and drag: `row`, `column`, `grid`, `box`, `scroll`, and drag and drop with `drag_source`/`drop_target`.

## Tasks

Native builds need macOS. SDL3 comes from Homebrew. AccessKit's prebuilt libraries are downloaded into `hosts/sdl3/accesskit/lib` by `mise run accesskit`, which the build tasks run first. Tasks run with [mise](https://mise.jdx.dev); `mise tasks` lists them.

```sh
mise run demo:gallery  # run the gallery
mise run build         # build it into build/gallery
mise run demo:t3       # run the T3 Code example
mise run demo:7guis    # run the 7GUIs tasks
mise run test          # headless tests of the whole library (fake host and font)
mise run demo:spec     # render the HTML Standard (downloaded once into build/spec)
mise run e2e           # gallery and T3 example driven with real SDL events, shots in build/e2e
mise run e2e:a11y      # through the macOS Accessibility API (needs Accessibility permission)
mise run libs          # build HarfBuzz, FreeType, SheenBidi, libunibreak and resvg into build/lib
mise run shader        # regenerate hosts/gpu/gpu.metal from gpu.wgsl
```

`DOUI_DO` scripts the SDL host, for example `DOUI_DO='click:@Save;expect:text "Saved";shot:out.png' ./build/gallery`. Steps are listed in `hosts/sdl3/script.odin`. In `key:` steps, `mod` is Cmd, `word` is Alt, and `top`/`bottom` jump to the start or end of a document.

`DOUI_TRACE=trace.tsv` writes per-frame timings and counters, and prints p50/p95/p99 and the slowest frames on exit. For a fast scrollbar drag in the spec demo: `DOUI_SHOW=1 DOUI_TRACE=trace.tsv DOUI_DO='wait:1500;sweep:@HTML Standard|6|1.5' ./build/spec-demo`.
