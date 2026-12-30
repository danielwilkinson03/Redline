extends UiScreen
## Team home: what needs a decision, the next race, and how things are going.


func build() -> void:
	var right := Ui.row([
		Ui.text(Look.money(data.money), "num", Look.LIMIT if data.money < 0 else Look.CREAM, false),
		Tap.glyph("settings", "Settings").then(func() -> void: go("settings")),
	], 8)
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	header(data.team, false, right)
	var p := page()

	var race: Dictionary = data.next_race
	var step: Dictionary = data.next_step
	var map := TrackMap.make(race.points, 400)
	map.road = Look.CREAM
	map.road_width = 9
	p.add_child(Ui.col([
		Ui.text("Special event: %s" % race.event if race.get("event", "") != "" else "Round %d of %d, %s" % [race.round, race.rounds, race.series], "small", Look.MUTED),
		Ui.text(race.name, "title"),
		map,
		Ui.text(race.problem, "body", Look.MUTED),
	], 12))

	if data.get("inbox", []).is_empty():
		p.add_child(Ui.text("Nothing needs you right now.", "body", Look.MUTED))
	else:
		var item: Dictionary = data.inbox[0]
		var more: int = data.inbox.size() - 1
		var inside := Ui.col([
			Ui.text(item.title, "head"),
			Ui.text(item.text, "body", Look.MUTED),
		], 16)
		if item.options.is_empty():
			inside.add_child(Tap.words("OK").then(func() -> void: act("answer", {"id": item.id, "option": ""})))
		else:
			var answers := Choice.make(item.options, "", item.options.size() > 2)
			answers.picked.connect(func(id: String) -> void: act("answer", {"id": item.id, "option": id}))
			inside.add_child(answers)
		if more > 0:
			inside.add_child(Ui.text("%d more after this" % more, "small", Look.MUTED))
		p.add_child(Ui.panel(inside))

	var s: Dictionary = data.season
	if s.places.is_empty():
		p.add_child(Ui.text(s.headline, "head"))
	else:
		p.add_child(_season(s, race.rounds))
	var goal: Dictionary = data.goal
	p.add_child(Ui.col([
		Ui.fact(goal.title, goal.now),
		TickGauge.make(goal.value),
		Ui.text(goal.note, "small", Look.MUTED),
	], 12))

	footer([Tap.words(step.title, "main", "season", step.get("note", "")).then(func() -> void: act("next_step"))])


func _season(s: Dictionary, rounds: int) -> Control:
	var chart := LineChart.make([{"name": Look.ordinal(s.places[-1]), "color": data.color, "values": s.places, "span": rounds}], 1, s.teams, 300)
	chart.top_label = "1st"
	chart.bottom_label = Look.ordinal(s.teams)
	return Ui.col([Ui.text(s.headline, "head"), chart], 24)
