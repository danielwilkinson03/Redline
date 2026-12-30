extends UiScreen
## An invitation to a special event. Shows its rules, risks and prizes, then asks yes or no.


func build() -> void:
	header(data.title, true, balance(data.money))
	var p := page()
	var map := TrackMap.make(data.track.points, 260)
	map.road = Look.CREAM
	map.road_width = 9
	p.add_child(Ui.col([
		Ui.text("Special event at %s" % data.track.name, "small", Look.MUTED),
		Ui.text(data.twist, "title"),
		Ui.text(data.text, "body", Look.MUTED),
	], 12))
	p.add_child(map)
	var facts := Ui.col([], 12)
	for f: Dictionary in data.facts:
		facts.add_child(Ui.fact(f.title, f.value))
	facts.add_child(Ui.fact("This track", data.track.problem))
	p.add_child(facts)

	p.add_child(Ui.col([Ui.text("What you keep", "head"), Ui.text(data.keep, "body", Look.MUTED)], 12))
	p.add_child(Ui.col([Ui.text("What could go wrong", "head"), Ui.text(data.risk, "body", Look.MUTED)], 12))
	var prizes := Ui.col([Ui.text("Prizes for each car", "head")], 12)
	var count: int = data.prizes.size()
	for i in mini(3, count):
		prizes.add_child(Ui.fact(Look.ordinal(i + 1), Look.money(data.prizes[i])))
	if count > 3:
		prizes.add_child(Ui.fact("4th to %s" % Look.ordinal(count), "%s down to %s" % [Look.money(data.prizes[3]), Look.money(data.prizes[-1])]))
	prizes.add_child(Ui.fact("%s and below" % Look.ordinal(count + 1), "Nothing"))
	p.add_child(prizes)
	p.add_child(Ui.panel(Ui.col([
		Ui.text("Passing on it costs nothing", "strong"),
		Ui.text("Events score no championship points, and no rival gains if you stay home. Once you enter, the fee is spent and the race has to be run.", "body", Look.MUTED),
	], 10)))

	var under: Array = []
	if data.can_enter:
		under.append(money_effect(data.effect))
		under.append(Tap.words("Enter for %s" % Look.money(data.fee), "main").then(func() -> void: act("enter_event")))
	else:
		under.append(Ui.text("The entry fee is %s, more than the team has." % Look.money(data.fee), "body", Look.LIMIT))
	under.append(Tap.words("Not this time").then(func() -> void: act("back")))
	footer(under)
