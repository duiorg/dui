# Plan: Designobo's renderer and UI on doui

Copy, don't move: Designobo keeps working at every step, and its frame times are checked against the phase 0 numbers.

Designobo builds against `../doui` while this runs.

- [x] **0. Baseline and map.** Designobo's frame times and the renderer map are in `RENDERER.md`.
- [x] **1. New doui APIs.** On the SDL, web and testing hosts.
  - [x] Images: `image`, box `image` and `fit`, `draw_image`, `image_info`, `alt`. Gallery page, tests.
  - [x] `wake_from_thread`, `repaint`.
  - [x] `region` for the canvas: pointer, drag, buttons, wheel, pinch, `.Host` drawing (SDL `Config.draw_host`). `examples/canvas`.
  - Not yet tried by hand: images and pinch in a browser, real trackpad pinch on macOS.
  - For phase 6: cursor shapes (`box.cursor` covers the rest), key-up events (space-to-pan while held).
- [x] **2. Clean Designobo's seams in place.** Font table, ramps, scheduler kinds (see `RENDERER.md`). Same frame times over three runs.
- [x] **3. Libraries and build (macOS).** `mise run libs` builds HarfBuzz, FreeType, SheenBidi, libunibreak and resvg from pinned sources (`libs/build.sh`). `mise run shader` regenerates the Metal shader.
- [x] **4. Renderer in doui (`hosts/gpu`).** The only native renderer, on Metal. Gallery, t3, spec and 7GUIs run on it.
  - [x] Every command, text (HarfBuzz, FreeType, fallbacks, vector glyphs, COLRv1), async images (ImageIO, 256 MB budget), scheduler.
  - [x] Colour emoji: sbix and CBDT PNGs through HarfBuzz into an RGBA atlas, COLRv0. OS emoji font as a fallback. Weights: `wght` axis, per-weight files, else synthetic bold.
  - [x] SVG: resvg rasters in the glyph and colour atlases, single-color ones as tinted masks. Web: `<img>` data URLs.
  - [x] Right-to-left text: UAX #9 bidi in the core, RTL shaping on the GPU and web hosts, visual carets and arrows.
- [ ] **5. Designobo on doui's renderer.** Its canvas draws through `hosts/gpu`; its renderer core is deleted file by file.
- [ ] **6. Designobo's UI on doui.** Both UIs draw in one frame during the move: dialogs, toasts, palette, then license and onboarding, dashboard, editor chrome, panels and inspector. Then `src/ui` is deleted.
- [ ] **7. Tooling and packaging.** Profiling, trace, recorder and scripted runs in doui's devtools. A `bundle` command for `.app`.

Later: other platforms. Native is macOS only for now; decisions so far:
- Linux images via Wuffs (memory-safe; stb_image is not for untrusted files).
- Windows images via WIC.
- Windows shaders: DXIL via naga → HLSL → dxc, for D3D12.
- WARP for Windows machines without a GPU.
- Linux libs built on an old glibc.
- CI builds the libs per OS and CPU as hashed release zips, plus a fetch step.
- SDL3 packaged with the libs.
- `hosts/gpu` on WebGPU for host drawing on the web.

Also later: Skrifa, OS text rasterizers, vector paths, several windows.
