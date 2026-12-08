package sevenguis

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"
import "libs:dui"

Temperature :: struct {
	celsius, fahrenheit: strings.Builder,
}

temperature :: proc(ui: ^dui.UI, temperature_state: ^Temperature) {
	if dui.row(ui, {gap = 8, align = .Center}) {
		celsius_field := dui.field(
			ui,
			&temperature_state.celsius,
			{
				label = "Celsius",
				width = dui.fixed(100),
				invalid = !numeric(temperature_state.celsius),
			},
		)
		dui.text(ui, "Celsius =")
		fahrenheit_field := dui.field(
			ui,
			&temperature_state.fahrenheit,
			{
				label = "Fahrenheit",
				width = dui.fixed(100),
				invalid = !numeric(temperature_state.fahrenheit),
			},
		)
		dui.text(ui, "Fahrenheit")

		if celsius_field.changed {
			convert(
				temperature_state.celsius,
				&temperature_state.fahrenheit,
				proc(celsius: f64) -> f64 {
					return celsius * 9 / 5 + 32
				},
			)
		}
		if fahrenheit_field.changed {
			convert(
				temperature_state.fahrenheit,
				&temperature_state.celsius,
				proc(fahrenheit: f64) -> f64 {
					return (fahrenheit - 32) * 5 / 9
				},
			)
		}
	}
}

numeric :: proc(builder: strings.Builder) -> bool {
	_, ok := strconv.parse_f64(strings.to_string(builder))

	return ok || strings.builder_len(builder) == 0
}

convert :: proc(from: strings.Builder, to: ^strings.Builder, formula: proc(_: f64) -> f64) {
	value, ok := strconv.parse_f64(strings.to_string(from))
	if !ok do return

	strings.builder_reset(to)
	fmt.sbprint(to, math.round(formula(value) * 100) / 100)
}
