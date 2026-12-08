// Inside a RAM chip: a corner of one bank, and one read from it.
package memory

import "core:fmt"
import "libs:dui"

BANK :: [3]f32{34, 0, 0}
BANK_COLS :: 16
BANK_ROWS :: 8
OPEN_ROW :: 4
SENSE_Z :: 3.0
CHARGED :: 0xffa940
EMPTY :: 0x252c48

bank_at :: proc(col, row: int) -> [3]f32 {
	return BANK + {-4.65 + 0.64 * f32(col), 0.4, -3.6 + 0.76 * f32(row)}
}

stored :: proc(col, row: int) -> bool {
	return (col * 7 + row * 13 + col * row) % 5 < 3
}

wanted :: proc(col: int) -> bool {
	return col == 9 // 128 of 2,048 bytes: 1 in 16
}

// index: 0 the cells, 1 a row is opened, 2 columns are picked, 3 refresh.
dram_bank :: proc(ui: ^dui.UI, m: Moment) {
	word_on: f32
	drain, sensed, restored: f32 = 0, 0, 0
	switch m.index {
	case 1:
		word_on = fly(0.08, 0.14, m)
		drain = fly(0.2, 0.46, m)
		sensed = fly(0.46, 0.54, m)
		restored = fly(0.66, 0.82, m)
	case 2:
		word_on, drain, sensed, restored = 1, 1, 1, 1
	}
	refreshing := int(m.u / 0.55) % BANK_ROWS if m.index == 3 else -1

	box(BANK + {0, 0.08, 0.35}, {11.6, 0.16, 9.4}, 0x141830, kind = .Silicon)
	box(BANK + {-5.55, 0.35, -0.9}, {0.5, 0.4, 6.1}, 0x6474b8, kind = .Silicon) // row decoder

	for row in 0 ..< BANK_ROWS {
		on := (row == OPEN_ROW && word_on > 0) || row == refreshing
		z := bank_at(0, row).z - 0.26
		box(
			{BANK.x - 0.1, 0.24, z},
			{10.4, 0.07, 0.08},
			0xffe08a if on else 0x8a7030,
			1,
			1 if on else 0,
			.Metal,
		)
	}
	for col in 0 ..< BANK_COLS {
		x := bank_at(col, 0).x - 0.24
		carrying := m.index == 1 && drain > 0 && sensed < 1 && stored(col, OPEN_ROW)
		box(
			{x, 0.2, -0.3},
			{0.06, 0.05, 6.9},
			CHARGED if carrying else 0x5b6a8c,
			1,
			0.8 if carrying else 0,
			.Metal,
		)

		for row in 0 ..< BANK_ROWS {
			at := bank_at(col, row)
			full: f32 = 1 if stored(col, row) else 0
			if row == OPEN_ROW && m.index == 1 do full *= max(1 - 0.6 * drain, restored)
			if m.index == 3 {
				// Charge leaks until the row's turn comes round again.
				since := f32((int(m.u / 0.55) - row + BANK_ROWS * 8) % BANK_ROWS) / BANK_ROWS
				full *= 1 - 0.65 * since
			}
			box({x + 0.09, 0.28, at.z - 0.17}, {0.12, 0.14, 0.12}, SILVER, kind = .Metal) // transistor
			box(at, {0.36, 0.36, 0.36}, mix(EMPTY, CHARGED, full), 1, full * 0.35, .Cell)
		}

		// A sense amplifier per bit line: together, the row buffer.
		bit := stored(col, OPEN_ROW)
		picked := m.index == 2 && wanted(col)
		color := mix(0x6d7fb5, CHARGED if bit else EMPTY, sensed)
		box(
			{bank_at(col, 0).x, 0.42, SENSE_Z},
			{0.42, 0.45 if picked else 0.36, 0.6},
			color,
			1,
			0.9 if picked else 0.4 * sensed,
		)
		if picked {
			box({bank_at(col, 0).x, 0.2, SENSE_Z}, {0.6, 0.08, 0.9}, HIT, 1, 1)
		}

		if m.index == 1 && drain > 0 && drain < 1 {
			// The nudge: up from a charged cell, down from an empty one.
			from := bank_at(col, OPEN_ROW)
			probe(
				from,
				{from.x, 0.5, SENSE_Z},
				clamp(drain, 0.01, 0.99),
				CHARGED if bit else 0x6d8cff,
				0.2,
				0.13,
			)
		}
	}
	box(BANK + {0, 0.3, 4.2}, {10.4, 0.2, 0.45}, 0x4b6ea8, kind = .Silicon) // column select

	if m.index == 2 {
		// Four bursts leave for the memory controller.
		out := BANK + {-4.4, 0.6, 5.4}
		for burst in 0 ..< 4 {
			p := f32((m.u - 1.2 - 0.55 * f64(burst)) / 1.4)
			from := [3]f32{bank_at(9, 0).x + 0.3, 0.5, 4.2}
			probe(from, out, clamp(p, 0, 1), HIT, 0.9, 0.42)
		}
	}

	tag(
		ui,
		bank_at(1, 0) + {0, 0.4, -0.5},
		"1 cell = 1 bit",
		"capacitor + transistor",
		CHARGED,
		appear(m, 0, 0.8) if m.index < 2 else 0,
		60,
	)
	tag(
		ui,
		bank_at(0, OPEN_ROW) + {-0.9, 0.2, -0.3},
		"word line",
		"",
		0xffe08a,
		appear(m, 0, 2),
		61,
	)
	tag(ui, bank_at(7, 0) + {-0.24, 0.2, -0.5}, "bit line", "", 0x8fb2ff, appear(m, 0, 3), 62)
	if m.index >= 1 && m.index <= 2 {
		shown := appear(m, 1, 0.3)
		box({bank_at(13, 0).x, 0.62, SENSE_Z + 1.2}, {0.04, 0.04, 2.0}, 0x8fb2ff, shown, 1)
		tag(
			ui,
			{bank_at(13, 0).x, 0.6, SENSE_Z + 2.8},
			"sense amplifiers",
			"the row buffer",
			0x8fb2ff,
			shown,
			63,
		)
	}
	if m.index == 2 {
		box({bank_at(9, 0).x, 0.68, SENSE_Z + 1.2}, {0.04, 0.04, 2.0}, HIT, appear(m, 2, 0.5), 1)
		tag(
			ui,
			{bank_at(9, 0).x - 0.5, 0.7, SENSE_Z + 2.8},
			"the part asked for",
			"",
			HIT,
			appear(m, 2, 0.5),
			64,
		)
		tag(ui, BANK + {-4.4, 0.7, 5.4}, "to the processor", "", HIT, appear(m, 2, 1.2), 65)
	}

	lines: []string
	switch m.index {
	case 0:
		lines = {"charged = 1, empty = 0"}
	case 1:
		lines = {"cells drawn per row      16", "cells in a real row  16,384"}
	case 2:
		lines = {"row opened   2,048 bytes", "line sent      128 bytes", "= 1/16 of the row"}
	case:
		lines = {fmt.tprint("each row rewritten in time:"), "at least every 32 ms"}
	}
	hud_panel(ui, lines, CHARGED)
}
