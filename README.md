# doui

Immediate-mode UI library for Odin that behaves like the web: focus, Tab order, text selection, IME, menus, dialogs, drag and drop and accessibility. The core makes no draw calls; it returns draw commands for a host to draw.

## Layout

- `doui/`: the core, no platform code. `doui/testing/` is a headless test harness.
- `hosts/sdl3/`: native host (macOS for now), with screen readers through [AccessKit](https://accesskit.dev).
- `hosts/gpu/`: the native renderer: SDL_GPU on Metal, HarfBuzz, FreeType, ImageIO, resvg.
- `hosts/web/`: wasm host drawing on Canvas 2D.
- `libs/`: builds the C libraries and holds their Odin bindings.
- `examples/`: `gallery` (every widget), `t3` (a chat app), `7guis`, `spec` (the HTML Standard), `canvas` (an infinite canvas).

## Use

```odin
app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^State)(data)
	if doui.column(ui, {padding = doui.all(16), gap = 8}) {
		doui.field(ui, &s.name, {label = "Name"})
		if doui.button(ui, "Save", {variant = .Primary}).clicked do save(s)
	}
}

main :: proc() {
	host.run({title = "app", size = {800, 600}}, app, &state)
}
```

Containers are `if` blocks that close themselves. Ids come from the call site; inside loops, pass `key`. Off-screen boxes skip their body.

- **Text:** `text`, `rich_text`, `select_text = true` on a box for document-style selection. Right-to-left text works everywhere.
- **Images and SVG:** `doui.image(ui, src, ...)`, `doui.svg(ui, markup, ...)`, or `image`/`svg` on any box.
- **Regions:** `doui.region(ui, box, draw, data)` is a box you draw and handle input for yourself, like a canvas.
- **Motion:** give a box a `transition` and it eases to new values. `presence` fades boxes in and out; `tween` animates your own values.

**Widgets:**
- Basics: `button`, `icon_button`, `link`, `text`, `rich_text`, `heading`, `label`, `muted`, `badge`, `kbd`, `card`, `divider`.
- Inputs: `field`, `text_area`, `selectable_text`, `checkbox`, `toggle_switch`, `radio_group`, `slider`, `progress`.
- Lists: `listbox`/`option`, `select`, `combobox`, `tabs`, `disclosure`.
- Overlays: `popover`, `dialog`, `tooltip`.
- Menus: `menu`/`menu_button`, `menu_item`, `menu_check`, `submenu`, `context_menu`, `menubar`.
- Layout: `row`, `column`, `grid`, `box`, `scroll`, `drag_source`/`drop_target`.

## Tasks

Needs macOS, [mise](https://mise.jdx.dev), cmake and Rust; SDL3 and the other libraries are built from pinned sources. `mise tasks` lists everything.

```sh
mise run libs          # build the C libraries into build/lib
mise run demo:gallery  # run the gallery
mise run test          # headless tests
mise run e2e           # gallery driven with real events
mise run web:t3        # T3 example in the browser on port 8080
```

`DOUI_DO` scripts the SDL host, e.g. `DOUI_DO='click:@Save;expect:text "Saved";shot:out.png'`; steps are in `hosts/sdl3/script.odin`. `DOUI_TRACE=trace.tsv` writes per-frame timings.
