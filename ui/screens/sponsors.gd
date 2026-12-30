extends UiScreen
## Sponsors: steady money against money you have to earn.

const TEAM_TABS := [{"id": "staff", "title": "Staff"}, {"id": "base", "title": "Home base"}, {"id": "sponsors", "title": "Sponsors"}]

var _pick := ""


func build() -> void:
	header("Team", false, Ui.text(Look.money(data.money), "num", Look.CREAM, false))
	var t := Tabs.make(TEAM_TABS, "sponsors")
	t.picked.connect(go)
	fixed(t)
	if not data.offers.any(func(o: Dictionary) -> bool: return o.id == _pick):
		_pick = ""
	var p := page()
	for d: Dictionary in data.deals:
		p.add_child(Ui.col([
			Ui.fact(d.name, "%s a race" % Look.money(d.pays)),
			TickGauge.make(d.progress),
			Ui.text(d.note, "small", Look.MUTED),
		], 12))
	if data.offers.is_empty():
		p.add_child(Ui.text("No offers this week. Better results bring more.", "body", Look.MUTED))
		return
	p.add_child(Ui.rule())
	p.add_child(Ui.text(data.offers_title, "head"))
	var options: Array = data.offers.map(func(o: Dictionary) -> Dictionary:
		return {"id": o.id, "title": o.name, "icon": "check" if o.kind == "safe" else "chart",
			"note": ("Pays %s every race, whatever happens." % Look.money(o.pays)) if o.kind == "safe"
				else "Pays %s a race, but only if you %s." % [Look.money(o.pays), o.target]})
	var c := Choice.make(options, _pick, true)
	c.picked.connect(func(id: String) -> void:
		_pick = id
		refresh())
	p.add_child(c)
	for o: Dictionary in data.offers:
		if o.id == _pick:
			p.add_child(Ui.text(o.advice, "body", Look.MUTED))
	footer([Tap.words("Sign the deal" if _pick != "" else "Choose an offer", "main" if _pick != "" else "plain")
		.set_enabled(_pick != "").then(_sign)])


func _sign() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot sign twice.
	act("sign_sponsor", {"id": id})
	refresh()
