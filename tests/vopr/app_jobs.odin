package vopr

import dui "../../dui"
import "core:fmt"
import "core:slice"
import "core:strings"

// Rows that each start work on another thread. Its news comes late, in any order and after the row
// has cancelled, started anew, moved or gone: it reaches the row that still waits for it, or none.
JOBS := Scenario {
	name = "jobs",
	size = {440, 360},
	slack = PIXEL,
	weights = #partial{
		.Wait = 1,
		.Move = 2,
		.Press = 4,
		.Click = 9,
		.Key = 3,
		.Wheel = 2,
		.Resize = 1,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 3,
		.App = 12,
	},
	app = jobs_app,
	create = proc(config: Config) -> rawptr {
		return new_clone(jobs_create())
	},
	model = proc(run: ^Run) -> rawptr {
		return new_clone(Jobs_Model{state = jobs_create()})
	},
	predict = jobs_predict,
	apply = jobs_apply,
	check = jobs_check,
	minimums = {
		{"started", 30},
		{"stopped", 51},
		{"removed", 24},
		{"rows added", 6},
		{"turned around", 8},
		{"news taken", 16},
		{"news nobody waits for", 19},
		{"all done at once", 2},
		{"pressed as news came", 6},
		{"pressed as news took it away", 1},
	},
}

JOBS_MAX_ROWS :: 12

Job_Status :: enum u8 {
	Idle,
	Running,
	Done,
	Failed,
}

Job_Row :: struct {
	id:      int,
	// The work it waits for; 0 for none.
	job:     int,
	status:  Job_Status,
	percent: int,
	result:  int,
}

Job_News :: struct {
	job:     int,
	status:  Job_Status,
	percent: int,
}

// Where the app takes the news in: before the frame as Config.poll does, or while it builds.
Jobs_Intake :: enum u8 {
	Poll,
	Build_Start,
	Build_Middle,
}

Jobs_State :: struct {
	rows:     [dynamic]Job_Row,
	last_row: int,
	last_job: int,
	inbox:    [dynamic]Job_News,
	intake:   Jobs_Intake,
}

Job_Work :: struct {
	id:      int,
	row:     int,
	percent: int,
}

Jobs_Model :: struct {
	using state: Jobs_State,
	// Every job a thread still works on, also for rows that no longer want it.
	working:     [dynamic]Job_Work,
	news:        [dynamic]Job_News,
	news_row:    int,
	turn:        bool,
	// A row's button, pressed by assistive technology in the frame the news comes in.
	press:       dui.Id,
}

JOB_BUTTONS := [Job_Status]string {
	.Idle    = "Start",
	.Running = "Stop",
	.Done    = "Again",
	.Failed  = "Retry",
}

jobs_create :: proc() -> Jobs_State {
	state: Jobs_State
	for id in 1 ..= 6 do append(&state.rows, Job_Row{id = id})
	state.last_row = 6
	return state
}

// What a job works out, so a result says which one it came from.
job_result :: proc(job: int) -> int {
	return job * 37 + 5
}

jobs_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Jobs_State)(data)
	if state.intake == .Build_Start do jobs_take(state)
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Start all").clicked {
				for &row in state.rows {
					if row.status != .Running do job_start(state, &row)
				}
			}
			if dui.button(ui, "Stop all").clicked {
				for &row in state.rows {
					if row.status == .Running do job_stop(&row)
				}
			}
		}
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow(), gap = 6}) {
			removed := 0
			for &row, i in state.rows {
				if i == 2 do jobs_take_middle(ui, state)
				box := dui.Box {
					key     = u64(row.id),
					width   = dui.grow(),
					height  = dui.fixed(44),
					gap     = 8,
					padding = dui.all(6),
					dir     = .Row,
				}
				if row.id % 2 == 0 {
					if dui.memo(ui, job_row_hash(row), box) {
						if job_row(ui, state, &row) do removed = row.id
					}
				} else if dui.row(ui, box) {
					if job_row(ui, state, &row) do removed = row.id
				}
			}
			jobs_take_middle(ui, state)
			if removed > 0 do job_row_remove(state, removed)
		}
	}
}

jobs_take_middle :: proc(ui: ^dui.UI, state: ^Jobs_State) {
	if state.intake != .Build_Middle || len(state.inbox) == 0 do return

	// What is above is built already, so the frame starts over.
	jobs_take(state)
	ui.dirty = true
}

