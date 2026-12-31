extends UiScreen
## How the season ended, and what changes for the next one.


func build() -> void:
	header(data.title)
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(40)
	p.add_child(SeriesCrest.make(data.series, 260))
	var color := Look.GAIN if data.good else Look.LIMIT if data.bad else Look.CREAM
	var words := [Ui.text(data.headline, "hero" if data.headline.length() < 10 else "title", color), Ui.text(data.text)]
	for l: Label in words:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(Ui.col(words, 16))
	if data.get("invitation") != null:
		var answer := Choice.make([
			{"id": "yes", "title": "Join them", "note": "Faster rivals, and more money"},
			{"id": "no", "title": "Stay here", "note": "Another season to get ready"},
		], "yes" if data.invitation.accepted else "no")
		answer.picked.connect(func(id: String) -> void: act("answer_invitation", {"accept": id == "yes"}))
		p.add_child(Ui.col([Ui.text("The %s invites you" % data.invitation.series, "head"), answer], 16))
	p.add_child(SeasonPage.band("Final standings"))
	p.add_child(SeasonTable.make("Team", [{"title": "Points", "wide": 200}],
		data.table.map(func(r: Dictionary) -> Dictionary: return r.merged({"cells": ["%d" % r.points]}))))
	p.add_child(SeasonPage.band("Champions"))
	for c: Dictionary in data.champions:
		p.add_child(Ui.panel(Ui.row([SeriesCrest.make(c.series_id, 170), Ui.col([
			Ui.text(c.series, "small", Look.MUTED), Ui.text(c.team, "head"), Ui.text(c.driver)], 0)], 32), Look.PANEL, 32, 20))
	for r: Dictionary in data.rules:
		p.add_child(Ui.panel(Ui.col([Ui.text("New rule: %s" % r.title, "head"), Ui.text(r.text, "body", Look.MUTED)], 12)))
	footer([Tap.words(data.button, "main", "season", data.next).then(func() -> void: act("next_season"))])
