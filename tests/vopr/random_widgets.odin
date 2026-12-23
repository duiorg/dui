package vopr

// Every widget of dui, one line each: where it goes, what the app passes it, and the call. The
// fields of its args are filled in by random_options.odin. widgets_check fails for a widget of
// dui that has no line here.

import dui "../../dui"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"

// What a widget has to be inside of.
Widget_Place :: enum {
	None,
	Page,
	Menu,
	Menubar,
	Listbox,
	Accordion,
	Toolbar,
	Tree,
	Reorder,
}

Widget_Rule :: enum {
	// A number the arrow keys step: Up never lowers it and Down never raises it.
	Steps,
}

Widget :: struct {
	name:     string,
	place:    Widget_Place,
	// What its children have to go in; None when it takes none.
	holds:    Widget_Place,
	args:     ^runtime.Type_Info,
	defaults: []Option_Edit,
	rules:    bit_set[Widget_Rule],
	build:    rawptr,
	call:     proc(build: rawptr, ui: ^dui.UI, node: Node),
}

WIDGETS: [dynamic]Widget

UI :: ^dui.UI
Node :: ^Random_Node

@(private = "file")
Boxed :: struct {
	box: dui.Box,
}

@(private = "file")
Labelled :: struct {
	label: string,
}

@(private = "file")
widget :: proc(
	name: string,
	place, holds: Widget_Place,
	defaults: string,
	build: proc(ui: UI, node: Node, args: ^$T),
	rules: bit_set[Widget_Rule] = {},
) {
	call :: proc(build: rawptr, ui: UI, node: Node) {
		(proc(ui: UI, node: Node, args: ^T))(build)(ui, node, (^T)(node.args))
	}
	edits := make([dynamic]Option_Edit)
	rest := defaults
	for word in strings.split_iterator(&rest, " ") {
		equals := strings.index_byte(word, '=')
		append(&edits, Option_Edit{word[:equals], word[equals + 1:]})
	}
	append(&WIDGETS, Widget{name, place, holds, type_info_of(T), edits[:], rules, rawptr(build), call})
}

