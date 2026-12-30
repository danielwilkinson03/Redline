class_name RaceDebrief
extends RefCounted
## Explains why the player's cars finished where they did.
##
## The accounts always balance: each place between the grid and the finish belongs to one rival who
## started on one side of the car and finished on the other. For each of those rivals this finds the
## last time the order changed for good, and what changed it. Moments that share a cause are told
## together, so their places add up to exactly what the car gained or lost.
##
## report() is ready at once. The answers to "what if" come from RaceWhatIf, which re-runs the race,
## so work them out off the main thread and then ask for report() again.

const Rules := preload("res://core/race/race_rules.gd")

const MOMENTS_PER_CAR := 4
const WHAT_IFS := 3
const LONGEST_PASS_S := 9.5
const PLACE_WORDS: Array[String] = ["no places", "a place", "two places", "three places", "four places", "five places",
	"six places", "seven places", "eight places", "nine places"]
const PASS_WORDS := {
	"tires": "fresher or faster tires", "surface": "the right tires for the wet or dry road", "pace": "a harder pace",
	"fuel": "a lighter car or more fuel to use", "trouble": "a rival's car problem", "mistake": "a rival's mistake",
	"car_and_driver": "a quicker car and driver", "racecraft": "a well-judged move", "order": "your team order",
}
const LOST_WORDS := {
	"tires": "your tires were older or slower", "surface": "your tires did not suit the wet or dry road",
	"pace": "they were pushing harder", "fuel": "your car was heavier or short of fuel", "trouble": "your car had a problem",
	"mistake": "of a mistake", "car_and_driver": "their car and driver were quicker", "racecraft": "they judged their moves better",
	"order": "you told your driver to give way",
}
const MISTAKE_WORDS := {
	"pace": "pushing hard", "driver": "a small error", "worn_tires": "worn tires", "wet_track": "the wet track",
	"pressure": "pressure from behind", "contact": "contact with another car", "heat": "an overheating engine",
	"wear_and_tear": "wear and tear",
}

var what_if: RaceWhatIf

var _setup: Dictionary
var _result: Dictionary
var _team: String
var _entries := {}
var _rows := {}  # car_id -> its line in the classification
var _laps := {}  # car_id -> its lap_log rows, in order
var _events := {}  # car_id -> events it took part in
var _moments: Array[Dictionary] = []


## `setup` must be the race_setup the race was started with. Null if there is nothing to explain,
## as after a race that was only worked out quickly.
static func create(setup: Dictionary, result: Dictionary) -> RaceDebrief:
	if result.get("lap_log", []).is_empty() or result.get("classification", []).is_empty():
		return null
	var d := RaceDebrief.new()
	d._setup = setup
	d._result = result
	d._team = str(setup.get("player_team_id", ""))
	for entry: Dictionary in setup["entries"]:
		d._entries[entry["car_id"]] = entry
		d._laps[entry["car_id"]] = []
		d._events[entry["car_id"]] = []
	for row: Dictionary in result["classification"]:
		d._rows[row["car_id"]] = row
	for row: Dictionary in result["lap_log"]:
		d._laps[row["car_id"]].append(row)
	for event: Dictionary in result["events"]:
		for key: String in ["car_id", "other_id"]:
			if d._events.has(event.get(key, "")):
				d._events[event[key]].append(event)
	for car_id: String in d.player_cars():
		d._moments.append_array(d._explain(car_id))
	d._moments.sort_custom(_bigger_first)
	d.what_if = RaceWhatIf.create(setup, result, d._questions())
	return d


## The player's cars, best finisher first.
func player_cars() -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in _result["classification"]:
		if row["team_id"] == _team and _team != "":
			ids.append(row["car_id"])
	return ids


