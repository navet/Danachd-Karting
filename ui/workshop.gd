extends RefCounted

const Bay = preload("res://ui/garage_bay.gd")
enum Tab { KART, ENGINES, BUDGET }
var tab := Tab.KART
var pending := ""
var notice := ""
var selection := 0
var previous := 0
var bay: Node3D
var from_paddock := false
var finances_only := false

func stage(ui) -> void:
	if not bay:
		bay = Bay.new()
		ui.race.add_child(bay)
	bay.show()
	ui.race.kart.place_at(Transform3D(Basis.IDENTITY, Bay.ORIGIN))
	ui.race.kart.model.set_steer(0.12)

func open(ui, finances := false) -> void:
	from_paddock = ui.page == ui.Page.PADDOCK
	finances_only = finances
	stage(ui)
	switch(ui, Tab.BUDGET if finances else Tab.KART)

func switch(ui, next: Tab, index := 0, message := "") -> void:
	tab = next
	selection = index
	pending = ""
	notice = message
	ui.show_page(ui.Page.WORKSHOP)

func back(ui) -> void:
	if pending:
		switch(ui, tab, previous)
	elif tab != Tab.KART and not finances_only:
		switch(ui, Tab.KART, 5 if tab == Tab.BUDGET else 0)
	elif from_paddock:
		ui.open_paddock("Team finances" if finances_only else "Garage")
	else:
		bay.hide()
		ui.open_title()
		ui.rows[2].grab_focus()

func frame(ui, kart: PlayerKart) -> void:
	var angle: float = 0.85 + 0.12*sin(ui.time*0.3)
	var view := Vector3(sin(angle), 0.66, -cos(angle))
	if tab == Tab.ENGINES:
		view = Vector3(0.85, 0.63, 0.72)
	elif selection in [1, 3]:
		view = Vector3(1.0, 0.36, -0.4)
	elif selection in [2, 4]:
		view = Vector3(0.42, 1.45, 0.85)
	var height := 2.78 if selection in [2,4] and tab == Tab.KART else 2.49
	ui.frame_showroom(kart.position + Vector3.UP*0.5, view, height, Vector2(916, 239))

func top() -> int:
	if pending:
		return 390
	return [180, 352, 455][tab]

func build(ui) -> void:
	var owner = ui.race.weekend.owner
	if pending:
		ui.add_button("Confirm", confirm.bind(ui))
		ui.add_button("Cancel", back.bind(ui))
	elif tab == Tab.KART:
		ui.add_button("Engines     /     " + owner.ENGINES[owner.data.engine], switch.bind(ui, Tab.ENGINES))
		action_button(ui, "tyres")
		action_button(ui, "repairs")
		for key in ["pressure", "width"]:
			var button = ui.add_button("", adjust.bind(key, 1, ui))
			button.gui_input.connect(ui.field_input.bind(button, key))
		refresh(ui)
		ui.add_button("Budget & sponsors", switch.bind(ui, Tab.BUDGET))
		ui.add_button("Driver profile", ui.show_page.bind(ui.Page.GARAGE))
		ui.add_button("Back to paddock" if from_paddock else "Main menu", back.bind(ui))
		for row in ui.rows:
			row.custom_minimum_size.y = 40
	elif tab == Tab.ENGINES:
		action_button(ui, "engine")
		action_button(ui, "service")
		ui.add_button("Back to garage", back.bind(ui))
	else:
		if owner.data.cash < owner.WEEKEND:
			action_button(ui, "skip")
		ui.add_button("Back to paddock" if finances_only else "Back to garage", back.bind(ui))
	for i in ui.rows.size():
		ui.rows[i].focus_entered.connect(focused.bind(ui, i))

func focused(ui, index: int) -> void:
	if selection != index:
		notice = ""
	selection = index
	ui.queue_redraw()

func action_button(ui, action: String) -> void:
	var owner = ui.race.weekend.owner
	var cost: int = owner.price(action)
	var price := "Free" if not cost else ("+£%d" % -cost if cost < 0 else "£%d" % cost)
	ui.add_button(owner.description(action) + "     /     " + price, review.bind(ui, action))

