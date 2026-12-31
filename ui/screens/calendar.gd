extends UiScreen
## The season's races, each with a page of its own, and what this year's rule change means.


func build() -> void:
	header(data.title)
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(16)
	for r: Dictionary in data.rounds:
		p.add_child(_round(r))
	for rule: Dictionary in data.rules:
		p.add_child(Ui.space(16))
		p.add_child(Ui.panel(Ui.col([Ui.text(rule.title, "head"), Ui.text(rule.text, "body", Look.MUTED)], 12)))


func _round(r: Dictionary) -> Control:
	var now: bool = r.state == "next"
	var map := TrackMap.make(r.points, 150)
	map.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	map.custom_minimum_size.x = 200
	map.inset = 14
	map.road_width = 7
	map.road = Look.CREAM if r.state != "done" else Look.MUTED
	var result := Ui.text(r.get("result", ""), "head" if r.state == "done" else "strong", Look.CREAM, false)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := Ui.col([Ui.text(r.name, "head", Look.CREAM if r.state != "done" else Look.MUTED), Ui.text(r.note, "small", Look.MUTED)], 2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	if r.state != "done" and r.get("tip", "") != "":
		words.add_child(Ui.text(r.tip, "small"))
	var line := Ui.row([map, words, result], 32)
	if r.get("open", false):
		words.add_child(Ui.text("See the event", "strong", Look.GAIN))
		return Tap.make(line, "plain", "See the event").then(func() -> void: go("event"))
	if r.get("race_id", "") == "":
		return Ui.panel(line, Color(Look.PANEL, 0.6), 40, 20)
	return Tap.make(line, "chosen" if now else "plain", "%s, %s" % [r.name, r.note]).then(func() -> void:
		act("go", {"screen": "round", "view": r.race_id}))
