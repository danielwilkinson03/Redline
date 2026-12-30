extends UiScreen
## The car: where it stands and what to build next.

const NAMES := {"power": "Power", "grip": "Grip", "cooling": "Cooling", "reliability": "Reliability"}

var _pick := ""


func build() -> void:
	header("Car", false, Ui.text(Look.money(data.money), "num", Look.CREAM, false))
	if _pick != "" and _project(_pick).get("cost", INF) > data.money:
		_pick = ""
	var p := page()
	var area := "" if _pick == "" else str(_project(_pick).area)
	var plan := CarPlan.make(Look.col(data.color), area, 460)
	p.add_child(plan)
	var stats := Ui.col([], 24)
	for a: String in NAMES:
		var s: Dictionary = data.car[a]
		var gain: float = _project(_pick).gain if area == a else 0.0
		stats.add_child(_stat(NAMES[a], s, gain))
	p.add_child(stats)
	p.add_child(Ui.text("The hollow ticks are what your designer thinks the part could add. The number in brackets is your rivals' average.", "small", Look.MUTED))

	if data.get("building") != null:
		var b: Dictionary = data.building
		p.add_child(Ui.panel(Ui.col([
			Ui.fact("Building: " + b.title, b.when),
			TickGauge.make(b.progress),
		], 16)))
	p.add_child(Ui.text("Build next", "head"))
	var options: Array = data.projects.map(func(x: Dictionary) -> Dictionary:
		return {"id": x.id, "title": x.title, "icon": x.area, "enabled": x.cost <= data.money,
			"note": "%s. %s, %s%s" % [x.note, Look.money(x.cost), x.time, ". Too expensive right now" if x.cost > data.money else ""]})
	var c := Choice.make(options, _pick, true)
	c.picked.connect(func(id: String) -> void:
		_pick = id
		refresh())
	p.add_child(c)
	p.add_child(Ui.text("New parts", "head"))
	for part: Dictionary in data.parts:
		p.add_child(Ui.col([
			Ui.fact(part.title, "Proven" if part.proof >= 1.0 else "Unproven", Look.CREAM if part.proof >= 1.0 else Look.LIMIT),
			TickGauge.make(part.proof),
			Ui.text(part.note, "small", Look.MUTED),
		], 12))
	var go_button := Tap.words("Start building" if _pick != "" else "Choose a part to build", "main" if _pick != "" else "plain")
	go_button.set_enabled(_pick != "")
	footer([go_button.then(_build)])


func _build() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot order it twice.
	act("build_part", {"id": id})
	refresh()


func _stat(label: String, s: Dictionary, gain: float) -> Control:
	var top := Ui.row([Ui.text(label, "body", Look.MUTED)], 16)
	if gain > 0.0:
		top.add_child(Ui.text("up to +%d" % roundi(gain), "strong", Look.GAIN, false))
	top.add_child(Ui.text("%d (%d)" % [roundi(s.value), roundi(s.rivals)], "num", Look.CREAM, false))
	return Ui.col([top, TickGauge.make(s.value / 100.0, (s.value + gain) / 100.0)], 4)


func _project(id: String) -> Dictionary:
	for x: Dictionary in data.projects:
		if x.id == id:
			return x
	return {"area": "", "gain": 0.0}
