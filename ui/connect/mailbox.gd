class_name Mailbox
## Everything waiting for the player: notices, news, and jobs that need an answer.
## Each is {id, title, text, options}. No options means it only needs reading.

## Where each kind of thing to do is dealt with: [screen, title, button].
const TO_DO := {
	"sponsor": ["sponsors", "Sponsor space free", "See offers"],
	"project": ["car", "The workshop is idle", "Build a part"],
	"staff_empty": ["staff", "A job is empty", "See staff"],
	"staff_contract": ["staff", "Contract ending", "See staff"],
	"stand_in": ["drivers", "You need a driver", "See drivers"],
	"driver_contract": ["drivers", "Contract ending", "See drivers"],
	"prospect": ["drivers", "Young driver found", "See drivers"],
}

## To-do items put off this week, kept while the game is open.
static var _later := {}


static func items(game: UiGame) -> Array:
	var career: Career = game.session.career
	var team: TeamWorld = game.session.team
	var letters := []
	for notice: String in game.notices:
		letters.append({"id": "notice", "title": "Saved game", "text": notice, "options": []})
	if not career.news.is_empty():
		var lines: Array = game.latest_news().map(func(n: Dictionary) -> String: return n.text)
		letters.append({"id": "news", "title": "News", "text": "\n".join(lines), "options": []})
	for job: Dictionary in team.to_do(career.player_team_id):
		var id := "%s %s" % [job.type, job.id]
		if _later.get(id) == _this_week(career):
			continue
		var how: Array = TO_DO.get(job.type, ["staff", "To do", "Have a look"])
		letters.append({"id": id, "title": how[1], "text": job.text,
			"options": [{"id": how[0], "title": how[2]}, {"id": "later", "title": "Not now"}]})
	return letters


## True when something has happened to the player's own team that they should not miss.
static func has_news(game: UiGame) -> bool:
	return not game.notices.is_empty() or game.session.career.news.any(func(n: Dictionary) -> bool: return n.team_id == game.team_id())


static func answer(game: UiGame, id: String, option: String) -> void:
	if id == "notice":
		game.notices.pop_front()
	elif id == "news":
		game.news_read()
		game.save()
	elif option == "later":
		_later[id] = _this_week(game.session.career)


static func _this_week(career: Career) -> String:
	return "%d %d %d" % [career.career_seed, career.season, career.week]
