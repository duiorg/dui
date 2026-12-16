// Every app the behaviour and end-to-end tests drive, in one program, so a change to dui builds once:
// --app=NAME picks one. Without it the program's own name does, as in a bundle the system opens.
// --compare OLD NEW DIFF compares two shots instead (tests/shots.nu).
package apps

import a11y "../../examples/a11y"
import buttons "../../examples/buttons"
import canvas "../../examples/canvas"
import fields "../../examples/fields"
import gallery "../../examples/gallery"
import menus "../../examples/menus"
import reorder "../../examples/reorder"
import t3 "../../examples/t3"
import transforms "../../examples/transforms"
import ax_001 "../behaviours/apps/ax-001"
import ax_084 "../behaviours/apps/ax-084"
import ax_084_list "../behaviours/apps/ax-084-list"
import ax_167 "../behaviours/apps/ax-167"
import co_001 "../behaviours/apps/co-001"
import co_086_rows "../behaviours/apps/co-086-rows"
import co_086_table "../behaviours/apps/co-086-table"
import co_086_tree "../behaviours/apps/co-086-tree"
import co_171 "../behaviours/apps/co-171"
import co_171_grid "../behaviours/apps/co-171-grid"
import co_171_list "../behaviours/apps/co-171-list"
import co_171_outline "../behaviours/apps/co-171-outline"
import co_171_rtl "../behaviours/apps/co-171-rtl"
import co_171_sheet "../behaviours/apps/co-171-sheet"
import co_171_table "../behaviours/apps/co-171-table"
import fo_001 "../behaviours/apps/fo-001"
import fo_077 "../behaviours/apps/fo-077"
import fo_077_first "../behaviours/apps/fo-077-first"
import fo_077_keys "../behaviours/apps/fo-077-keys"
import fo_077_modal "../behaviours/apps/fo-077-modal"
import fo_077_removal "../behaviours/apps/fo-077-removal"
import fo_077_route "../behaviours/apps/fo-077-route"
import fo_154 "../behaviours/apps/fo-154"
import harness_ext "../behaviours/apps/harness-ext"
import pt_001 "../behaviours/apps/pt-001"
import pt_112_drag "../behaviours/apps/pt-112-drag"
import pt_112_scroll "../behaviours/apps/pt-112-scroll"
import pt_222 "../behaviours/apps/pt-222"
import sy_108 "../behaviours/apps/sy-108"
import sy_108_menu "../behaviours/apps/sy-108-menu"
import sy_214 "../behaviours/apps/sy-214"
import sy_214_doc "../behaviours/apps/sy-214-doc"
import sy_336 "../behaviours/apps/sy-336"
import tk_001 "../behaviours/apps/tk-001"
import tk_081 "../behaviours/apps/tk-081"
import tp_001 "../behaviours/apps/tp-001"
import tp_106 "../behaviours/apps/tp-106"
import wp_001 "../behaviours/apps/wp-001"
import wp_099_select "../behaviours/apps/wp-099-select"
import wp_099_sliders "../behaviours/apps/wp-099-sliders"
import wp_194_menu "../behaviours/apps/wp-194-menu"
import wp_289 "../behaviours/apps/wp-289"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import sdl "libs:dui/libs/sdl3"

App :: struct {
	name: string,
	main: proc(),
}

