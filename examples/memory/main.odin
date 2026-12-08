// How a program's memory reads and writes travel through the machine:
// nu examples/memory/make.nu
package memory

import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:os"
import "core:strconv"
import "core:strings"
import "libs:dui"
import "libs:video"

FPS :: 30
PANEL :: 820
VIEW_SHIFT :: f32(PANEL) / 1920 // in clip space, half the panel's width

Step :: enum {
	Machine,
	Dram,
	Translate,
	First_Touch,
	Levels,
	Line,
	Order,
	Particles,
}

Info :: struct {
	title, source: string,
	program:       string, // the folder in steps/ whose output is shown, if any
	means:         string, // the words used in this chapter
}

MACHINE_SOURCE :: `//+show
for i := 0; i < len(numbers); i += step {
    numbers[i] += 1
}

// the middle line, as this Mac runs it
// (instructions from the compiled program):
ldr w9, [x19, x4, lsl #2]   // load
add w9, w9, #1              // add
str w9, [x19, x4, lsl #2]   // store

// w9       a register holding the number
// x19, x4  registers: where numbers starts, and i
// lsl #2   i * 4, because a number is 4 bytes
//-show`

DRAM_SOURCE :: `//+show
// no code here: this is the hardware

// cell        1 capacitor + 1 transistor
//             holds one bit
// word line   opens one row of cells
// bit line    carries a cell's charge out
// sense amps  read the row, write it back
// refresh     rewrite before it leaks away
// column pick send only the part asked for

// DRAM = dynamic random access memory
//-show`

STEPS := [Step]Info {
	.Machine     = {
		"The machine",
		MACHINE_SOURCE,
		"",
		"core: runs your program's instructions\ncache: a small, fast copy of parts of RAM\nRAM: large, slower memory beside the processor die\nregister: a slot in the core holding one value\nsystem cache: one last cache before RAM\nmemory controller: sends requests on to RAM\nTLB: speeds up finding addresses in RAM (see part 3)",
	},
	.Dram        = {
		"Inside RAM",
		DRAM_SOURCE,
		"",
		"bank: a block of cells (really many small grids)\nline: 128 bytes of neighbouring data\nburst: bytes sent back to back\nwhich bank a line lands in is not published\n1 byte = 8 bits, 1 KB = 1,024 bytes",
	},
	.Translate   = {
		"Where an address lives",
		#load("steps/translate/main.odin", string),
		"translate",
		"page: a 16 KB block, the unit of address translation\nline: a 128 byte block, what moves between RAM and caches\nTLB: the core's small memory of recent translations\n(the core really checks TLB and L1 together)",
	},
	.First_Touch = {
		"RAM arrives on first touch",
		#load("steps/first_touch/main.odin", string),
		"first_touch",
		"OS: the operating system, here macOS\npage fault: the core stops and lets the OS fix the page\nms: a thousandth of a second",
	},
	.Levels      = {
		"Three distances",
		#load("steps/levels/main.odin", string),
		"levels",
		"ns: a billionth of a second\nL1: cache inside each fast core, 128 KB\nL2: cache shared by 5 cores, 16 MB",
	},
	.Line        = {
		"The line is the unit",
		#load("steps/line/main.odin", string),
		"line",
		"line: the 128 bytes that move together\n(L1 stores it as two halves of 64)\nstep: how far the loop jumps each time",
	},
	.Order       = {
		"Order matters",
		#load("steps/order/main.odin", string),
		"order",
		"order[]: the list of indexes the loop follows\nshuffle: put a list in random order",
	},
	.Particles   = {
		"Where your data sits",
		#load("steps/particles/main.odin", string),
		"particles",
		"pointer: the address of something\nnew_clone: allocates one copy on its own",
	},
}

Shot :: enum {
	Module,
	Die,
	Core,
	Bank,
	Wide,
	Pages,
	Line,
	Particles,
}

View :: struct {
	eye, target: [3]f32,
}

SHOTS := [Shot]View {
	.Module    = {{-1.3, 34, 26.5}, {-1.3, 0, -0.6}},
	.Die       = {{-1.9, 33, 24}, {-1.9, 0, -0.4}},
	.Core      = {{-9.22, 7.0, FOCUS_Z + 3.7}, {-9.22, 0.6, FOCUS_Z + 0.25}},
	.Bank      = {{34, 16.5, 12.5}, {34, 0, 0.7}},
	.Wide      = {{-1.2, 31, 25.5}, {-1.0, 0, 0.3}},
	.Pages     = {{11.4, 28, 19}, {11.4, 0, 0.3}},
	.Line      = {{-2.4, 27, 27}, {-1.7, 1.2, 0}},
	.Particles = {{-2.4, 29, 27}, {-1.7, 1, 0.3}},
}

// Right up against one RAM chip: where the camera goes in.
CHIP :: View{{5.83, 3.4, -0.9}, {5.83, 0.6, -2.65}}

Phase :: struct {
	step:    Step,
	shot:    Shot,
	seconds: f64, // at least; longer if the narration needs it
	mark:    string, // highlights the first code line that has it
	printed: int, // lines of output shown
	note:    string, // on screen
	say:     string, // spoken
}

