class_name Mailbox
## Everything in the player's mail: questions, notices, jobs, and letters from the career.
## Each is {id, part, from, title, text, options, kind?, face?, when?}, where part is "asks" for what
## needs an answer or an OK, "new" for unread letters and "old" for the rest.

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
## How many letters already read are still shown.
const OLD_SHOWN := 12

## To-do items put off this week, kept while the game is open.
static var _later := {}


## fresh: ids of letters to call new even though they have been marked as read.
static func items(game: UiGame, fresh: Array = []) -> Array:
	var found := _asks(game)
	var old := []
	for letter: Dictionary in game.session.career.mail:
		var is_new: bool = not letter.read or letter.id in fresh
		(found if is_new else old).append({"id": str(int(letter.id)), "part": "new" if is_new else "old", "from": letter.from, "title": letter.title,
			"text": letter.text, "when": "season %d, week %d" % [letter.season, letter.week], "options": []})
	return found + old.slice(0, OLD_SHOWN)


## How many things the hub should say are waiting.
static func waiting(game: UiGame) -> int:
	return _asks(game).size() + game.session.career.unread_mail()


static func _asks(game: UiGame) -> Array:
	var career: Career = game.session.career
	var team: TeamWorld = game.session.team
	var asks := []
	for notice: String in game.notices:
		asks.append({"id": NOTICE + notice, "from": "Redline", "title": "Saved game", "text": notice, "options": []})
	var asked := team.dilemma()
	if not asked.is_empty():
		asks.append({"id": "dilemma", "title": asked.title, "from": asked.from, "text": "\"%s\"" % asked.text,
			"options": range(asked.answers.size()).map(func(i: int) -> Dictionary:
				return {"id": str(i), "title": asked.answers[i].text, "note": asked.answers[i].note})})
		asks[-1].merge(_who_asks(team, career.player_team_id, asked))
	var offer := career.open_event()
	if not offer.is_empty() and _later.get(offer.race_id) != _this_week(career):
		var event := SpecialEvents.find(offer.id)
		asks.append({"id": offer.race_id, "from": "Race control", "title": "Special event: %s" % event.title,
			"text": "%s, at %s. This week only, and yours to take or leave." % [event.twist, game.track(offer.track_id).get("name", "")],
			"options": [{"id": "event", "title": "See the event"}, {"id": "later", "title": "Not now"}]})
	for job: Dictionary in team.to_do(career.player_team_id):
		# One letter covers every empty sponsor space, since they all lead to the same screen.
		var id := "sponsor" if job.type == "sponsor" else "%s %s" % [job.type, job.id]
		if _later.get(id) == _this_week(career) or asks.any(func(l: Dictionary) -> bool: return l.id == id):
			continue
		var how: Array = TO_DO.get(job.type, ["staff", "To do", "Have a look"])
		asks.append({"id": id, "from": "Team office", "title": how[1], "text": job.text,
			"options": [{"id": how[0], "title": how[2]}, {"id": "later", "title": "Not now"}]})
	for ask: Dictionary in asks:
		ask.part = "asks"
	return asks


## The face to show beside a question.
static func _who_asks(team: TeamWorld, team_id: String, asked: Dictionary) -> Dictionary:
	match asked.who:
		"driver":
			return {"kind": "driver", "face": asked.get("driver_id", "")}
		"fans":
			return {"kind": "fan"}
		"press":
			return {"kind": "press"}
	return {"kind": "staff", "face": team.staff_in(team_id, asked.who).get("id", "")}


## True when there is something the player should not miss: news that concerns their own
## team, a question, or an invitation that lasts only this week.
static func has_news(game: UiGame) -> bool:
	return not game.notices.is_empty() or not game.session.team.dilemma().is_empty() or not game.session.career.open_event().is_empty() \
		or game.session.career.mail.any(func(l: Dictionary) -> bool: return not l.read and l.from != CareerMail.PADDOCK_FROM)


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
	elif option == "later":
		_later[id] = _this_week(game.session.career)
	return ""


static func _this_week(career: Career) -> String:
	return "%d %d %d" % [career.career_seed, career.season, career.week]
