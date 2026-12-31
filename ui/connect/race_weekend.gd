class_name RaceWeekend
extends RefCounted
## What the race weekend screens share: whose cars they are, how forecasts are worded, and which
## screen the player should be on.

## For the career check in tools/career, which has nobody to press buttons: a car's setup as one
## number, and when to send it out in qualifying, as shares of the time up to the last call: a safe
## early lap, then two that should count.
const SETUPS := {"corners": -0.6, "balanced": 0.0, "straights": 0.6}
const RUNS := {"early": [0.02, 0.2, 0.45], "middle": [0.06, 0.4, 0.7], "late": [0.1, 0.5, 0.93]}
## What practice can study, and how its runs are shared out. See InsightDoubt.
const PRACTICE := {
	"all": {"title": "A bit of everything", "note": "Every forecast gets a little narrower", "runs": {"tires": 1, "rain": 1, "pit": 1}},
	"tires": {"title": "Tires", "note": "Know much better how long each set lasts", "runs": {"tires": 3}},
	"rain": {"title": "The sky", "note": "See rain coming more clearly", "runs": {"rain": 3}},
	"pit": {"title": "Pit stops", "note": "Know better where a stop would leave you", "runs": {"pit": 3}},
}
## Two cars sent at the same moment would spoil each other's lap.
const APART_S := 9.0
const PLAN_NAMES := ["No stops", "One stop", "Two stops", "Three stops"]


## "prep", "qualifying" or "race": where the player left this weekend. "" when no race is due.
static func screen_for(session: GameSession) -> String:
	if session == null or session.career.phase != Career.RACE:
		return ""
	if session.live is RaceSim:
		return "race"
	if session.live is QualifyingSim or session.career.weekend.has("grid"):
		return "qualifying"
	return "prep"


## The player's entries in a race_setup.
static func mine(setup: Dictionary) -> Array:
	return setup["entries"].filter(func(e: Dictionary) -> bool: return e["is_player"])


## "Okoro-Vale" from "Tamsin Okoro-Vale".
static func surname(full: String) -> String:
	var gap := full.find(" ")
	return full.substr(gap + 1) if gap >= 0 else full


## {car_id: surname} for every entry.
static func names(entries: Array) -> Dictionary:
	var found := {}
	for entry: Dictionary in entries:
		found[entry["car_id"]] = surname(entry["driver"]["name"])
	return found


## Plays qualifying to the end for the player's cars. windows is {car_id: a key of RUNS}.
static func run_qualifying(sim: QualifyingSim, windows: Dictionary) -> void:
	var last_sent := -APART_S
	var runs := {}
	for car_id: String in windows:
		runs[car_id] = RUNS[windows[car_id]].duplicate()
	while not sim.is_finished():
		for car_id: String in runs:
			if runs[car_id].is_empty() or sim.t < runs[car_id][0] * sim.last_call or sim.t < last_sent + APART_S:
				continue
			# Refused until the car is back in the garage and ready.
			if sim.command({"type": "send", "car_id": car_id}.merged(QualifyingAdvice.run(sim, car_id))):
				runs[car_id].pop_front()
				last_sent = sim.t
		sim.advance(1.0)


## What to call the race engineer.
static func engineer_name(session: GameSession) -> String:
	var person: Dictionary = session.team.staff_in(session.career.player_team_id, "race_engineer")
	return String(person.get("name", "Your engineer")).get_slice(" ", 0) if not person.is_empty() else "Your engineer"


## Changes one of a car's choices and keeps the rest.
static func choose(session: GameSession, car_id: String, changes: Dictionary) -> void:
	var choices: Dictionary = session.career.weekend.get("cars", {}).get(car_id, {}).duplicate(true)
	choices.merge(changes, true)
	session.career.set_car_choices(car_id, choices)


## A plan as a strip of tire stints, for StintBar.
static func stints(start_tire: String, stops: Array, laps: int) -> Array:
	var found := []
	var tire := start_tire
	var from := 0
	for stop: Dictionary in stops:
		found.append({"tire": tire, "laps": int(stop["lap"]) - from})
		from = int(stop["lap"])
		tire = stop["tire"]
	found.append({"tire": tire, "laps": laps - from})
	return found


static func life_words(life: Dictionary) -> String:
	var low := int(life["low"])
	var high := int(life["high"])
	return "%d %s" % [low, "lap" if low == 1 else "laps"] if low == high else "%d to %d laps" % [low, high]


static func tire_choices(sim: RaceSim, car_id: String) -> Array:
	return [
		{"id": "sprint", "title": TireMark.NAMES.sprint, "tire": "sprint",
			"note": "Fast, %s" % life_words(RaceForecast.tire_life(sim, car_id, "sprint"))},
		{"id": "steady", "title": TireMark.NAMES.steady, "tire": "steady",
			"note": life_words(RaceForecast.tire_life(sim, car_id, "steady"))},
		{"id": "wet", "title": "Wet", "tire": "wet", "note": "Rain only"},
	]
