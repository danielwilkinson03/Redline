extends UiConnector
## After the race: what happened to each car and the moments that moved it, all taken from the
## race's own record. Nothing here is a guess; "what if" answers can be added as `what_if`.

const MOST_MOMENTS := 4
## Laps after a stop by which most rivals have stopped too.
const SETTLED_LAPS := 3
const EARNED := {"race_prizes": "Prize money", "sponsors": "Sponsors", "sponsor_bonuses": "Sponsor bonuses", "repairs": "Repairs"}
const WHY_PASSED := {
	"tires": "on better tires", "surface": "on the right tires for the track", "pace": "by pushing harder",
	"fuel": "with less fuel trouble", "trouble": "when the other car had a problem", "mistake": "after a mistake ahead",
	"car_and_driver": "with a quicker car", "racecraft": "with a well-judged move", "order": "on team orders",
}
const WHY_SLIPPED := {
	"pace": "Pushing hard brings more mistakes.", "driver": "It was a plain slip.",
	"worn_tires": "The tires were worn out.", "wet_track": "The track was wet.",
	"pressure": "There was a car right behind.", "contact": "Two cars touched.",
	"heat": "The engine ran too hot.", "wear_and_tear": "A part wore out.",
}

var _result: Dictionary
var _names: Dictionary


func get_data() -> Dictionary:
	var race := app.game.last_race
	if race.is_empty():
		app.go.call_deferred("home")
		return app.sample("debrief")
	_result = race["result"]
	_names = RaceWeekend.names(race["setup"]["entries"])
	var laps := int(race["setup"]["laps"])
	var cars := []
	var lines := []
	var moments := []
	var points := 0
	for entry: Dictionary in RaceWeekend.mine(race["setup"]):
		var row := _row(entry["car_id"])
		var places := _places(row)
		points += int(race["points"].get(entry["driver"]["id"], 0))
		cars.append({"driver": _names[entry["car_id"]], "color": entry["color"], "grid": int(row["grid"]),
			"position": int(row["position"]), "status": row["status"]})
		lines.append({"name": _names[entry["car_id"]], "color": entry["color"] if lines.is_empty() else "#a8beb2",
			"main": lines.is_empty(), "values": places, "span": laps + 1})
		moments.append_array(_moments(row, places))
	moments.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["weight"] > b["weight"])
	moments = moments.slice(0, MOST_MOMENTS)
	moments.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["lap"] < b["lap"])
	var earned := [{"title": "Points", "value": "+%d" % points}]
	for source: String in EARNED:
		if race["earned"].has(source):
			earned.append({"title": EARNED[source], "value": Look.money(race["earned"][source])})
	return {"headline": _headline(cars), "cars": cars, "field": _result["classification"].size(), "lines": lines,
		"marks": _marks(laps), "moments": moments, "learned": "", "earned": earned}


func on_action(name: String, _payload: Dictionary) -> bool:
	if name == "debrief_done":
		app.game.last_race = {}
		return true
	return false


func _row(car_id: String) -> Dictionary:
	for row: Dictionary in _result["classification"]:
		if row["car_id"] == car_id:
			return row
	return {}


## Place at the start, then after each completed lap.
func _places(row: Dictionary) -> Array:
	var places := [int(row["grid"])]
	for lap: Dictionary in _result["lap_log"]:
		if lap["car_id"] == row["car_id"]:
			places.append(int(lap["position"]))
	if row["status"] == "finished":
		places[-1] = int(row["position"])
	return places


static func _headline(cars: Array) -> String:
	var best: Dictionary = {}
	for car: Dictionary in cars:
		if car["status"] == "finished" and (best.is_empty() or car["position"] < best["position"]):
			best = car
	if best.is_empty():
		return "Neither car reached the finish"
	var gained: int = best["grid"] - best["position"]
	if best["position"] == 1:
		return "%s won the race" % best["driver"]
	if gained == 0:
		return "%s finished %s, where the race began" % [best["driver"], Look.ordinal(best["position"])]
	return "%s %s %d %s to finish %s" % [best["driver"], "gained" if gained > 0 else "lost", absi(gained),
		"place" if absi(gained) == 1 else "places", Look.ordinal(best["position"])]