## What the debrief screen shows: {headline, cars, field, lines, marks, moments}, as in ui/sample/debrief.gd.
## Each moment is {car_id, kind, lap, places, title, text, what_if}.
func report() -> Dictionary:
	var cars: Array[Dictionary] = []
	var lines: Array[Dictionary] = []
	for car_id in player_cars():
		var row: Dictionary = _rows[car_id]
		var color := str(_entries[car_id].get("color", "#ffffff"))
		cars.append({"car_id": car_id, "driver": _name(car_id), "color": color, "grid": int(row["grid"]),
			"position": int(row["position"]), "status": row["status"]})
		var values: Array[int] = [int(row["grid"])]
		for lap: Dictionary in _laps[car_id]:
			values.append(int(lap["position"]))
		if row["status"] == "finished":
			values[-1] = int(row["position"])
		lines.append({"name": _name(car_id), "color": color if lines.is_empty() else "#a8beb2", "main": lines.is_empty(),
			"values": values, "span": int(_setup["laps"]) + 1})
	return {"headline": _headline(), "cars": cars, "field": _rows.size(), "lines": lines, "marks": _marks(), "moments": _told()}


## Every moment for one car. Their places always add up to its grid place minus its finish.
func moments_of(car_id: String) -> Array[Dictionary]:
	return _moments.filter(func(m: Dictionary) -> bool: return m["car_id"] == car_id)


# --- Balancing the accounts -------------------------------------------------------------------

func _explain(car_id: String) -> Array[Dictionary]:
	var groups := {}
	for rival: String in _rows:
		if rival == car_id:
			continue
		var started_ahead: bool = _rows[rival]["grid"] < _rows[car_id]["grid"]
		var ended_ahead: bool = _rows[rival]["position"] < _rows[car_id]["position"]
		if started_ahead == ended_ahead:
			continue
		var why := _turning_point(car_id, rival, ended_ahead)
		var key: String = why["key"]
		if not groups.has(key):
			groups[key] = {"car_id": car_id, "kind": why["kind"], "reason": why.get("reason", ""), "slip": why.get("slip", ""), "lap": why["lap"],
				"stop": why.get("stop", -1), "places": 0, "won": [], "lost": []}
		var group: Dictionary = groups[key]
		group["lap"] = mini(group["lap"], why["lap"])
		group["places"] += -1 if ended_ahead else 1
		group["lost" if ended_ahead else "won"].append(rival)
	if _rows[car_id]["dnf"] and not groups.has("retired"):
		# Out while already last: no place changed hands, but it is still what decided the race.
		groups["retired"] = {"car_id": car_id, "kind": "retired", "reason": "", "lap": _laps[car_id].size() + 1, "stop": -1,
			"places": 0, "won": [], "lost": []}
	# Every stop is worth a line, even one that changed nothing: it was a decision.
	var stops := stops_of(_result, car_id)
	for i in stops.size():
		if not groups.has("stop%d" % i):
			groups["stop%d" % i] = {"car_id": car_id, "kind": "stop", "reason": "", "lap": stops[i]["lap"], "stop": i,
				"places": 0, "won": [], "lost": []}
	var list: Array[Dictionary] = []
	list.assign(groups.values())
	if list.is_empty():
		list.append({"car_id": car_id, "kind": "steady", "reason": "", "lap": 1, "stop": -1, "places": 0, "won": [], "lost": []})
	for moment in list:
		moment.merge(_words(moment))
	list.sort_custom(_bigger_first)
	return list


