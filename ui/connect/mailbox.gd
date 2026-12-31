class_name Mailbox
## Everything waiting for the player: notices, news, and jobs that need an answer.
## Each is {id, title, text, options}. No options means it only needs reading.

## Where each kind of thing to do is dealt with: [screen, title, button].
const TO_DO := {
	"sponsor": ["sponsors", "Sponsor space free", "See offers"],
	"budget": ["car", "The departments need a budget", "Set the budget"],
	"staff_empty": ["staff", "A job is empty", "See staff"],
	"staff_contract": ["staff", "Contract ending", "See staff"],
	"stand_in": ["drivers", "You need a driver", "See drivers"],
	"driver_contract": ["drivers", "Contract ending", "See drivers"],
	"prospect": ["young", "Young driver found", "See young drivers"],
}

const NOTICE := "notice "

## To-do items put off this week, kept while the game is open.
static var _later := {}


static func items(game: UiGame) -> Array:
	var career: Career = game.session.career
	var team: TeamWorld = game.session.team
	var letters := []
	for notice: String in game.notices:
		letters.append({"id": NOTICE + notice, "title": "Saved game", "text": notice, "options": []})
	var asked := team.dilemma()
	if not asked.is_empty():
		letters.append({"id": "dilemma", "title": asked.title, "text": "%s: \"%s\"" % [asked.from, asked.text],
			"options": range(asked.answers.size()).map(func(i: int) -> Dictionary:
				return {"id": str(i), "title": asked.answers[i].text, "note": asked.answers[i].note})})
	if not career.news.is_empty():
		var lines: Array = game.latest_news().map(func(n: Dictionary) -> String: return n.text)
		letters.append({"id": "news", "title": "News", "text": "\n".join(lines), "options": []})
	var offer := career.open_event()
	if not offer.is_empty() and _later.get(offer.race_id) != _this_week(career):
		var event := SpecialEvents.find(offer.id)
		letters.append({"id": offer.race_id, "title": "Special event: %s" % event.title,
			"text": "%s, at %s. This week only, and yours to take or leave." % [event.twist, game.track(offer.track_id).get("name", "")],
			"options": [{"id": "event", "title": "See the event"}, {"id": "later", "title": "Not now"}]})
	for job: Dictionary in team.to_do(career.player_team_id):
		# One letter covers every empty sponsor space, since they all lead to the same screen.
		var id := "sponsor" if job.type == "sponsor" else "%s %s" % [job.type, job.id]
		if _later.get(id) == _this_week(career) or letters.any(func(l: Dictionary) -> bool: return l.id == id):
			continue
		var how: Array = TO_DO.get(job.type, ["staff", "To do", "Have a look"])
		letters.append({"id": id, "title": how[1], "text": job.text,
			"options": [{"id": how[0], "title": how[2]}, {"id": "later", "title": "Not now"}]})
	return letters


## True when there is something the player should not miss: news that concerns their own
## team, or an invitation that lasts only this week.
static func has_news(game: UiGame) -> bool:
	return not game.notices.is_empty() or not game.session.team.dilemma().is_empty() or not game.session.career.open_event().is_empty() or game.session.career.news.any(func(n: Dictionary) -> bool: return n.team_id in ["", game.team_id()])


## Returns why the answer could not be taken, or "".
static func answer(game: UiGame, id: String, option: String) -> String:
	if id == "dilemma":
		if game.session.live != null:
			return "Finish the race first. This can wait until the cars are home."
		var result: Dictionary = game.session.team.answer_dilemma(int(option))
		if not result.ok:
			return result.reason
		game.save()
	elif id.begins_with(NOTICE):
		game.notices.erase(id.trim_prefix(NOTICE))
	elif id == "news":
		game.news_read()
		game.save()
	elif option == "later":
		_later[id] = _this_week(game.session.career)
	return ""


static func _this_week(career: Career) -> String:
	return "%d %d %d" % [career.career_seed, career.season, career.week]
