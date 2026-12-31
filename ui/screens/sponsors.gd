extends TeamPage
## Sponsors: three spaces on the car. Each deal pays by the month and sets a goal for every race.


func build() -> void:
	header("Sponsors", true, balance(data.money))
	var p := wide_page()
	for space: Dictionary in data.spaces:
		var deals: Array = data.deals.filter(func(d: Dictionary) -> bool: return d.slot == space.id)
		var offers: Array = data.offers.filter(func(o: Dictionary) -> bool: return o.slot == space.id)
		p.add_child(strip(space.title, "" if not deals.is_empty() else "Empty. Choose one offer." if not offers.is_empty() else "Empty. New offers come when the season ends."))
		for d: Dictionary in deals:
			p.add_child(_deal(d))
		if deals.is_empty():
			for o: Dictionary in offers:
				p.add_child(_offer(o))
	p.add_child(loose(Ui.text(data.standing, "small", Look.MUTED)))


func _deal(d: Dictionary) -> Control:
	var rows: Array = []
	if d.goal != "":
		rows = [Ui.text("Goal for the next race", "small", Look.MUTED), Ui.text(d.goal, "strong"), Ui.fact("Reward", Look.money(d.goal_pay), Look.GAIN)]
	if d.note != "":
		rows.append(Ui.text(d.note, "small", Look.MUTED))
	var facts := [["Each month", Look.money(d.pays)]]
	if d.met != "":
		facts.append(["Goals met", d.met])
	return card(_logo(d.name), {"name": d.name, "title": "Signed for this season", "icon": "check", "rows": rows, "facts": facts})


func _offer(o: Dictionary) -> Control:
	var safe: bool = o.kind == "safe"
	return card(_logo(o.name), {"name": o.name, "icon": "check" if safe else "chart", "title": "Steady money, easier goals" if safe else "Bigger rewards, harder goals",
		"rows": [Ui.fact("Each month", Look.money(o.pays)), Ui.fact("Each race goal you meet", "About %s" % Look.money(o.bonus))],
		"facts": [["This season", "%s to %s" % [Look.money(o.low), Look.money(o.high)]]],
		"buttons": [button("Sign", o.name, _ask_sign.bind(o))]})


func _ask_sign(o: Dictionary) -> void:
	ask("Sign %s?" % o.name, "They set a goal before every race, and pay a reward each time you meet it. The deal lasts until the season ends.", [
		Ui.fact("If you meet no goals", Look.money(o.low)),
		Ui.fact("If you meet as many as most teams", Look.money(o.expected)),
		Ui.fact("If you meet them all", Look.money(o.high)),
	], "Sign for this season", func() -> void: decide("sign_sponsor", {"id": o.id}))


## The first letters of the first two words, on a made-up company's behalf.
func _logo(company: String) -> Control:
	var letters := ""
	for word in company.split(" ", false).slice(0, 2):
		letters += word.left(1).to_upper()
	return emblem("", letters)