PHASES := [?]Phase {
	{
		.Machine,
		.Module,
		7,
		"numbers[i] += 1",
		0,
		"This Mac's processor (M4 Pro) is one module: a silicon die that computes, with the RAM chips beside it.",
		"Let's follow one line of code. This Mac's processor is one module: a piece of silicon that computes, with the memory chips, the RAM, beside it.",
	},
	{
		.Machine,
		.Die,
		9,
		"numbers[i] += 1",
		0,
		"On the die: cores run your code. 5 of them share the L2 cache. Then a system cache, then the way to RAM.",
		"The cores run your program. We draw five, which share a cache called L2. Past it, a system cache, and the memory controllers that talk to RAM. The chip has more, which we leave aside.",
	},
	{
		.Machine,
		.Core,
		10,
		"numbers[i] += 1",
		0,
		"A core fetches, decodes and carries out instructions (really many at once). Maths works only on registers.",
		"Inside one core. It fetches instructions, decodes them, and carries them out, really many at once, but we follow one at a time. Arithmetic works only on registers, so data must be brought in first.",
	},
	{
		.Machine,
		.Core,
		7,
		"ldr w9",
		0,
		"1. LOAD: the load/store unit copies the number from the L1 cache into a register.",
		"Our line is three instructions. First, load: copy the number from the nearest cache, L1, into a register.",
	},
	{
		.Machine,
		.Core,
		5,
		"add w9",
		0,
		"2. ADD: an arithmetic unit adds 1 to the register.",
		"Second, add one to the register.",
	},
	{
		.Machine,
		.Core,
		8,
		"str w9",
		0,
		"3. STORE: 42 goes to the L1 cache. RAM gets it later. So the core works on copies of what is in memory.",
		"Third, store it back to the L1 cache. The other caches and RAM get the new value later. So the core works on copies. Where do the originals live?",
	},
	{
		.Dram,
		.Bank,
		9,
		"// cell",
		0,
		"RAM is billions of tiny cells. Each holds one bit as charge on a capacitor, behind a transistor switch.",
		"A RAM chip holds billions of cells in grids. Each is a tiny capacitor behind a transistor switch, and holds one bit: charged or not.",
	},
	{
		.Dram,
		.Bank,
		11,
		"// sense amps",
		0,
		"A read opens a whole row. Each cell nudges its bit line; sense amplifiers turn that into 0 or 1.",
		"To read, a word line switches on a whole row. Each cell nudges the voltage on its bit line, and a sense amplifier turns that nudge into a clear zero or one. The nudge disturbs the cell, so the value is written back.",
	},
	{
		.Dram,
		.Bank,
		9,
		"// column",
		0,
		"Only the part asked for is sent: 128 bytes out of the 2 KB row. (One bank, simplified.)",
		"The open row holds two thousand bytes. Only the part asked for is sent on: a hundred and twenty eight bytes, in a few quick bursts.",
	},
	{
		.Dram,
		.Bank,
		9,
		"// refresh",
		0,
		"Charge leaks, so rows are rewritten over and over. RAM is big but slow: off the die, and a row must open first.",
		"Charge leaks away, so every row is rewritten again and again: that's the dynamic in dynamic memory. And RAM is slow next to a core: a row must be opened and sensed, and the data has to travel off the chip.",
	},
	{
		.Translate,
		.Wide,
		11,
		"PAGE ::",
		0,
		"A program's addresses are not places in RAM: a table maps each 16 KB page. Imagine reading these: nothing cached or fetched ahead.",
		"Your program's addresses are not positions in RAM. A table, kept in RAM, says where each sixteen kilobyte page really is. This code only does the arithmetic. Let's imagine reading those numbers one by one, with nothing cached yet and nothing fetched ahead.",
	},
	{
		.Translate,
		.Wide,
		13,
		"address :=",
		1,
		"[0]: look up the page, then L1, L2, system cache. Not there, so RAM sends its whole 128 byte line.",
		"Number zero. The TLB doesn't know this page, so the core reads the page table. Then it looks for the data: not in L1, not in L2, not in the system cache. So RAM sends it, with its whole line of a hundred and twenty eight bytes.",
	},
	{
		.Translate,
		.Wide,
		7,
		"line :=",
		2,
		"[31] is in that same line, so it is already in the caches. No trip to RAM.",
		"Number thirty one is in that same line. It's already in the caches, so there's no trip to RAM.",
	},
	{
		.Translate,
		.Wide,
		8,
		"line :=",
		3,
		"[32] starts the next line (byte 128): another trip. Same page, so the TLB already knows it.",
		"Number thirty two starts the next line: another trip. Same page, though, so the TLB already knows where it is.",
	},
	{
		.Translate,
		.Wide,
		11,
		"page :=",
		4,
		"[5000] is page 1, which need not be next to page 0. So: a page says where, a line is what moves.",
		"Number five thousand is at byte twenty thousand, so it's in page one: a new lookup, and page one can be anywhere in RAM. So, the page says where data is, and the line is what moves.",
	},
	{
		.First_Touch,
		.Pages,
		8,
		"reserve_and_commit",
		0,
		"Asking the OS for 1 GB gives you addresses only. No RAM is behind them yet.",
		"Now we ask the operating system for a whole gigabyte. It only hands out addresses. There's no RAM behind them yet.",
	},
	{
		.First_Touch,
		.Pages,
		10,
		"memory[i] = 1",
		0,
		"First touch of a page: page fault. The OS takes a blank 16 KB of RAM, notes it in the table, and resumes.",
		"The first time we touch a page, there's no entry for it: a page fault. The system takes sixteen kilobytes of RAM, filled with zeros, notes it in the page table, and lets the program carry on.",
	},
	{
		.First_Touch,
		.Pages,
		5,
		"memory[i] = 1",
		1,
		"Second pass: every page already has its RAM.",
		"On the second pass, every page already has its memory.",
	},
	{
		.First_Touch,
		.Pages,
		8,
		"fmt.printfln",
		2,
		"About 10 times faster. The first pass paid for 65,536 page faults: new memory costs on first touch.",
		"About ten times faster. The first pass paid for sixty five thousand page faults. New memory is paid for when you first touch it.",
	},
	{
		.Levels,
		.Wide,
		10,
		"next := make",
		0,
		"To time reads: each value says where to read next, so the core must finish one before starting the next.",
		"How slow is each place? Each slot holds the position of the next one, in a random loop. So the core must finish one read before it knows what to read next.",
	},
	{
		.Levels,
		.Wide,
		6,
		"// waits for",
		1,
		"64 KB fits in L1, inside the core: about 1 ns per read.",
		"Sixty four kilobytes fits in L1: about a nanosecond a read.",
	},
	{
		.Levels,
		.Wide,
		6,
		"// waits for",
		2,
		"8 MB is too big for L1 but fits in L2: about 8 ns (some of it translating addresses).",
		"Eight megabytes only fits in L2: about eight nanoseconds.",
	},
	{
		.Levels,
		.Wide,
		12,
		"// waits for",
		3,
		"512 MB fits no cache: 118 ns to go out to RAM and back, often with a page lookup. At 1 s per L1 read: 2 minutes.",
		"Half a gigabyte fits in no cache. Each read goes past every cache, out to RAM, and all the way back, often after a page table lookup: a hundred and eighteen nanoseconds. If L1 took a second, this would take two minutes.",
	},
	{
		.Line,
		.Line,
		9,
		"numbers := make",
		0,
		"Nothing comes alone: a whole line does, here 32 numbers of 4 bytes.",
		"That's why lines matter. Nothing comes alone: a whole line does, here thirty two numbers. What happens when we use fewer of them?",
	},
	{
		.Line,
		.Line,
		8,
		"numbers[i] += 1",
		1,
		"Step 1 uses all 32. The trip is shared so many ways that the loop's own work is what takes the time.",
		"Step one uses all thirty two. The trip is shared so many ways, and the next lines are fetched early, that the loop's own work is what takes the time.",
	},
	{
		.Line,
		.Line,
		5,
		"numbers[i] += 1",
		2,
		"Step 8 uses only 4 numbers of each line. Each costs a bit more, though far from 8 times.",
		"Step eight uses only four numbers of each line. Each costs a bit more, though far from eight times.",
	},
	{
		.Line,
		.Line,
		8,
		"numbers[i] += 1",
		3,
		"Step 32: 1 per line, 10 times the cost. Not 118 ns, as many lines are on the way at once. So use the whole line.",
		"Step thirty two uses just one, and each number costs ten times more. Still nowhere near a hundred and eighteen nanoseconds: this loop never has to wait for one line before asking for the next. So use all of the line you pay for.",
	},
	{
		.Order,
		.Wide,
		7,
		"order := make",
		0,
		"This loop adds up numbers[], visiting them in the order that order[] lists.",
		"Now we add up the same numbers twice. A second list says which one to read next.",
	},
	{
		.Order,
		.Wide,
		7,
		"sum +=",
		0,
		"In order: one line serves 32 reads, and the next line is fetched before it is needed.",
		"In order, one line serves thirty two reads, and the next is fetched before it's needed.",
	},
	{.Order, .Wide, 4, "ms :=", 1, "In order: about 12 ms.", "That takes twelve milliseconds."},
	{
		.Order,
		.Wide,
		11,
		"rand.shuffle",
		1,
		"Shuffled: nearly every read wants a different line. The core has dozens on the way at once, or it'd be worse.",
		"Now we shuffle the list. Nearly every read wants a different line. The core can have dozens of reads on the way at once, or this would be far worse.",
	},
	{
		.Order,
		.Wide,
		6,
		"ms :=",
		2,
		"Same numbers, same sum, over 7 times slower. So walk memory in order.",
		"Same numbers, same sum, over seven times slower. So walk memory in order.",
	},
	{
		.Particles,
		.Particles,
		10,
		"Particle :: struct",
		0,
		"A particle is 32 bytes. We keep a million in one array, or make each one by itself and keep pointers.",
		"Last, a million particles of thirty two bytes each. We keep them in one array, or make them one by one and keep a list of pointers.",
	},
	{
		.Particles,
		.Particles,
		6,
		"for &p in array",
		2,
		"Array: next in the list is next in memory. A line holds 4 particles, and all get used.",
		"With the array, next in the loop is next in memory. A line holds four, and all get used.",
	},
	{
		.Particles,
		.Particles,
		9,
		"walk(\"pointers\"",
		3,
		"Pointers, in the order made: they landed 48 bytes apart (see output), so lines are still well used.",
		"Pointers, in the order we made them. Each landed right after the last, with a little bookkeeping between, so it's still fast. Pointers alone are not the problem.",
	},
	{
		.Particles,
		.Particles,
		9,
		"walk(\"shuffled\"",
		4,
		"Same pointers, shuffled: each step lands in another line. About 7 times slower, for the same work.",
		"Now the same pointers, shuffled. Each step lands in a different line, and the rest of it is mostly wasted. About seven times slower, for the same work.",
	},
	{
		.Particles,
		.Particles,
		11,
		"walk(\"shuffled\"",
		4,
		"Memory moves in lines: keep what you use together and walk it in order. The name for this is locality.",
		"So remember: memory moves in lines, and far ones are slow. Keep what you use together, and walk through it in order. Programmers call this locality.",
	},
}