job_row_hash :: proc(row: Job_Row) -> u64 {
	hash := dui.mix(u64(row.job), u64(row.status))
	return dui.mix(hash ~ u64(row.percent), u64(row.result))
}

job_row :: proc(ui: ^dui.UI, state: ^Jobs_State, row: ^Job_Row) -> bool {
	name := fmt.tprintf("%s %d", JOB_BUTTONS[row.status], row.id)
	// Lights up under the pointer, which no hash says.
	lit := dui.Text_Options {
		width    = dui.grow(),
		nowrap   = true,
		ellipsis = true,
	}
	if dui.here(ui).hovered do lit.color = {200, 40, 40, 255}
	if row.status == .Running {
		if dui.button(ui, name).clicked do job_stop(row)
		dui.progress(ui, f32(row.percent) / 100, fmt.tprintf("Progress %d", row.id))
	} else {
		if dui.button(ui, name).clicked do job_start(state, row)
		if row.status == .Done do dui.text(ui, fmt.tprintf("Row %d got %d", row.id, row.result), lit)
	}
	return dui.button(ui, fmt.tprintf("Remove %d", row.id)).clicked
}

job_start :: proc(state: ^Jobs_State, row: ^Job_Row) {
	state.last_job += 1
	row^ = {
		id     = row.id,
		job    = state.last_job,
		status = .Running,
	}
}

job_stop :: proc(row: ^Job_Row) {
	row^ = {
		id = row.id,
	}
}

job_row_remove :: proc(state: ^Jobs_State, id: int) {
	for row, i in state.rows {
		if row.id != id do continue

		ordered_remove(&state.rows, i)
		return
	}
}

jobs_take :: proc(state: ^Jobs_State) {
	for news in state.inbox {
		for &row in state.rows {
			if row.job != news.job do continue

			row.status = news.status
			row.percent = news.percent
			if news.status == .Done do row.result = job_result(news.job)
			if news.status != .Running do row.job = 0
		}
	}
	clear(&state.inbox)
}

jobs_apply :: proc(run: ^Run, world: ^World, action: Action) {
	model := (^Jobs_Model)(run.model)
	state := (^Jobs_State)(world.state)
	if model.turn do slice.reverse(state.rows[:])
	if len(state.rows) < len(model.rows) {
		state.last_row += 1
		inject_at(&state.rows, 0, Job_Row{id = state.last_row})
	}
	append(&state.inbox, ..model.news[:])
	state.intake = model.intake
	if state.intake == .Poll do jobs_take(state)
	if model.press != 0 do dui.input_a11y(&world.harness.ui, model.press, .Press)
}

jobs_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Jobs_Model)(run.model)
	if effect.has_click do jobs_click(run, model, effect.clicks.label)
	if action.kind != .App do return

	clear(&model.news)
	model.turn = action.value % 16 == 0
	model.press = 0
	model.intake = Jobs_Intake(action.value / 16 % len(Jobs_Intake))
	which := action.value / 64
	if model.turn {
		slice.reverse(model.rows[:])
		count(run, "turned around")
	}
	if action.value % 16 == 1 && len(model.rows) < JOBS_MAX_ROWS {
		model.last_row += 1
		inject_at(&model.rows, 0, Job_Row{id = model.last_row})
		count(run, "rows added")
	}
	if len(model.working) == 0 do return

	place := which % len(model.working)
	switch action.value % 16 {
	case 2 ..< 6:
		job := &model.working[place]
		job.percent = min(job.percent + 5 + which % 40, 100)
		job_tell(run, model, job^, .Running)
	case 6 ..< 11:
		job_tell(run, model, model.working[place], .Done)
		ordered_remove(&model.working, place)
	case 11, 12:
		job_tell(run, model, model.working[place], .Failed)
		ordered_remove(&model.working, place)
	case 13:
		#reverse for job in model.working do job_tell(run, model, job, .Done)
		clear(&model.working)
		count(run, "all done at once")
	}
	if len(model.news) == 0 || model.intake != .Poll || which % 3 != 0 do return

	// Often the very button the news is about.
	node, ok := node_find(fast(run), .Button, fmt.tprintf("Stop %d", model.news_row))
	if !ok || which % 2 == 0 do node, ok = target_pick_at(run, which, .Button)
	if !ok || .Disabled in node.states do return

	model.press = node.id
	count(run, "pressed as news came")
	// A button that the news has turned into another is gone, and so is the press.
	if !job_button_stays(model, node.label) {
		count(run, "pressed as news took it away")
		return
	}
	jobs_click(run, model, node.label)
}

