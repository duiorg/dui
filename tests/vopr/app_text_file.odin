package vopr

import dui "../../dui"
import "core:strings"

// A text area over a longer text of many paragraphs, which the app also edits in place and shows
// differently. dui's own checks compare the layout it keeps between builds with a fresh one.
TEXT_FILE := Scenario {
	name = "text_file",
	size = {360, 400},
	weights = #partial{
		.Wait = 1,
		.Move = 1,
		.Press = 2,
		.Click = 4,
		.Key = 12,
		.Type = 10,
		.Compose = 3,
		.Wheel = 3,
		.Resize = 2,
		.Blur = 1,
		.App = 5,
	},
	app = text_file_app,
	create = proc(config: Config) -> rawptr {
		state := new(Text_State)
		strings.write_string(&state.text, FILE_TEXT)
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(Text_Model)
		model.known = true
		model.file = true
		model.text = FILE_TEXT
		model.anchor = len(FILE_TEXT)
		model.head = len(FILE_TEXT)
		append(&model.history, FILE_TEXT)
		return model
	},
	generate = text_generate,
	predict = text_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		state := (^Text_State)(world.state)
		text := strings.clone(
			text_file_write(strings.to_string(state.text), action.value),
			context.temp_allocator,
		)
		strings.builder_reset(&state.text)
		strings.write_string(&state.text, text)
		if text_file_looks(action.value) do state.look = action.value
	},
	check = text_check,
	minimums = {
		{"typed", 40},
		{"deleted", 10},
		{"selected", 15},
		{"undone", 2},
		{"composed", 3},
	},
}

FILE_TEXT :: "first line\n\n\tindented, and long enough to wrap in a narrow field more than once\n" +
	"שלום עולם 123 abc\nab שלום cd\n日本語のテキストは空白なしで折り返す\n" +
	"e\u0301👨\u200d👩\u200d👧🇪🇸\n   \nwindows\r\nline\r\n" +
	"averylongwordthatdoesnotfitonasinglelineofthefieldandbreaksanywhere\n\n\nend\n"

FILE_WRITES :: 12
FILE_LOOK_FROM :: 8

// The text after the app's edit: a pure function of what was there, so the model can follow.
text_file_write :: proc(text: string, value: int) -> string {
	middle := len(text) / 2
	for middle > 0 && middle < len(text) && text[middle] & 0xc0 == 0x80 do middle -= 1
	allocator := context.temp_allocator

	switch value % FILE_WRITES {
	case 0:
		return FILE_TEXT
	case 1:
		return ""
	case 2:
		return strings.concatenate({"new first\n", text}, allocator)
	case 3:
		return strings.concatenate({text[:middle], "\nשלום in the middle\n", text[middle:]}, allocator)
	case 4:
		return strings.concatenate({text, "\n"}, allocator)
	case 5:
		return text[middle:]
	case 6:
		return text[:middle]
	case 7:
		joined, _ := strings.replace(text, "\n", "", 2, allocator)
		return joined
	}
	return text
}

// Whether the app's edit changes how the area looks rather than its text.
text_file_looks :: proc(value: int) -> bool {
	return value % FILE_WRITES >= FILE_LOOK_FROM
}

text_file_rtl :: proc(look: int) -> bool {
	return look / FILE_WRITES % 4 == 3
}

text_file_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Text_State)(data)
	look := state.look / FILE_WRITES
	options := dui.Field {
		label         = "Notes",
		rows          = 6,
		max_rows      = 6 + look % 3 * 4,
		width         = dui.grow(),
		autofocus     = true,
		no_drag       = true,
		substitutions = .Off,
		mono          = look % 2 == 1,
	}
	if look % 5 == 1 do options.width = dui.fixed(120)
	if look % 5 == 2 do options.width = dui.fixed(30)
	if look % 7 == 1 do options.align = .Center
	if look % 7 == 2 do options.align = .End
	if text_file_rtl(state.look) do options.dir = .RTL

	if dui.column(ui, {padding = dui.all(12), gap = 8, width = dui.grow(), height = dui.grow()}) {
		dui.text_area(ui, &state.text, options)
		// Sees every edit as one the app made.
		dui.text_area(
			ui,
			&state.text,
			{label = "Copy", rows = 2, width = dui.grow(), disabled = true},
		)
	}
}