outputs: [Step][]string
codes: [Step][]string

hud_panel :: proc(ui: ^dui.UI, lines: []string, color: u32) {
	panel := dui.Box {
		position     = .Absolute,
		anchor       = {1, 0},
		pivot        = {1, 0},
		offset       = {-48, 44},
		padding      = dui.pad(28, 18),
		radius       = 14,
		fill         = {10, 13, 26, 235},
		border       = dui.rgb(color),
		border_width = 2,
		gap          = 4,
	}
	if dui.column(ui, panel) {
		for line, line_idx in lines {
			if dui.box(ui, {key = u64(line_idx)}) {
				dui.text(
					ui,
					line,
					{size = 28, mono = true, color = dui.rgb(0xe8ecff), line_height = 38},
				)
			}
		}
	}
}

code_panel :: proc(ui: ^dui.UI, phase: Phase) {
	info := STEPS[phase.step]
	panel := dui.Box {
		position = .Absolute,
		width    = dui.fixed(PANEL),
		height   = dui.fixed(1080),
		padding  = dui.pad(32, 32),
		fill     = {9, 11, 22, 255},
		gap      = 12,
		align    = .Start,
		key      = u64(phase.step) + 500,
	}
	if dui.column(ui, panel) {
		dui.text(ui, info.title, {size = 40, weight = .Bold, color = dui.rgb(0xf4f6ff)})
		where_from := ""
		if info.program != "" do where_from = fmt.tprintf("   steps/%s/main.odin", info.program)
		dui.text(
			ui,
			fmt.tprintf("%d / %d%s", int(phase.step) + 1, len(Step), where_from),
			{size = 21, mono = true, color = dui.rgb(0x7f8bb8)},
		)

		dui.text(ui, info.means, {size = 21, color = dui.rgb(0xc6cdec), line_height = 28})

		if dui.column(ui, {padding = {top = 6}, width = dui.grow()}) {
			marked := false
			for line, line_idx in codes[phase.step] {
				on := !marked && strings.contains(line, phase.mark)
				marked ||= on
				comment := strings.has_prefix(strings.trim_space(line), "//")
				row := dui.Box {
					width = dui.grow(),
					height = dui.fixed(24 if len(codes[phase.step]) <= 26 else 20),
					padding = {left = 12},
					radius = 6,
					fill = {255, 210, 63, 46} if on else {},
					key = u64(line_idx),
				}
				if dui.row(ui, row) {
					color: u32 = 0xffe9a3 if on else 0xa4aed4 if comment else 0xd5dcf7
					dui.text(ui, line, {size = 18, mono = true, color = dui.rgb(color)})
				}
			}
		}

		if info.program == "" do return

		if dui.column(ui, {padding = {top = 8}, gap = 8, width = dui.grow()}) {
			dui.text(
				ui,
				"output on this Mac (one run, built with -o:speed)",
				{size = 21, color = dui.rgb(0x7f8bb8)},
			)
			out := dui.Box {
				width        = dui.grow(),
				padding      = dui.pad(20, 16),
				radius       = 10,
				fill         = {0, 0, 0, 140},
				border       = {255, 255, 255, 30},
				border_width = 1,
				gap          = 4,
			}
			if dui.column(ui, out) {
				for line, line_idx in outputs[phase.step] {
					shown := line_idx < phase.printed
					if dui.box(ui, {height = dui.fixed(30), key = u64(line_idx)}) {
						dui.text(
							ui,
							line if shown else "",
							{size = 21, mono = true, color = dui.rgb(0x7ff0a8)},
						)
					}
				}
			}
		}
	}
}

// Everything about one phase: `u` seconds into it, `p` of the way through.
Moment :: struct {
	index:   int, // among its step's phases
	u:       f64,
	p:       f32,
	leaving: f32, // rises to 1 as the step ends
}

