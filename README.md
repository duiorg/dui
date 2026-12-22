# dui

Immediate-mode UI library for Odin that behaves like the web: focus, Tab order, text selection, IME, menus, dialogs, drag and drop and accessibility. The core makes no draw calls; it returns draw commands for a host to draw.

## Install

Unzip `dui-<version>.zip` from the [releases](https://github.com/guillemus/dui/releases) into your project as `libs/dui`, then `import "libs/dui"`. The same folder builds on macOS, Linux and Windows with no flags or system libraries: SDL3 and the rest are inside a library per platform, `libdui_<os>_<arch>`. Raw SDL is `import sdl "libs/dui/libs/sdl3"`.

## Platforms

- **macOS:** arm64, macOS 13 or later.
- **Linux:** x86_64 and arm64, on X11 and Wayland. Needs a Vulkan driver. On GNOME's Wayland session the title bar comes from `libdecor`, installed by default on current Ubuntu and Fedora.
- **Windows:** x64, built with the MSVC toolchain Odin uses. Direct3D 12 on a GPU, with Vulkan as a fallback. Build apps with `-subsystem:windows`, or a console window opens beside them. So far tested only in a VM on Vulkan, at 100% and 150% scale: Direct3D 12 has not been run on a real GPU yet.
- `Config.custom_titlebar`, vibrancy, the native menu bar and toolbar, and dragging out to other apps are macOS only for now.
- `video/` is tested on macOS and Linux only, and is not in the zip.

## Use

```odin
app :: proc(ui: ^dui.UI, s: ^State) {
	if dui.column(ui, {padding = dui.all(16), gap = 8}) {
		dui.field(ui, &s.name, {label = "Name"})
		if dui.button(ui, "Save", {variant = .Primary}).clicked do save(s)
	}
}

main :: proc() {
	dui.run({title = "app", size = {800, 600}}, app, &state)
}
```

`app` takes a pointer to your state, or nothing: `dui.run(config, app)` with `app :: proc(ui: ^dui.UI)`. Containers are `if` blocks that close themselves. Ids come from the call site; inside loops, pass `key`. Off-screen boxes skip their body, so keep one dialog after a list, not one inside each row.

A container closes when its `if` ends, so `if !dui.column(ui, {}) { return }` closes the column at once and what follows lands outside it. Always put the children inside `if dui.column(...) { }`.

- **Text:** `text`, `rich_text`, `select_text = true` on a box for document-style selection. Right-to-left text works everywhere.
- **Images and SVG:** `dui.image(ui, src, ...)`, `dui.svg(ui, markup, ...)`, or `image`/`svg` on any box. `Config.image_source` reads sources on a decode thread.
- **Regions:** `dui.region(ui, box, draw, &state)` is a box you draw and handle input for yourself, like a canvas. `r.precise` is set when `r.wheel` is trackpad pixels, to pan by as is.
  - `focusable = true` lets a click or `dui.focus` focus it; then read keys with `key_pressed` when `r.focused`.
  - For your own text editing with IME, read keys first, then pass your text, selection, marked range and caret rect to `region_text_input(ui, r, input)` and apply each returned edit (`text_edit_apply` does it for a `[dynamic]u8`). App shortcuts then skip the keys a text field takes, as in a dui field.
  - `region_dropped_files(ui, r)` returns files dropped on it this frame, at a point in the region, and makes file drags over it show the copy cursor.
  - `region_gpu(ui, prepare, &state)` in a region's draw fills it with your own GPU work: before dui draws the frame, `prepare(gpu, &state)` gets dui's GPU device (Metal on macOS, SDL_GPU elsewhere), the frame's command buffer and a texture the region's size in pixels (swapchain format, premultiplied alpha) to record your own passes into. dui draws it in paint order, clipped like the region. The texture is kept while its size stays, so draw when `gpu.fresh` is set or your content changed; return true to be called again next frame. Recreate your pipelines when `gpu.generation` changes: dui recreated a lost device. See `examples/gpu`; `offscreen_render` paints commands the same way without a window.
  - `gpu_box(ui, box, prepare, &state)` is the same without a region: it draws but takes no pointer input, e.g. under a custom title bar.
  - `draw_host(ui, rect, user)` in a draw calls `Config.draw_host` there in paint order. `draw_target(renderer)` gives it the device, command buffer and texture to record passes into, and the device `generation`.
  - `draw_clip_begin(ui, rect, radius)` in a draw clips what is drawn up to `draw_clip_end(ui)` to that rounded rect, within the clip already there, like a canvas's save, clip and restore. They nest.
  - Images in your own renderer: `Image_Cache` decodes on worker threads and uploads with your `upload`/`release` procs. Set `cache.frame` and call `image_cache_ask`/`image_cache_draw` each frame, then `image_cache_poll` (or `decode_take_one` and `image_cache_arrive` for your own budget), `image_cache_end_frame`, and `image_cache_sweep` or `image_cache_forget` to evict when you choose. `image_decode`, `image_decode_file` and `Decoder` work alone too.
  - `texture_read_later(renderer, texture, done)` reads a texture without waiting on the GPU: `done` gets the pixels a frame later.
  - `Config.hz` (or `--dui-hz=N` in test builds) sets the frame rate instead of the display's. `frame_timing(renderer)` gives the frame's budget, start, GPU wait and time left; for your own work use the renderer's scheduler (`sched_kind`, `sched_room`, `sched_unit_begin`/`end`).
- **Absolute boxes:** `position = .Absolute` puts a box over its parent at `offset`. `anchor` is a point on the parent and `pivot` the point on the box set there, both as fractions: `{anchor = {1, 0}, pivot = {1, 0}, offset = {-8, 8}}` sits 8 px in from the top-right corner, `{0.5, 1}` for both centres it on the bottom edge.
- **Keys:** `shortcut(ui, mods, key)` and `key_pressed` take a key press once. `key_down(ui, .Space)` is true while a key is held, for things like hold to pan; held keys clear when the window loses focus.
- **Pointer:** `block_pointer = true` makes a box catch the pointer and wheel, so nothing below it gets them, without making it clickable or focusable.
- **Styles:** every component takes a `style` pointer. `ui.styles` holds the defaults for every component and the implicit parts: focus ring, text selection, scrollbars, tooltips, menus. `default_styles()` is a shadcn-like light look; set your own with `Config.styles` or by assigning `ui.styles`. dui has no themes: keep your colors in your app and build components (procs) for shared looks. Buttons and menu items show the arrow on macOS, as AppKit's do; `pointer_on_buttons = true` gives them the pointing hand, as on the web. `ui.prefers_dark` and `ui.prefers_reduced_motion` come from the system; the app decides what to do with them.
- **Window:** `Config.custom_titlebar` runs the content under a transparent title bar; `titlebar_inset(ui)` gives the space beside the traffic lights and the bar's height, and `window_drag_area(ui, rect)` each frame marks where dragging moves the window (dui's own controls there still get clicks). `Config.maximize` opens it filling the screen's usable area.
- **Quit:** call `quit_requested(ui)` every frame to be asked before Cmd-Q, the Quit menu item, the Dock or logout quit the app, then call `quit(ui)` or ignore it to cancel. Apps that never call it quit right away.
- **Clipboard:** `clipboard_image(ui)` and `set_clipboard_image(ui, bytes, mime)` read and write images, alongside text, HTML and `clipboard_files`.
- **Motion:** give a box a `transition` and it eases to new values. `presence` fades boxes in and out; `tween` animates your own values.
- **Transforms:** `Box.transform` turns, scales, skews and tilts a box and what is inside it, like CSS transforms: `{rotate_y = 0.5, perspective = 800}`. Fields are `scale`, `rotate`, `skew`, `rotate_x`, `rotate_y`, `translate_z`, `perspective`, `origin` (from the centre, as fractions), `backface_hidden`, or your own `mat`. Layout ignores it; drawing, hits and a11y follow it. 2D draws in place; perspective draws through an offscreen layer. A look's `transform` replaces the box's, and `.Transform` transitions ease it. `pointer_local(ui, id)` and `local_point` map the pointer into a box's own coordinates. The web build draws transforms flat. See `examples/transforms`.

