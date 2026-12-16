extends RefCounted

const Career = preload("res://race/career.gd")
const Grid = preload("res://race/race_grid.gd")

func build(ui) -> void:
	var meeting = ui.race.weekend
	var club = meeting.career
	match club.stage:
		Career.Stage.READY:
			ui.add_button("Start qualifying     /     £%d" % meeting.owner.WEEKEND, ui.enter_club)
		Career.Stage.QUALIFYING:
			ui.add_button("Resume qualifying", ui.enter_club)
		Career.Stage.FINAL:
			ui.add_button("Start final     /     P%d" % club.position(), ui.enter_club)
		Career.Stage.FINISHED:
			ui.add_button("New meeting", ui.new_meeting)
	if club.stage != Career.Stage.FINISHED:
		ui.add_button("Practice", ui.open_practice)
	if club.stage == Career.Stage.READY:
		for key in ["laps", "level"]:
			var button = ui.add_button("", adjust.bind(key, 1, ui))
			button.gui_input.connect(ui.field_input.bind(button, key))
		refresh(ui)
	ui.add_button("Garage", ui.workshop.open.bind(ui))
	ui.add_button("Team finances", ui.workshop.open.bind(ui, true))
	ui.add_button("Main menu", ui.open_title)
	for row in ui.rows:
		row.custom_minimum_size.y = 41

func adjust(key: String, direction: int, ui) -> void:
	ui.entry_error = ui.race.weekend.career_change(key, direction)
	refresh(ui)
	ui.queue_redraw()

func refresh(ui) -> void:
	var club = ui.race.weekend.career
	ui.rows[2].text = "Final length           ‹    %d laps    ›" % club.laps
	ui.rows[3].text = "Difficulty                 ‹    %s    ›" % ui.Sprint.DIFFICULTIES[club.level]

func draw(ui) -> void:
	var rd = ui.race_day
	var meeting = ui.race.weekend
	var club = meeting.career
	var finished: bool = club.stage == Career.Stage.FINISHED
	var qualified: bool = club.stage >= Career.Stage.FINAL
	ui.draw_rect(Rect2(0,0,554,720), rd.NAVY)
	ui.draw_rect(Rect2(554,0,6,720), rd.ORANGE)
	ui.draw_texture_rect(rd.LIGHT_CREST, Rect2(50,28,113,52), false)
	ui.word(Vector2(185,61), "CAREER     /     PADDOCK", 17, ui.ORANGE)
	ui.word(Vector2(48,139), "Larkhall", 55, ui.PAPER, ui.logo)
	ui.word(Vector2(54,173), "BAMBINO CLUB MEETING    /    TRACK A", 15, rd.PALE)
	for i in 2:
		var x := 54+i*237
		var done: bool = qualified if i == 0 else finished
		var current: bool = qualified == bool(i) and not finished
		var tint: Color = Color("56d8ad") if done else (ui.ORANGE if current else rd.PALE)
		ui.draw_rect(Rect2(x,195,207,4), tint if done or current else Color("32566a"))
		var label: String = "01   Qualifying" if i == 0 else "02   Final"
		var info: String = "2 laps" if i == 0 else "%d laps" % club.laps
		ui.word(Vector2(x,224), label, 16, tint)
		ui.draw_string(ui.bold,Vector2(x+125,224),"Done" if done else info,HORIZONTAL_ALIGNMENT_RIGHT,82,15,tint)
	ui.draw_rect(Rect2(602,38,635,57), rd.NAVY)
	ui.draw_rect(Rect2(602,38,6,57), rd.ORANGE)
	ui.word(Vector2(626,73), "#%d    /    %s" % [ui.race.driver.number, ui.race.driver.driver_name.to_upper()], 18, ui.PAPER)
	ui.draw_string(ui.bold, Vector2(986,74), "£%d" % meeting.owner.data.cash, HORIZONTAL_ALIGNMENT_RIGHT, 226, 23, ui.PAPER)
	ui.workshop.draw_condition(ui, meeting.owner)
	var status := "£%d covers qualifying and the final." % meeting.owner.WEEKEND
	if club.stage == Career.Stage.QUALIFYING:
		status = "Entry paid. Your fastest lap sets the grid."
	elif qualified:
		status = "Finished P%d" % club.position() if finished else "Starting P%d" % club.position()
		status += "    /    %d laps    /    %s" % [club.laps, ui.Sprint.DIFFICULTIES[club.level]]
	if finished:
		for i in 3:
			var slot: int = club.order[i]
			var driver: String = ui.race.driver.driver_name if slot == Grid.PLAYER_SLOT else Grid.NAMES[slot]
			var y := 471+i*35
			ui.draw_rect(Rect2(54,y-16,5,19), Color(Grid.COLOURS[slot]))
			ui.word(Vector2(73,y), "P%d" % (i+1), 17, rd.PALE)
			ui.word(Vector2(126,y), driver, 18, ui.ORANGE if slot == Grid.PLAYER_SLOT else ui.PAPER)
	elif qualified:
		var index: int = club.position()-1
		var other: int = club.order[index ^ 1]
		var number: int = Grid.NUMBERS[other]
		if number == ui.race.driver.number:
			number = 90
		ui.word(Vector2(54,517), "ALONGSIDE YOU ON THE GRID", 14, rd.PALE)
		ui.draw_rect(Rect2(54,533,5,21), Color(Grid.COLOURS[other]))
		ui.word(Vector2(73,551), "#%d    /    %s" % [number, Grid.NAMES[other]], 20, ui.PAPER)
	ui.draw_rect(Rect2(54,590,444,1), Color("32566a"))
	ui.word(Vector2(54,619), ui.entry_error if ui.entry_error else status, 17, ui.ORANGE)
	if not finished:
		ui.word(Vector2(54,646), "Finish the final penalty-free for £60 sponsorship.", 16, ui.PAPER)
	else:
		ui.word(Vector2(54,646), "Your kart and budget carry into the next meeting.", 16, ui.PAPER)
	ui.word(Vector2(54,689), "D-pad   Navigate      A   Select      B   Back" if ui.pad else "↑ ↓   Navigate      Enter   Select      Esc   Back", 15, rd.PALE)