widgets_init :: proc() {
	if len(WIDGETS) > 0 do return
	// They outlive the run that asks for them first.
	context.allocator = runtime.heap_allocator()

	body :: random_children
	LABEL :: "label=Label"
	THREE :: "labels.0=One labels.1=Two labels.2=Three"
	TODAY :: "options.today.year=2026 options.today.month=3 options.today.day=14"
	DAY :: "value.year=2026 value.month=3 value.day=9 " + TODAY

	// Boxes
	widget("box", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.box(ui, args.box) do body(ui, node)})
	widget("row", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.row(ui, args.box) do body(ui, node)})
	widget("column", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.column(ui, args.box) do body(ui, node)})
	widget("grid", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.grid(ui, args.box) do body(ui, node)})
	// Enough of them to scroll, with the children somewhere along the way.
	widget("long", .Page, .Page, "count=40 at=1", proc(ui: UI, node: Node, args: ^struct {box: dui.Box, count, at: int}) {if dui.box(ui, args.box) do for i in 0 ..< min(args.count, 1000) {if i == args.at do body(ui, node);if dui.box(ui, {height = dui.fixed(20), width = dui.grow()}) do dui.text(ui, "Line")}})
	widget("enter", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.enter(ui, args.box);body(ui, node);dui.leave(ui)})
	widget("leaf", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.leaf(ui, args.box)})
	widget("card", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.card(ui, args.box) do body(ui, node)})
	widget("memo", .Page, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.memo(ui, random_hash(node), args.box) do body(ui, node)})
	widget("scroll", .Page, .Page, "", proc(ui: UI, node: Node, args: ^struct {box: dui.Box, horizontal: bool, keys: dui.Scroll_Keys, smooth: Maybe(f32), contain, follow: bool, bars: dui.Scroll_Bars, gutter: Maybe(dui.Scrollbar_Gutter)}) {if dui.scroll(ui, args.box, args.horizontal, args.keys, args.smooth, args.contain, args.follow, args.bars, args.gutter) do body(ui, node)})
	widget("rows", .Page, .Page, "count=12 at=1", proc(ui: UI, node: Node, args: ^struct {count, at: int, options: dui.Rows}) {if list, ok := dui.rows(ui, min(args.count, 100_000), args.options); ok do for row in dui.rows_next(ui, &list) {if row == args.at do body(ui, node);dui.text(ui, fmt.tprint("Row", row))}})
	widget("presence", .Page, .Page, "open=true", proc(ui: UI, node: Node, args: ^struct {open: bool, options: dui.Presence}) {if dui.presence(ui, args.open, args.options) do body(ui, node)})
	widget("button_box", .Page, .Page, "", proc(ui: UI, node: Node, args: ^struct {options: dui.Button}) {if dui.button_box_begin(ui, args.options) do body(ui, node);dui.interact(ui, ui.last_id)})
	widget("region", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.region_plain(ui, args.box, random_draw)})
	widget("region_bare", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.region_bare(ui, args.box)})
	widget("region_typed", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.region_typed(ui, args.box, random_draw_box, &args.box)})
	widget("region_raw", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.region_raw(ui, args.box, random_draw_raw)})
	widget("custom", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.custom_plain(ui, args.box, random_draw)})
	widget("custom_typed", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.custom_typed(ui, args.box, random_draw_box, &args.box)})
	widget("custom_raw", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.custom_raw(ui, args.box, random_draw_raw)})
	widget("gpu_box", .Page, .None, "", proc(ui: UI, node: Node, args: ^Boxed) {dui.gpu_box(ui, args.box, random_draw_gpu, &random_gpu_data)})
	widget("spacer", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {}) {dui.spacer(ui)})
	widget("gap", .Page, .None, "size=8 cross=-1", proc(ui: UI, node: Node, args: ^struct {size, cross: f32}) {dui.gap(ui, args.size, args.cross)})
	widget("divider", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {}) {dui.divider(ui)})
	widget("tween", .Page, .None, "width=40 at.1=3 color.3=255", proc(ui: UI, node: Node, args: ^struct {width: f32, at: dui.Vec2, color: dui.Color, timing: dui.Timing}) {dui.leaf(ui, {width = dui.fixed(dui.tween_f32(ui, args.width, args.timing)), height = dui.fixed(9), translate = dui.tween_vec2(ui, args.at, args.timing), fill = dui.tween_color(ui, args.color, args.timing)})})

	// Text and pictures
	widget("text", .Page, .None, "content=Some_words", proc(ui: UI, node: Node, args: ^struct {content: string, options: dui.Text_Options}) {dui.text(ui, args.content, args.options)})
	widget("rich_text", .Page, .None, "spans.0.text=Some_words", proc(ui: UI, node: Node, args: ^struct {spans: []dui.Span, options: dui.Text_Options}) {dui.rich_text(ui, args.spans, args.options)})
	widget("heading", .Page, .None, "content=Heading level=1", proc(ui: UI, node: Node, args: ^struct {content: string, size: f32, level: int}) {dui.heading(ui, args.content, args.size, args.level)})
	widget("label", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^Labelled) {dui.label(ui, args.label)})
	widget("muted", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^Labelled) {dui.muted(ui, args.label)})
	widget("kbd", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^Labelled) {dui.kbd(ui, args.label)})
	widget("badge", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, variant: dui.Variant}) {dui.badge(ui, args.label, args.variant)})
	widget("link", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, disabled: bool, url: string}) {dui.link(ui, args.label, disabled = args.disabled, url = args.url)})
	widget("icon", .Page, .None, "icon=Sun", proc(ui: UI, node: Node, args: ^struct {icon: dui.Icon, size: f32, color: dui.Color}) {dui.icon(ui, args.icon, args.size, args.color)})
	widget("image", .Page, .None, "src=" + OPTION_PICTURE, proc(ui: UI, node: Node, args: ^struct {src: string, options: dui.Image_Options}) {dui.image(ui, args.src, args.options)})
	widget("svg", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {markup: string, options: dui.Svg_Options}) {dui.svg(ui, args.markup, args.options)})
	widget("spinner", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {options: dui.Spinner}) {dui.spinner(ui, args.options)})
	widget("progress", .Page, .None, "fraction=0.5", proc(ui: UI, node: Node, args: ^struct {fraction: f32, label: string}) {dui.progress(ui, args.fraction, args.label)})
	widget("meter", .Page, .None, "value=30 max=100", proc(ui: UI, node: Node, args: ^struct {value, min, max: f32, label: string}) {dui.meter(ui, args.value, args.min, args.max, args.label)})

	// Controls
	widget("button", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Button}) {dui.button(ui, args.label, args.options)})
	widget("icon_button", .Page, .None, LABEL + " icon=Sun", proc(ui: UI, node: Node, args: ^struct {label: string, icon: dui.Icon, options: dui.Button}) {dui.icon_button(ui, args.icon, args.label, args.options)})
	widget("split_button", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Split_Button}) {dui.split_button(ui, args.label, args.options)})
	widget("checkbox", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, value: bool, options: dui.Check}) {dui.checkbox(ui, args.label, &args.value, args.options)})
	widget("toggle_switch", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, value: bool, options: dui.Switch}) {dui.toggle_switch(ui, args.label, &args.value, args.options)})
	widget("radio_group", .Page, .None, THREE, proc(ui: UI, node: Node, args: ^struct {value: int, labels: []string, options: dui.Radio_Group}) {dui.radio_group(ui, &args.value, args.labels, args.options)})
	widget("segmented", .Page, .None, THREE, proc(ui: UI, node: Node, args: ^struct {value: int, labels: []string, options: dui.Segmented}) {dui.segmented(ui, &args.value, args.labels, args.options)})
	widget("segmented_multi", .Page, .None, THREE + " values.2=true", proc(ui: UI, node: Node, args: ^struct {values: []bool, labels: []string, options: dui.Segmented}) {dui.segmented_multi(ui, args.values, args.labels, args.options)})
	widget("slider", .Page, .None, "options.max=100 options.step=1", proc(ui: UI, node: Node, args: ^struct {value: f32, options: dui.Slider}) {dui.slider(ui, &args.value, args.options)}, {.Steps})
	widget("range_slider", .Page, .None, "high=50 options.max=100 options.step=1", proc(ui: UI, node: Node, args: ^struct {low, high: f32, options: dui.Range_Slider}) {dui.range_slider(ui, &args.low, &args.high, args.options)})
	widget("spin_button", .Page, .None, "options.max=100 options.step=1", proc(ui: UI, node: Node, args: ^struct {value: f64, options: dui.Spin}) {dui.spin_button(ui, &args.value, args.options)}, {.Steps})
	widget("splitter", .Page, .None, "size=80 options.min=20 options.max=200", proc(ui: UI, node: Node, args: ^struct {size: f32, options: dui.Splitter}) {if dui.row(ui, {height = dui.fixed(60)}) {dui.leaf(ui, {width = dui.fixed(args.size)});dui.splitter(ui, &args.size, args.options)}})
	widget("breadcrumb", .Page, .None, THREE, proc(ui: UI, node: Node, args: ^struct {labels: []string, options: dui.Breadcrumb}) {dui.breadcrumb(ui, args.labels, args.options)})
	widget("color_editor", .Page, .None, "value.0=200 value.3=255", proc(ui: UI, node: Node, args: ^struct {value: dui.Color, options: dui.Color_Editor}) {dui.color_editor(ui, &args.value, args.options)})
	widget("color_well", .Page, .None, "value.0=200 value.3=255", proc(ui: UI, node: Node, args: ^struct {value: dui.Color, options: dui.Color_Well}) {dui.color_well(ui, &args.value, args.options)})

	// Typing
	widget("field", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {text: strings.Builder, options: dui.Field}) {dui.field(ui, &args.text, args.options)})
	widget("text_area", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {text: strings.Builder, options: dui.Field}) {dui.text_area(ui, &args.text, args.options)})
	widget("search_field", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {text: strings.Builder, options: dui.Field}) {dui.search_field(ui, &args.text, args.options)})
	widget("field_begin", .Page, .Page, "", proc(ui: UI, node: Node, args: ^struct {text: strings.Builder, options: dui.Field}) {dui.field_begin(ui, &args.text, args.options);body(ui, node);dui.field_text(ui);dui.field_end(ui)})
	widget("combobox", .Page, .None, THREE + " value=-1", proc(ui: UI, node: Node, args: ^struct {text: strings.Builder, value: int, labels: []string, options: dui.Combobox}) {dui.combobox(ui, &args.text, &args.value, args.labels, args.options)})
	widget("calendar", .Page, .None, DAY, proc(ui: UI, node: Node, args: ^struct {value: dui.Date, options: dui.Calendar}) {dui.calendar(ui, &args.value, args.options)})
	widget("range_calendar", .Page, .None, TODAY, proc(ui: UI, node: Node, args: ^struct {value: dui.Date_Range, options: dui.Calendar}) {dui.range_calendar(ui, &args.value, args.options)})
	widget("date_field", .Page, .None, DAY, proc(ui: UI, node: Node, args: ^struct {value: dui.Date, options: dui.Date_Field}) {dui.date_field(ui, &args.value, args.options)})
	widget("date_picker", .Page, .None, DAY, proc(ui: UI, node: Node, args: ^struct {value: dui.Date, options: dui.Date_Picker}) {dui.date_picker(ui, &args.value, args.options)})
	widget("date_range_picker", .Page, .None, TODAY, proc(ui: UI, node: Node, args: ^struct {value: dui.Date_Range, options: dui.Date_Picker}) {dui.date_range_picker(ui, &args.value, args.options)})
	widget("time_field", .Page, .None, "", proc(ui: UI, node: Node, args: ^struct {value: dui.Time_Of_Day, options: dui.Time_Field}) {dui.time_field(ui, &args.value, args.options)})

	// Lists
	widget("select", .Page, .None, THREE, proc(ui: UI, node: Node, args: ^struct {value: int, labels: []string, options: dui.Select}) {dui.select(ui, &args.value, args.labels, args.options)})
	widget("listbox", .Page, .Listbox, "", proc(ui: UI, node: Node, args: ^struct {value: int, options: dui.Listbox}) {if dui.listbox(ui, &args.value, args.options) do body(ui, node)})
	widget("listbox_multi", .Page, .Listbox, "", proc(ui: UI, node: Node, args: ^struct {value: dui.Selection, options: dui.Listbox}) {if dui.listbox_multi(ui, &args.value, args.options) do body(ui, node)})
	widget("option", .Listbox, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Option}) {dui.option(ui, args.label, args.options)})
	widget("option_row", .Listbox, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Option}) {if _, ok := dui.option_row(ui, args.label, args.options); ok do body(ui, node)})
	widget("list_section", .Listbox, .None, LABEL, proc(ui: UI, node: Node, args: ^Labelled) {dui.list_section(ui, args.label)})
	widget("tabs", .Page, .Page, THREE, proc(ui: UI, node: Node, args: ^struct {value: int, labels: []string, options: dui.Tabs}) {if dui.tabs(ui, &args.value, args.labels, args.options) do body(ui, node)})
	widget("tree", .Page, .Tree, "", proc(ui: UI, node: Node, args: ^struct {value: dui.Tree_State, options: dui.Tree}) {if dui.tree(ui, &args.value, args.options) do body(ui, node)})
	widget("tree_item", .Tree, .Tree, LABEL + " options.branch=true", proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Tree_Item}) {options := args.options;options.key = u64(node.number) + 1;if dui.tree_item(ui, args.label, options) do body(ui, node)})
	widget("table", .Page, .None, "columns.0.label=Name columns.0.width=60 columns.1.label=Size options.keys.0=1 options.keys.1=2 options.keys.2=3", proc(ui: UI, node: Node, args: ^struct {value: dui.Table_State, columns: []dui.Column, row: dui.Table_Row, cell: dui.Table_Cell, options: dui.Table}) {if dui.table(ui, &args.value, args.columns, args.options) do for row in dui.table_rows(ui) do if dui.table_row(ui, row, args.row) do for column in dui.table_columns(ui) do if dui.table_cell(ui, column, "cell", args.cell) {}})
	widget("accordion", .Page, .Accordion, "", proc(ui: UI, node: Node, args: ^struct {open: dui.Accordion_Set, options: dui.Accordion}) {if dui.accordion(ui, &args.open, args.options) do body(ui, node)})
	widget("accordion_item", .Accordion, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Accordion_Item}) {if dui.accordion_item(ui, args.label, args.options) do body(ui, node)})
	widget("disclosure", .Page, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, open: bool}) {if dui.disclosure(ui, args.label, &args.open) do body(ui, node)})
	widget("toolbar", .Page, .Toolbar, "", proc(ui: UI, node: Node, args: ^struct {options: dui.Toolbar}) {if dui.toolbar(ui, args.options) do body(ui, node)})
	widget("toolbar_button", .Toolbar, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Toolbar_Item}) {dui.toolbar_button(ui, args.label, args.options)})
	widget("toolbar_toggle", .Toolbar, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, value: bool, options: dui.Toolbar_Item}) {dui.toolbar_toggle(ui, args.label, &args.value, args.options)})
	widget("toolbar_separator", .Toolbar, .None, "", proc(ui: UI, node: Node, args: ^struct {}) {dui.toolbar_separator(ui)})

	// What opens over the page
	widget("menu", .Page, .Menu, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, button: dui.Button, options: dui.Menu}) {if dui.menu(ui, dui.menu_button(ui, args.label, args.button), args.options) do body(ui, node)})
	widget("context_menu", .Page, .Menu, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Menu}) {dui.button(ui, args.label);if dui.context_menu(ui, args.options) do body(ui, node)})
	widget("menubar", .Page, .Menubar, "", proc(ui: UI, node: Node, args: ^struct {box: dui.Box, auto_hide: bool}) {if dui.menubar(ui, args.box, auto_hide = args.auto_hide) do body(ui, node)})
	widget("menubar_menu", .Menubar, .Menu, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Menu}) {if dui.menubar_menu(ui, args.label, args.options) do body(ui, node)})
	widget("submenu", .Menu, .Menu, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Menu_Item}) {if dui.submenu(ui, args.label, args.options) do body(ui, node)})
	widget("menu_item", .Menu, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Menu_Item}) {dui.menu_item(ui, args.label, args.options)})
	widget("menu_item_begin", .Menu, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Menu_Item}) {dui.menu_item_begin(ui, args.label, args.options);body(ui, node);dui.menu_item_text(ui);dui.menu_item_end(ui)})
	widget("menu_check", .Menu, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, value: bool, options: dui.Menu_Item}) {dui.menu_check(ui, args.label, &args.value, args.options)})
	widget("menu_separator", .Menu, .None, "", proc(ui: UI, node: Node, args: ^struct {}) {dui.menu_separator(ui)})
	widget("menu_label", .Menu, .None, LABEL, proc(ui: UI, node: Node, args: ^Labelled) {dui.menu_label(ui, args.label)})
	widget("popover", .Page, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, open: bool, options: dui.Popover}) {if dui.button(ui, args.label).clicked do args.open = !args.open;if dui.popover(ui, &args.open, args.options) do body(ui, node)})
	widget("dialog", .Page, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, open: bool, options: dui.Dialog}) {if dui.button(ui, args.label).clicked do args.open = true;if dui.dialog(ui, &args.open, args.options) do body(ui, node)})
	widget("layer", .Page, .Page, "open=true", proc(ui: UI, node: Node, args: ^struct {open: bool, options: dui.Layer_Options}) {if args.open {if dui.layer(ui, args.options) do body(ui, node);if dui.layer_dismissed(ui, ui.last_id) {args.open = false;ui.dirty = true}}})
	widget("tooltip", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Tooltip}) {dui.button(ui, "Tipped");dui.tooltip(ui, args.label, args.options)})
	widget("interactive_tooltip", .Page, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Tooltip}) {dui.button(ui, "Tipped");if dui.interactive_tooltip(ui, args.label, args.options) do body(ui, node)})
	widget("hover_card", .Page, .Page, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Hover_Card}) {dui.button(ui, args.label);if dui.hover_card(ui, args.options) do body(ui, node)})
	widget("floating_panel", .Page, .Page, "options.title=Panel", proc(ui: UI, node: Node, args: ^struct {options: dui.Floating_Panel}) {if dui.floating_panel(ui, args.options) do body(ui, node)})
	widget("toast", .Page, .None, LABEL, proc(ui: UI, node: Node, args: ^struct {label: string, options: dui.Toast}) {if dui.button(ui, args.label).clicked do dui.toast(ui, args.label, args.options)})

	// Dragging
	widget("drag", .Page, .None, "box.width.kind=Fixed box.width.value=40 box.height.kind=Fixed box.height.value=20", proc(ui: UI, node: Node, args: ^struct {box: dui.Box, threshold: f32, got: int}) {dui.leaf(ui, args.box);dui.drag_source(ui, node.number, args.threshold);if got, ok := dui.drop_target(ui, int); ok do args.got = got})
	widget("reorder", .Page, .Reorder, "", proc(ui: UI, node: Node, args: ^struct {value: dui.Reorder, box: dui.Box, options: dui.Reorder_Options}) {if dui.reorder(ui, &args.value, args.box, args.options) do body(ui, node)})
	widget("reorder_item", .Reorder, .Page, "", proc(ui: UI, node: Node, args: ^Boxed) {if dui.reorder_item(ui, node.place, args.box) do body(ui, node)})
}

