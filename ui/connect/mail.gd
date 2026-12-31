extends UiConnector

## Letters that were unread when the page opened. They stay under "New" until the player leaves.
var _fresh: Array = []


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	for letter: Dictionary in career.mail:
		if not letter.read and not letter.id in _fresh:
			_fresh.append(letter.id)
	return {"subtitle": "Season %d, week %d" % [career.season, career.week], "items": Mailbox.items(app.game, _fresh)}


## Leaving the page is what marks its letters as read.
func closing() -> void:
	if app.game.session == null or _fresh.is_empty():
		return
	for id: int in _fresh:
		app.game.session.career.read_mail(id)
	app.game.save()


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