func review(ui, action: String) -> void:
	var owner = ui.race.weekend.owner
	var key: String = {"service": owner.motor(), "repairs": "chassis", "tyres": "tyres"}.get(action, "")
	if key and owner.data[key] == 100:
		notice = "Already at 100%. No work needed."
	elif owner.price(action) > owner.data.cash:
		notice = "Need £%d more." % (owner.price(action)-owner.data.cash)
	else:
		pending = action
		previous = selection
		selection = 0
		notice = ""
		ui.show_page(ui.Page.WORKSHOP)
	ui.queue_redraw()

func confirm(ui) -> void:
	var owner = ui.race.weekend.owner
	var label: String = owner.description(pending)
	var problem: String = ui.race.weekend.transaction(pending)
	if problem:
		notice = problem
		ui.queue_redraw()
		return
	switch(ui, tab, previous, "Saved   /   " + label)

func adjust(key: String, step: int, ui) -> void:
	notice = ui.race.weekend.transaction(key, step)
	refresh(ui)
	ui.queue_redraw()

func refresh(ui) -> void:
	var owner = ui.race.weekend.owner
	ui.rows[3].text = "Tyre pressure       ‹    %s    ›" % owner.PRESSURES[owner.data.pressure]
	ui.rows[4].text = "Rear width           ‹    %s    ›" % owner.WIDTHS[owner.data.width]

func draw(ui) -> void:
	var owner = ui.race.weekend.owner
	var d: Dictionary = owner.data
	var navy: Color = ui.race_day.NAVY
	ui.draw_rect(Rect2(0,0,554,720), navy)
	ui.draw_rect(Rect2(554,0,6,720), ui.race_day.ORANGE)
	ui.word(Vector2(54,68), "HMT RACING     /     #%d     /     BAMBINO" % ui.race.driver.number, 17, ui.ORANGE)
	var title: String = ["Garage", "Sealed engines", "Team budget"][tab]
	ui.word(Vector2(49,130), "Review" if pending else title, 47, ui.PAPER, ui.logo)
	ui.word(Vector2(54,165), "£%d available" % d.cash, 19, ui.MUTED)
	if tab == Tab.BUDGET:
		draw_ledger(ui, d)
	else:
		draw_condition(ui, owner)
	if pending:
		var cost: int = owner.price(pending)
		ui.word(Vector2(54,249), owner.description(pending), 25, ui.PAPER)
		ui.word(Vector2(54,296), "Family funding     +£%d" % -cost if cost < 0 else "Cost     £%d" % cost, 19, ui.MUTED)
		ui.word(Vector2(54,341), "Balance after     £%d" % (d.cash-cost), 22, ui.ORANGE)
	elif tab == Tab.KART:
		var help := ["Compare lap times and engine condition.", "New all-weather tyres restore cornering grip.", "Hard impacts reduce steering response.", "Lower pressure adds grip and rolling resistance.", "A wider rear adds grip and slows turn-in.", "Check entry fees, rewards and recent spending.", "Customise your name, number and helmet.", "Changes save as you go."]
		ui.word(Vector2(54,590), help[selection], 16, ui.PAPER)
		ui.word(Vector2(54,618), "Fixed gearing    /    10T front    ·    80T rear", 16, ui.MUTED)
	elif tab == Tab.ENGINES:
		draw_engines(ui, owner)
	else:
		draw_budget(ui, owner)
	if notice:
		ui.draw_rect(Rect2(40,563,495,70), navy)
		ui.word(Vector2(54,606), notice, 17, ui.ORANGE)
	var hint := "D-pad   Change      A   Select      B   Back" if ui.pad else "← →   Change       Enter   Select       Esc   Back"
	ui.word(Vector2(54,677), hint, 16, ui.MUTED)

