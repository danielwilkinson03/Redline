extends UiScreen
## One race of the season. Before it, what the track asks for and what sponsors want. After it, the result.

var _view := ""


func build() -> void:
	header(data.title, true)
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(36)
	if data.order.is_empty():
		_ahead(p)
	else:
		_result(p)


func _ahead(p: VBoxContainer) -> void:
	var map := TrackMap.make(data.points, 560)
	map.road = Look.CREAM
	map.road_width = 11
	p.add_child(map)
	var facts := Ui.row([], 16)
	for f: Dictionary in data.facts:
		var words := [Ui.text(f.title, "small", Look.MUTED), Ui.text(f.value, "head")]
		for l: Label in words:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		facts.add_child(Ui.panel(Ui.col(words, 0), Look.PANEL, 16, 18))
	p.add_child(facts)
	p.add_child(Ui.text(data.blurb, "body", Look.MUTED))
	if not data.goals.is_empty():
		p.add_child(SeasonPage.band("What sponsors want"))
		var goals := Ui.col([], 18)
		for g: Dictionary in data.goals:
			var pay := Ui.text(Look.money(g.pay), "strong", Look.GAIN, false)
			pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			goals.add_child(Ui.row([Ui.col([Ui.text(g.text, "strong"), Ui.text(g.sponsor, "small", Look.MUTED)], 0), pay]))
		p.add_child(Ui.panel(goals))
	p.add_child(SeasonPage.band("The track"))
	if not data.problem.is_empty():
		p.add_child(Ui.col([Ui.text(data.problem.title, "head"), Ui.text(data.problem.get("problem", ""), "body", Look.MUTED)], 10))
	for d: Dictionary in data.demands:
		p.add_child(Ui.col([Ui.fact(d.title, d.word), Gauge.make(d.value)], 6))


func _result(p: VBoxContainer) -> void:
	p.add_child(SeasonPage.podium(data.podium))
	p.add_child(SeasonTable.make("Driver", [{"title": "Points", "wide": 200}], data.order.map(func(r: Dictionary) -> Dictionary:
		return {"pos": "Out" if r.place == 0 else r.place, "name": r.name, "color": r.color, "mine": r.mine, "out": r.place == 0,
			"cells": ["%d" % r.points if r.points > 0 else "-"]})))
	for note: Dictionary in data.notes:
		p.add_child(Ui.fact(note.title, note.value))