@(private = "file")
random_draw :: proc(ui: UI, rect: dui.Rect) {
	dui.draw_rect(ui, rect, {90, 90, 200, 255})
}

@(private = "file")
random_draw_box :: proc(ui: UI, rect: dui.Rect, box: ^dui.Box) {
	dui.draw_rect(ui, rect, box.border)
}

@(private = "file")
random_draw_raw :: proc(ui: UI, rect: dui.Rect, data: rawptr) {
	dui.draw_rect(ui, rect, {90, 200, 90, 255})
}

// Its address goes in what is drawn, so it is the same in every run.
@(private = "file")
random_gpu_data: int

@(private = "file")
random_draw_gpu :: proc(gpu: ^dui.Gpu_Region, data: ^int) -> bool {
	return false
}

widget_find :: proc(name: string) -> ^Widget {
	for &known in WIDGETS {
		if known.name == name do return &known
	}
	return nil
}

// Public procs of dui that build something but aren't widgets.
WIDGETS_LEFT_OUT := []string {
	// The app's own data, kept by dui.
	"state",
	// One a frame, of an app that draws what it drags; two are a mistake.
	"drag_preview",
}

// The widgets of dui that have no line above, from its source: each takes the place it was called
// from, to name what it builds.
widgets_missing :: proc() -> []string {
	calls, lines_err := os.read_entire_file("tests/vopr/random_widgets.odin", context.allocator)
	files, dir_err := os.read_all_directory_by_path("dui", context.allocator)
	missing := make([dynamic]string)
	if lines_err != nil || dir_err != nil {
		append(&missing, "(dui's source can't be read: run this from the repository)")
		return missing[:]
	}

	for file in files {
		if !strings.has_suffix(file.name, ".odin") do continue
		data, _ := os.read_entire_file(file.fullpath, context.allocator)
		rest := string(data)
		private := false
		for line in strings.split_lines_iterator(&rest) {
			if strings.has_prefix(line, "@(private") do private = true
			name_end := strings.index(line, " :: ")
			if name_end <= 0 || line[0] == '\t' || line[0] == '/' do continue

			name := line[:name_end]
			was_private := private
			private = false
			if !strings.contains(line, "proc(") do continue

			// The parameters may be on the lines below.
			start := len(data) - len(rest) - len(line) - 1
			params_end := strings.index(string(data[start:]), "{\n")
			if was_private || params_end < 0 do continue

			params := string(data[start:][:params_end])
			if !strings.contains(params, "ui: ^UI") || !strings.contains(params, "#caller_location") do continue

			known := strings.contains(string(calls), fmt.tprintf("dui.%s(", name))
			for left_out in WIDGETS_LEFT_OUT do known ||= name == left_out
			if !known do append(&missing, name)
		}
	}
	return missing[:]
}
