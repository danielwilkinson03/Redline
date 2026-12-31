extends UiScreen
## The people who run the three departments, the race forecasts and the pit stops.

## The job being looked at, or "" for all of them.
var _role := ""
var _pick := ""
var _seasons := 2


func build() -> void:
	for s: Dictionary in data.staff:
		if s.id == _role:
			_show_job(s)
			return
	_role = ""
	header("Engineers", true, balance(data.money))
	var p := page(64)
	for s: Dictionary in data.staff:
		var c := Ui.col([
			Ui.row([Ui.col([
				Ui.text(s.name, "head"),
				Ui.text("%s. %s" % [s.role, "Nobody has this job" if s.empty else "%s a season, %s" % [Look.money(s.pay), s.contract]], "body", Look.MUTED),
			], 2), Ui.text(str(roundi(s.skill)), "bignum", Look.CREAM, false)]),
			Gauge.make(s.skill / 100.0),
			Ui.text(s.effect if s.scores == "" else "%s %s" % [s.effect, s.scores], "body"),
			Tap.words("Hire someone" if s.empty else "New contract or someone else").then(func() -> void:
				_role = s.id
				_pick = ""
				refresh()),
		], 20)
		p.add_child(c)


func _show_job(s: Dictionary) -> void:
	header(s.role, true, balance(data.money))
	var p := page()
	var options: Array = s.candidates.map(func(x: Dictionary) -> Dictionary:
		return {"id": x.id, "title": "%s, %d" % [x.name, roundi(x.skill)], "note": "%s %s a season" % [x.note, Look.money(x.pay)]})
	var chosen := {}
	for x: Dictionary in s.candidates:
		if x.id == _pick:
			chosen = x
	if not s.empty:
		p.add_child(Ui.text("%s has the job now, rated %d, for %s a season." % [s.name, roundi(s.skill), Look.money(s.pay)], "body", Look.MUTED))
	if options.is_empty():
		p.add_child(Ui.text("Nobody is available for this job right now.", "body"))
	else:
		var c := Choice.make(options, _pick, true)
		c.picked.connect(func(id: String) -> void:
			_pick = id
			refresh())
		p.add_child(c)
	if s.list_note != "":
		p.add_child(Ui.text(s.list_note, "small", Look.MUTED))
	if s.can_reject:
		p.add_child(Tap.words("Reject this month's list").then(func() -> void:
			_pick = ""
			decide("reject_staff", {"role": s.id})))
	if s.out_of_reach > 0:
		p.add_child(Ui.text("%d more want to work for a stronger team." % s.out_of_reach if s.out_of_reach > 1 else "One more wants to work for a stronger team.", "small", Look.MUTED))
	if chosen.is_empty():
		footer([Tap.words("Choose someone").set_enabled(false)])
		return
	var terms := Choice.make([{"id": "1", "title": "1 season"}, {"id": "2", "title": "2 seasons"}, {"id": "3", "title": "3 seasons"}], str(_seasons))
	terms.picked.connect(func(id: String) -> void:
		_seasons = int(id)
		refresh())
	var under: Array = []
	for line: Array in chosen.changes:
		under.append(Ui.shift(line[0], line[1], line[2], line[3]))
	if chosen.cost > 0:
		under.append(Ui.fact("Paid now to end %s's deal" % s.name, Look.money(chosen.cost)))
	under.append(money_effect(chosen.effect))
	if chosen.renewal:
		under.append(Ui.text("The new pay starts now. The seasons are added after this one.", "small", Look.MUTED))
	under.append(terms)
	var poor: bool = chosen.cost > 0 and chosen.cost > data.money
	under.append(Tap.words("Too expensive right now" if poor else ("Keep %s" if chosen.renewal else "Hire %s") % chosen.name, "plain" if poor else "main")
		.set_enabled(not poor).then(_agree.bind(s.id, chosen.renewal)))
	footer(under)


func _agree(role: String, renewal: bool) -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot pay twice.
	_role = ""
	decide("renew_staff" if renewal else "hire_staff", {"role": role, "person_id": id, "seasons": _seasons})


func handle_back() -> bool:
	if super():
		return true
	if _role == "":
		return false
	_role = ""
	refresh()
	return true
