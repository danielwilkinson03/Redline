extends UiScreen
## Points for teams and drivers.

const SEASON_TABS := [{"id": "calendar", "title": "Calendar"}, {"id": "standings", "title": "Standings"}]

var _table := "teams"


func build() -> void:
	header(data.title)
	var t := Tabs.make(SEASON_TABS, "standings")
	t.picked.connect(go)
	fixed(t)
	var c := Choice.make([{"id": "teams", "title": "Teams"}, {"id": "drivers", "title": "Drivers"}], _table)
	c.picked.connect(func(id: String) -> void:
		_table = id
		refresh())
	fixed(c, 16)
	var p := page(0)
	var rows: Array = data[_table]
	for i in rows.size():
		var r: Dictionary = rows[i]
		var car := r.duplicate()
		car.gap = "%d" % r.points
		p.add_child(TimingRow.make(car, 124))
		p.add_child(Ui.rule())
		if _table == "teams" and i + 1 == data.get("promoted", 0):
			p.add_child(Ui.pad(Ui.text(data.promoted_note, "small", Look.GAIN), 0, 14, 0, 14))
			p.add_child(Ui.rule())
		var falling := int(data.get("relegated", 0))
		if _table == "teams" and falling > 0 and i + 1 == rows.size() - falling:
			p.add_child(Ui.pad(Ui.text(data.relegated_note, "small", Look.LIMIT), 0, 14, 0, 14))
			p.add_child(Ui.rule())
