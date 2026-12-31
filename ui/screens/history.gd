extends UiScreen
## The career so far: what has been won, and every season's place.


func build() -> void:
	header("History")
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(24)
	var totals := Ui.row([], 16)
	for t: Dictionary in data.totals:
		var words := [Ui.text(t.value, "title"), Ui.text(t.title, "small", Look.MUTED)]
		for l: Label in words:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
		totals.add_child(Ui.panel(Ui.col(words, 0), Look.DEEP, 8, 20))
	p.add_child(totals)
	p.add_child(SeasonPage.band("Seasons"))
	for s: Dictionary in data.seasons:
		p.add_child(_season(s))
	if not data.events.is_empty():
		p.add_child(SeasonPage.band("Special events"))
	for e: Dictionary in data.events:
		var result := Ui.text(e.result, "head", Look.CREAM, false)
		result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_child(Ui.panel(Ui.row([Ui.col([Ui.text(e.title, "strong"), Ui.text(e.note, "small", Look.MUTED),
			Ui.text("Prize: %s" % (Look.money(e.prize) if e.prize > 0 else "none"), "small", Look.MUTED)], 2), result]), Look.PANEL, 40, 22))


func _season(s: Dictionary) -> Control:
	var place := Ui.text(Look.ordinal(s.place) if s.place > 0 else "-", "title", Look.GAIN if s.place == 1 else Look.CREAM, false)
	place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := Ui.col([Ui.text("Season %d" % s.season, "head"), Ui.text("%s, %s" % [s.series_name, s.team], "body"), Ui.text(s.note, "small", Look.MUTED)], 2)
	if s.champions != "":
		words.add_child(Ui.text("Champions: %s" % s.champions, "small", Look.MUTED))
	if s.move != "":
		words.add_child(Ui.text(s.move, "small", Look.GAIN if s.move == "Moved up" else Look.LIMIT))
	return Ui.panel(Ui.row([SeriesCrest.make(s.series, 170), words, place], 32), Look.PANEL, 32, 24)
