extends UiScreen
## Home base: four buildings, one builder. Pick what to expand next.

var _pick := ""


func build() -> void:
	header("Headquarters", true, balance(data.money))
	var p := page(36)
	var busy: bool = data.get("building") != null
	if busy:
		p.add_child(Ui.panel(Ui.col([
			Ui.fact("Expanding: " + data.building.title, data.building.when),
			Gauge.make(data.building.progress),
		], 16)))
	var chosen := {}
	for b: Dictionary in data.buildings:
		var on: bool = b.id == _pick
		if on:
			chosen = b
		var soft := Look.CREAM if on else Look.MUTED
		var full: bool = b.level >= b.max_level
		var poor: bool = not full and b.cost > data.money
		var lines := Ui.col([
			Ui.row([Ui.text(b.title, "head"), Ui.text("Level %d" % b.level, "strong", Look.CREAM, false)]),
			Ui.text(b.now, "body", soft),
			Ui.text("Fully expanded." if full else "%s, %s%s" % [Look.money(b.cost), b.time, ". Too expensive right now." if poor else "."], "body"),
		], 8)
		if on:
			for c: Array in b.changes:
				lines.add_child(Ui.shift(c[0], c[1], c[2], c[3]))
		var tap := Tap.make(Ui.row([Ui.icon(b.icon, 130), lines], 36), "chosen" if on else "plain", b.title)
		tap.set_enabled(not full)
		p.add_child(tap.then(func() -> void:
			_pick = "" if _pick == b.id else str(b.id)
			refresh()))
	var word := "Choose a building"
	var ready_to := false
	var under: Array = []
	if not chosen.is_empty():
		ready_to = not busy and chosen.cost <= data.money
		word = "Expand for %s" % Look.money(chosen.cost)
		if not ready_to:
			word = "Builders are busy" if busy else "Too expensive right now"
		under.append(money_effect(chosen.effect))
	under.append(Tap.words(word, "main" if ready_to else "plain").set_enabled(ready_to).then(_expand))
	footer(under)


func _expand() -> void:
	var id := _pick
	_pick = ""  # So a second tap cannot pay twice.
	decide("expand_building", {"id": id})
