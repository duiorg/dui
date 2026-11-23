package sevenguis

import doui "../../doui"
import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"

Temperature :: struct {
	celsius, fahrenheit: strings.Builder,
}

temperature :: proc(ui: ^doui.Context, s: ^Temperature) {
	if doui.row(ui, {gap = 8, align = .Center}) {
		c := doui.field(ui, &s.celsius, {label = "Celsius", width = doui.fixed(100), invalid = !numeric(s.celsius)})
		doui.text(ui, "Celsius =")
		f := doui.field(
			ui,
			&s.fahrenheit,
			{label = "Fahrenheit", width = doui.fixed(100), invalid = !numeric(s.fahrenheit)},
		)
		doui.text(ui, "Fahrenheit")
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