// Fades a label in during the phase that first shows it.
appear :: proc(m: Moment, since: int, delay: f64 = 0) -> f32 {
	if m.index != since do return 1 if m.index > since else 0
	return video.ramp(m.u, delay, 0.5, dui.EASE_IN_OUT)
}

fly :: proc(from, to: f32, moment: Moment) -> f32 {
	return clamp((moment.p - from) / (to - from), 0, 1)
}

// The parts of the module, then one line of code run by one core.
tour :: proc(ui: ^dui.UI, light: ^Light, m: Moment) {
	switch m.index {
	case 0:
		light.lid = 1
		shown := appear(m, 0, 1)
		tag(ui, {-7.0, 1.4, -1.2}, "processor die", "does the computing", 0x8fb2ff, shown, 20)
		tag(ui, {5.83, 0.8, -2.65}, "RAM chips", "24 GB", MISS, appear(m, 0, 2), 21)
	case 1:
		light.lid = 1 - video.ramp(m.u, 0.2, 1.6, dui.EASE_IN_OUT)
		light.l2 = between(f32(m.u), 2.6, 3.8)
		light.slc = between(f32(m.u), 3.8, 5.0)
		pinned(
			ui,
			{-10.2, 0.8, core_z(2)},
			"5 cores",
			"each with its own L1",
			0x8fb2ff,
			appear(m, 1, 1.8),
			22,
		)
		pinned(ui, {-5.0, 0.6, core_z(1)}, "L2", "16 MB, shared", L2_COLOR, appear(m, 1, 2.6), 23)
		pinned(
			ui,
			{-2.95, 0.6, core_z(3) - 0.5},
			"system cache",
			"",
			0x9aa6d8,
			appear(m, 1, 3.8),
			24,
		)
		pinned(ui, {-2.15, 0.6, core_z(4)}, "memory controllers", "", GOLD, appear(m, 1, 5.0), 25)
		tag(
			ui,
			{-9.6, 0.8, -8.2},
			"graphics, more cores",
			"not in this story",
			0x59607a,
			appear(m, 1, 5.8),
			26,
		)
		tag(ui, {5.83, 0.8, -2.65}, "RAM chips", "24 GB", MISS, 1, 21)
	case 2:
		// An instruction on its way from the front end to a unit.
		light.fetch = f32(0.5 + 0.5 * math.sin(m.u * 5))
		at := f32(math.mod(m.u / 1.6, 1))
		route({FETCH, ALU_AT, REGISTER}, clamp(at, 0.01, 0.99), 0x8fb2ff, 0.5, 0.14)
	case 3:
		light.lsu = 1
		light.l1 = 0.5
		got := fly(0.55, 0.7, m)
		light.reg = got
		route({LSU, L1_AT, LSU, REGISTER}, fly(0.1, 0.65, m), YOURS, 0.6, 0.16)
	case 4:
		light.reg = 1
		light.alu = 1 if m.p > 0.2 && m.p < 0.75 else 0
		route({REGISTER, ALU_AT, REGISTER}, fly(0.1, 0.75, m), YOURS, 0.5, 0.16)
	case:
		light.reg = 1
		light.lsu = 1
		light.l1 = 0.5 * fly(0.4, 0.5, m)
		route({REGISTER, LSU, L1_AT}, fly(0.05, 0.45, m), YOURS, 0.6, 0.16)
	}

	if m.index >= 2 {
		value := "31 you can name"
		if m.index == 3 && m.p > 0.65 do value = "w9 = 41"
		if m.index == 4 do value = "w9 = 42" if m.p > 0.75 else "w9 = 41"
		if m.index == 5 do value = "w9 = 42"

		back, front := f32(FOCUS_Z - 1.2), f32(FOCUS_Z + 1.65)
		part(ui, m, {-11.05, 0.9, back}, FOCUS_Z - 0.45, "code cache", "", 0x4fc3b5, 1.4, 31)
		part(ui, m, {-11.05, 0.9, front}, FOCUS_Z + 0.45, "decode", "", 0x8fb2ff, 0.8, 30)
		part(ui, m, {-10.2, 0.9, front}, FOCUS_Z + 0.6, "registers", value, YOURS, 2.2, 33)
		part(ui, m, {-10.2, 0.9, back}, FOCUS_Z - 0.45, "arithmetic", "", 0x7f9be8, 3.0, 32)
		part(ui, m, {-9.35, 0.9, front}, FOCUS_Z + 0.45, "load/store", "", 0x4fc3d8, 3.8, 34)
		part(
			ui,
			m,
			{-7.9, 0.9, back},
			FOCUS_Z - 0.45,
			"L1 data cache",
			"128 KB",
			L1_COLOR,
			4.6,
			36,
		)
		part(ui, m, {-9.35, 0.9, back}, FOCUS_Z - 0.45, "TLB", "", TLB_COLOR, 5.4, 35)
	}
	if m.index == 3 || m.index == 4 {
		tag(ui, {-7.9, 0.9, FOCUS_Z + 1.65}, "numbers[i] = 41", "", L1_COLOR, 1, 38)
	}
	if m.index == 5 {
		now := "numbers[i] = 42" if m.p > 0.45 else "numbers[i] = 41"
		tag(ui, {-7.9, 0.9, FOCUS_Z + 1.65}, now, "RAM: still 41", L1_COLOR, 1, 38)
	}
}

// A label held above a block, with a line down to it.
pinned :: proc(ui: ^dui.UI, at: [3]f32, title, detail: string, color: u32, alpha: f32, key: int) {
	box(at + {0, 0.8, 0}, {0.05, 1.6, 0.05}, color, alpha, 1)
	box(at, 0.18, color, alpha, 1)
	tag(ui, at + {0, 1.6, 0}, title, detail, color, alpha, key)
}

// A label for a part of the core, with a line from the part to it.
part :: proc(
	ui: ^dui.UI,
	m: Moment,
	at: [3]f32,
	part_z: f32,
	title, detail: string,
	color: u32,
	delay: f64,
	key: int,
) {
	shown := appear(m, 2, delay)
	box({at.x, 0.98, (at.z + part_z) / 2}, {0.025, 0.025, abs(at.z - part_z)}, color, shown, 1)
	box({at.x, 0.98, part_z}, 0.08, color, shown, 1)
	tag(ui, at, title, detail, color, shown, key)
}

// One line of RAM held up large: it leaves its square, unfolds, and goes back before the next
// step. Returns how far out it is.
HELD :: [3]f32{-2.2, 4.2, 1.5}

