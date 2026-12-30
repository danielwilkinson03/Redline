class_name RivalRules
extends RefCounted
## What the player and the rivals learn about each other, from races the player watched.
## Only what anyone at the track could see is used: when cars stopped, who led in the rain.
##
## state.rival_book    what the player has seen: {team_id: {races, <habit>: {n, sum}}}
## state.player_book   what rivals have seen: {stops: [share of a tire set used], rain: [1 or 0]}
## team.player_read    0 to 1, how well a team knows the player. Grows with its `adapts` habit.

## Team signatures, matching each team's habit_note in data/teams.json. RaceRivals explains them.
## Kept here rather than in the save, so careers already under way get them too.
const STYLES := {
	"copper_finch": "fast_start", "voltamar": "flat_out", "corvane": "flat_out",
	"solenne": "late_charge", "halcyra": "late_charge", "delacroux": "late_charge", "kuromori": "late_charge",
	"tannery_nine": "contrary", "northmark": "contrary",
	"fallowmere": "one_less", "gorsebank": "one_less", "rimewolf": "stubborn",
}
const MEMORY := 8  # stops and rain calls remembered about the player
const LEARN := 0.45
const ENOUGH := 3.0  # stops seen before anyone is sure
const SPREAD_LIMIT := 0.22  # stops varying this much can't be predicted
const SEEN_LEAST := 2
const WET := 0.3

## How the player's notebook describes a habit: [seen first or most, seen last or least].
const HABITS := {
	"stops": ["Usually stops earlier than most.", "Usually runs longer than most before stopping."],
	"rain": ["Among the first to fit wet tires.", "Among the last to fit wet tires."],
	"early_pace": ["Pushes hard in the opening laps.", "Takes the opening laps gently."],
	"late_pace": ["Saves its attack for the end.", "Fades in the closing laps."],
	"orders": ["Swaps its cars around when it suits the team.", ""],
}


static func new_team_fields() -> Dictionary:
	return {"player_read": 0.0}


static func new_state_fields() -> Dictionary:
	return {"rival_book": {}, "player_book": {"stops": [], "rain": []}}


## What a rival brings to a race against the player, for `reads` in a race entry. {} if nothing yet.
static func reads(w: TeamWorld, team: Dictionary) -> Dictionary:
	if team.id == w.state.player_team_id or team.player_read <= 0.0:
		return {}
	var stops: Array = w.state.player_book.stops
	var rain: Array = w.state.player_book.rain
	var rain_score := 0.0
	if not rain.is_empty():
		rain_score = (_mean(rain) * 2.0 - 1.0) * minf(1.0, rain.size() / ENOUGH)
	return {"sure": float(team.player_read) * predictability(w), "stop": _mean(stops), "rain": rain_score * team.player_read}


## 0 to 1: how well the player's past stops give away the next one.
static func predictability(w: TeamWorld) -> float:
	var stops: Array = w.state.player_book.stops
	if stops.size() < 2:
		return 0.0
	var middle := _mean(stops)
	var off := 0.0
	for used: float in stops:
		off += (used - middle) * (used - middle)
	return clampf(1.0 - sqrt(off / stops.size()) / SPREAD_LIMIT, 0.0, 1.0) * minf(1.0, stops.size() / ENOUGH)


static func _mean(list: Array) -> float:
	var sum := 0.0
	for value: float in list:
		sum += value
	return sum / maxi(1, list.size())


# --- Learning from a race ---

static func after_race(w: TeamWorld, result: Dictionary) -> void:
	var mine: String = w.state.player_team_id
	var rows: Array = result.classification
	if not result.has("events") or not rows.any(func(row: Dictionary) -> bool: return row.team_id == mine):
		return
	var team_of := {}
	for row: Dictionary in rows:
		team_of[row.car_id] = row.team_id
	var stops := _stops(result.events)
	_learn_player(w, result, stops, team_of)
	_note_rivals(w, result, stops, team_of)
	for team_id: String in _unique(team_of.values()):
		var team := w.team(team_id)
		if team_id != mine:
			team.player_read += (1.0 - team.player_read) * float(team.habits.get("adapts", 0.5)) * LEARN


## Every stop: {car_id, lap, t, used, from, to, safety_car, first}.
static func _stops(events: Array) -> Array:
	var stops := []
	var coming_in := {}
	var made := {}
	var safety_car := false
	for event: Dictionary in events:
		match event.type:
			"safety_car_out":
				safety_car = true
			"safety_car_in":
				safety_car = false
			"pit_in":
				coming_in[event.car_id] = {"car_id": event.car_id, "lap": int(event.lap), "t": event.t,
					"used": float(event.data.get("used", -1.0)), "from": event.data.tire, "safety_car": safety_car,
					"first": not made.has(event.car_id)}
			"pit_stop":
				if coming_in.has(event.car_id):
					stops.append(coming_in[event.car_id].merged({"to": event.data.tire}))
					coming_in.erase(event.car_id)
					made[event.car_id] = true
	return stops


## A stop made for its own sake, rather than for rain or a safety car.
static func _by_choice(stop: Dictionary) -> bool:
	return stop.from != "wet" and stop.to != "wet" and not stop.safety_car and stop.used >= 0.0