## When the order between two cars last changed for good, and what changed it.
func _turning_point(car_id: String, rival: String, ended_ahead: bool) -> Dictionary:
	var mine: Array = _laps[car_id]
	var theirs: Array = _laps[rival]
	var shared := mini(mine.size(), theirs.size())
	var lap := shared + 1  # the first lap from which the order never changed again
	while lap > 1 and (theirs[lap - 2]["t"] < mine[lap - 2]["t"]) == ended_ahead:
		lap -= 1
	if lap > shared:
		# Never on the road in the final order: one of the two did not make it.
		if _rows[car_id]["dnf"] and ended_ahead:
			return {"key": "retired", "kind": "retired", "lap": mine.size() + 1}
		if _rows[rival]["dnf"]:
			return {"key": "rivals_out", "kind": "rivals_out", "lap": theirs.size() + 1}
	lap = clampi(lap, 1, maxi(1, shared))
	var from := minf(_line_time(mine, lap - 1), _line_time(theirs, lap - 1))
	var until := maxf(_line_time(mine, lap), _line_time(theirs, lap))
	var winner := rival if ended_ahead else car_id
	var loser := car_id if ended_ahead else rival
	var passed := {}
	var pit_after := false
	for event: Dictionary in _events[car_id]:
		# A pass is only recorded once it is complete, which can be after both cars cross the line.
		if event["type"] == "overtake" and event["car_id"] == winner and event.get("other_id", "") == loser \
				and event["t"] > from and (event["t"] <= until or (passed.is_empty() and event["t"] <= until + LONGEST_PASS_S)):
			passed = event
	var pitted := false
	for id: String in [car_id, rival]:
		for event: Dictionary in _events[id]:
			if event["type"] == "pit_in" and event["car_id"] == id and event["t"] > from - 1.0 and event["t"] <= until:
				pitted = true
				pit_after = pit_after or (not passed.is_empty() and event["t"] > passed["t"])
	if pitted and (passed.is_empty() or pit_after):
		var stop := _nearest_stop(car_id, lap)
		return {"key": "stop%d" % stop, "kind": "stop" if stop >= 0 else "no_stop", "stop": stop, "lap": _stop_lap(car_id, stop, lap)}
	if lap == 1:
		return {"key": "start", "kind": "start", "lap": 1}
	var reason := str(passed.get("reason", ""))
	var kind := "lost_place" if ended_ahead else "pass"
	var slip := ""
	if reason == "mistake" and ended_ahead:
		for event: Dictionary in _events[car_id]:
			if event["type"] == "mistake" and event["car_id"] == car_id and event["t"] <= passed["t"]:
				slip = str(event.get("reason", ""))
	return {"key": "%s %s %s %d" % [kind, reason, slip, (lap - 1) / 4], "kind": kind, "reason": reason, "slip": slip, "lap": lap}


static func _line_time(rows: Array, lap: int) -> float:
	if lap <= 0:
		return 0.0
	return rows[lap - 1]["t"] if lap <= rows.size() else INF


## The car's stops, as {lap, tire, crew, seconds, error, wetness}.
static func stops_of(result: Dictionary, car_id: String) -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	var lap := 1
	for event: Dictionary in result["events"]:
		if event["car_id"] != car_id:
			continue
		if event["type"] == "pit_in":
			lap = int(event["lap"])
		elif event["type"] == "pit_stop":
			stops.append({"lap": lap, "tire": event["data"]["tire"], "crew": event["data"]["crew"],
				"seconds": event["data"]["seconds"], "error": event.get("reason", "") == "crew_error"})
	return stops


func _nearest_stop(car_id: String, lap: int) -> int:
	var best := -1
	var least := INF
	var stops := stops_of(_result, car_id)
	for i in stops.size():
		if absf(stops[i]["lap"] - lap) < least:
			least = absf(stops[i]["lap"] - lap)
			best = i
	return best


func _stop_lap(car_id: String, stop: int, lap: int) -> int:
	return stops_of(_result, car_id)[stop]["lap"] if stop >= 0 else lap


static func _bigger_first(a: Dictionary, b: Dictionary) -> bool:
	if absi(a["places"]) != absi(b["places"]):
		return absi(a["places"]) > absi(b["places"])
	# Between equals, the player's own decisions come first.
	if a["kind"] != b["kind"] and "stop" in [a["kind"], b["kind"]]:
		return a["kind"] == "stop"
	return a["lap"] < b["lap"] or (a["lap"] == b["lap"] and a["car_id"] + a["title"] < b["car_id"] + b["title"])


# --- Words ------------------------------------------------------------------------------------

