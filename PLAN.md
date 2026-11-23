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
- [ ] **3. Libraries and build.** Prebuilt static libs per OS from CI (HarfBuzz, FreeType, SheenBidi, libunibreak, resvg, SDL3) and a `fetch` step. On Linux the system FreeType, HarfBuzz and image libs, stb_image as fallback. WGSL to Metal and SPIR-V.
  - [x] `mise run libs` builds them from pinned sources (`libs/build.sh`). `mise run shader` regenerates Metal and SPIR-V.
  - [x] The Linux and Windows VM e2e scripts build them (`tests/windows/libs.ps1` with MSVC).
  - [ ] CI prebuilt libs and `fetch`. Linux system libs.
- [ ] **4. Renderer in doui (`hosts/gpu`).** GPU plumbing, shader and batch, shaping, fonts, glyph atlas, emoji, big text, images, SVG, scheduler. Every doui command, including opacity groups, images and host regions. OS default font. Gallery, t3, spec and 7GUIs run on it.
  - [x] Every command, text (HarfBuzz, FreeType, fallbacks, vector glyphs, COLRv1), async images (ImageIO, 256 MB budget), scheduler. `DOUI_RENDERER=gpu`.
  - [x] Colour emoji: sbix and CBDT PNGs through HarfBuzz into an RGBA atlas, COLRv0. OS emoji font as a fallback. Weights: `wght` axis, per-weight files, else synthetic bold.
  - [ ] Right-to-left text, SVG, GPU as the default.
- [ ] **5. Designobo on doui's renderer.** Its canvas draws through `doui/gpu`; its renderer core is deleted file by file.
- [ ] **6. Designobo's UI on doui.** Both UIs draw in one frame during the move: dialogs, toasts, palette, then license and onboarding, dashboard, editor chrome, panels and inspector. Then `src/ui` is deleted.
- [ ] **7. Tooling and packaging.** Profiling, trace, recorder and scripted runs in doui's devtools. A `bundle` command for `.app`, AppImage and a Windows folder.

Later: Windows (WIC, D3D12 shaders), Skrifa, OS text rasterizers, vector paths, several windows.
