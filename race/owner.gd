extends RefCounted

# Whole pounds. All prices and wear rates are game balancing values.
const ENGINES := ["Blue Tag", "Green Tag"]
const MODELS := ["C50", "C50G"]
const PRESSURES := ["Low", "Standard", "High"]
const WIDTHS := ["1060 mm", "1080 mm", "1100 mm"]
const SINGLE := 35
const WEEKEND := 140
const ENGINE := 720
const TYRES := 161
const SERVICE := 110
const SKIP := 150
const INITIAL := {
	"cash": 1000, "engine": 0, "blue": 100, "green": -1, "tyres": 100, "chassis": 100,
	"pressure": 1, "width": 1, "blue_ms": 0, "green_ms": 0, "paid": false,
	"rounds": 0, "skipped": 0, "ledger": [["Family budget", 1000]]
}
var data := INITIAL.duplicate(true)

func restore(saved: Variant) -> bool:
	if saved is not Dictionary:
		return false
	for key in INITIAL:
		if not saved.has(key) or typeof(saved[key]) != typeof(INITIAL[key]):
			return false
	for key in ["cash", "rounds", "skipped", "blue_ms", "green_ms"]:
		if saved[key] < 0:
			return false
	for key in ["tyres", "chassis", "blue", "green"]:
		if saved[key] > 100 or saved[key] < (-1 if key == "green" else 0):
			return false
	if saved.engine not in [0, 1] or (saved.engine == 1 and saved.green < 0):
		return false
	if saved.pressure not in [0, 1, 2] or saved.width not in [0, 1, 2] or saved.ledger.size() > 10:
		return false
	for row in saved.ledger:
		if row is not Array or row.size() != 2 or row[0] is not String or row[1] is not int:
			return false
	data = saved.duplicate(true)
	return true

func motor() -> String:
	return "blue" if data.engine == 0 else "green"

func condition() -> int:
	return data[motor()]

func post(label: String, amount: int) -> void:
	data.cash += amount
	data.ledger.push_front([label, amount])
	if data.ledger.size() > 10:
		data.ledger.pop_back()

func price(action: String) -> int:
	match action:
		"engine": return ENGINE if data.green < 0 else 0
		"tyres": return TYRES
		"service": return SERVICE
		"repairs": return 15 + (100-data.chassis)*2
		"skip": return -SKIP
		"single": return SINGLE
		"meeting": return WEEKEND
	return 0

func description(action: String) -> String:
	match action:
		"engine": return ("Buy " if data.green < 0 else "Fit ") + ENGINES[1-data.engine]
		"tyres": return "Fit new LeCont MSA 04s"
		"service": return "Service " + ENGINES[data.engine]
		"repairs": return "Repair chassis"
		"skip": return "Skip a round"
		"single": return "Single Race entry"
		"meeting": return "Weekend entry"
	return ""

func transact(action: String, step := 1) -> String:
	var cost := price(action)
	var label := description(action)
	if cost > data.cash:
		return "Need £%d more. See Garage." % (cost-data.cash)
	match action:
		"engine":
			if data.green < 0:
				data.green = 100
			data.engine = 1-data.engine
		"service", "repairs", "tyres":
			var key: String = {"service": motor(), "repairs": "chassis", "tyres": "tyres"}[action]
			if data[key] == 100:
				return "Already at 100%"
			data[key] = 100
		"pressure", "width":
			data[action] = posmod(data[action]+step, 3)
		"skip":
			if data.cash >= WEEKEND:
				return "You can already afford a weekend"
			data.skipped += 1
			data.rounds += 1
			label = "Family funds · skipped round"
		"meeting": data.paid = true
		"single": pass
		_: return "Unknown garage action"
	if cost:
		post(label, -cost)
	return ""

func apply_to(kart: PlayerKart, bambino: bool) -> void:
	# Both sealed specifications have identical nominal output. The selected
	# engine's own service state is the only power difference.
	kart.power_factor = 1.0
	kart.corner_factor = 1.0
	kart.response_factor = 1.0
	kart.extra_drag = 0.0
	if not bambino:
		return
	kart.power_factor = 1.0 - 0.12*(100-condition())/100.0
	kart.corner_factor = 1.0 - 0.16*(100-data.tyres)/100.0 - 0.025*(data.pressure-1)
	kart.extra_drag = -0.08*(data.pressure-1)
	kart.response_factor = 1.0 - 0.1*(100-data.chassis)/100.0 - 0.04*(data.width-1)
	kart.corner_factor += 0.012*(data.width-1)

func log_pace(ms: int) -> bool:
	var key := motor()+"_ms"
	if ms <= 0 or (data[key] > 0 and ms >= data[key]):
		return false
	data[key] = ms
	return true

func classify(grid: Node, meeting: bool) -> String:
	var driver = grid.player
	var laps: int = driver.clock.completed
	log_pace(driver.clock.best_ms)
	data.tyres = maxi(0, data.tyres-2*laps)
	data[motor()] = maxi(0, condition()-laps)
	data.chassis = maxi(0, data.chassis-ceili(laps*0.4)-grid.impacts*3)
	if meeting and grid.session_name != "Final":
		return "Tyres %d%%    /    Engine %d%%" % [data.tyres, condition()]
	data.rounds += 1
	var place: int = grid.standings.find(driver)
	var family := 100 if meeting else 20
	var sponsor := 0
	if driver.penalty == 0:
		sponsor = 60 if meeting else 15
	var bonus := maxi(0, 3-place)*(10 if meeting else 4)
	post("Family contribution", family)
	if sponsor:
		post("Sponsor · clean finish", sponsor)
	if bonus:
		post("Result · P%d" % (place+1), bonus)
	return "Family £%d   Sponsor £%d   P%d £%d" % [family, sponsor, place+1, bonus]
