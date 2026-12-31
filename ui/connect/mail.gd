extends UiConnector


func get_data() -> Dictionary:
	app.game.news_shown = app.game.latest_news()
	return {"items": Mailbox.items(app.game)}


func on_action(name: String, payload: Dictionary) -> bool:
	if name != "answer":
		return false
	var problem := Mailbox.answer(app.game, payload.id, payload.option)
	if problem != "":
		screen.tell("That didn't work", problem)
		return true
	if UiApp.SCREENS.has(payload.option):
		app.go(payload.option)
	else:
		app.refresh.call_deferred()
	return true
