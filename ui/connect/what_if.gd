extends UiConnector
## Picks where to take over the race just finished, and compares the replay with the real thing.
## Everything lives in app.game.last_race, which is never saved: `replay` is the RaceReplay,
## `from` the lap taken over from, and `replayed` the replay's result once it is over.

const MOST := 5

var _replay: RaceReplay
var _task := -1


func get_data() -> Dictionary:
	var race := app.game.last_race
	if race.is_empty():
		app.go.call_deferred("home")
		return app.sample("what_if")
	if _replay == null:
		_replay = race.get("replay")
		if _replay == null or not _replay.ready:
			_replay = RaceReplay.create(race["setup"], race["result"])
			race["replay"] = _replay
			_get_ready()
	var names := RaceWeekend.names(race["setup"]["entries"])
	return _comparison(race, names) if race.has("replayed") else _choices(race, names)


func on_action(name: String, payload: Dictionary) -> bool:
	match name:
		"start_replay":
			if _replay.ready and _replay.works:
				app.game.last_race["from"] = int(payload["lap"])
				app.go("replay")
		"choose_again":
			app.game.last_race.erase("replayed")
			app.refresh()
		_:
			return false
	return true


func closing() -> void:
	# The next visit starts from picking a moment; the replay screen puts a fresh result here.
	app.game.last_race.erase("replayed")
	if _task >= 0:
		app.tree_exiting.disconnect(_stop)
		_stop()


## Nothing may still be running when the screen goes, even if the whole game is closing.
func _stop() -> void:
	_replay.cancelled = true
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


func _get_ready() -> void:
	app.tree_exiting.connect(_stop)
	var replay := _replay
	_task = WorkerThreadPool.add_task(func() -> void:
		_prepared.call_deferred(replay, replay.prepare()))


func _prepared(replay: RaceReplay, starts: Array[Dictionary]) -> void:
	if not replay.cancelled:
		replay.put(starts)
		app.refresh()


# --- What the screen shows ----------------------------------------------------------------------

func _choices(race: Dictionary, names: Dictionary) -> Dictionary:
	var laps := []
	for m in _replay.moments():
		laps.append({"lap": m["lap"], "note": places_words(m["places"], names, "was")})
	var moments := []
	var debrief: RaceDebrief = race.get("debrief")
	if debrief == null:
		debrief = RaceDebrief.create(race["setup"], race["result"])
	for m: Dictionary in debrief.report()["moments"]:
		if m["kind"] in ["rest", "steady"] or moments.size() == MOST:
			continue
		# A lap early, so there is time to do something else.
		var lap := clampi(int(m["lap"]) - 1, 1, laps.size())
		moments.append({"id": str(moments.size()), "lap": lap, "title": m["title"], "note": "Take over from lap %d" % lap})
	return {"phase": "choose", "state": "waiting" if not _replay.ready else ("ready" if _replay.works else "broken"),
		"lap": race.get("from", moments[0]["lap"] if not moments.is_empty() else 1), "laps": laps, "moments": moments}


func _comparison(race: Dictionary, names: Dictionary) -> Dictionary:
	var colors := {}
	for entry: Dictionary in race["setup"]["entries"]:
		colors[entry["car_id"]] = entry["color"]
	var cars := []
	var most := {}
	for c in _replay.compare(race["replayed"]):
		var real: Dictionary = c["real"]
		var other: Dictionary = c["replay"]
		var car := {"car_id": c["car_id"], "name": names[c["car_id"]], "color": colors[c["car_id"]], "gained": c["gained"],
			"real": _place(real), "replay": _place(other), "real_stops": _stops(real["stops"]), "replay_stops": _stops(other["stops"]),
			"real_places": real["places"], "replay_places": other["places"]}
		car.merge(_verdict(real, other))
		cars.append(car)
		if car["tone"] != 0 and (most.is_empty() or absi(car["gained"]) > absi(most["gained"])):
			most = car
	var headline := "It ends the same way"
	if not most.is_empty():
		headline = "%s does %s this way: %s, not %s" % [most["name"], "better" if most["tone"] > 0 else "worse",
			_in_a_line(most["replay"]), _in_a_line(most["real"])]
	return {"phase": "result", "headline": headline, "from": race["from"], "field": race["setup"]["entries"].size(),
		"race_laps": int(race["setup"]["laps"]), "cars": cars}


## How a replay turned out for one car: {verdict, tone}, with tone above 0 for better and below for
## worse. Finishing always beats dropping out, whatever the places say.
static func _verdict(real: Dictionary, other: Dictionary) -> Dictionary:
	if real["out"] and other["out"]:
		return {"verdict": "Out either way", "tone": 0}
	if real["out"] or other["out"]:
		return {"verdict": "Out this time" if other["out"] else "Finishes this time", "tone": -1 if other["out"] else 1}
	var gained: int = real["position"] - other["position"]
	if gained == 0:
		return {"verdict": "No change", "tone": 0}
	return {"verdict": "%d %s %s" % [absi(gained), "place" if absi(gained) == 1 else "places", "better" if gained > 0 else "worse"],
		"tone": signi(gained)}


static func _place(story: Dictionary) -> String:
	return "Out" if story["out"] else Look.ordinal(story["position"])


static func _in_a_line(place: String) -> String:
	return "out of the race" if place == "Out" else place


static func _stops(stops: Array) -> String:
	if stops.is_empty():
		return "No stops"
	var parts := PackedStringArray()
	for stop: Dictionary in stops:
		parts.append("lap %d for %s tires" % [stop["lap"], TireMark.NAMES[stop["tire"]].to_lower()])
	var all := ", ".join(parts)
	return all.left(1).to_upper() + all.substr(1)


## "Okafor was 5th, Vrel was 9th", best placed first.
static func places_words(places: Dictionary, names: Dictionary, verb: String) -> String:
	var ids := places.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return places[a] < places[b])
	return ", ".join(PackedStringArray(ids.map(func(id: String) -> String:
		return "%s %s %s" % [names[id], verb, Look.ordinal(places[id])])))
