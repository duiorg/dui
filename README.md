# dui

Immediate-mode UI library for Odin that behaves like the web: focus, Tab order, text selection, IME, menus, dialogs, drag and drop and accessibility. The core makes no draw calls; it returns draw commands for a host to draw.

## Install

Unzip `dui-macos-arm64.zip` (from `mise run dist`) into your project as `libs/dui`, then `import "libs/dui"`. No flags or system libraries: SDL3 and the rest are inside `libdui.a`. Raw SDL is `import sdl "libs/dui/libs/sdl3"`.

## Use

```odin
app :: proc(ui: ^dui.Context, s: ^State) {
	if dui.column(ui, {padding = dui.all(16), gap = 8}) {
		dui.field(ui, &s.name, {label = "Name"})
		if dui.button(ui, "Save", {variant = .Primary}).clicked do save(s)
	}
}

main :: proc() {
	dui.run({title = "app", size = {800, 600}}, app, &state)
}
```

`app` takes a pointer to your state, or nothing: `dui.run(config, app)` with `app :: proc(ui: ^dui.Context)`. Containers are `if` blocks that close themselves. Ids come from the call site; inside loops, pass `key`. Off-screen boxes skip their body.

A container closes when its `if` ends, so `if !dui.column(ui, {}) { return }` closes the column at once and what follows lands outside it. Always put the children inside `if dui.column(...) { }`.

- **Text:** `text`, `rich_text`, `select_text = true` on a box for document-style selection. Right-to-left text works everywhere.
- **Images and SVG:** `dui.image(ui, src, ...)`, `dui.svg(ui, markup, ...)`, or `image`/`svg` on any box.
- **Regions:** `dui.region(ui, box, draw, &state)` is a box you draw and handle input for yourself, like a canvas.
- **Absolute boxes:** `position = .Absolute` puts a box over its parent at `offset`. `anchor` is a point on the parent and `pivot` the point on the box set there, both as fractions: `{anchor = {1, 0}, pivot = {1, 0}, offset = {-8, 8}}` sits 8 px in from the top-right corner, `{0.5, 1}` for both centres it on the bottom edge.
- **Keys:** `shortcut(ui, mods, key)` and `key_pressed` take a key press once. `key_down(ui, .Space)` is true while a key is held, for things like hold to pan; held keys clear when the window loses focus.
- **Pointer:** `block_pointer = true` makes a box catch the pointer and wheel, so nothing below it gets them, without making it clickable or focusable.
- **Styles:** every component takes a `style` pointer. `ui.styles` holds the defaults for every component and the implicit parts: focus ring, text selection, scrollbars, tooltips, menus. `default_styles()` is a shadcn-like light look; set your own with `Config.styles` or by assigning `ui.styles`. dui has no themes: keep your colors in your app and build components (procs) for shared looks. `ui.prefers_dark` and `ui.prefers_reduced_motion` come from the system; the app decides what to do with them.
- **Motion:** give a box a `transition` and it eases to new values. `presence` fades boxes in and out; `tween` animates your own values.

**Components:**
- Basics: `button`, `icon_button`, `link`, `text`, `rich_text`, `heading`, `label`, `muted`, `badge`, `kbd`, `card`, `divider`.
  - Buttons take `icon`, `icon_svg` or `icon_image`. `focusable = false` keeps one out of Tab order. `Button_Style.disabled` replaces the 50% fade, and a variant's `selected`/`selected_text` style `selected = true`.
- Inputs: `field`, `text_area`, `selectable_text`, `checkbox`, `toggle_switch`, `radio_group`, `slider`, `progress`.
  - `checkbox` with `indicator = true` only shows the tick, for rows that handle the click. `Check_Style` sets the tick (`tick`, `tick_svg`) and the disabled look.
  - `Field_Style` has `hover_fill`, `hover_border` and `focus_fill`.
  - A field takes `prefix`/`suffix` text, or any content around its text with `field_begin`, `field_text` and `field_end`.
  - Give a field `id = dui.id(ui, "name")` to focus it with `dui.focus` before it is drawn.
  - `result.committed` is set on Enter, or when focus leaves after an edit. With `revert_on_escape`, Escape restores the text and sets `result.cancelled`.
