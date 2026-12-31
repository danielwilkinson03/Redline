extends UiScreen
## Sponsors: steady money against money you have to earn. Three spaces on the car.

var _pick := ""
var _slot := ""


func build() -> void:
	header("Sponsors", true, balance(data.money))
	var p := page()
	for d: Dictionary in data.deals:
		p.add_child(Ui.col([
			Ui.fact(d.name, "%s a race" % Look.money(d.pays)),
			Ui.text(d.note, "small", Look.MUTED),
		], 4))
	if data.offers.is_empty():
		p.add_child(Ui.text(data.none_note, "body", Look.MUTED))
		return
	if not data.deals.is_empty():
		p.add_child(Ui.rule())
	var open: Array = data.spaces.filter(func(s: Dictionary) -> bool:
		return data.offers.any(func(o: Dictionary) -> bool: return o.slot == s.id))
	if not open.any(func(s: Dictionary) -> bool: return s.id == _slot):
		_slot = open[0].id
	p.add_child(Ui.text(data.offers_title, "head"))
	if open.size() > 1:
		var t := Tabs.make(open, _slot)
		t.picked.connect(func(id: String) -> void:
			_slot = id
			_pick = ""
			refresh())
		p.add_child(t)
	var here: Array = data.offers.filter(func(o: Dictionary) -> bool: return o.slot == _slot)
	if not here.any(func(o: Dictionary) -> bool: return o.id == _pick):
		_pick = ""
	var c := Choice.make(here.map(_option), _pick, true)
	c.picked.connect(func(id: String) -> void:
		_pick = id
		refresh())
	p.add_child(c)
	p.add_child(Ui.text(data.standing, "small", Look.MUTED))
	var under: Array = []
	for o: Dictionary in here:
		if o.id == _pick:
			under.append(Ui.fact("This season it pays", Look.money(o.low) if o.low == o.high else "%s to %s" % [Look.money(o.low), Look.money(o.high)]))
			if o.advice != "":
				under.append(Ui.text(o.advice, "body", Look.MUTED))
	under.append(Tap.words("Sign for this season" if _pick != "" else "Choose an offer", "main" if _pick != "" else "plain")
		.set_enabled(_pick != "").then(_sign))
	footer(under)


func _option(o: Dictionary) -> Dictionary:
	var note := "Pays %s every race, whatever happens." % Look.money(o.pays)
	if o.kind != "safe":
		note = "Pays %s every race, and %s more %s if you %s." % [Look.money(o.pays), Look.money(o.bonus),
			"for each race at the end" if o.at_end else "each time", o.target]
	return {"id": o.id, "title": o.name, "icon": "check" if o.kind == "safe" else "chart", "note": note}


func _sign() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot sign twice.
	decide("sign_sponsor", {"id": id})