func _marks(laps: int) -> Array:
	var marks := [{"x": 0, "text": "Start"}]
	for event: Dictionary in _result["events"]:
		var word: String = {"rain_start": "Rain", "safety_car_out": "Safety car"}.get(event["type"], "")
		var x := int(event["lap"])
		# Room for the words, so no two run into each other.
		if word != "" and x - int(marks[-1]["x"]) >= laps / 4.0 and laps - x >= laps / 4.0:
			marks.append({"x": x, "text": word})
	marks.append({"x": laps, "text": "Finish"})
	return marks


func _moments(row: Dictionary, places: Array) -> Array:
	var found := []
	var who: String = _names[row["car_id"]]
	var stop := {}
	var passes := {}  # lap: [events], so a lap with several passes is one moment
	for event: Dictionary in _result["events"]:
		var lap := int(event["lap"])
		var data: Dictionary = event.get("data", {})
		if event["type"] == "overtake" and event["car_id"] == row["car_id"]:
			passes.get_or_add(lap, []).append(event)
			continue
		if event["car_id"] != row["car_id"]:
			continue
		match event["type"]:
			"pit_in":
				# Judged from before rivals began to stop, or staying out would look like a gain.
				stop = {"lap": lap, "from": int(places[maxi(0, lap - SETTLED_LAPS)]), "text": ""}
			"pit_stop":
				var wrong: bool = event.get("reason", "") == "crew_error"
				stop["title"] = "%s's stop went wrong" % who if wrong else "%s stopped for %s tires" % [who, data["tire"]]
				var after: int = places[mini(int(stop["lap"]) + SETTLED_LAPS, places.size() - 1)]
				stop["places"] = int(stop["from"]) - after
				stop["text"] = "The stop took %.1f seconds. In %s before the stops, and %s after them." % [
					data["seconds"], Look.ordinal(stop["from"]), Look.ordinal(after)]
				stop["weight"] = absi(stop["places"]) + (4.0 if wrong else 2.0)
				found.append(stop)
			"mistake":
				if float(data.get("seconds", 0.0)) >= 1.5:
					var moved := _change(places, lap)
					found.append({"lap": lap, "places": mini(moved, 0), "title": "%s made a mistake" % who,
						"text": "It cost about %.1f seconds. %s" % [data["seconds"], WHY_SLIPPED.get(event.get("reason", ""), "")],
						"weight": 2.0 + absi(mini(moved, 0))})
			"trouble":
				found.append({"lap": lap, "places": 0, "title": "%s's car developed a fault" % who,
					"text": "It was slower from here on. %s" % WHY_SLIPPED.get(event.get("reason", ""), ""), "weight": 5.0})
			"retired":
				found.append({"lap": lap, "places": places[-1] - int(row["position"]),
					"title": "%s crashed out" % who if data.get("cause", "") == "crash" else "%s's car failed" % who,
					"text": WHY_SLIPPED.get(event.get("reason", ""), ""), "weight": 100.0})
			"order_refused":
				found.append({"lap": lap, "places": 0, "title": "%s refused an order" % who,
					"text": "A driver who trusts you more is more likely to give up a place.", "weight": 4.0})
	for lap: int in passes:
		var made: Array = passes[lap]
		var last: Dictionary = made[-1]
		var title := "%s passed %s" % [who, _names[last["other_id"]]] if made.size() == 1 else "%s passed %d cars" % [who, made.size()]
		found.append({"lap": lap, "places": made.size(), "title": title,
			"text": "It was done %s." % WHY_PASSED.get(last.get("reason", ""), "on track"), "weight": 0.9 * made.size()})
	return found


static func _change(places: Array, lap: int) -> int:
	if lap >= places.size():
		return 0
	return int(places[lap - 1]) - int(places[lap])
