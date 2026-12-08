package sevenguis

import "core:fmt"
import "core:strconv"
import "core:strings"
import "core:time"
import "core:time/datetime"
import "libs:dui"

Flight :: struct {
	kind:        int,
	start, back: strings.Builder,
	booked:      bool,
}

FLIGHT_KINDS := []string{"one-way flight", "return flight"}

flight_init :: proc(flight_state: ^Flight) {
	year, month, day := time.date(time.now())
	fmt.sbprintf(&flight_state.start, "%02d.%02d.%04d", day, int(month), year)
	fmt.sbprint(&flight_state.back, strings.to_string(flight_state.start))
}

flight :: proc(ui: ^dui.UI, flight_state: ^Flight) {
	start, start_ok := parse_date(strings.to_string(flight_state.start))
	back, back_ok := parse_date(strings.to_string(flight_state.back))
	one_way := flight_state.kind == 0

	if dui.column(ui, {gap = 8, width = dui.fixed(240)}) {
		dui.select(
			ui,
			&flight_state.kind,
			FLIGHT_KINDS,
			{label = "Flight type", width = dui.grow()},
		)
		dui.field(
			ui,
			&flight_state.start,
			{label = "Departure", width = dui.grow(), invalid = !start_ok},
		)
		dui.field(
			ui,
			&flight_state.back,
			{
				label = "Return",
				width = dui.grow(),
				invalid = !one_way && !back_ok,
				disabled = one_way,
			},
		)

		can_book := start_ok && (one_way || back_ok && back >= start)
		if dui.button(ui, "Book", {variant = .Primary, width = dui.grow(), disabled = !can_book}).clicked {
			flight_state.booked = true
		}
	}

	message := fmt.tprintf(
		"You have booked a one-way flight on %s.",
		strings.to_string(flight_state.start),
	)
	if !one_way {
		message = fmt.tprintf(
			"You have booked a return flight on %s, back on %s.",
			strings.to_string(flight_state.start),
			strings.to_string(flight_state.back),
		)
	}

	if dui.dialog(ui, &flight_state.booked, {title = "Booked", description = message}) {
		if dui.button(ui, "OK", {variant = .Primary}).clicked {
			flight_state.booked = false
		}
	}
}

parse_date :: proc(text: string) -> (int, bool) {
	parts := strings.split(text, ".", context.temp_allocator)
	well_formed :=
		len(parts) == 3 && len(parts[0]) == 2 && len(parts[1]) == 2 && len(parts[2]) == 4
	if !well_formed do return 0, false

	day, day_ok := strconv.parse_int(parts[0], 10)
	month, month_ok := strconv.parse_int(parts[1], 10)
	year, year_ok := strconv.parse_int(parts[2], 10)
	_, err := datetime.components_to_date(year, month, day)

	date_key := year * 10000 + month * 100 + day
	valid := day_ok && month_ok && year_ok && err == nil
	return date_key, valid
}