**Components:**
- Basics: `button`, `icon_button`, `link`, `text`, `rich_text`, `heading`, `label`, `muted`, `badge`, `kbd`, `card`, `divider`.
  - Buttons take `icon`, `icon_svg` or `icon_image`. `focusable = false` keeps one out of Tab order. `Button_Style.disabled` replaces the 50% fade, and a variant's `selected`/`selected_text` style `selected = true`.
- Inputs: `field`, `text_area`, `selectable_text`, `checkbox`, `toggle_switch`, `radio_group`, `slider`, `progress`, `spinner`, `color_well`.
  - `color_editor` is the well's area, hue and alpha bars and optional swatches, to put in your own panel. `hsv_to_color`/`color_to_hsv` convert.
  - `checkbox` with `indicator = true` only shows the tick, for rows that handle the click. `Check_Style` sets the tick (`tick`, `tick_svg`) and the disabled look.
  - `Field_Style` has `hover_fill`, `hover_border` and `focus_fill`.
  - A field takes `prefix`/`suffix` text, or any content around its text with `field_begin`, `field_text` and `field_end`.
  - Give a field `id = dui.id(ui, "name")` to focus it with `dui.focus` before it is drawn.
  - `result.committed` is set on Enter, or when focus leaves after an edit. With `revert_on_escape`, Escape restores the text and sets `result.cancelled`.
  - `clean_text` cleans text the way fields take it in (CRLF and CR to LF, no control characters), for your own text editing.
