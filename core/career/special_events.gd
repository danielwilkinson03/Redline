class_name SpecialEvents
extends RefCounted
## Optional one-off races in weeks without a championship race. Each changes one rule, costs a fee
## to enter and pays its own prizes. They never score points, and passing on one costs nothing.
##
## What they cost and pay is in TeamBalance, under EVENT_. An id is kept in saved games, so never
## remove or rename one.
## - laps: race length against the track's normal one
## - weather, demands: replace those fields of the track
## - grid: there is no qualifying. "weakest_first" puts the strongest car last; "drawn" is random
## - same_cars: every team drives a borrowed, equal car, and the lender pays for repairs
## - avoid: tracks where the twist would not make sense

const EVENTS: Array[Dictionary] = [
	{"id": "long_haul", "title": "The Long Haul", "twist": "Half as long again",
		"text": "Half as many laps again as a normal race here. Expect an extra pit stop, and more time for a car to break.",
		"laps": 1.5,
		"keep": "Parts on a car that finishes get three races' worth of proof instead of one.",
		"risk": "More laps mean more chances of a breakdown or a crash, and you pay for repairs.",
		"avoid": ["aurel_crown", "stannick_quarry"]},
	{"id": "back_to_front", "title": "Back to Front", "twist": "Strongest car starts last",
		"text": "There is no qualifying. The weakest car on paper starts first and the strongest starts last, so half the field is out of place.",
		"grid": "weakest_first",
		"keep": "Drivers who finish get better at passing and defending.",
		"risk": "With so much passing, a stop at the wrong time can drop you into heavy traffic. You pay for repairs.",
		"avoid": ["lantern_row", "narrowgate", "kestrel_downs"]},
	{"id": "storm_run", "title": "Storm Run", "twist": "Rain is certain",
		"text": "It will rain during the race. Nobody can say exactly when, or for how long. The right tires at the right moment decide it.",
		"weather": {"rain_chance": 1.0, "changeability": 0.8, "rain_intensity": [0.45, 0.95]},
		"keep": "Drivers who finish get better in the wet.",
		"risk": "Drivers make more mistakes on a wet track, and you pay for repairs.",
		"avoid": ["ember_flats", "saffron_wells"]},
	{"id": "level_field", "title": "Level Field", "twist": "Everyone drives the same car",
		"text": "Every team gets the same borrowed car, so your own parts don't matter. Only drivers, pit crews and your decisions do.",
		"same_cars": true,
		"keep": "Drivers who finish get calmer under pressure. Your own cars stay at home, so nothing on them is proven.",
		"risk": "The fee is higher because it covers repairs. A weak driver has no strong car to hide in.",
		"avoid": []},
	{"id": "all_or_nothing", "title": "All or Nothing", "twist": "A short race, places by lot",
		"text": "Two thirds of the usual laps, starting places drawn at random, and only the first three cars are paid. One set of tires might just last, or a stop might win it.",
		"laps": 0.7, "grid": "drawn",
		"keep": "Nothing. This one is only for the money.",
		"risk": "You only learn your starting places after paying. Fourth place earns nothing, and you still pay for repairs.",
		"avoid": []},
]

const PER_SEASON := 2
## No event is offered before this week, while a new player learns the ropes.
const FIRST_WEEK := 5


static func find(id: String) -> Dictionary:
	for event: Dictionary in EVENTS:
		if event["id"] == id:
			return event
	return {}


## A season's invitations: [{id, race_id, week, track_id}], the soonest first. Worked out from the
## seed each time, so careers begun before events existed get them too.
static func schedule(career_seed: int, season: int, calendar: Array, tracks: Dictionary) -> Array:
	var free := []
	var racing := {}
	var visited := {}
	for race: Dictionary in calendar:
		racing[int(race["week"])] = true
		visited[race["track_id"]] = true
	for week in range(FIRST_WEEK, SeasonFormat.WEEKS):
		if not racing.has(week):
			free.append(week)
	var planned := []
	if free.is_empty() or tracks.is_empty():
		return planned
	# One order for the whole career, so every event comes round before any returns.
	var order := _mixed(EVENTS.map(func(e: Dictionary) -> String: return e["id"]), "%d|events" % career_seed)
	var share := float(free.size()) / PER_SEASON
	for i in PER_SEASON:
		var event := find(order[((season - 1) * PER_SEASON + i) % order.size()])
		var seed_text := "%d|%d|event|%d" % [career_seed, season, i]
		# One in each part of the season, so two never come close together by accident.
		var span := free.slice(int(share * i), maxi(int(share * i) + 1, int(share * (i + 1))))
		if span.is_empty():
			continue
		var week: int = _mixed(span, seed_text + "|week")[0]
		var used: Array = planned.map(func(p: Dictionary) -> String: return p["track_id"])
		planned.append({"id": event["id"], "race_id": "s%d_w%d_event" % [season, week], "week": week,
			"track_id": _track_for(event, tracks, visited, used, seed_text + "|track")})
	return planned


## A track the event suits, away from this season's calendar where possible.
static func _track_for(event: Dictionary, tracks: Dictionary, visited: Dictionary, used: Array, seed_text: String) -> String:
	var ids := tracks.keys()
	ids.sort()
	ids = _mixed(ids, seed_text)
	var fits := ids.filter(func(id: String) -> bool: return not id in event["avoid"] and not id in used)
	var fresh := fits.filter(func(id: String) -> bool: return not visited.has(id))
	return (fresh + fits + ids)[0]


## What entering costs and pays in a series: {fee, prizes, learn, proving, same_cars}, in credits.
static func terms(id: String, tier: int) -> Dictionary:
	return {
		"fee": TeamBalance.money(TeamBalance.EVENT_FEES[id], tier),
		"prizes": TeamBalance.EVENT_PRIZES[id].map(func(share: float) -> int: return TeamBalance.money(share, tier)),
		"learn": TeamBalance.EVENT_LEARNING.get(id, {}).duplicate(),
		"proving": int(TeamBalance.EVENT_PROVING.get(id, 0)),
		"same_cars": find(id).get("same_cars", false),
	}


## The event's version of a track. The original is left alone.
static func track(event: Dictionary, normal: Dictionary) -> Dictionary:
	var changed := normal.duplicate()
	for part: String in ["weather", "demands"]:
		if event.has(part):
			changed[part] = normal.get(part, {}).merged(event[part], true)
	return changed


static func laps(event: Dictionary, normal: Dictionary) -> int:
	return maxi(3, roundi(int(normal["race_laps"]) * float(event.get("laps", 1.0))))


## Changes the entries, in place, to suit the event. `seed_text` settles a drawn grid.
static func prepare_entries(event: Dictionary, entries: Array, seed_text := "") -> void:
	if event.get("same_cars", false) and not entries.is_empty():
		var shared := {}
		for area: String in entries[0]["car"]:
			var total := 0.0
			for entry: Dictionary in entries:
				total += float(entry["car"][area])
			shared[area] = total / entries.size()
		for entry: Dictionary in entries:
			entry["car"] = shared.duplicate()
			entry["rating"] = float(entry["driver"]["speed"])
	if event.has("grid"):
		var order := entries.duplicate()
		order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var one: float = a.get("best_rating", a["rating"])
			var two: float = b.get("best_rating", b["rating"])
			return one < two if one != two else a["car_id"] < b["car_id"])
		if event["grid"] == "drawn":
			order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["car_id"] < b["car_id"])
			order = _mixed(order, seed_text)
		for i in order.size():
			order[i]["grid"] = i + 1


## The same list in an order set by the text.
static func _mixed(list: Array, seed_text: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out