static func _learn_player(w: TeamWorld, result: Dictionary, stops: Array, team_of: Dictionary) -> void:
	var book: Dictionary = w.state.player_book
	for stop: Dictionary in stops:
		if team_of.get(stop.car_id, "") != w.state.player_team_id:
			continue
		if _by_choice(stop):
			book.stops.append(snappedf(stop.used, 0.01))
		elif stop.to == "wet" and stop.from != "wet":
			# Right if the track then stayed wet enough for them.
			var after: Array = result.lap_log.filter(func(row: Dictionary) -> bool:
				return row.car_id == stop.car_id and row.lap > stop.lap and row.lap <= stop.lap + 3)
			if not after.is_empty():
				book.rain.append(1.0 if _mean(after.map(func(row: Dictionary) -> float: return row.wetness)) > WET else 0.0)
	book.stops = book.stops.slice(-MEMORY)
	book.rain = book.rain.slice(-MEMORY)


static func _note_rivals(w: TeamWorld, result: Dictionary, stops: Array, team_of: Dictionary) -> void:
	var book: Dictionary = w.state.rival_book
	for team_id: String in _unique(team_of.values()):
		if team_id != w.state.player_team_id:
			if not book.has(team_id):
				book[team_id] = {"races": 0}
			book[team_id].races += 1
	var first := {}
	var wets := {}
	for stop: Dictionary in stops:
		var team_id: String = team_of.get(stop.car_id, "")
		if stop.first and _by_choice(stop):
			first.get_or_add(team_id, []).append(stop.used)
		elif stop.to == "wet" and stop.from != "wet" and not wets.has(team_id):
			wets[team_id] = [stop.t]
	_rank(w, "stops", first)
	_rank(w, "rain", wets)
	var laps := 0
	for row: Dictionary in result.lap_log:
		laps = maxi(laps, int(row.lap))
	var early := {}
	var late := {}
	for row: Dictionary in result.lap_log:
		var push: float = {"attack": -1.0, "save": 1.0}.get(row.pace, 0.0)
		var team_id: String = team_of.get(row.car_id, "")
		if row.lap <= laps * 0.25:
			early.get_or_add(team_id, []).append(push)
		elif row.lap > laps * 0.65:
			late.get_or_add(team_id, []).append(push)
	_rank(w, "early_pace", early)
	_rank(w, "late_pace", late)
	var swapped := {}
	for event: Dictionary in result.events:
		if event.type == "overtake" and event.get("reason", "") == "order":
			swapped[team_of.get(event.car_id, "")] = true
	for team_id: String in swapped:
		if book.has(team_id):
			_add(book[team_id], "orders", 0.0)


## Adds each team's place in the field for one race, 0 for the lowest value and 1 for the highest.
static func _rank(w: TeamWorld, habit: String, values: Dictionary) -> void:
	if values.size() < 4:
		return
	var means := {}
	for team_id: String in values:
		means[team_id] = _mean(values[team_id])
	for team_id: String in means:
		if not w.state.rival_book.has(team_id):
			continue
		# Teams that did the same share the middle of the places they fill.
		var below := 0
		var level := 0
		for other: String in means:
			if other != team_id:
				below += int(means[other] < means[team_id])
				level += int(means[other] == means[team_id])
		_add(w.state.rival_book[team_id], habit, (below + level * 0.5) / (means.size() - 1))


static func _add(notes: Dictionary, habit: String, score: float) -> void:
	var seen: Dictionary = notes.get_or_add(habit, {"n": 0, "sum": 0.0})
	seen.n += 1
	seen.sum += score


static func _unique(list: Array) -> Array:
	var found := {}
	for value: Variant in list:
		found[value] = true
	return found.keys()


# --- What the player can read ---

## The player's notebook on a rival: {races, notes: [text], reads_you: text}. Notes appear only once
## a habit has been seen often enough, and say nothing the player couldn't have noticed.
static func notebook(w: TeamWorld, team_id: String) -> Dictionary:
	var seen: Dictionary = w.state.rival_book.get(team_id, {"races": 0})
	var notes: Array[String] = []
	for habit: String in HABITS:
		var tally: Dictionary = seen.get(habit, {})
		if tally.is_empty() or tally.n < SEEN_LEAST:
			continue
		# The more races seen, the smaller the lean worth mentioning.
		var needed := 0.16 + 0.2 / float(tally.n)
		var lean: float = tally.sum / tally.n - 0.5
		if absf(lean) >= needed and HABITS[habit][0 if lean < 0.0 else 1] != "":
			notes.append(HABITS[habit][0 if lean < 0.0 else 1])
	return {"races": int(seen.races), "notes": notes, "reads_you": _reads_you(w, team_id)}


static func _reads_you(w: TeamWorld, team_id: String) -> String:
	var read := reads(w, w.team(team_id))
	if read.is_empty() or w.state.player_book.stops.size() < 2:
		return ""
	if read.sure >= 0.5:
		return "They know when you like to stop. Change your timing to catch them out."
	if read.sure >= 0.2:
		return "They are starting to guess when you will stop."
	if w.team(team_id).player_read >= 0.4:
		return "They study you, but your stops are hard to predict."
	return ""


## A driver's record on the radio before the player worked with them, so it can be weighed before
## signing them. It fits their honesty, with luck, and is the same every time for the same driver.
static func past_record(d: Dictionary) -> Dictionary:
	var calls := mini(9, 2 + maxi(0, int(d.age) - 18))
	var right := 0
	var chance := clampf(0.4 + float(d.honesty) * 0.006, 0.0, 0.97)
	var luck := RandomNumberGenerator.new()
	luck.seed = ("radio|" + String(d.id)).hash()
	for i in calls:
		right += int(luck.randf() < chance)
	return {"right": right, "wrong": calls - right}
