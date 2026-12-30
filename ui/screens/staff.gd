extends UiScreen
## The three people who make you better at decisions, parts and pit stops.

const TEAM_TABS := [{"id": "staff", "title": "Staff"}, {"id": "base", "title": "Home base"}, {"id": "sponsors", "title": "Sponsors"}]


func build() -> void:
	header("Team", false, Ui.text(Look.money(data.money), "num", Look.CREAM, false))
	var t := Tabs.make(TEAM_TABS, "staff")
	t.picked.connect(go)
	fixed(t)
	var p := page(64)
	for s: Dictionary in data.staff:
		var c := Ui.col([
			Ui.row([Ui.col([
				Ui.text(s.name, "head"),
				Ui.text("%s, %s a race" % [s.role, Look.money(s.pay)], "body", Look.MUTED),
			], 2), Ui.text(str(roundi(s.skill)), "bignum", Look.CREAM, false)]),
			TickGauge.make(s.skill / 100.0),
			Ui.text(s.effect, "body"),
			Tap.words("See who else is available").then(_candidates.bind(s)),
		], 20)
		p.add_child(c)


func _candidates(s: Dictionary) -> void:
	var sheet := [null]
	var options: Array = s.candidates.map(func(x: Dictionary) -> Dictionary:
		return {"id": x.id, "title": "%s, %d" % [x.name, roundi(x.skill)], "note": "%s %s a race" % [x.note, Look.money(x.pay)]})
	var body := Ui.col([Ui.text("Replace %s?" % s.name, "head"),
		Ui.text("Leaving early costs %s." % Look.money(s.exit_cost), "body", Look.MUTED)])
	if options.is_empty():
		body.add_child(Ui.text("Nobody is available right now. New people appear after each race.", "body"))
	else:
		var hire := Tap.words("Hire", "main").set_enabled(false)
		var c := Choice.make(options, "", true)
		c.picked.connect(func(_id: String) -> void: hire.set_enabled(true))
		body.add_child(c)
		body.add_child(hire.then(func() -> void:
			sheet[0].close()
			act("hire_staff", {"role": s.id, "person_id": c.chosen})))
	body.add_child(Tap.words("Keep %s" % s.name.get_slice(" ", 0), "bare").then(func() -> void: sheet[0].close()))
	sheet[0] = open_sheet(body)
