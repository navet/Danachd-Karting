extends RefCounted

static func briefing(ui, meeting) -> void:
	ui.word(Vector2(54, 77), "LARKHALL    /    TRACK A    /    BAMBINO", 17, ui.ORANGE)
	ui.word(Vector2(49, 148), "Race Weekend", 50, ui.PAPER, ui.logo)
	ui.word(Vector2(54, 197), "2 flying laps    /    2 heats    /    Final", 20, ui.race_day.PALE)
	ui.word(Vector2(54, 569), "Finish the final penalty-free for £60 sponsorship.", 16, ui.PAPER)
	ui.word(Vector2(54, 596), "Practice is free. Pause to end the session.", 16, ui.PAPER)
	var note := "Progress saves between sessions."
	if meeting.started:
		note = "Starting a session replaces the saved weekend."
	elif meeting.damaged:
		note = "Save unreadable. Check the weekend file."
	ui.word(Vector2(54, 623), note, 16, ui.ORANGE)
	var hint := "D-pad   Change      A   Select      B   Back" if ui.pad else "← →   Change       Enter   Select       Esc   Back"
	ui.word(Vector2(54, 670), hint, 16, ui.race_day.PALE)

static func save_status(ui, meeting) -> void:
	var message := "Progress saved"
	if meeting.path.is_empty():
		message = "Session only"
	elif meeting.save_failed:
		message = "Save failed    /    Retry save"
	ui.word(Vector2(925, 612), message, 17, ui.ORANGE if meeting.save_failed else ui.race_day.PALE)

static func standings(ui, meeting) -> void:
	var navy: Color = ui.race_day.NAVY
	var order: Array = meeting.order_for_next()
	var count: int = meeting.orders.size()
	var complete := count == 4
	ui.draw_rect(Rect2(0, 0, 1280, 720), ui.race_day.CREAM)
	ui.draw_rect(Rect2(875, 0, 405, 720), navy)
	ui.draw_rect(Rect2(875, 0, 6, 720), ui.race_day.ORANGE)
	ui.word(Vector2(46, 67), "LARKHALL    /    RACE WEEKEND    /    BAMBINO", 18, navy)
	var title: String = ["Qualifying", "Heat 1 grid", "Heat 2 grid", "Final grid", "Final results"][count]
	ui.word(Vector2(42, 136), title, 52, navy, ui.logo)
	for heading in [[64, "POS" if complete else "GRID"], [146, "DRIVER"], [405, "QUALIFYING"], [561, "HEAT 1"], [651, "HEAT 2"], [744, "PTS"]]:
		ui.word(Vector2(heading[0], 190), heading[1], 15, navy)
	for i in order.size():
		var id: int = order[i]
		var y := 205+54*i
		var mine: bool = id == meeting.Grid.PLAYER_SLOT
		var tint: Color = ui.PAPER if mine else navy
		var name: String = ui.race.driver.driver_name if mine else meeting.Grid.NAMES[id]
		ui.draw_rect(Rect2(46, y, 780, 51), navy if mine else Color.WHITE)
		ui.draw_rect(Rect2(46, y, 7, 51), Color(meeting.Grid.COLOURS[id]))
		ui.word(Vector2(72, y+33), str(i+1) if count else "—", 19, tint)
		ui.draw_string(ui.bold, Vector2(146, y+33), name, HORIZONTAL_ALIGNMENT_LEFT, 243, 18, tint)
		var best: String = ui.race.hud.lap_time(meeting.times[id]) if count and meeting.times[id] else "—"
		ui.word(Vector2(405, y+33), best, 18, tint)
		for heat in [1, 2]:
			var pos: String = "P%d" % (meeting.orders[heat].find(id)+1) if count > heat else "—"
			ui.word(Vector2(480+90*heat, y+33), pos, 18, tint)
		ui.word(Vector2(747, y+33), str(meeting.points(id)) if count >= 3 else "—", 18, tint)
	var notes := ["Two flying laps in clear air. A recovery deletes that lap.", "The best valid qualifying lap sets the Heat 1 grid.", "Heat 1 finishing order sets the Heat 2 grid.", "Lowest sum of heat positions starts first. Qualifying breaks ties.", "The final decides the weekend result. Heat points set the grid only."]
	ui.word(Vector2(46, 678), notes[count], 16, navy)
	ui.draw_texture_rect(ui.race_day.LIGHT_CREST, Rect2(925, 57, 155, 72), false)
	ui.word(Vector2(925, 189), "%d LAPS    /    %s" % [meeting.laps, ui.Sprint.DIFFICULTIES[meeting.level].to_upper()], 18, ui.ORANGE)
	var place: int = order.find(meeting.Grid.PLAYER_SLOT)+1
	var label: String = "You finished P%d" % place if complete else ("You start P%d" % place if count else "2 flying laps")
	ui.word(Vector2(920, 259), label, 34, ui.PAPER, ui.logo)
	var balance := "£%d available" % meeting.owner.data.cash
	if meeting.owner.data.paid:
		balance += "    /    Entry paid"
	ui.word(Vector2(925, 302), ui.entry_error if ui.entry_error else balance, 16, ui.ORANGE)
	save_status(ui, meeting)
	ui.word(Vector2(925, 670), "A   Select      B   Quick Drive" if ui.pad else "Enter   Select     Esc   Quick Drive", 16, ui.race_day.PALE)
