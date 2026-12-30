extends UiScreen
## Home base: four buildings, one builder. Pick what to expand next.

const TEAM_TABS := [{"id": "staff", "title": "Staff"}, {"id": "base", "title": "Home base"}, {"id": "sponsors", "title": "Sponsors"}]

var _pick := ""


func build() -> void:
	header("Team", false, Ui.text(Look.money(data.money), "num", Look.CREAM, false))
	var t := Tabs.make(TEAM_TABS, "base")
	t.picked.connect(go)
	fixed(t)
	var p := page(36)
	if data.get("building") != null:
		p.add_child(Ui.panel(Ui.col([
			Ui.fact("Expanding: " + data.building.title, data.building.when),
			TickGauge.make(data.building.progress),
		], 16)))
	for b: Dictionary in data.buildings:
		var on: bool = b.id == _pick
		var soft := Look.CREAM if on else Look.MUTED
		var poor: bool = b.cost > data.money
		var full: bool = b.level >= b.max_level
		var inside := Ui.row([Ui.icon(b.icon, 130), Ui.col([
			Ui.row([Ui.text(b.title, "head"), Ui.text("Level %d" % b.level, "strong", Look.CREAM, false)]),
			Ui.text(b.now, "body", soft),
			Ui.text("Fully expanded" if full else "Next: %s %s, %s%s" % [b.next, Look.money(b.cost), b.time, ". Too expensive right now." if poor else "."], "body"),
		], 8)], 36)
		var tap := Tap.make(inside, "chosen" if on else "plain", b.title)
		tap.set_enabled(not full and not poor)
		p.add_child(tap.then(func() -> void:
			_pick = "" if _pick == b.id else str(b.id)
			refresh()))
	var busy: bool = data.get("building") != null
	var word := "Builders are busy" if busy else ("Choose a building" if _pick == "" else "Expand")
	var ready_to: bool = _pick != "" and not busy
	footer([Tap.words(word, "main" if ready_to else "plain").set_enabled(ready_to).then(_expand)])


func _expand() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot pay twice.
	act("expand_building", {"id": id})
	refresh()
