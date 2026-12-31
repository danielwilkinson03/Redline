extends UiScreen
## Points for teams and drivers. Tapping a rival team opens what you have noticed about it.

var _table := "teams"


func build() -> void:
	header(data.title)
	fixed(SeasonPage.subtitle(data.subtitle))
	var tabs := Choice.make([{"id": "teams", "title": "Teams"}, {"id": "drivers", "title": "Drivers"}], _table)
	tabs.picked.connect(func(id: String) -> void:
		_table = id
		_scroll.scroll_vertical = 0
		refresh())
	fixed(tabs)
	var p := page(40)
	p.add_child(SeriesCrest.make(data.series, 230))
	var table := SeasonTable.make("Team" if _table == "teams" else "Driver", [{"title": "Points", "wide": 200}], _rows())
	table.picked.connect(func(id: String) -> void:
		for team: Dictionary in data.teams:
			if team.id == id:
				_open_notebook(team))
	p.add_child(table)
	if _table == "teams":
		p.add_child(Ui.text("Tap a rival to read your notes on how they race.", "small", Look.MUTED))
		p.add_child(_goal())


func _rows() -> Array:
	var rows: Array = data[_table].map(func(r: Dictionary) -> Dictionary: return r.merged({"cells": ["%d" % r.points]}))
	if _table == "drivers":
		return rows
	for r: Dictionary in rows:
		if r.has("notebook"):
			r.merge({"opens": r.id, "spoken": "Your notes on %s" % r.name})
	var rising := int(data.get("promoted", 0))
	var falling := int(data.get("relegated", 0))
	if rising > 0 and rows.size() >= rising:
		rows[rising - 1].after = {"text": data.promoted_note, "bad": false}
	if falling > 0 and rows.size() > falling:
		rows[rows.size() - falling - 1].after = {"text": data.relegated_note, "bad": true}
	return rows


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