APPS := [?]App {
	{"a11y", a11y.main},
	{"ax-001", ax_001.main},
	{"ax-084", ax_084.main},
	{"ax-084-list", ax_084_list.main},
	{"ax-167", ax_167.main},
	{"buttons", buttons.main},
	{"canvas", canvas.main},
	{"co-001", co_001.main},
	{"co-086-rows", co_086_rows.main},
	{"co-086-table", co_086_table.main},
	{"co-086-tree", co_086_tree.main},
	{"co-171", co_171.main},
	{"co-171-grid", co_171_grid.main},
	{"co-171-list", co_171_list.main},
	{"co-171-outline", co_171_outline.main},
	{"co-171-rtl", co_171_rtl.main},
	{"co-171-sheet", co_171_sheet.main},
	{"co-171-table", co_171_table.main},
	{"fields", fields.main},
	{"fo-001", fo_001.main},
	{"fo-077", fo_077.main},
	{"fo-077-first", fo_077_first.main},
	{"fo-077-keys", fo_077_keys.main},
	{"fo-077-modal", fo_077_modal.main},
	{"fo-077-removal", fo_077_removal.main},
	{"fo-077-route", fo_077_route.main},
	{"fo-154", fo_154.main},
	{"gallery", gallery.main},
	{"harness-ext", harness_ext.main},
	{"menus", menus.main},
	{"pt-001", pt_001.main},
	{"pt-112-drag", pt_112_drag.main},
	{"pt-112-scroll", pt_112_scroll.main},
	{"pt-222", pt_222.main},
	{"reorder", reorder.main},
	{"sy-108", sy_108.main},
	{"sy-108-menu", sy_108_menu.main},
	{"sy-214", sy_214.main},
	{"sy-214-doc", sy_214_doc.main},
	{"sy-336", sy_336.main},
	{"t3", t3.main},
	{"tk-001", tk_001.main},
	{"tk-081", tk_081.main},
	{"tp-001", tp_001.main},
	{"tp-106", tp_106.main},
	{"transforms", transforms.main},
	{"wp-001", wp_001.main},
	{"wp-099-select", wp_099_select.main},
	{"wp-099-sliders", wp_099_sliders.main},
	{"wp-194-menu", wp_194_menu.main},
	{"wp-289", wp_289.main},
}

app_name :: proc() -> string {
	for arg in os.args[1:] {
		if strings.has_prefix(arg, "--app=") do return arg[len("--app="):]
	}
	return filepath.stem(os.args[0])
}

main :: proc() {
	if len(os.args) == 5 && os.args[1] == "--compare" {
		if !compare(os.args[2], os.args[3], os.args[4]) do os.exit(2)
		return
	}

	name := app_name()
	for app in APPS {
		if app.name != name do continue

		app.main()
		return
	}
	fmt.eprintfln("no app called %q in tests/apps/main.odin", name)
	os.exit(2)
}

// Prints how many pixels of two PNGs differ and their sizes: "COUNT WxH WxH". If any differ, writes
// diff: the old image faded, with the pixels that differ, or that only one image has, in red.
compare :: proc(old_path, new_path, diff_path: string) -> bool {
	old_image := png_load(old_path) or_return
	defer sdl.DestroySurface(old_image)
	new_image := png_load(new_path) or_return
	defer sdl.DestroySurface(new_image)

	width := max(old_image.w, new_image.w)
	height := max(old_image.h, new_image.h)
	diff := sdl.CreateSurface(width, height, .RGBA32)
	if diff == nil do return false
	defer sdl.DestroySurface(diff)

	differ_count := 0
	for y in 0 ..< height {
		for x in 0 ..< width {
			old_pixel, in_old := pixel_at(old_image, x, y)
			new_pixel, in_new := pixel_at(new_image, x, y)
			diff_pixel := &([^][4]u8)(diff.pixels)[int(y) * int(diff.pitch) / 4 + int(x)]
			if in_old && in_new && old_pixel == new_pixel {
				luma :=
					0.299 * f32(old_pixel.r) + 0.587 * f32(old_pixel.g) + 0.114 * f32(old_pixel.b)
				faded := u8(255 + (luma - 255) * 0.1)
				diff_pixel^ = {faded, faded, faded, 255}
			} else {
				differ_count += 1
				diff_pixel^ = {255, 0, 0, 255}
			}
		}
	}
	fmt.printfln(
		"%d %dx%d %dx%d",
		differ_count,
		old_image.w,
		old_image.h,
		new_image.w,
		new_image.h,
	)
	if differ_count == 0 do return true

	return sdl.SavePNG(diff, strings.clone_to_cstring(diff_path, context.temp_allocator))
}

png_load :: proc(path: string) -> (^sdl.Surface, bool) {
	loaded := sdl.LoadPNG(strings.clone_to_cstring(path, context.temp_allocator))
	if loaded == nil {
		fmt.eprintfln("can't read %s: %s", path, sdl.GetError())
		return nil, false
	}
	defer sdl.DestroySurface(loaded)

	rgba := sdl.ConvertSurface(loaded, .RGBA32)
	return rgba, rgba != nil
}

pixel_at :: proc(image: ^sdl.Surface, x, y: i32) -> ([4]u8, bool) {
	if x >= image.w || y >= image.h do return {}, false

	return ([^][4]u8)(image.pixels)[int(y) * int(image.pitch) / 4 + int(x)], true
}