- Lists: `listbox`/`option`, `select`, `combobox`, `tabs`, `disclosure`.
  - `segmented` with `width` grows its segments to fill the track.
- Overlays: `popover`, `dialog`, `tooltip`, and `layer` for any panel above everything.
  - `popover` anchors to the last item, `anchor` (an id) or `anchor_rect`.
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
  - `rows(ui, count, {estimate = 40})` is a scroll area that builds only the rows near its view, so its cost doesn't grow with `count`: build row `i` in `for i in dui.rows_next(ui, &list) { }`. Rows can be any height. `rows_reveal(ui, list.id, i)` scrolls to a row; rows holding focus, a press or a text selection stay built. When rows can be added, removed or moved, pass `row_keys`, a unique `u64` for each row, so that focus and other state stay with their row; without them a row is known by its index.
  - `scroll(..., smooth = 0)` overrides `Scrollbar_Style.smooth` for that scroll.
  - `Scrollbar_Style.gutter`, or `scroll(..., gutter = .Overlay)` for one scroll, sets the space always-shown vertical bars take: `.Auto` only when content overflows, `.Overlay` none (the bar paints over the content and only its thumb takes presses), `.Stable` always, so the layout never shifts.

### Your own loop and renderer

`dui.run` owns the window, loop and renderer. To keep your own, drive the core yourself and use `dui.Window` for everything that isn't drawing: input, window focus, cursor, IME, screen readers and, on macOS, native context menus.

```odin
host := dui.Host{shape = my_shape, native_menus = true}
dui.window_clipboard(&host) // the system clipboard: text, HTML, files, images
dui.ui_init(&ui, host)
win.custom_titlebar = true // optional, like win.maximize; set before attaching
dui.window_attach(&win, sdl_window, &ui)

// each SDL event
changes := dui.window_event(&win, &event) // .Density: ui.density changed, resize your renderer; .Quit: quit

// each frame
dui.frame_begin(&ui, size, time)
app(&ui)
out := dui.frame_end(&ui)
my_draw(out.commands)
if dui.window_apply(&win, out) do run_again() // a native menu closed
```

`window_wake(&win)` wakes a loop blocked in `SDL_WaitEvent`; `window_event` reports it as `.Wake`. Screen reader actions use it too.

## Videos

`video/` renders a UI to an MP4, without a window. It is not in the zip: copy it next to `libs/dui` as `libs/video`. Needs `ffmpeg`.

```odin
scene :: proc(ui: ^dui.UI, t: f64) {
	if dui.box(ui, {translate = {0, 100 * (1 - video.spring(t, 0.2))}}) {
		dui.text(ui, "Hello", {size = 200})
	}
}

main :: proc() {
	video.render({size = {1920, 1080}, fps = 60, seconds = 6, out = "hello.mp4"}, scene)
}
```