hold_line :: proc(m: Moment, used: bit_set[0 ..< 32], groups := false) -> (at: [3]f32, out: f32) {
	out = video.ramp(m.u, 0.7, 2.2, dui.EASE_IN_OUT) if m.index == 0 else 1
	out *= 1 - m.leaving

	home := cell_at(5, 18)
	at = arc(home, HELD, out, 1.5)
	box(home + {0, 0.06, 0}, {0.38, 0.3, 0.38}, LINE_COLOR, 1, 0.8)
	halo(home, 0.8, LINE_COLOR, 0.8)
	scale := math.lerp(f32(1), 5, out)
	cache_line(at, used, HIT, open = out, turn = out, scale = scale, groups = groups)

	// Dotted lines from the square to both ends: the big thing is that one square, up close.
	for value in ([2]int{0, 31}) {
		end := value_at(at, value, LINE_LENGTH * scale, out)
		for dot in 1 ..< 14 {
			box(home + (end - home) * (f32(dot) / 14), 0.06, LINE_COLOR, 0.7 * out, 1)
		}
	}
	return
}

SPOTS := [?][2]int {
	{2, 4},
	{13, 19},
	{5, 15},
	{11, 3},
	{1, 21},
	{14, 9},
	{7, 6},
	{3, 17},
	{9, 22},
	{0, 8},
}

ping :: proc(from, to: [3]f32, u, period: f64) {
	phase := f32(math.mod(u / period, 1))
	probe(from, to, clamp(1 - abs(phase * 2 - 1), 0.01, 0.99))
}

page_cell :: proc(page, line: int) -> [3]f32 {
	first := PAGE0_ROW if page == 0 else PAGE1_ROW
	return cell_at(line % 16, first + line / 16)
}

translate :: proc(ui: ^dui.UI, light: ^Light, m: Moment) {
	READS := [4]struct {
		index, page, line, slot: int,
	}{{0, 0, 0, 0}, {31, 0, 0, 0}, {32, 0, 1, 1}, {5000, 1, 28, 2}}

	opened := appear(m, 0, 1.4)
	tag(ui, cell_at(15, PAGE0_ROW + 3) + {1.5, 0.3, 0}, "page 0", "", 0x8fb2ff, opened, 1)
	tag(ui, cell_at(15, PAGE1_ROW + 6) + {1.5, 0.3, 0}, "page 1", "", 0xe0c660, opened, 2)
	tag(ui, cell_at(0, 0) + {-1.7, 0.3, 0.3}, "page table", "", TLB_COLOR, appear(m, 0, 2.6), 3)

	if m.index == 0 {
		// An address looked up in the table gives the place of its page.
		turn := int(m.u / 3.5) % 2
		light.table = 0.7
		route(
			{LSU, cell_at(4 + 6 * turn, 0), page_cell(turn, 8)},
			clamp(f32(math.mod(m.u / 3.5, 1)), 0.01, 0.99),
			TLB_COLOR,
		)
	}

	for read, read_idx in READS {
		current := m.index == read_idx + 1
		if m.index < read_idx + 1 do continue

		hit := read.index == 31
		walks := read.index == 0 || read.index == 5000 // a page the TLB hasn't seen
		cell := page_cell(read.page, read.line)
		slot := l1_slot(read.slot)
		value := read.index % 32

		back := fly(0.6, 0.84, m) if current else 1
		if !current || back > 0 do box(cell + {0, 0.06, 0}, {0.38, 0.3, 0.38}, LINE_COLOR, 1, 0.7)
		if !hit {
			if back > 0 {
				// Back through L2, which keeps a copy, into L1.
				second := clamp(back * 2 - 1, 0, 1)
				at := arc(cell, l2_slot(read.slot), clamp(back * 2, 0, 1), 2.4)
				if back >= 0.5 {
					cache_line(l2_slot(read.slot), alpha = 0.7)
					at = arc(l2_slot(read.slot), slot, second, 0.8)
				}
				cache_line(at, {value} if current else {}, open = min(back * 3, 1))
			}
		} else if current {
			cache_line(l2_slot(read.slot), {31}, HIT)
		}
		if !current do continue

		if hit {
			light.tlb = 1
			light.l2 = 0.7
			ping(LSU, l2_slot(read.slot), m.u, 1.2)
			tag(ui, L2_AT + {0, 0.9, 0}, "already cached", "", HIT, appear(m, 2, 0.6), 5)
		} else {
			walk_end: f32 = 0.24 if walks else 0.06
			light.tlb = 1 if m.p < walk_end + 0.04 else 0
			if walks {
				table := cell_at(3 if read.page == 0 else 9, 0)
				light.table = 1 if m.p > 0.05 && m.p < 0.2 else 0
				route({LSU, TLB, table, TLB}, fly(0.02, walk_end, m), TLB_COLOR)
				tag(
					ui,
					TLB + {0, 0.8, -1.6},
					"TLB: unknown page",
					"read the page table",
					TLB_COLOR,
					between(m.p, 0.04, 0.3),
					6,
				)
			} else {
				tag(
					ui,
					TLB + {0, 0.8, -1.6},
					"TLB: known page",
					"",
					HIT,
					between(m.p, 0.04, 0.4),
					6,
				)
			}
			trip := fly(walk_end, 0.58, m)
			route({LSU, L1_AT, L2_AT, SLC_AT, MC_AT, cell}, trip)
			// Each stop says it doesn't have it, as the request passes.
			reached := trip * 5
			if trip > 0 && trip < 1 {
				light.l1 = 0.7 if reached >= 1 && reached < 2 else 0
				light.l2 = 0.7 if reached >= 2 && reached < 3 else 0
				light.slc = 0.7 if reached >= 3 && reached < 4 else 0
			}
			if reached >= 1 && back == 0 do tag(ui, L1_AT + {0.3, 0.9, 3.0}, "L1: no", "", MISS, 1, 7)
			if reached >= 2 && back == 0 do tag(ui, L2_AT + {0, 0.9, -1.4}, "L2: no", "", MISS, 1, 8)
			if reached >= 3 && back == 0 do tag(ui, SLC_AT + {0.4, 0.9, 1.2}, "system cache: no", "", MISS, 1, 9)
			if m.p > 0.84 do probe(slot, REGISTER, clamp(fly(0.85, 0.99, m), 0.01, 0.99))
		}
		tag(
			ui,
			cell + {0, 0.9, 0},
			fmt.tprintf("numbers[%d]", read.index),
			fmt.tprintf("page %d, line %d", read.page, read.line),
			YOURS,
			1,
			4,
		)
	}
}

// 1 while `p` is between the two, with short fades.
between :: proc(p, from, to: f32) -> f32 {
	return clamp(min(p - from, to - p) / 0.03, 0, 1)
}

PAGE_TABLE :: [3]f32{5.83, 0.84, -5.35}

