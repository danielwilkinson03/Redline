extends UiScreen
## Choose the team to run. Starting asks again if it would replace a career.


func build() -> void:
	header("Choose your team", true)
	var p := page()
	if data.get("problem", "") != "":
		p.add_child(Ui.text(data.problem, "strong", Look.LIMIT))
	p.add_child(Ui.text(data.intro, "body", Look.MUTED))
	var list := Ui.col([], 16)
	for t: Dictionary in data.teams:
		var ribbon := ColorRect.new()
		ribbon.color = Look.col(t.color)
		ribbon.custom_minimum_size.x = 16
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var note := "Strength: %s of %d" % [Look.ordinal(t.place), data.teams.size()]
		if t.starter:
			note = "Good first team. " + note
		var words := Ui.col([Ui.text(t.name, "head"), Ui.text(note, "small", Look.MUTED)], 4)
		list.add_child(Tap.make(Ui.row([ribbon, words], 28), "plain", t.name).then(_show_team.bind(t)))
	p.add_child(list)


func _show_team(t: Dictionary) -> void:
	var inside := Ui.col([
		Ui.text(t.name, "title"),
		Ui.text(t.blurb, "body", Look.MUTED),
		Ui.fact("Home", t.home),
		Ui.fact("Drivers", "\n".join(t.drivers)),
		Ui.fact("Money", Look.money(t.money)),
	], 24)
	for area: String in ["power", "grip", "cooling", "reliability"]:
		inside.add_child(Ui.stat(area.capitalize(), t.ratings[area]))
	inside.add_child(Ui.space(8))
	inside.add_child(Tap.words("Take charge", "main").then(func() -> void:
		if data.replaces == "":
			act("start_career", {"id": t.id})
		else:
			handle_back()
			_ask_to_replace(t)))
	open_sheet(inside)


func _ask_to_replace(t: Dictionary) -> void:
	open_sheet(Ui.col([
		Ui.text("Replace your career?", "title"),
		Ui.text("%s.\n\nStarting with %s erases it. This cannot be undone." % [data.replaces, t.name], "body", Look.MUTED),
		Tap.words("Keep my career", "main").then(func() -> void: act("back")),
		Tap.words("Erase it and start", "limit").then(func() -> void: act("start_career", {"id": t.id})),
	]))