- Lists: `listbox`/`option`, `select`, `combobox`, `tabs`, `disclosure`.
- Overlays: `popover`, `dialog`, `tooltip`, and `layer` for any panel above everything.
  - `keep_focus = true` on a `layer` or `popover` makes a non-modal panel that leaves focus, Escape and shortcuts to the app: it doesn't take focus when it opens or blur the app when clicked, and a popover then doesn't close on Escape.
  - Embedding dui: `layer_takes_keys(ui)` is true when a node has focus or a layer without `keep_focus` is open; `layer_takes_pointer(ui)` when the pointer is over a dui node or such a layer is open. `ui.open_layers` lists last frame's layers with `keep_focus`.
- Menus: `menu`/`menu_button`, `menu_item`, `menu_check`, `submenu`, `context_menu`, `menubar`.
  - Items take `icon`, `icon_svg` or `icon_image`; for any content use `menu_item_begin` (returns clicked), your content, `menu_item_text` to place the label, `menu_item_end`.
  - Open a menu without a trigger: give it `id = dui.id(ui, "name")` and call `open_menu` (anchored to an id), `open_menu_at` (a point), `open_menu_rect`, `close_menu` or `toggle_menu`; pass `{}` as the trigger. `menu_open(ui, id)` tells if it, or a menu anchored to `id`, is open.
  - `Menu_Style`: `icon`/`icon_hover` colour item icons (zero follows the text); `tick_svg` and `tick_inset` draw the check; `check_trailing` puts checks after the label; `separator_px` sets the separator in device pixels (`pixels(ui, n)` converts).
- Layout: `row`, `column`, `grid`, `box`, `scroll`, `drag_source`/`drop_target`, `reorder`/`reorder_item`.
  - `gap(ui, size, cross)` is `size` along the parent and `cross` across it (square by default). Wrapping rows and grids take `gap` and `row_gap`.
  - `reorder` on a `wrap` row or a grid finds the slot under the pointer in 2D.
  - `reorder(ui, &result, box, {threshold = 6, free = true, cancel_outside = true})`: drag start distance (4 px by default), a preview that follows the pointer outside the list, and a drop outside that cancels.
  - `scroll(..., smooth = 0)` overrides `Scrollbar_Style.smooth` for that scroll.

### Your own loop and renderer

`dui.run` owns the window, loop and renderer. To keep your own, drive the core yourself and use `dui.Window` for everything that isn't drawing: input, window focus, cursor, IME, VoiceOver and native context menus.

```odin
dui.context_init(&ui, {shape = my_shape, clipboard_get = dui.window_clipboard_get, clipboard_set = dui.window_clipboard_set, native_menus = true})
dui.window_attach(&win, sdl_window, &ui)

// each SDL event
changes := dui.window_event(&win, &event) // .Density: ui.density changed, resize your renderer

// each frame
dui.frame_begin(&ui, size, time)
app(&ui)
out := dui.frame_end(&ui)
my_draw(out.commands)
if dui.window_apply(&win, out) do run_again() // a native menu closed
```

`window_wake(&win)` wakes a loop blocked in `SDL_WaitEvent`; `window_event` reports it as `.Wake`. VoiceOver actions use it too.

## Develop

- `dui/`: the package. The core makes no draw calls; `sdl_window.odin` is the public `Window` (input, focus, IME, screen readers through [AccessKit](https://accesskit.dev), menus), `sdl_*` the rest of the native host behind `dui.run` (macOS for now), `gpu_*` its renderer, `web_host.odin` the wasm host. `libs/` holds the C bindings, `testing/` a headless harness.
- `deps/`: builds SDL3, HarfBuzz, FreeType, SheenBidi, libunibreak and resvg from pinned sources and merges them with AccessKit into `dui/libdui.a`.
- `examples/`: `todo` (the smallest app), `gallery` (every component), `t3` (a chat app), `7guis`, `spec` (the HTML Standard), `canvas` (an infinite canvas). One small app per feature: `styles`, `boxes`, `buttons`, `fields`, `menus`, `reorder`, `layers`, `focus`, `a11y`; run one with `mise run example styles`. They import `libs:dui` from `build/dist`, like an app.

Needs macOS, [mise](https://mise.jdx.dev), cmake and Rust. `mise tasks` lists everything.

```sh
mise run dist          # build libdui.a, fill build/dist/dui and zip it
mise run demo:gallery  # run the gallery
mise run test          # headless tests
mise run e2e           # gallery driven with real events
mise run web:t3        # T3 example in the browser on port 8080
```

Build with `-define:DUI_TEST=true` to script the SDL host, then run e.g. `app --dui-do='click:@Save;expect:text "Saved";shot:out.png'`; steps are in `dui/sdl_script.odin`. Build with `-define:DUI_TRACE=true` to write per-frame timings to `trace.tsv`.