- `video.ramp` and `video.spring` go from 0 to 1 starting at a time you give.
- Use `video.fade` for `Box.opacity`: a plain 0 means unset.
- `hello-sheet.png`, 12 frames of the video, is written beside it.
- `quality` is `.Draft` (half the size and frames, fastest), `.Standard` or `.Best` (twice the size, slowest). `range = {2, 4}` renders only those seconds.
- Both can be set at run time: `VIDEO_QUALITY=draft VIDEO_RANGE=2:4`.
- Up to 3 processes share the frames. Each extra one runs your program again up to `video.render`, so the scene must depend on `t` alone; `jobs = 1` or `VIDEO_JOBS=1` turns it off.
- `VIDEO_PREVIEW=1` plays the video in a window instead of rendering it (no sound): space pauses, arrows seek (shift for 5 s), `,` `.` step a frame, drag the bar. Build the program again while it is open and it reloads at the same moment. `mise run preview promo`.
- While trying things out, compile with `-o:minimal`: it builds much faster than `-o:speed`.
- In your own GPU drawing, size things with `gpu.density`, or draft and best frame them differently.
- No audio yet. See `examples/video`; `mise run promo` renders `examples/promo`, with 3D in its own Metal shaders.

## Develop

- `dui/`: the package. The core makes no draw calls; `sdl_window.odin` is the public `Window` (input, focus, IME, screen readers through [AccessKit](https://accesskit.dev), menus), `sdl_*` the rest of the native host behind `dui.run`, `gpu_*` its renderer (Metal on macOS, SDL_GPU elsewhere), `web_host.odin` the wasm host. `libs/` holds the C bindings, `testing/` a headless harness.
- `video/`: renders a UI to an MP4. Before changing it, `tests/video.nu --save`; then `mise run test:video` checks the frames stay the same.
- `deps/`: builds SDL3, HarfBuzz, FreeType, SheenBidi, libunibreak and resvg from pinned sources and merges them with AccessKit into `dui/libdui_<os>_<arch>`, for the machine it runs on.
- `examples/`: `todo` (the smallest app), `gallery` (every component), `t3` (a chat app), `7guis`, `spec` (the HTML Standard), `canvas` (an infinite canvas). One small app per feature: `styles`, `boxes`, `buttons`, `fields`, `menus`, `reorder`, `layers`, `focus`, `a11y`, `gpu`, `transforms`, `video` (writes `build/dui.mp4`); run one with `mise run example styles`. They import `libs:dui` and `libs:video` from `build/dist`, like an app.

Needs macOS, [mise](https://mise.jdx.dev), cmake and Rust. Linux runs in Docker (`tests/linux`), Windows in a VM (`tests/windows`). `mise tasks` lists everything; RELEASING.md covers releases.

```sh
mise run dist          # build the library, fill build/dist and zip dui with the libraries dui/ has
mise run demo:gallery  # run the gallery
mise run test          # headless tests
mise run vopr          # simulated users on small apps, new seeds until stopped (tests/vopr)
mise run stress        # random screens on a worn-out renderer must match a new one
mise run test:linux    # the same and e2e on Linux, in Docker
mise run e2e           # gallery driven with real events; its shots must match tests/shots/<os>
mise run e2e:approve   # approve the last e2e run's shots: all, or by name (buttons forms)
mise run e2e:behaviours  # runs eligible behaviours without a GPU, renders the rest
mise run web:t3        # T3 example in the browser on port 8080
```

A shot that differs from its approved image fails e2e with the count of pixels, and its old, new and diff images go to `build/e2e/differ`. Only macOS has approved shots so far; on CI's Mac they are reported, not failed.

Build with `-define:DUI_TEST=true` to script the SDL host, then run e.g. `app --dui-do='click:@Save;expect:text "Saved";shot:out.png'`; steps are in `dui/sdl_script.odin`. Add `--dui-clock=virtual` to skip the waits instead of sleeping them, as the test runners do. Build with `-define:DUI_TRACE=true` to write per-frame timings to `trace.tsv`.
