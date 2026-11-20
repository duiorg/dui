# doui

Immediate-mode UI library for Odin. It works like the web: focus, Tab order, text selection, IME, menus, dialogs, drag and drop, and accessibility. The core makes no draw calls; it produces draw commands that a host draws.

## Layout

- `doui/` holds the core, with no platform code.
- `doui/testing/` is a headless harness for tests.
- `hosts/sdl3/` is the SDL3 host: window, input, clipboard, IME, the VoiceOver bridge and `DOUI_DO` scripting.
- `hosts/sdl_renderer/` draws commands with SDL_Renderer and SDL3_ttf.
- `examples/gallery/` shows every widget.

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

Containers are `if` blocks that close themselves. Ids come from the call site plus the scope; inside loops, pass `key`.

**Widgets:**
- Basics: `button`, `icon_button`, `link`, `text`, `heading`, `label`, `muted`, `badge`, `kbd`, `card`, `divider`.
- Inputs: `field`, `text_area`, `selectable_text`, `checkbox`, `toggle_switch`, `radio_group`, `slider`, `progress`.
- Lists: `listbox`/`option`, `select`, `combobox`, `tabs`, `disclosure`.
- Overlays: `popover`, `dialog`, `tooltip`.
- Menus: `menu`/`menu_button`, `menu_item`, `menu_check`, `submenu`, `context_menu`, `menubar`.
- Layout and drag: `row`, `column`, `grid`, `box`, `scroll`, and drag and drop with `drag_source`/`drop_target`.

## Build and run

SDL3 and SDL3_ttf come from Homebrew. Run these from the repo root:

```sh
FLAGS="-extra-linker-flags:-L/opt/homebrew/opt/sdl3/lib -L/opt/homebrew/opt/sdl3_ttf/lib -Wl,-rpath,/opt/homebrew/opt/sdl3/lib -Wl,-rpath,/opt/homebrew/opt/sdl3_ttf/lib"
odin run examples/gallery -o:speed "$FLAGS"
```

## Test

```sh
odin test tests -vet     # headless unit tests
./tests/e2e.sh           # gallery driven with real SDL events, screenshots in build/e2e
./tests/a11y_e2e.sh      # gallery driven through the macOS Accessibility API (needs Accessibility permission)
./tests/linux/e2e.sh     # tests + e2e in the OrbStack VM vm-1, on X11 and Wayland; shots in build/e2e-linux
./tests/windows/e2e.sh   # tests + e2e in the UTM VM doui-win (start it first); shots in build/e2e-windows
```

The Windows VM is Windows 11 ARM in UTM, set up from `~/VMs/doui-windows`. Odin builds x64, which Windows runs under emulation.

To try the gallery by hand, `./tests/vm-open.sh windows` or `./tests/vm-open.sh linux` copies the repo into the UTM VM (`doui-win` or `doui-linux`, Ubuntu with GNOME on Wayland), builds it and opens the gallery on the VM's screen.

`DOUI_DO` scripts the SDL host, for example `DOUI_DO='click:@Save;expect:text "Saved";shot:out.png' ./build/gallery`. Steps are listed in `hosts/sdl3/script.odin`.
