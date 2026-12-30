extends UiScreen
## Race preparation in three steps: read the track, set up each car, pick a plan.

const STEPS := [{"id": "track", "title": "Track"}, {"id": "cars", "title": "Cars"}, {"id": "plan", "title": "Plan"}]

var _step := "track"
var _car := ""
var _setup := {}
var _tire := {}
var _plan := {}


func build() -> void:
	if _car == "":
		for c: Dictionary in data.cars:
			_setup[c.car_id] = c.setup
			_tire[c.car_id] = c.start_tire
			_plan[c.car_id] = c.plan
		_car = data.cars[0].car_id
		if data.get("setup_locked", false):
			_step = "cars"  # Only tires and the plan are left to change.
	# New starting tires can bring new plans.
	for c: Dictionary in data.cars:
		if not data.plans[c.car_id].any(func(p: Dictionary) -> bool: return p.id == _plan[c.car_id]):
			_plan[c.car_id] = c.plan
	header(data.track.name, true)
	var t := Tabs.make(STEPS, _step)
	t.picked.connect(_to)
	fixed(t)
	match _step:
		"track": _track()
		"cars": _cars()
		"plan": _plans()


func _to(step: String) -> void:
	_step = step
	_scroll = null
	refresh()


func handle_back() -> bool:
	if super():
		return true
	var i := STEPS.find_custom(func(s: Dictionary) -> bool: return s.id == _step)
	if i <= 0:
		return false
	_to(STEPS[i - 1].id)
	return true


func _track() -> void:
	var p := page()
	var event: Dictionary = data.get("event", {})
	if not event.is_empty():
		p.add_child(Ui.panel(Ui.col([Ui.text("Special event: %s" % event.title, "head"), Ui.text(event.text, "body", Look.MUTED)], 12)))
	var map := TrackMap.make(data.track.points, 520)
	map.road = Look.CREAM
	map.road_width = 11
	p.add_child(map)
	p.add_child(Ui.col([Ui.text(data.problem.title, "title"), Ui.text(data.problem.text, "body", Look.MUTED)], 16))
	var demands := Ui.col([], 24)
	for d: Dictionary in data.demands:
		demands.add_child(Ui.col([Ui.fact(d.title, d.word), TickGauge.make(d.value)], 6))
	p.add_child(demands)
	p.add_child(_forecast())
	p.add_child(_practice())
	footer([Tap.words("Set up the cars", "main").then(_to.bind("cars"))])


func _forecast() -> Control:
	var f: Dictionary = data.forecast
	var chart := LineChart.make([], 1, 0, 340)
	chart.band = {"low": f.low, "high": f.high, "color": Look.WET}
	chart.top_label = "Certain"
	chart.bottom_label = "None"
	chart.marks = f.marks
	return Ui.col([Ui.text("Chance of rain", "head"), chart, Ui.text(f.words, "body", Look.MUTED)], 20)


func _practice() -> Control:
	var practice: Dictionary = data.practice
	var c := Ui.col([Ui.text("Practice", "head")], 20)
	if practice.done:
		for o: Dictionary in practice.options:
			if o.id == practice.focus:
				c.add_child(Ui.text("Done: %s." % o.title.to_lower(), "strong"))
				c.add_child(Ui.text(o.note + ".", "body", Look.MUTED))
		if practice.focus == "":
			c.add_child(Ui.text("Practice is over for this race.", "body", Look.MUTED))
		return c
	c.add_child(Ui.text("There is time to study one thing before the race. What should it be?", "body", Look.MUTED))
	var pick := Choice.make(practice.options, "", true)
	pick.picked.connect(func(id: String) -> void: act("practice", {"focus": id}))
	c.add_child(pick)
	return c


func _pick_car() -> CarTabs:
	var tabs := CarTabs.make(data.cars.map(func(c: Dictionary) -> Dictionary:
		return {"car_id": c.car_id, "name": c.driver, "color": c.color, "note": c.note}), _car)
	tabs.picked.connect(func(id: String) -> void:
		_car = id
		refresh())
	return tabs


func _cars() -> void:
	var p := page()
	p.add_child(_pick_car())
	if data.get("setup_locked", false):
		p.add_child(Ui.text("Setup is fixed once %s. Tires and plans can still change." % ("the grid is set" if data.get("no_qualifying", false) else "qualifying is over"), "body", Look.MUTED))
	else:
		var s := Choice.make(data.setups, _setup[_car], true)
		s.picked.connect(func(id: String) -> void:
			_setup[_car] = id
			act("setup", {"car_id": _car, "setup": id}))
		p.add_child(Ui.col([Ui.text("Setup", "head"), s], 20))
	var t := Choice.make(data.tires[_car], _tire[_car])
	t.picked.connect(func(id: String) -> void:
		_tire[_car] = id
		act("start_tire", {"car_id": _car, "tire": id}))
	p.add_child(Ui.col([Ui.text("Starting tires", "head"), t], 20))
	footer([Tap.words("Make the plan", "main").then(_to.bind("plan"))])


func _plans() -> void:
	var p := page()
	p.add_child(_pick_car())
	for plan: Dictionary in data.plans[_car]:
		var on: bool = _plan[_car] == plan.id
		var name_row := Ui.row([Ui.text(plan.title, "head")])
		if on:
			name_row.add_child(Ui.text("Main plan", "strong", Look.CREAM, false))
		var body := Ui.col([name_row, Ui.text(plan.note, "body", Look.CREAM if on else Look.MUTED)], 10)
		p.add_child(Ui.col([
			Tap.make(body, "chosen" if on else "plain", plan.title).then(func() -> void:
				_plan[_car] = plan.id
				act("plan", {"car_id": _car, "plan": plan.id})
				refresh()),
			StintBar.make(plan.stints),
		], 24))
	p.add_child(Ui.text("Stops in the plan are booked for you, and you can change or cancel any of them during the race.", "small", Look.MUTED))
	footer([Tap.words("Back to the grid" if data.get("setup_locked", false) else ("See the grid" if data.get("no_qualifying", false) else "Go to qualifying"), "main").then(func() -> void:
		act("ready", {"setup": _setup, "start_tire": _tire, "plan": _plan})
		go("qualifying"))])
