// A 25 second promo for dui, made with dui: `mise run promo` writes build/promo.mp4.
package promo

import "core:fmt"
import "core:math"
import "core:os"
import "libs:dui"
import "libs:dui/video"

FPS :: 60

Scene_Kind :: enum {
	Code,
	Storm,
	App,
	Explode,
	Rows,
	End,
}

STARTS := [Scene_Kind]f64 {
	.Code    = 0,
	.Storm   = 3,
	.App     = 7,
	.Explode = 13.9,
	.Rows    = 18.5,
	.End     = 21.4,
}

LENGTH :: 25.2

stage: Stage
ready: bool
exploded: bool

scene_at :: proc(t: f64) -> Scene_Kind {
	kind := Scene_Kind.Code
	for start, candidate in STARTS {
		if t >= start do kind = candidate
	}
	return kind
}

scene :: proc(ui: ^dui.UI, t: f64) {
	if !ready {
		ready = true
		studio_init()
		app_init()
		assets_init()
	}

	kind := scene_at(t)
	u := t - STARTS[kind]

	#partial switch kind {
	case .App:
		app_update(u, t)
	case .Explode:
		if !exploded {
			exploded = true
			explode_capture(app_frame(6.9, t).commands)
		}
	case .Rows:
		rows_update(u, t)
	}

	stage.frame = int(math.round(t * FPS))
	stage.t = t
	for &shot, sample_idx in stage.shots {
		// Spread over the shutter, in an order unrelated to the lens points'.
		offset := ((f64((sample_idx * 13) % SAMPLES) + 0.5) / SAMPLES - 0.5) * SHUTTER / FPS
		at := max(u + offset, 0)

		clear(&shot.world)
		clear(&shot.hud)
		shot.look = {}
		switch kind {
		case .Code:
			compose_code(&shot, at)
		case .Storm:
			compose_storm(&shot, at)
		case .App:
			compose_app(&shot, at)
		case .Explode:
			compose_explode(&shot, at)
		case .Rows:
			compose_rows(&shot, at, u)
		case .End:
			compose_end(&shot, at)
		}
	}

	dui.gpu_box(ui, {width = dui.grow(), height = dui.grow()}, stage_prepare, &stage)
}

main :: proc() {
	out := os.args[1] if len(os.args) > 1 else "build/promo.mp4"
	if !video.render({size = {1920, 1080}, fps = FPS, seconds = LENGTH, out = out}, scene) do os.exit(1)
	fmt.println("wrote", out)
}
