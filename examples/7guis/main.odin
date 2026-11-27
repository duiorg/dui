package sevenguis

import "core:strings"
import "libs:dui"

TASKS := [?]string{"Counter", "Temperature Converter", "Flight Booker", "Timer", "CRUD", "Circle Drawer", "Cells"}

State :: struct {
	task:        int,
	counter:     Counter,
	temperature: Temperature,
	flight:      Flight,
	timer:       Timer,
	crud:        Crud,
	circles:     Circles,
	cells:       Cells,
}

state_init :: proc(s: ^State) {
	flight_init(&s.flight)
	s.timer.duration = 10
	s.circles.hover, s.circles.target = -1, -1
	s.crud.selected = -1
	for name in ([?][2]string{{"Hans", "Emil"}, {"Max", "Mustermann"}, {"Roman", "Tisch"}}) {
		append(&s.crud.people, Person{strings.clone(name[0]), strings.clone(name[1])})
	}
}

app :: proc(ui: ^dui.Context, s: ^State) {
	if dui.row(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(
			ui,
			{width = dui.fixed(220), height = dui.grow(), padding = dui.all(12), gap = 12, fill = MUTED},
		) {
			dui.text(ui, "7GUIs", {size = 18, weight = .Bold})
			if dui.listbox(ui, &s.task, {label = "Tasks", height = dui.grow()}) {
				for task in TASKS do dui.option(ui, task)
			}
		}
		if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(28), gap = 20}) {
			dui.heading(ui, TASKS[s.task], 22)
			switch s.task {
			case 0:
				counter(ui, &s.counter)
			case 1:
				temperature(ui, &s.temperature)
			case 2:
				flight(ui, &s.flight)
			case 3:
				timer(ui, &s.timer)
			case 4:
				crud(ui, &s.crud)
			case 5:
				circles(ui, &s.circles)
			case 6:
				cells(ui, &s.cells)
			}
		}
	}
}

BG :: dui.Color{0xff, 0xff, 0xff, 255}
BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
FG :: dui.Color{0x09, 0x09, 0x0b, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
RING :: dui.Color{0x3b, 0x82, 0xf6, 255}
