class_name CareerMail
extends RefCounted
## The mailbox: what has happened to the player's team, kept until newer letters push it out.
## A letter is {id, season, week, type, from, title, text, read}, newest first. `type` is the event's
## own, so a screen can offer the right next step, such as answering a "dilemma".

const KEPT := 60

## Who writes about each kind of event, and under what heading. Anything else isn't worth a letter.
const LETTERS := {
	"development": ["Car development", "This month's progress"],
	"building_done": ["Headquarters", "The builders have finished"],
	"loan_repaid": ["The bank", "Your loan is paid off"],
	"debt_warning": ["The bank", "Your debt is too high"],
	"broke": ["The bank", "The money has run out"],
	"team_lost": ["The owners", "The end of the road"],
	"team_taken_over": ["The owners", "Welcome to the team"],
	"staff_left": ["Personnel", "Someone has left"],
	"staff_retired": ["Personnel", "A retirement"],
	"driver_left": ["Personnel", "A driver has left"],
	"driver_retired": ["Personnel", "A driver retires"],
	"driver_bought_out": ["Personnel", "A driver is leaving"],
	"driver_leaving": ["Personnel", "A driver is leaving"],
	"stand_in": ["Personnel", "A stand-in driver"],
	"prospect_found": ["Driver academy", "A young driver to look at"],
	"prospect_lost": ["Driver academy", "Too late"],
	"academy_left": ["Driver academy", "Too old for the academy"],
	"rules_announced": ["Race control", "Next season's rules"],
	"season_over": ["Race control", "The season is over"],
	"season_started": ["Race control", "A new season"],
	"final_prize": ["Race control", "Your prize for the season"],
	"promotion_terms": ["Race control", "Joining a bigger series"],
	"relegation_terms": ["Race control", "Joining a smaller series"],
	"sponsor_bonus": ["Sponsors", "A goal met"],
	"dilemma": ["Team office", "A decision for you"],
}
## Rivals' news worth a letter, if they race in the player's series.
const PADDOCK_FROM := "Paddock news"
const PADDOCK := {"driver_signed": "A rival signs a driver", "driver_retired": "A driver retires"}


static func welcome(mail: Array, team_name: String) -> void:
	_add(mail, {"season": 1, "week": 0, "type": "welcome", "from": "The owners", "title": "Welcome to %s" % team_name,
		"text": "The team is yours to run. Sell the empty spaces on the car, set the departments' budget, and take us up a series."})


## `rivals` are the ids of the teams in the player's series.
static func file(mail: Array, events: Array, team_id: String, rivals: Array, season: int, week: int) -> void:
	for event: Dictionary in events:
		var type: String = event["type"]
		var about: String = event.get("team_id", "")
		var heading: Array = []
		if about in ["", team_id]:
			heading = LETTERS.get(type, [])
		elif about in rivals and PADDOCK.has(type):
			heading = [PADDOCK_FROM, PADDOCK[type]]
		if not heading.is_empty():
			_add(mail, {"season": season, "week": week, "type": type, "from": heading[0], "title": heading[1], "text": event["text"]})


static func _add(mail: Array, letter: Dictionary) -> void:
	letter["id"] = 1 if mail.is_empty() else int(mail[0]["id"]) + 1
	letter["read"] = false
	mail.push_front(letter)
	if mail.size() > KEPT:
		mail.resize(KEPT)


static func unread(mail: Array) -> int:
	return mail.filter(func(letter: Dictionary) -> bool: return not letter["read"]).size()


static func read(mail: Array, id: int) -> void:
	for letter: Dictionary in mail:
		if int(letter["id"]) == id:
			letter["read"] = true
