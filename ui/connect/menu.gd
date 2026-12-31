extends UiConnector


func needs_career() -> bool:
	return false


func get_data() -> Dictionary:
	var d: Dictionary = UiApp.sample("menu")
	# Hidden until the race weekend is real.
	d.quick_race = ResourceLoader.exists("res://ui/connect/race_weekend.gd")
	d.erase("continue")
	if app.game.has_career():
		d["continue"] = {"note": app.game.about()}
	d.note = app.game.problem
	return d


func on_action(name: String, _payload: Dictionary) -> bool:
	match name:
		"quick_race":
			app.game.start_quick_race()
			app.game.go_racing()
			return true
		"continue_career":
			if not app.game.open_career():
				app.refresh()
				return true
			app.go("home")
			if app.game.session.live != null:
				app.game.go_racing()
			elif not app.game.notices.is_empty():
				app.go("mail")
			return true
	return false