func draw_condition(ui, owner) -> void:
	var d: Dictionary = owner.data
	ui.draw_rect(Rect2(603,535,634,144), ui.race_day.NAVY)
	ui.draw_rect(Rect2(603,535,634,4), ui.race_day.ORANGE)
	ui.word(Vector2(629,573), "COMER   /   %s     ·     %s" % [owner.MODELS[d.engine], owner.ENGINES[d.engine].to_upper()], 17, ui.PAPER)
	for i in 3:
		var x := 629+200*i
		var value: int = [owner.condition(), d.tyres, d.chassis][i]
		ui.word(Vector2(x,615), ["Engine", "Tyres", "Chassis"][i], 17, ui.MUTED)
		ui.word(Vector2(x+101,615), "%d%%" % value, 19, ui.PAPER)
		ui.draw_rect(Rect2(x,636,174,9), Color("32566a"))
		ui.draw_rect(Rect2(x,636,1.74*value,9), Color("56d8ad") if value >= 60 else ui.ORANGE)

func draw_engines(ui, owner) -> void:
	var d: Dictionary = owner.data
	for i in 2:
		var x := 54+i*230
		var tint := Color("64bbff") if i == 0 else Color("56d8ad")
		ui.word(Vector2(x,221), owner.ENGINES[i]+"   /   "+owner.MODELS[i], 19, tint)
		var status: String = "Fitted" if d.engine == i else "Owned"
		var health: int = [d.blue,d.green][i]
		ui.word(Vector2(x,252), status+"   %d%%" % health if health >= 0 else "Available", 17, ui.PAPER)
		var ms: int = [d.blue_ms,d.green_ms][i]
		ui.word(Vector2(x,285), ui.race.hud.lap_time(ms) if ms else "No lap yet", 19, ui.PAPER)
	ui.word(Vector2(54,319), "Best competitive lap   /   Larkhall Track A", 16, ui.MUTED)
	ui.word(Vector2(54,560), "Both start at equal power. Servicing restores it.", 16, ui.PAPER)
	ui.word(Vector2(54,590), "Switch between owned engines for free.", 16, ui.MUTED)

func draw_budget(ui, owner) -> void:
	ui.word(Vector2(54,218), "SINGLE RACE    /    £%d" % owner.SINGLE, 17, ui.ORANGE)
	ui.word(Vector2(54,249), "£20 family   ·   £15 sponsor   ·   £12 / £8 / £4", 17, ui.PAPER)
	ui.word(Vector2(54,297), "RACE WEEKEND    /    £%d" % owner.WEEKEND, 17, ui.ORANGE)
	ui.word(Vector2(54,328), "£100 family   ·   £60 sponsor   ·   £30 / £20 / £10", 17, ui.PAPER)
	ui.word(Vector2(54,377), "Finish the race or final without a penalty for", 16, ui.MUTED)
	ui.word(Vector2(54,403), "sponsorship. Podium bonuses pay P1 / P2 / P3.", 16, ui.MUTED)
	ui.word(Vector2(54,594), "Practice and time trials are free of fees and wear.", 16, ui.PAPER)
	ui.word(Vector2(54,621), "Below £140, skip a round for family funding.", 16, ui.MUTED)

func draw_ledger(ui, d: Dictionary) -> void:
	ui.draw_rect(Rect2(560,0,720,720), ui.race_day.CREAM)
	var navy: Color = ui.race_day.NAVY
	ui.word(Vector2(615,87), "Recent activity", 36, navy, ui.logo)
	ui.word(Vector2(616,131), "%d rounds     /     %d skipped" % [d.rounds,d.skipped], 18, navy)
	for i in d.ledger.size():
		var row: Array = d.ledger[i]
		var y: int = 164+46*i
		ui.draw_rect(Rect2(615,y,604,43), Color.WHITE)
		ui.word(Vector2(633,y+29), row[0], 17, navy)
		var amount: int = row[1]
		var label := ("+£" if amount > 0 else "−£")+str(absi(amount))
		ui.draw_string(ui.bold, Vector2(1084,y+29), label, HORIZONTAL_ALIGNMENT_RIGHT, 113, 18, Color("03775d") if amount > 0 else Color("ba420e"))
	ui.word(Vector2(616,671), "Balance    £%d" % d.cash, 23, navy)
