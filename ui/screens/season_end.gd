extends UiScreen
## How the season ended, and what changes for the next one.


func build() -> void:
	header(data.title)
	var p := page()
	var color := Look.GAIN if data.good else Look.LIMIT if data.bad else Look.CREAM
	p.add_child(Ui.col([Ui.text(data.headline, "hero" if data.headline.length() < 10 else "title", color), Ui.text(data.text)], 16))
	var table := Ui.col([], 0)
	for r: Dictionary in data.table:
		table.add_child(TimingRow.make(r.merged({"gap": "%d" % r.points})))
		table.add_child(Ui.rule())
	p.add_child(table)
	var champions := Ui.col([Ui.text("Champions", "head")], 24)
	for c: Dictionary in data.champions:
		var ribbon := ColorRect.new()
		ribbon.color = Look.col(c.color)
		ribbon.custom_minimum_size.x = 16
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		champions.add_child(Ui.row([ribbon, Ui.col([
			Ui.text(c.series, "small", Look.MUTED),
			Ui.text(c.team, "strong"),
			Ui.text(c.driver),
		], 2)], 28))
	p.add_child(champions)
	for r: Dictionary in data.rules:
		p.add_child(Ui.panel(Ui.col([Ui.text("New rule: %s" % r.title, "head"), Ui.text(r.text, "body", Look.MUTED)], 12)))
	footer([Tap.words(data.button, "main", "season", data.next).then(func() -> void: act("next_season"))])
