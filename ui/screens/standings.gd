extends UiScreen
## Points for teams and drivers. Tapping a rival team opens what you have noticed about it.

var _table := "teams"


func build() -> void:
	header(data.title)
	var c := Choice.make([{"id": "teams", "title": "Teams"}, {"id": "drivers", "title": "Drivers"}], _table)
	c.picked.connect(func(id: String) -> void:
		_table = id
		refresh())
	fixed(c, 16)
	var p := page(0)
	if _table == "teams":
		p.add_child(_goal())
		p.add_child(Ui.space(40))
		p.add_child(Ui.pad(Ui.text("Tap a rival to read your notes on how they race.", "small", Look.MUTED), 0, 0, 0, 14))
	var rows: Array = data[_table]
	for i in rows.size():
		var r: Dictionary = rows[i]
		var car := r.duplicate()
		car.gap = "%d" % r.points
		var line := TimingRow.make(car, 124)
		if r.has("notebook"):
			var open := Tap.make(line, "bare", "Your notes on %s" % r.name).then(_open_notebook.bind(r))
			open.custom_minimum_size.y = Look.TAP
			p.add_child(open)
		else:
			p.add_child(line)
		p.add_child(Ui.rule())
		if _table == "teams" and i + 1 == data.get("promoted", 0):
			p.add_child(Ui.pad(Ui.text(data.promoted_note, "small", Look.GAIN), 0, 14, 0, 14))
			p.add_child(Ui.rule())
		var falling := int(data.get("relegated", 0))
		if _table == "teams" and falling > 0 and i + 1 == rows.size() - falling:
			p.add_child(Ui.pad(Ui.text(data.relegated_note, "small", Look.LIMIT), 0, 14, 0, 14))
			p.add_child(Ui.rule())


func _open_notebook(team: Dictionary) -> void:
	var s := [null]
	var notes: Dictionary = team.notebook
	var lines := Ui.col([Ui.text(team.name, "head"), Ui.text(notes.seen, "small", Look.MUTED)])
	for note: String in notes.notes:
		lines.add_child(Ui.text(note, "strong"))
	if notes.notes.is_empty():
		lines.add_child(Ui.text(notes.empty, "body"))
	if notes.reads_you != "":
		lines.add_child(Ui.rule())
		lines.add_child(Ui.text("What they know about you", "small", Look.MUTED))
		lines.add_child(Ui.text(notes.reads_you, "body"))
	lines.add_child(Tap.words("Close", "bare").then(func() -> void: s[0].close()))
	s[0] = open_sheet(lines)


## How the season is going, and what it is worth.
func _goal() -> Control:
	var goal: Dictionary = data.goal
	return Ui.col([
		Ui.text(data.season.headline, "head") if data.season.places.is_empty() else _season(data.season, data.rounds), Ui.space(20),
		Ui.fact(goal.title, goal.now), Gauge.make(goal.value), Ui.text(goal.note, "small", Look.MUTED),
	], 12)


func _season(s: Dictionary, rounds: int) -> Control:
	var chart := LineChart.make([{"name": Look.ordinal(s.places[-1]), "color": data.color, "values": s.places, "span": rounds}], 1, s.teams, 300)
	chart.top_label = "1st"
	chart.bottom_label = Look.ordinal(s.teams)
	return Ui.col([Ui.text(s.headline, "head"), chart], 24)