// Here the grid is the program's 1 GB of addresses, set apart from the RAM chips. A row stands
// for many pages, and so does each patch of RAM it gets.
first_touch :: proc(ui: ^dui.UI, light: ^Light, m: Moment) {
	PAGES :: 65_536
	attached: f32
	switch m.index {
	case 1:
		attached = fly(0.1, 0.95, m)
	case 2, 3:
		attached = 1
	}
	light.apart = appear(m, 0, 0.2)
	light.open = 1 - m.leaving
	here := light.apart * light.open
	label_fade = light.open
	rows := int(attached * RAM_ROWS)
	for row in 0 ..< RAM_ROWS {
		light.row_color[row] = 0x6f9bff if row < rows else 0x59628a
		if row >= rows do light.row_alpha[row] = 0.8
		if m.index == 1 && row == rows - 1 do light.row_color[row] = MISS
	}
	if m.index == 2 {
		sweep := int(fly(0, 0.45, m) * RAM_ROWS)
		if sweep < RAM_ROWS do light.row_color[sweep] = HIT
	}

	// Where in RAM each row's memory came from: anywhere.
	ram_spot :: proc(row: int) -> [3]f32 {
		return {3.0 + 0.52 * f32(row * 7 % 12), 0.8, -4.2 + 0.4 * f32(row * 11 % 24)}
	}
	for row in 0 ..< rows {
		newest := m.index == 1 && row == rows - 1
		box(ram_spot(row), {0.42, 0.08, 0.3}, MISS if newest else 0x6f9bff, here, 0.8)
	}
	if m.index == 1 && rows > 0 && rows < RAM_ROWS {
		from := cell_at(0, rows - 1) + {APART, 0, 0}
		travel := clamp(f32(math.mod(attached * RAM_ROWS, 1)), 0.01, 0.99)
		route({from, PAGE_TABLE, ram_spot(rows - 1)}, travel, MISS)
	}

	box(PAGE_TABLE, {5.6, 0.12, 0.4}, TLB_COLOR, here, 0.6 if m.index == 1 else 0.2)
	tag(ui, PAGE_TABLE + {0, 0.2, -0.5}, "page table", "", TLB_COLOR, appear(m, 0, 2.4), 42)

	tag(
		ui,
		cell_at(8, 23) + {APART, 0.6, 1.2},
		"your 1 GB of addresses",
		"bright = has RAM behind it",
		0x8fb2ff,
		appear(m, 0, 2.1),
		40,
	)
	tag(ui, {5.8, 0.9, 6.0}, "RAM chips", "handed out in pieces", MISS, appear(m, 0, 1.8), 41)

	count := int(attached * PAGES)
	faults := count if m.index == 1 else PAGES if m.index > 1 else 0
	hud_panel(
		ui,
		{fmt.tprintf("pages with RAM %6d", count), fmt.tprintf("page faults    %6d", faults)},
		MISS if m.index == 1 else HIT,
	)
}

levels :: proc(ui: ^dui.UI, light: ^Light, m: Moment) {
	switch m.index {
	case 0:
		HOP :: 1.3
		hop := int(m.u / HOP)
		for past in 0 ..= min(hop, len(SPOTS) - 1) {
			cell := cell_at(SPOTS[past].x, SPOTS[past].y)
			box(cell + {0, 0.06, 0}, {0.38, 0.3, 0.38}, YOURS, 1, 1 if past == hop else 0.2)
			if past == 0 do continue
			from := cell_at(SPOTS[past - 1].x, SPOTS[past - 1].y)
			for dot in 1 ..< 12 do box(arc(from, cell, f32(dot) / 12, 0.9), 0.09, YOURS, 0.8, 1)
		}
		last := SPOTS[hop % len(SPOTS)]
		ping(REGISTER, cell_at(last.x, last.y), m.u, HOP)
		tag(
			ui,
			cell_at(last.x, last.y) + {0, 1.0, 0},
			"next: read here",
			"",
			YOURS,
			appear(m, 0, 1),
			8,
		)
	case 1:
		light.l1 = 0.8
		ping(REGISTER, L1_AT, m.u, 0.35)
	case 2:
		light.l2 = 0.8
		ping(REGISTER, L2_AT, m.u, 0.9)
	case 3:
		spot := SPOTS[int(m.u / 2.4) % len(SPOTS)]
		cell := cell_at(spot.x, spot.y)
		halo(cell, 0.8, MISS, 0.9)
		box(cell + {0, 0.06, 0}, {0.38, 0.3, 0.38}, MISS, 1, 0.7)
		ping(REGISTER, cell, m.u, 2.4)
	}
	if m.index >= 1 do tag(ui, L1_AT + {0, 0.9, 0}, "L1", "0.9 ns", L1_COLOR, appear(m, 1), 6)
	if m.index >= 2 do tag(ui, L2_AT + {0, 0.9, -2.6}, "L2", "8 ns", L2_COLOR, appear(m, 2), 7)
	if m.index >= 3 do tag(ui, cell_at(8, 3) + {0, 0.9, 0}, "RAM", "118 ns", MISS, appear(m, 3), 8)
}

line_step :: proc(ui: ^dui.UI, m: Moment) {
	every := 1
	if m.index == 2 do every = 8
	if m.index == 3 do every = 32

	used: bit_set[0 ..< 32]
	if m.index >= 1 {
		reached := int(fly(0.05, 0.7, m) * 31)
		for value := 0; value <= reached; value += every do used += {value}
	}

	at, out := hold_line(m, used)
	// Once it has been explained, lines keep arriving in L1.
	wait: f64 = 3.2 if m.index == 0 else 0
	if m.u > wait {
		arriving := f32(math.mod((m.u - wait) / 1.3, 1))
		col := int((m.u - wait) / 1.3) % 16
		cache_line(
			arc(cell_at(col, PAGE0_ROW), l1_slot(int((m.u - wait) / 1.3) % 5), arriving, 1.8),
			open = min(arriving * 3, 1),
			alpha = 1 - m.leaving,
		)
	}

	shown := clamp((out - 0.75) * 4, 0, 1)
	tag(ui, at + {0, 1.1, 0}, "one line, enlarged", "128 bytes, 32 numbers", LINE_COLOR, shown, 9)
	for value in ([2]int{0, 31}) {
		below := value_at(at, value, LINE_LENGTH * 5, 1) + {0, -2.1, 0}
		tag(ui, below, fmt.tprintf("[%d]", value), "", LINE_COLOR, shown, 30 + value)
	}
	if m.index >= 1 {
		count := 32 / every
		hud_panel(
			ui,
			{fmt.tprintf("step           %2d", every), fmt.tprintf("used per line  %2d", count)},
			HIT if count > 1 else MISS,
		)
	}
}

