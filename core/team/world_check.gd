class_name WorldCheck
extends RefCounted
## Finds problems in saved team data before the game relies on it. Never fails on damaged data.

const TOP := {
	"version": TYPE_INT, "next_id": TYPE_INT, "week": TYPE_INT, "season": TYPE_INT, "season_weeks": TYPE_INT,
	"player_team_id": TYPE_STRING, "series": TYPE_DICTIONARY, "teams": TYPE_DICTIONARY,
	"drivers": TYPE_DICTIONARY, "staff": TYPE_DICTIONARY, "sponsor_book": TYPE_ARRAY, "names": TYPE_DICTIONARY,
	"rival_book": TYPE_DICTIONARY, "player_book": TYPE_DICTIONARY, "posts": TYPE_ARRAY, "shortlists": TYPE_DICTIONARY,
	"dilemma": TYPE_DICTIONARY, "dilemma_week": TYPE_INT, "dilemmas_seen": TYPE_ARRAY,
}
const SERIES := {"tier": TYPE_INT, "races": TYPE_INT}
const TEAM := {
	"id": TYPE_STRING, "name": TYPE_STRING, "series_id": TYPE_STRING, "tier": TYPE_INT, "colors": TYPE_DICTIONARY,
	"habits": TYPE_DICTIONARY, "money": TYPE_INT, "ledger": TYPE_DICTIONARY, "last_ledger": TYPE_DICTIONARY,
	"popularity": TYPE_FLOAT, "base": TYPE_DICTIONARY, "building": TYPE_DICTIONARY, "cars": TYPE_ARRAY,
	"car": TYPE_DICTIONARY, "budget": TYPE_INT, "budget_set": TYPE_BOOL, "split": TYPE_DICTIONARY, "found": TYPE_DICTIONARY,
	"month": TYPE_DICTIONARY, "last_month": TYPE_DICTIONARY, "sponsors": TYPE_DICTIONARY,
	"sponsor_offers": TYPE_ARRAY, "pit_crew": TYPE_FLOAT, "loan": TYPE_INT, "loan_weekly": TYPE_INT,
	"debt_weeks": TYPE_INT, "season_races": TYPE_INT, "player_read": TYPE_FLOAT,
}
const DRIVER := {
	"id": TYPE_STRING, "name": TYPE_STRING, "code": TYPE_STRING, "age": TYPE_INT, "skills": TYPE_DICTIONARY,
	"potential": TYPE_DICTIONARY, "honesty": TYPE_FLOAT, "trust": TYPE_FLOAT, "focus": TYPE_STRING,
	"status": TYPE_STRING, "team_id": TYPE_STRING, "contract": TYPE_DICTIONARY, "next": TYPE_DICTIONARY,
	"patience": TYPE_INT, "cooldown": TYPE_INT, "prospect_weeks": TYPE_INT, "record": TYPE_DICTIONARY,
	"radio": TYPE_DICTIONARY,
}
const CONTRACT := {"salary": TYPE_INT, "seasons_left": TYPE_INT, "lead": TYPE_BOOL, "stand_in": TYPE_BOOL}
const STAFF := {
	"id": TYPE_STRING, "name": TYPE_STRING, "role": TYPE_STRING, "skill": TYPE_FLOAT, "trait": TYPE_STRING,
	"team_id": TYPE_STRING, "salary": TYPE_INT, "seasons_left": TYPE_INT,
}
const ENGINEER := {"leadership": TYPE_FLOAT, "technical": TYPE_FLOAT}
const DEAL := {
	"id": TYPE_STRING, "name": TYPE_STRING, "slot": TYPE_STRING, "kind": TYPE_STRING, "monthly": TYPE_INT,
	"bonus": TYPE_INT, "goal": TYPE_DICTIONARY, "hits": TYPE_INT, "races": TYPE_INT,
}
const GOAL := {"kind": TYPE_STRING, "difficulty": TYPE_STRING, "pay": TYPE_INT, "text": TYPE_STRING}
const DILEMMA := {"id": TYPE_STRING, "title": TYPE_STRING, "who": TYPE_STRING, "from": TYPE_STRING, "text": TYPE_STRING,
	"answers": TYPE_ARRAY, "weeks_left": TYPE_INT, "driver_id": TYPE_STRING}


static func problems(state: Dictionary) -> Array[String]:
	var found: Array[String] = []
	_fields(state, TOP, "world", found)
	if not found.is_empty():
		return found
	_fields(state.player_book, {"stops": TYPE_ARRAY, "rain": TYPE_ARRAY}, "player_book", found)
	for id: String in state.rival_book:
		_fields(state.rival_book[id], {"races": TYPE_INT}, id + " notes", found)
	for id: String in state.series:
		_fields(state.series[id], SERIES, id, found)
	for id: String in state.teams:
		_team_fields(state.teams[id], id, found)
	for id: String in state.drivers:
		_driver_fields(state.drivers[id], id, found)
	for id: String in state.staff:
		if _fields(state.staff[id], STAFF, id, found) and state.staff[id].role in TeamBalance.DEPARTMENTS:
			_fields(state.staff[id], ENGINEER, id, found)
	if not state.dilemma.is_empty() and _fields(state.dilemma, DILEMMA, "dilemma", found):
		for answer: Variant in state.dilemma.answers:
			_fields(answer, {"text": TYPE_STRING, "note": TYPE_STRING, "effects": TYPE_DICTIONARY}, "dilemma answer", found)
	# Only once every field is there is it safe to compare them with each other.
	if found.is_empty():
		_links(state, found)
	return found


