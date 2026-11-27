package sevenguis

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"
import "libs:dui"

Temperature :: struct {
	celsius, fahrenheit: strings.Builder,
}

temperature :: proc(ui: ^dui.Context, s: ^Temperature) {
	if dui.row(ui, {gap = 8, align = .Center}) {
		c := dui.field(ui, &s.celsius, {label = "Celsius", width = dui.fixed(100), invalid = !numeric(s.celsius)})
		dui.text(ui, "Celsius =")
		f := dui.field(
			ui,
			&s.fahrenheit,
			{label = "Fahrenheit", width = dui.fixed(100), invalid = !numeric(s.fahrenheit)},
		)
		dui.text(ui, "Fahrenheit")
		if c.changed do convert(s.celsius, &s.fahrenheit, proc(c: f64) -> f64 {return c * 9 / 5 + 32})
		if f.changed do convert(s.fahrenheit, &s.celsius, proc(f: f64) -> f64 {return (f - 32) * 5 / 9})
	}
}

numeric :: proc(b: strings.Builder) -> bool {
	_, ok := strconv.parse_f64(strings.to_string(b))
	return ok || strings.builder_len(b) == 0
}

convert :: proc(from: strings.Builder, to: ^strings.Builder, formula: proc(_: f64) -> f64) {
	value, ok := strconv.parse_f64(strings.to_string(from))
	if !ok do return
	strings.builder_reset(to)
	fmt.sbprint(to, math.round(formula(value) * 100) / 100)
}