order :: proc(ui: ^dui.UI, m: Moment) {
	shuffled := m.index >= 3
	every := 0.14 if shuffled else 0.9
	took := every * (28 if shuffled else 1.4)
	// The finished picture stays while the time is printed.
	u := m.u if m.index == 1 || m.index == 3 else 100
	if m.index == 0 do u = 0
	count := 48 if shuffled else 7

	fetched, waiting := 0, 0
	taken: [20 * 16]bool
	seed: u32 = 12345
	for jump in 0 ..< count {
		scattered: int
		for {
			seed ~= seed << 13
			seed ~= seed >> 17
			seed ~= seed << 5
			scattered = int(seed % len(taken))
			if !taken[scattered] do break
		}
		taken[scattered] = true
		travel := f32(clamp((u - every * f64(jump)) / took, 0, 1))
		if travel <= 0 do continue
		fetched += 1
		if travel < 1 do waiting += 1
		spot := [2]int{scattered % 16, 3 + scattered / 16} if shuffled else {jump, PAGE0_ROW}
		cell := cell_at(spot.x, spot.y)
		color: u32 = MISS if shuffled else HIT
		box(cell + {0, 0.06, 0}, {0.38, 0.3, 0.38}, color, 1, 0.7)
		used: bit_set[0 ..< 32]
		if shuffled {
			used = {jump * 11 % 32}
		} else {
			for value in 0 ..< 32 do used += {value}
		}
		if travel < 1 || jump >= count - 5 {
			cache_line(
				arc(cell, l1_slot(jump % 5), travel, 2.6),
				used,
				HIT if !shuffled else YOURS,
				open = min(travel * 3, 1),
			)
		}
	}
	reads := fetched if shuffled else fetched * 32
	hud_panel(
		ui,
		{
			"order[]: 21904417, 835026 ..." if shuffled else "order[]: 0, 1, 2, 3 ...",
			fmt.tprintf("lines fetched %3d", fetched),
			fmt.tprintf("numbers used  %3d", reads),
			fmt.tprintf("on the way    %3d", waiting),
		},
		MISS if shuffled else HIT,
	)
}

// Made one by one, a particle takes 48 bytes: 12 of the 32 slots, 8 used by it.
particles :: proc(ui: ^dui.UI, m: Moment) {
	listed := m.index == 2 || m.index == 3
	shuffled := m.index == 3
	stride, shown := 8, 4
	if listed do stride, shown = 12, 3

	used: bit_set[0 ..< 32]
	next := 0
	switch m.index {
	case 1, 2:
		next = min(int(fly(0.1, 0.85, m) * f32(shown)), shown - 1)
		for particle in 0 ..= next {
			for value in 0 ..< 8 do used += {particle * stride + value}
		}
	case 3:
		jump := int(m.u / 0.8)
		next = jump * 2 % shown
		for value in 0 ..< 8 do used += {next * stride + value}
		spot := SPOTS[jump % len(SPOTS)]
		cell := cell_at(spot.x, spot.y)
		box(cell + {0, 0.06, 0}, {0.38, 0.3, 0.38}, MISS, 1, 0.8)
		halo(cell, 0.8, MISS, 0.9)
		travel := f32(math.mod(m.u / 0.8, 1))
		probe(cell, HELD, clamp(travel, 0.01, 0.99), LINE_COLOR)
	case 4:
		for value in 0 ..< 32 do used += {value}
	}
	at, out := hold_line(m, used, groups = !listed)
	visible := clamp((out - 0.75) * 4, 0, 1)
	for particle in 0 ..< shown {
		pos := value_at(at, particle * stride + 4, LINE_LENGTH * 5, 1)
		name := "other" if shuffled else fmt.tprintf("p%d", particle)
		if shuffled && particle == next do name = "next"
		tag(ui, pos + {0, 0.9, 0}, name, "", LINE_COLOR, visible, 10 + particle)
	}
	if listed {
		for entry in 0 ..< 3 {
			slot := HELD + {-2.4 + 2.4 * f32(entry), 2.6, -2.6}
			box(slot, {0.9, 0.35, 0.5}, TLB_COLOR, visible, 0.5)
			// In order each entry points into this line. Shuffled, anywhere.
			spot := SPOTS[(entry * 3 + 1) % len(SPOTS)]
			to :=
				cell_at(spot.x, spot.y) if shuffled else value_at(at, entry * stride + 4, LINE_LENGTH * 5, 1)
			for dot in 1 ..< 12 {
				box(slot + (to - slot) * (f32(dot) / 12), 0.08, TLB_COLOR, 0.85 * visible, 1)
			}
		}
		tag(ui, HELD + {-4.6, 2.6, -2.6}, "pointers", "", TLB_COLOR, visible, 15)
	}
	if m.index == 4 {
		hud_panel(
			ui,
			{
				"L1 read          0.9 ns",
				"L2 read            8 ns",
				"RAM read         118 ns",
				"shuffled sum  7x slower",
				"first touch  10x slower",
			},
			HIT,
		)
	}
}

