# Designobo's renderer

Map of `designobo/src/render` for moving it into `doui/gpu`. Line numbers are from commit 6454d22.

## Frame

`main.odin` `tick` (329-406) → `render_begin` (`renderer.odin` 201-282) → `scene_build` (301) or `scene_reuse` (357) → `render_end` (519-545) → `frame_flush` (561-593): upload glyph and color atlases, flush previews, `scene_draw`, `batch_flush`. `gpu_begin_frame` / `gpu_end_frame` are in `host.odin` (728-755, 966-1100).

## GPU

- SDL_GPU, Metal on macOS. One shader, `gpu.wgsl`, compiled by naga to `gpu.metal` (`msl.sh`) and `gpu.spv` (`spv.sh`).
- Everything is a 160-byte `Instance` quad (`batch.odin` 23-40): rect, radii, rounded clip, uv, two colors, params, kind, texture slot, a 2×2 transform and an outer clip.
- `batch_push` (102-108) appends instances; a new `Draw_Command` starts when the 15 texture slots fill up. `batch_flush` (122-131) uploads and draws.
- Fragment kinds (`fs` 700-835): SDF rounded box with border and gradient, shadow, bitmap glyph, vector glyph, COLR glyph, atlas image cell.
- Gradients sample a ramp texture (`color.odin`).

## Text

libunibreak (line breaks, graphemes) → SheenBidi (bidi, scripts) → HarfBuzz (shaping) → FreeType (outlines, raster) → R8 atlas pages.

- `unicode.odin`, `harfbuzz.odin`, `freetype.odin`: bindings.
- `shape.odin`: shaped paragraphs and caches. `text.odin`: measure, wrap, bidi per line, ellipsis, decorations.
- `font.odin`, `fontinfo.odin`: font loading and matching by family, weight, italic. `fallback.odin` downloads Google Fonts (Designobo only).
- `raster.odin` + `atlas.odin` (245-343): glyph bitmaps keyed by font, glyph and size.
- `curves.odin`: glyphs at 40 px/em and up drawn from outlines in the shader. `colr.odin`: COLRv1 emoji into a color atlas.
- `draw.odin` `draw_text` (801-926), `push_glyph` (930-1102).

## Images and SVG

- `image.odin` (64-301): states, mips, 256 MB budget, retry. Bytes come from the host's `image_source(url)`.
- `decode.odin`: 3 decode threads. `imageio_darwin.odin` uses ImageIO and vImage, `imageio_other.odin` stb_image.
- `svg.odin` (150-493) + `svgr.odin`: resvg (Rust staticlib) into SVG atlas pages.

## Scheduler

`sched.odin` spreads raster work over frames within a time budget. Generic kinds: Glyph, Svg, Color, Image, Upload, Stage. Designobo kinds: Install, View, Full, Picture, Strip, Card, Live, Sweep, Pics.

## What moves, what stays

| Moves to `doui/gpu` | Stays in Designobo |
|---|---|
| `gpu.odin`, `gpu.wgsl`, `batch.odin`, `color.odin` | `scene.odin`, `layout.odin`, `document.odin`, `ids.odin` |
| `unicode`, `harfbuzz`, `freetype`, `shape`, `text`, `font`, `fontinfo` | `board`, `card`, `grid`, `view`, `camera`, `live`, `flash`, `drag` |
| `raster`, `atlas`, `curves`, `colr` | `editor`, `text_edit`, `preview`, `tint`, `video`, `probe` |
| `image`, `decode`, `imageio_*`, `svg`, `svgr` | `fallback.odin` (Google Fonts), `api.odin`, `memory.odin`, `grave.odin` |
| `sched.odin` | `units.odin` (Designobo's sched kinds) |
| the GPU half of `host.odin` and `draw.odin` | `families.odin` (bundled fonts), `host.odin` `Clock`, previews |

## Seams cut in phase 2

- `families.odin` maps a family to the bundled font files; the host calls it through `host.font_resolve`. `host_init` takes any number of font files.
- `batch_flush` takes the ramp texture. When the ramp table fills, `Ramps.full` lets the app flush and invalidate its caches.
- Scheduler kinds are registered with `sched_kind(name, flags)`. Built in: `UNIT_GLYPH`, `SVG`, `COLOR`, `IMAGE`, `UPLOAD`, `STAGE`. Designobo's are in `units.odin`, and `scheduler.queued_ms` reports its queued preview work.
- `camera_fit_all` stays: it reads Designobo's frames, and `camera.odin` stays with the scene.

## Baseline

Commit 6454d22, M-series Mac at 60 Hz, `page:medium frames stress test`. Run from `designobo/`, sandbox off, Homebrew sqlite first in `PATH`:

```sh
PATH=/opt/homebrew/opt/sqlite/bin:$PATH DESIGNOBO_HZ=60 tools/profile run idle \
  "open:Port: Logs workspace" "page:medium frames stress test" fit idle x4 \
  wheel:3,2,900,500 x60 idle x2 zoom:3,860,560 x25 idle x2
```

| Step | p50 | p95 | max |
|---|---|---|---|
| stress page | 8.1 ms | 8.4 ms | 12.1 ms |
| idle after fit (34743 instances) | 7.6 ms | 9.4 ms | 10.8 ms |
| wheel ×60 | 8.2 ms | 8.4 ms | 8.5 ms |
| zoom ×25 | 8.2 ms | 8.3 ms | 8.5 ms |

Wall ms per frame (script step + frame). Peak footprint 1007 MB. The full report (CPU samples per step) is in `~/Library/Caches/designobo/profile/run-20261123-132558/report.md`.