## The moments the screen shows: the biggest few for each car, and the rest added together so that
## the numbers still balance.
func _told() -> Array[Dictionary]:
	var told: Array[Dictionary] = []
	for car_id in player_cars():
		var shown := 0
		var rest := 0
		var rest_lap := 0
		for moment in moments_of(car_id):
			var answer := what_if.answer(car_id, moment["stop"]) if moment["stop"] >= 0 else ""
			var needed: bool = moment["kind"] == "retired" or shown == 0
			if not needed and (shown >= MOMENTS_PER_CAR or (moment["places"] == 0 and answer == "")):
				rest += moment["places"]
				rest_lap = maxi(rest_lap, moment["lap"])
				continue
			shown += 1
			told.append({"car_id": car_id, "kind": moment["kind"], "lap": moment["lap"], "places": moment["places"],
				"title": moment["title"], "text": moment["text"], "what_if": answer})
		if rest != 0:
			told.append({"car_id": car_id, "kind": "rest", "lap": rest_lap, "places": rest, "title": "%s's smaller moments" % _name(car_id),
				"text": "Other swaps through the race added up to %s %s." % [_places(rest), "gained" if rest > 0 else "lost"], "what_if": ""})
	told.sort_custom(_bigger_first)
	return told


func _headline() -> String:
	if _moments.is_empty():
		return "Race finished"
	for car_id in player_cars():
		if _rows[car_id]["position"] == 1:
			return "%s won the race" % _name(car_id)
	var top: Dictionary = _moments[0]
	var driver := _name(top["car_id"])
	if top["kind"] == "retired":
		return "%s did not finish" % driver
	if top["places"] == 0 and _rows[top["car_id"]]["dnf"]:
		return "%s did not finish" % driver
	if top["places"] == 0:
		return "%s finished %s, just as they started" % [driver, _ordinal(_rows[top["car_id"]]["position"])] \
			if _rows[top["car_id"]]["position"] == _rows[top["car_id"]]["grid"] else "A race of small gains and losses"
	var what: String = {
		"start": "The opening lap", "stop": "Pit stop timing", "no_stop": "Staying out", "rivals_out": "Rivals dropping out",
		"pass": "Passing on track", "lost_place": "Being passed on track",
	}.get(top["kind"], "A key moment")
	# The same thing may have happened more than once in the race, so give the total.
	var total := 0
	for m in _moments:
		if m["car_id"] == top["car_id"] and m["kind"] == top["kind"]:
			total += m["places"]
	if signi(total) != signi(top["places"]):
		total = top["places"]
	return "%s %s %s %s" % [what, "won" if total > 0 else "cost", driver, _places(total)]


func _words(m: Dictionary) -> Dictionary:
	var driver := _name(m["car_id"])
	var won: Array = m["won"]
	var lost: Array = m["lost"]
	match m["kind"]:
		"start":
			var title := "%s swapped places on lap 1" % driver
			if m["places"] != 0:
				title = "%s %s %s on lap 1" % [driver, "gained" if m["places"] > 0 else "lost", _places(m["places"])]
			return {"title": title, "text": _swaps(won, lost)}
		"rivals_out":
			return {"title": "%s dropped out" % _names(won), "text": "%s inherited %s." % [driver, _places(m["places"])]}
		"retired":
			return {"title": "%s retired" % driver, "text": _retirement(m["car_id"])}
		"pass":
			return {"title": "%s passed %s" % [driver, _names(won)], "text": "What made the difference: %s." % PASS_WORDS[m["reason"]] if PASS_WORDS.has(m["reason"]) else "It was done on track."}
		"lost_place":
			return {"title": "%s passed %s" % [_names(lost), driver], "text": _why_passed(m)}
		"no_stop":
			return {"title": "%s never stopped" % driver, "text": "Rivals lost time in the pits. " + _swaps(won, lost)}
		"stop":
			return _stop_words(m)
	return {"title": "%s held station" % driver, "text": "Started and finished %s. No rival changed places with them for good." % _ordinal(_rows[m["car_id"]]["position"])}


func _why_passed(m: Dictionary) -> String:
	if m["reason"] != "mistake":
		return "They got by because %s." % LOST_WORDS[m["reason"]] if LOST_WORDS.has(m["reason"]) else "They got by on track."
	var cause: String = m["slip"]
	var text := "%s slipped up. Cause: %s." % [_name(m["car_id"]), MISTAKE_WORDS.get(cause, "a small error")]
	if cause == "pace":
		text += " Pushing makes mistakes about twice as likely."
	return text