job_tell :: proc(run: ^Run, model: ^Jobs_Model, job: Job_Work, status: Job_Status) {
	append(&model.news, Job_News{job = job.id, status = status, percent = job.percent})
	model.news_row = job.row
	for &row in model.rows {
		if row.id != job.row || row.job != job.id do continue

		row.status = status
		row.percent = job.percent
		if status == .Done do row.result = job_result(job.id)
		if status != .Running do row.job = 0
		count(run, "news taken")
		return
	}
	count(run, "news nobody waits for")
}

job_button_stays :: proc(model: ^Jobs_Model, label: string) -> bool {
	verb, _, _ := strings.partition(label, " ")
	running := verb == "Stop"
	if !running && verb != "Start" && verb != "Again" && verb != "Retry" do return true

	id := card_of(label)
	if id == 0 do return true

	for row in model.rows {
		if row.id == id do return (row.status == .Running) == running
	}
	return false
}

// The nth control with this role that shows on screen.
target_pick_at :: proc(run: ^Run, value: int, role: dui.Role) -> (dui.A11y_Node, bool) {
	nodes := make([dynamic]dui.A11y_Node, context.temp_allocator)
	for node in fast(run).harness.out.a11y {
		if node.role == role && node.clickable && node_shown(node) do append(&nodes, node)
	}
	if len(nodes) == 0 do return {}, false
	return nodes[value % len(nodes)], true
}

jobs_click :: proc(run: ^Run, model: ^Jobs_Model, label: string) {
	switch label {
	case "Start all":
		for &row in model.rows {
			if row.status != .Running do job_model_start(run, model, &row)
		}
		return
	case "Stop all":
		for &row in model.rows {
			if row.status == .Running do job_stop(&row)
		}
		count(run, "stopped")
		return
	}

	id := card_of(label)
	verb, _, _ := strings.partition(label, " ")
	if verb == "Remove" {
		job_row_remove(model, id)
		count(run, "removed")
		return
	}
	for &row in model.rows {
		if row.id != id do continue

		switch verb {
		case "Start", "Again", "Retry":
			job_model_start(run, model, &row)
		case "Stop":
			job_stop(&row)
			count(run, "stopped")
		}
	}
}

job_model_start :: proc(run: ^Run, model: ^Jobs_Model, row: ^Job_Row) {
	job_start(model, row)
	append(&model.working, Job_Work{id = row.job, row = row.id})
	count(run, "started")
}

jobs_check :: proc(run: ^Run, world: ^World) {
	model := (^Jobs_Model)(run.model)
	state := (^Jobs_State)(world.state)
	RULE :: "news reaches the row that waits for it"
	check(
		run,
		len(state.rows) == len(model.rows),
		RULE,
		"%d rows, not %d",
		len(state.rows),
		len(model.rows),
	)
	if run.failed do return

	for row, i in state.rows {
		check(run, row == model.rows[i], RULE, "row %d is %v, not %v", i, row, model.rows[i])
	}
	if run.failed do return

	bars, buttons := 0, 0
	for node in world.harness.out.a11y {
		id := card_of(node.label)
		if id == 0 do continue

		row: Job_Row
		for wanted in model.rows {
			if wanted.id == id do row = wanted
		}
		#partial switch node.role {
		case .Progress_Bar:
			bars += 1
			right := row.status == .Running && near(f32(node.num * 100), f32(row.percent), 0.01)
			check(
				run,
				right,
				"a row shows how far its own work is",
				"row %d at %v, not %v",
				id,
				node.num,
				row,
			)
		case .Button:
			if strings.has_prefix(node.label, "Remove") do continue
			buttons += 1
			wanted := fmt.tprintf("%s %d", JOB_BUTTONS[row.status], id)
			check(
				run,
				node.label == wanted,
				"a row's button does what it says",
				"%q, not %q",
				node.label,
				wanted,
			)
		}
	}
	if !world.slow do return

	running := 0
	for row in model.rows {
		if row.status == .Running do running += 1
	}
	check(
		run,
		bars == running,
		"a row shows how far its own work is",
		"%d bars for %d rows",
		bars,
		running,
	)
	check(
		run,
		buttons == len(model.rows),
		"a row's button does what it says",
		"%d buttons for %d rows",
		buttons,
		len(model.rows),
	)
}
