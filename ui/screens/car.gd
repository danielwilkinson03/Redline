extends UiScreen
## The car: what to build next, and which parts each car runs.

const NAMES := {"power": "Power", "grip": "Grip", "cooling": "Cooling", "reliability": "Reliability"}

## "build" or "parts".
var _view := "build"
var _pick := ""
var _bold := false
var _car := 0


func build() -> void:
	header("Car development", false, balance(data.money))
	var t := Tabs.make([{"id": "build", "title": "Build"}, {"id": "parts", "title": "Parts"}], _view)
	t.picked.connect(func(id: String) -> void:
		_view = id
		refresh())
	fixed(t)
	if _view == "parts":
		_show_parts()
	else:
		_show_build()


# --- Building ---

func _show_build() -> void:
	var project := _project(_pick)
	if project.is_empty() or project.blocked != "":
		_pick = ""
		project = {}
	var way: Dictionary = {} if project.is_empty() else project.bold if _bold else project.careful
	var p := page()
	p.add_child(CarPlan.make(Look.col(data.color), _pick, 380))
	var stats := Ui.col([], 24)
	for a: String in NAMES:
		stats.add_child(_stat(NAMES[a], data.car[a], way if a == _pick else {}))
	p.add_child(stats)
	p.add_child(Ui.text("The best part you own for each job. In brackets, your rivals' average.%s" % (
		" The paler part of a bar is what your designer thinks a new part could add." if _pick != "" else ""), "small", Look.MUTED))
	for b: Dictionary in data.building:
		p.add_child(Ui.panel(Ui.col([
			Ui.fact("Building: " + b.title, b.when),
			Gauge.make(b.progress),
		], 16)))
	p.add_child(Ui.text("Build next", "head"))
	var options: Array = data.projects.map(func(x: Dictionary) -> Dictionary:
		return {"id": x.id, "title": x.title, "icon": x.id, "enabled": x.blocked == "",
			"note": x.blocked if x.blocked != "" else "+%s to +%s, from %s" % [_points(x.careful.low), _points(x.careful.high), Look.money(x.careful.cost)]})
	var c := Choice.make(options, _pick, true)
	c.picked.connect(func(id: String) -> void:
		_pick = id
		refresh())
	p.add_child(c)
	p.add_child(Ui.text(data.rules_note, "small", Look.MUTED))
	if way.is_empty():
		footer([Tap.words("Choose a part to build").set_enabled(false)])
		return
	var how := Choice.make([
		{"id": "careful", "title": "Careful", "note": "%s, +%s to +%s" % [Look.money(project.careful.cost), _points(project.careful.low), _points(project.careful.high)]},
		{"id": "bold", "title": "Bold", "note": "%s, +%s to +%s" % [Look.money(project.bold.cost), _points(project.bold.low), _points(project.bold.high)]},
	], "bold" if _bold else "careful")
	how.picked.connect(func(id: String) -> void:
		_bold = id == "bold"
		refresh())
	var ready_to: bool = data.free_slots > 0 and way.cost <= data.money
	var word := "Start building"
	if not ready_to:
		word = "Too expensive right now" if data.free_slots > 0 else "The workshop is busy"
	footer([
		how,
		Ui.text("%s A new part is less reliable until it is proven, and a %s one starts %s proven." % [
			project.when, "bold" if _bold else "careful", "barely" if _bold else "about half"], "small", Look.MUTED),
		money_effect(way.effect),
		Tap.words(word, "main" if ready_to else "plain").set_enabled(ready_to).then(_build)])


func _build() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot order it twice.
	decide("build_part", {"id": id, "bold": _bold})


func _stat(label: String, s: Dictionary, way: Dictionary) -> Control:
	var top := Ui.row([Ui.text(label, "body", Look.MUTED)], 16)
	var high := -1.0
	if not way.is_empty():
		high = (s.value + way.high) / 100.0
		top.add_child(Ui.text("+%s to +%s" % [_points(way.low), _points(way.high)], "strong", Look.GAIN, false))
	top.add_child(Ui.text("%d (%d)" % [roundi(s.value), roundi(s.rivals)], "num", Look.CREAM, false))
	return Ui.col([top, Gauge.make(s.value / 100.0, high)], 4)


## Small gains need a decimal to mean anything.
func _points(amount: float) -> String:
	return "%d" % roundi(amount) if amount >= 10.0 else "%.1f" % amount


func _project(id: String) -> Dictionary:
	for x: Dictionary in data.projects:
		if x.id == id:
			return x
	return {}


# --- Choosing parts ---

func _show_parts() -> void:
	_car = clampi(_car, 0, data.cars.size() - 1)
	var car: Dictionary = data.cars[_car]
	var p := page()
	var tabs: Array = []
	for i: int in data.cars.size():
		tabs.append({"car_id": str(i), "name": data.cars[i].driver, "color": data.color, "note": "Car %d" % (i + 1)})
	var pick := CarTabs.make(tabs, str(_car))
	pick.picked.connect(func(id: String) -> void:
		_car = int(id)
		refresh())
	p.add_child(pick)
	var stats := Ui.col([], 24)
	for a: String in NAMES:
		stats.add_child(_stat(NAMES[a], car.ratings[a], {}))
	p.add_child(stats)
	p.add_child(Ui.text("This car as it would race today. In brackets, your rivals' average.", "small", Look.MUTED))
	p.add_child(Ui.fact("In the test lab", data.lab if data.lab != "" else "Nothing"))
	for part: Dictionary in data.parts:
		var on: bool = _car in _whole(part.fitted_on)
		var r := Ui.row([Ui.icon(part.area, 84), Ui.col([
			Ui.fact(part.title, "On this car" if on else ("On the other car" if not part.fitted_on.is_empty() else "Spare"), Look.CREAM if on else Look.MUTED),
			Gauge.make(part.proof),
			Ui.text("Proven" if part.proof >= 1.0 else "%d%% proven" % floori(part.proof * 100.0), "small", Look.MUTED if part.proof >= 1.0 else Look.LIMIT),
		], 8)])
		p.add_child(Tap.make(r, "plain", part.title).then(_open_part.bind(part)))


func _open_part(part: Dictionary) -> void:
	var s := [null]
	var close := func() -> void: s[0].close()
	var body := Ui.col([Ui.text(part.title, "head"), Ui.text(part.note, "body", Look.MUTED)])
	var fitted := _whole(part.fitted_on)
	if _car not in fitted:
		var e: Dictionary = part.if_fitted[_car]
		for change: Array in e.changes:
			body.add_child(Ui.shift(change[0], change[1], change[2], change[3]))
		body.add_child(Tap.words("Fit to %s's car" % data.cars[_car].driver, "main", "", "Free, and you can change it back").then(func() -> void:
			s[0].close()
			act("fit_part", {"id": part.id, "car": _car})))
	if part.testing:
		body.add_child(Tap.words("Stop testing").then(func() -> void:
			s[0].close()
			act("test_part", {"id": ""})))
	elif part.proof < 1.0:
		body.add_child(money_effect(part.test.effect))
		body.add_child(Tap.words("Test it in the lab", "main" if _car in fitted else "plain", "",
			"%s, %s a week%s" % [part.test.time, Look.money(part.test.weekly), ". Replaces what is there now" if data.lab != "" else ""]).then(func() -> void:
				s[0].close()
				act("test_part", {"id": part.id})))
	body.add_child(Tap.words("Close", "bare").then(close))
	s[0] = open_sheet(body)


## Whole numbers become decimals in saved data, and 1 in [1.0] is false.
func _whole(list: Array) -> Array:
	return list.map(func(n: float) -> int: return int(n))
