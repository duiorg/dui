package sevenguis

import doui "../../doui"
import "core:fmt"
import "core:strconv"
import "core:strings"
import "core:time"
import "core:time/datetime"

Flight :: struct {
	kind:        int,
	start, back: strings.Builder,
	booked:      bool,
}

FLIGHT_KINDS := []string{"one-way flight", "return flight"}

flight_init :: proc(s: ^Flight) {
	y, m, d := time.date(time.now())
	fmt.sbprintf(&s.start, "%02d.%02d.%04d", d, int(m), y)
	fmt.sbprint(&s.back, strings.to_string(s.start))
}

flight :: proc(ui: ^doui.Context, s: ^Flight) {
	start, start_ok := parse_date(strings.to_string(s.start))
	back, back_ok := parse_date(strings.to_string(s.back))
	one_way := s.kind == 0

	if doui.column(ui, {gap = 8, width = doui.fixed(240)}) {
		doui.select(ui, &s.kind, FLIGHT_KINDS, {label = "Flight type", width = doui.grow()})
		doui.field(ui, &s.start, {label = "Departure", width = doui.grow(), invalid = !start_ok})
		doui.field(
			ui,
			&s.back,
			{label = "Return", width = doui.grow(), invalid = !one_way && !back_ok, disabled = one_way},
		)
		can_book := start_ok && (one_way || back_ok && back >= start)
		if doui.button(ui, "Book", {variant = .Primary, width = doui.grow(), disabled = !can_book}).clicked {
			s.booked = true
		}
	}

	message := fmt.tprintf("You have booked a one-way flight on %s.", strings.to_string(s.start))
	if !one_way {
		message = fmt.tprintf(
			"You have booked a return flight on %s, back on %s.",
			strings.to_string(s.start),
			strings.to_string(s.back),
		)
	}
	if doui.dialog(ui, &s.booked, {title = "Booked", description = message}) {
		if doui.button(ui, "OK", {variant = .Primary}).clicked do s.booked = false
	}
}

parse_date :: proc(text: string) -> (int, bool) {
	parts := strings.split(text, ".", context.temp_allocator)
	if len(parts) != 3 || len(parts[0]) != 2 || len(parts[1]) != 2 || len(parts[2]) != 4 do return 0, false
	d, d_ok := strconv.parse_int(parts[0], 10)
	m, m_ok := strconv.parse_int(parts[1], 10)
	y, y_ok := strconv.parse_int(parts[2], 10)
	_, err := datetime.components_to_date(y, m, d)
	return y * 10000 + m * 100 + d, d_ok && m_ok && y_ok && err == nil
}
