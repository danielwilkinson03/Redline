extends UiScreen
## The season's races, and what this year's rule change means.

const SEASON_TABS := [{"id": "calendar", "title": "Calendar"}, {"id": "standings", "title": "Standings"}]


func build() -> void:
	header(data.title)
	var t := Tabs.make(SEASON_TABS, "calendar")
	t.picked.connect(go)
	fixed(t)
	var p := page(0)
	for rule: Dictionary in data.rules:
		p.add_child(Ui.panel(Ui.col([Ui.text(rule.title, "head"), Ui.text(rule.text, "body", Look.MUTED)], 12)))
		p.add_child(Ui.space(40))
	for r: Dictionary in data.rounds:
		var now: bool = r.state == "next"
		var map := TrackMap.make(r.points, 170)
		map.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		map.custom_minimum_size.x = 220
		map.inset = 14
		map.road_width = 7
		map.road = Look.CREAM if now else Look.MUTED
		var result := Ui.text(r.get("result", ""), "strong" if now else "num", Look.CREAM, false)
		var line := Ui.row([map, Ui.col([
			Ui.text(r.name, "head", Look.CREAM if r.state != "done" else Look.MUTED),
			Ui.text(r.note, "small", Look.MUTED),
		], 2), result], 36)
		(line.get_child(1) as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_child(Ui.panel(line, Look.RAISED, 24, 16) if now else Ui.pad(line, 24, 16, 24, 16))
		if r.get("open", false):
			p.add_child(Ui.pad(Tap.words("See the event").then(func() -> void: go("event")), 24, 0, 24, 24))
		p.add_child(Ui.rule())
