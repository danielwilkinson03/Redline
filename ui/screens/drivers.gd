extends UiScreen
## Your two drivers and the people you could sign.

const SKILLS := [["speed", "Speed"], ["tire_care", "Tire care"], ["racecraft", "Racecraft"], ["wet", "Wet skill"], ["nerve", "Nerve"]]

var _who := ""
var _market := false


func build() -> void:
	header("Drivers")
	var view := Tabs.make([{"id": "team", "title": "Your drivers"}, {"id": "market", "title": "Available"}], "market" if _market else "team")
	view.picked.connect(func(id: String) -> void:
		_market = id == "market"
		_who = ""
		refresh())
	fixed(view)
	if _market:
		_show_market()
	else:
		_show_team()


func _show_team() -> void:
	var mine: Array = data.drivers
	if mine.is_empty():
		page().add_child(Ui.text("You have no drivers. Sign one from Available.", "body", Look.MUTED))
		return
	if _find(mine, _who).is_empty():
		_who = mine[0].id
	var d := _find(mine, _who)
	var p := page()
	var tabs: Array = mine.map(func(x: Dictionary) -> Dictionary:
		return {"car_id": x.id, "name": x.name.get_slice(" ", 1), "color": data.color, "note": "Car %d" % x.car})
	var pick := CarTabs.make(tabs, _who)
	pick.picked.connect(func(id: String) -> void:
		_who = id
		refresh())
	p.add_child(pick)
	p.add_child(_person(d))
	p.add_child(_skills(d))
	p.add_child(Ui.col([
		Ui.fact("Trust in you", d.trust_word),
		TickGauge.make(d.trust / 100.0, -1, 0.25, true),
		Ui.text(d.trust_note, "small", Look.MUTED),
	], 12))
	p.add_child(Ui.rule())
	p.add_child(Ui.col([
		Ui.fact("Pay for each race", Look.money(d.pay)),
		Ui.fact("Contract", d.contract),
	], 16))
	footer([Tap.words("Offer a new contract", "main", "", d.contract_hint).then(func() -> void: act("offer_contract", {"driver_id": _who}))])


func _show_market() -> void:
	var p := page(24)
	for d: Dictionary in data.market:
		var r := Ui.row([
			Helmet.make(d.helmet, 148),
			Ui.col([
				Ui.text(d.name, "strong"),
				Ui.text("Age %d. %s" % [d.age, d.summary], "small", Look.MUTED),
				Ui.text("Asks %s a race" % Look.money(d.pay), "small"),
			], 2),
			Ui.icon("next", 60, Look.MUTED),
		])
		p.add_child(Tap.make(r, "plain", d.name).then(func() -> void: _open(d)))


func _open(d: Dictionary) -> void:
	var s := [null]
	var body := Ui.col([_person(d), _skills(d), Ui.fact("Asks for", "%s a race" % Look.money(d.pay)),
		Tap.words("Make an offer", "main").then(func() -> void:
			s[0].close()
			act("offer_contract", {"driver_id": d.id})),
		Tap.words("Not now", "bare").then(func() -> void: s[0].close()),
	], 32)
	s[0] = open_sheet(body)


func _person(d: Dictionary) -> Control:
	return Ui.row([Helmet.make(d.helmet, 260), Ui.col([
		Ui.text(d.name, "title"),
		Ui.text("Age %d. %s" % [d.age, d.summary], "body", Look.MUTED),
	], 8)], 40)


func _skills(d: Dictionary) -> Control:
	var c := Ui.col([], 24)
	for s: Array in SKILLS:
		c.add_child(Ui.stat(s[1], d[s[0]], d.get("change", {}).get(s[0], 0)))
	return c


func _find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return {}