scene :: proc(ui: ^dui.UI, t: f64) {
	phase_idx, index: int
	start: f64
	for phase_idx < len(PHASES) - 1 && t >= start + PHASES[phase_idx].seconds {
		start += PHASES[phase_idx].seconds
		phase_idx += 1
		index = index + 1 if PHASES[phase_idx].step == PHASES[phase_idx - 1].step else 0
	}
	phase := PHASES[phase_idx]
	m := Moment{index, t - start, f32(clamp((t - start) / phase.seconds, 0, 1)), 0}
	if phase_idx + 1 < len(PHASES) && PHASES[phase_idx + 1].step != phase.step {
		m.leaving = video.ramp(t, start + phase.seconds - 1.2, 1.2, dui.EASE_IN_OUT)
	}

	step_start := start
	for back := phase_idx - 1; back >= 0 && PHASES[back].step == phase.step; back -= 1 {
		step_start -= PHASES[back].seconds
	}
	view := SHOTS[phase.shot]
	veil: f32
	if phase_idx > 0 {
		previous := PHASES[phase_idx - 1].shot
		crossed := (previous == .Bank) != (phase.shot == .Bank)
		from := SHOTS[previous]
		if crossed {
			// Arrive close, then pull back: from the chip, or from inside it.
			from =
				CHIP if previous == .Bank else {view.target + (view.eye - view.target) * 0.45, view.target}
			veil = 1 - video.ramp(t, start, 0.25, dui.EASE_IN_OUT)
		}
		move := video.ramp(t, start, 2.2, dui.EASE_IN_OUT)
		view.eye = from.eye + (view.eye - from.eye) * move
		view.target = from.target + (view.target - from.target) * move
	} else {
		view.eye = view.target + (view.eye - view.target) * (1.14 - 0.14 * m.p)
	}
	label_fade = 1
	if phase_idx + 1 < len(PHASES) &&
	   (PHASES[phase_idx + 1].shot == .Bank) != (phase.shot == .Bank) {
		label_fade = 1 - video.ramp(t, start + phase.seconds - 1.2, 0.4, dui.EASE_IN_OUT)
		dive := video.ramp(t, start + phase.seconds - 0.9, 0.9, dui.EASE_IN_OUT)
		into := CHIP
		if phase.shot == .Bank do into = {view.target + (view.eye - view.target) * 0.45, view.target}
		view.eye += (into.eye - view.eye) * dive
		view.target += (into.target - view.target) * dive
		veil = max(veil, video.ramp(t, start + phase.seconds - 0.25, 0.25, dui.EASE_IN_OUT))
	}

	clear(&stage.solid)
	clear(&stage.clear_ones)
	reach := linalg.length(view.eye - view.target)
	camera_set(view.eye + {f32(math.sin(t * 0.35)) * 0.025 * reach, 0, 0}, view.target)

	light: Light
	if phase.step > .Dram do light.open = 1
	if phase.step == .Levels && m.index == 0 do light.open = video.ramp(m.u, 0, 0.8, dui.EASE_IN_OUT)
	if phase.step == .Translate {
		light.open = appear(m, 0, 0.8)
		for row in TABLE_ROWS ..< RAM_ROWS do light.row_color[row] = 0x222a44
		for row in 0 ..< 8 {
			light.row_color[PAGE0_ROW + row] = 0x5a82d8
			light.row_color[PAGE1_ROW + row] = 0xa89038
		}
	}

	if dui.box(ui, {width = dui.grow(), height = dui.grow()}) {
		dui.gpu_box(ui, {width = dui.grow(), height = dui.grow()}, stage_prepare, &stage)

		switch phase.step {
		case .Machine:
			tour(ui, &light, m)
		case .Dram:
			dram_bank(ui, m)
		case .Translate:
			translate(ui, &light, m)
		case .First_Touch:
			first_touch(ui, &light, m)
		case .Levels:
			levels(ui, &light, m)
		case .Line:
			line_step(ui, m)
		case .Order:
			order(ui, m)
		case .Particles:
			particles(ui, m)
		}
		machine(light)
		if phase.step > .Dram && phase.step != .First_Touch {
			tag(
				ui,
				cell_at(7, 23) + {0, 0.2, 3.0},
				"a tiny piece of RAM",
				"1 square = 128 bytes",
				0x5b6a8c,
				light.open,
				50,
			)
		}
		if veil > 0 {
			dark := dui.Box {
				position = .Absolute,
				offset   = {PANEL, 0},
				width    = dui.fixed(1920 - PANEL),
				height   = dui.fixed(1080),
				fill     = {7, 8, 14, u8(255 * veil)},
			}
			if dui.box(ui, dark) {}
		}
		code_panel(ui, phase)
		// The next chapter's panel fades through its colour instead of cutting.
		arrived: f32 = video.ramp(t, step_start, 0.35, dui.EASE_IN_OUT) if step_start > 0 else 1
		closing: f32
		if m.leaving > 0 do closing = video.ramp(t, start + phase.seconds - 0.25, 0.25, dui.EASE_IN_OUT)
		hidden := max(1 - arrived, closing)
		if hidden > 0 {
			cover := dui.Box {
				position = .Absolute,
				width    = dui.fixed(PANEL),
				height   = dui.fixed(1080),
				fill     = {9, 11, 22, u8(255 * hidden)},
			}
			if dui.box(ui, cover) {}
		}

		honest := dui.Box {
			position = .Absolute,
			offset   = {PANEL + 24, 22},
			padding  = dui.pad(12, 6),
			radius   = 8,
			fill     = {6, 8, 18, 220},
		}
		if dui.box(ui, honest) {
			dui.text(
				ui,
				"diagram: not to scale, layout simplified",
				{size = 19, color = dui.rgb(0x95a0c8)},
			)
		}

		note := dui.Box {
			position = .Absolute,
			pivot    = {0.5, 1},
			offset   = {PANEL + (1920 - PANEL) / 2, 1044},
			width    = dui.fixed(1040),
			align    = .Center,
		}
		if dui.column(ui, note) {
			if dui.box(
				ui,
				{
					padding = dui.pad(26, 14),
					radius = 14,
					fill = {6, 8, 18, 235},
					width = dui.fit(0, 1040),
				},
			) {
				dui.text(ui, phase.note, {size = 30, color = dui.rgb(0xeef1ff), line_height = 42})
			}
		}
	}
}

// The lines between //+show and //-show.
shown_code :: proc(source: string) -> []string {
	_, _, rest := strings.partition(source, "//+show\n")
	body, _, _ := strings.partition(rest, "//-show")
	lines := strings.split_lines(strings.trim_right_space(body))
	indented := strings.has_prefix(body, "\t")
	for &line in lines {
		if indented do line = strings.trim_prefix(line, "\t")
		line, _ = strings.replace_all(line, "\t", "    ")
	}
	return lines
}

// `say` prints each phase's seconds and narration. Otherwise: the folder with each program's
// output as name.txt, the MP4 to write, and optionally a file with each phase's seconds.
main :: proc() {
	if len(os.args) == 2 && os.args[1] == "say" {
		for phase in PHASES do fmt.printfln("%v\t%s", phase.seconds, phase.say)
		return
	}
	if len(os.args) < 3 {
		fmt.eprintln("usage: memory say | memory outputs-folder out.mp4 [lengths]")
		os.exit(1)
	}
	if len(os.args) > 3 {
		data, error := os.read_entire_file(os.args[3], context.allocator)
		lines := strings.split_lines(strings.trim_space(string(data)))
		if error != nil || len(lines) != len(PHASES) {
			fmt.eprintln("memory: need one length per phase in", os.args[3])
			os.exit(1)
		}
		for line, line_idx in lines do PHASES[line_idx].seconds = strconv.parse_f64(line) or_else 0
	} else {
		// No voice yet: leave the time it would take to say it.
		for &phase in PHASES do phase.seconds = max(phase.seconds, f64(len(phase.say)) / 15 + 0.5)
	}

	for info, step in STEPS {
		codes[step] = shown_code(info.source)
		if info.program == "" do continue

		path := fmt.tprintf("%s/%s.txt", os.args[1], info.program)
		data, error := os.read_entire_file(path, context.allocator)
		if error != nil {
			fmt.eprintln("memory: can't read", path)
			os.exit(1)
		}
		outputs[step] = strings.split_lines(strings.trim_right_space(string(data)))
	}

	seconds: f64
	for phase in PHASES do seconds += phase.seconds
	if !video.render({fps = FPS, seconds = seconds, out = os.args[2]}, scene) do os.exit(1)
}