static func _fields(value: Variant, wanted: Dictionary, where: String, found: Array[String]) -> bool:
	if not value is Dictionary:
		found.append("%s is damaged" % where)
		return false
	var sound := true
	for key: String in wanted:
		if not value.has(key):
			found.append("%s has no %s" % [where, key])
			sound = false
		elif typeof(value[key]) != wanted[key] and not (wanted[key] == TYPE_FLOAT and value[key] is int):
			found.append("%s has a damaged %s" % [where, key])
			sound = false
	return sound


static func _all(keys: Array[String], type: int) -> Dictionary:
	var wanted := {}
	for key: String in keys:
		wanted[key] = type
	return wanted


static func _team_fields(team: Variant, id: String, found: Array[String]) -> void:
	if not _fields(team, TEAM, id, found):
		return
	if team.has("no_loan_until"):
		_fields(team, {"no_loan_until": TYPE_INT}, id, found)
	_fields(team.base, _all(TeamBalance.FACILITIES, TYPE_INT), id + " base", found)
	_fields(team.colors, {"primary": TYPE_STRING, "secondary": TYPE_STRING, "ribbon": TYPE_STRING}, id + " colors", found)
	_fields(team.habits, {"aggression": TYPE_FLOAT, "early_pit": TYPE_FLOAT, "rain_gamble": TYPE_FLOAT}, id + " habits", found)
	if not team.building.is_empty():
		_fields(team.building, {"facility": TYPE_STRING, "weeks_left": TYPE_INT}, id + " building", found)
	_fields(team.car, _all(TeamBalance.AREAS, TYPE_FLOAT), id + " car ratings", found)
	_fields(team.split, _all(TeamBalance.DEPARTMENTS, TYPE_INT), id + " budget split", found)
	for car: Variant in team.cars:
		_fields(car, {"car_id": TYPE_STRING, "driver_id": TYPE_STRING}, id + " car", found)
	if _fields(team.sponsors, _all(TeamBalance.SPONSOR_SLOTS, TYPE_DICTIONARY), id + " sponsors", found):
		for deal: Dictionary in team.sponsors.values():
			if not deal.is_empty() and _fields(deal, DEAL, id + " sponsor", found) and not deal.goal.is_empty():
				_fields(deal.goal, GOAL, id + " sponsor goal", found)
	for offer: Variant in team.sponsor_offers:
		_fields(offer, DEAL, id + " sponsor offer", found)


static func _driver_fields(d: Variant, id: String, found: Array[String]) -> void:
	if not _fields(d, DRIVER, id, found):
		return
	_fields(d.skills, _all(TeamBalance.SKILLS, TYPE_FLOAT), id + " skills", found)
	_fields(d.potential, _all(TeamBalance.SKILLS, TYPE_FLOAT), id + " potential", found)
	_fields(d.record, {"races": TYPE_INT, "wins": TYPE_INT, "podiums": TYPE_INT}, id + " record", found)
	_fields(d.radio, {"right": TYPE_INT, "wrong": TYPE_INT}, id + " radio record", found)
	if d.status in ["race", "academy"]:
		_fields(d.contract, CONTRACT, id + " contract", found)
	if not d.next.is_empty() and _fields(d.next, CONTRACT, id + " next contract", found):
		_fields(d.next, {"team_id": TYPE_STRING}, id + " next contract", found)


static func _links(state: Dictionary, found: Array[String]) -> void:
	if state.player_team_id != "" and not state.teams.has(state.player_team_id):
		found.append("the player's team is missing")
	var seated := {}
	for team: Dictionary in state.teams.values():
		if not state.series.has(team.series_id):
			found.append("%s is in no known series" % team.id)
		if team.cars.size() != 2:
			found.append("%s doesn't have two cars" % team.id)
		for car: Dictionary in team.cars:
			if not state.drivers.has(car.driver_id):
				found.append("%s has no driver" % car.car_id)
				continue
			if seated.has(car.driver_id):
				found.append("%s is in two cars" % car.driver_id)
			seated[car.driver_id] = true
			if state.drivers[car.driver_id].team_id != team.id:
				found.append("%s and %s disagree" % [car.car_id, car.driver_id])
	for d: Dictionary in state.drivers.values():
		if d.status not in ["race", "academy", "prospect", "free"]:
			found.append("%s has an unknown status" % d.id)
		if (d.status == "race") != seated.has(d.id):
			found.append("%s is marked %s wrongly" % [d.id, d.status])
		if (d.team_id == "") != (d.status == "free") or (d.team_id != "" and not state.teams.has(d.team_id)):
			found.append("%s is with an unknown team" % d.id)
		if not d.next.is_empty() and not state.teams.has(d.next.team_id):
			found.append("%s has signed for an unknown team" % d.id)
	for s: Dictionary in state.staff.values():
		if s.team_id != "" and not state.teams.has(s.team_id):
			found.append("%s works for an unknown team" % s.id)