func _stop_words(m: Dictionary) -> Dictionary:
	var driver := _name(m["car_id"])
	var stop: Dictionary = stops_of(_result, m["car_id"])[m["stop"]]
	var title := "%s stopped on lap %d for %s tires" % [driver, stop["lap"], Rules.TIRE_WORDS[stop["tire"]]]
	var parts: Array[String] = []
	if stop["error"]:
		title = "A slow stop for %s on lap %d" % [driver, stop["lap"]]
		parts.append("The crew made a mistake and the car stood still for %.1f seconds." % stop["seconds"])
		if stop["crew"] == "quick":
			parts.append("A quick stop goes wrong more often than a careful one.")
	if won_or_lost(m):
		parts.append(_swaps(m["won"], m["lost"]))
		var earlier := 0
		var later := 0
		for rival: String in (m["won"] if m["places"] >= 0 else m["lost"]):
			var i := _nearest_stop(rival, stop["lap"])
			if i >= 0:
				var gap: int = stops_of(_result, rival)[i]["lap"] - stop["lap"]
				earlier += int(gap > 0)
				later += int(gap < 0)
		if earlier != later:
			parts.append("%s stopped %s." % ["They" if m["won"].size() + m["lost"].size() > 1 else "That rival", "later" if earlier > later else "earlier"])
	else:
		parts.append("No places changed hands for good.")
	return {"title": title, "text": " ".join(parts)}


static func won_or_lost(m: Dictionary) -> bool:
	return not m["won"].is_empty() or not m["lost"].is_empty()


func _retirement(car_id: String) -> String:
	for event: Dictionary in _events[car_id]:
		if event["type"] == "retired" and event["car_id"] == car_id:
			var crash: bool = event["data"]["cause"] == "crash"
			return "%s on lap %d. Cause: %s." % ["Crashed" if crash else "The car broke down", event["lap"], MISTAKE_WORDS.get(event.get("reason", ""), "wear and tear")]
	return "The car did not reach the finish."


func _swaps(won: Array, lost: Array) -> String:
	var parts: Array[String] = []
	if not won.is_empty():
		parts.append("Got ahead of %s." % _names(won))
	if not lost.is_empty():
		parts.append("Fell behind %s." % _names(lost))
	return " ".join(parts)


func _marks() -> Array[Dictionary]:
	var laps := int(_setup["laps"])
	var marks: Array[Dictionary] = [{"x": 0, "text": "Start"}]
	for event: Dictionary in _result["events"]:
		var text: String = {"rain_start": "Rain", "safety_car_out": "Safety car"}.get(event["type"], "")
		# Notes need room to be read, so any too close to the one before are left out.
		if text != "" and event["lap"] - marks[-1]["x"] >= maxi(2, laps / 4) and laps - event["lap"] >= maxi(2, laps / 5):
			marks.append({"x": int(event["lap"]), "text": text})
	marks.append({"x": laps, "text": "Finish"})
	return marks


func _names(ids: Array) -> String:
	if ids.size() > 3:
		return "%d cars" % ids.size()
	var names := PackedStringArray(ids.map(_name))
	if names.size() < 2:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


## A driver's last name.
func _name(car_id: String) -> String:
	var full := str(_entries[car_id]["driver"].get("name", car_id))
	var cut := full.find(" ")
	return full.substr(cut + 1) if cut > 0 else full


static func _places(n: int) -> String:
	return PLACE_WORDS[absi(n)] if absi(n) < PLACE_WORDS.size() else "%d places" % absi(n)


static func _ordinal(n: int) -> String:
	return RaceWhatIf.ordinal(n)


# --- What to ask ------------------------------------------------------------------------------

## The pit stops worth asking about: those that moved the most places, then the rest in order.
func _questions() -> Array[Dictionary]:
	var asked: Array[Dictionary] = []
	for moment in _moments:
		if moment["stop"] >= 0 and asked.size() < WHAT_IFS:
			asked.append({"car_id": moment["car_id"], "stop": moment["stop"]})
	return asked
