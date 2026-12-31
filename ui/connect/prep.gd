extends UiConnector
## Race preparation: the real track, forecast, tires and plans. Every choice is kept in the career
## as it is made. The track and practice come before qualifying, and the cars and plan after it.

## Rain has to be at least this likely before "wait for rain" is worth offering.
const RAIN_PLAN_CHANCE := 0.3

var _sim: RaceSim
var _setup: Dictionary
var _rain := {}


func get_data() -> Dictionary:
	var career := app.game.session.career
	if _setup.is_empty():
		_ask_again()
		if _setup.is_empty():
			app.go.call_deferred("home")
			return app.sample("prep")
		_fill_choices()
		_ask_again()  # The choices just made change how fast tires wear.
	var track: Dictionary = _setup["track"]
	var cars := []
	var tires := {}
	var plans := {}
	for entry: Dictionary in RaceWeekend.mine(_setup):
		var id: String = entry["car_id"]
		var chosen: Dictionary = career.weekend["cars"][id]
		tires[id] = RaceWeekend.tire_choices(_sim, id)
		plans[id] = _plans(id, chosen["start_tire"]).map(func(p: Dictionary) -> Dictionary:
			return {"id": p["id"], "title": p["title"], "note": p["note"], "stints": p["stints"]})
		cars.append({"car_id": id, "driver": RaceWeekend.surname(entry["driver"]["name"]), "color": entry["color"],
			"note": _driver_note(entry["driver"]), "gears": chosen["gears"], "aero": chosen["aero"], "advice": _advice(id),
			"start_tire": chosen["start_tire"],
			"plan": chosen["plan_id"]})
	var event := SpecialEvents.find(_setup.get("event", ""))
	return {
		"event": {} if event.is_empty() else {"title": event["title"], "text": event["text"]},
		"no_qualifying": event.has("grid"),
		"track": {"name": track["name"], "points": track["points"], "laps": _setup["laps"]},
		"problem": {"title": track.get("strategy", {}).get("title", track["name"]), "text": track.get("strategy", {}).get("problem", "")},
		"demands": _demands(track),
		"forecast": _forecast(),
		"practice": _practice(),
		"cars": cars,
		"tires": tires,
		"plans": plans,
		"grid_set": career.weekend.has("grid"),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	var session := app.game.session
	match name:
		"setup":
			RaceWeekend.choose(session, payload["car_id"], {"gears": payload["gears"], "aero": payload["aero"]})
			# Setup changes how fast tires wear, so the plans have to be worked out again.
			_ask_again()
			_use_tire(payload["car_id"], session.career.weekend["cars"][payload["car_id"]]["start_tire"])
			app.refresh.call_deferred()
		"start_tire":
			_use_tire(payload["car_id"], payload["tire"])
			app.refresh.call_deferred()
		"plan":
			_use_plan(payload["car_id"], payload["plan"])
		"practice":
			_run_practice(payload["focus"])
			app.game.save()
			app.refresh.call_deferred()
		"ready":
			if not _practice()["done"]:
				_run_practice("all")
			app.game.save()
		_:
			return false
	return true


func closing() -> void:
	app.game.save()


func _ask_again() -> void:
	_setup = app.game.session.career.race_setup(app.game.session.team)
	# Never run: it only answers questions about this track and these cars.
	_sim = RaceSim.create(_setup) if not _setup.is_empty() else null


## Sensible choices for anything the player hasn't touched, so nothing has to be filled in.
func _fill_choices() -> void:
	var session := app.game.session
	for entry: Dictionary in RaceWeekend.mine(_setup):
		var id: String = entry["car_id"]
		var chosen: Dictionary = session.career.weekend.get("cars", {}).get(id, {})
		if not chosen.has("gears"):
			# Also for a weekend saved when a setup was one choice, which the rules still understand.
			RaceWeekend.choose(session, id, _sim_setup(id))
		if chosen.has("plan_id"):
			continue
		var quickest := "steady"
		var least := INF
		for suggestion: Dictionary in _sim.suggest_plans(id):
			if suggestion["cost"] < least:
				least = suggestion["cost"]
				quickest = suggestion["start_tire"]
		_use_tire(id, quickest)


## What the car would race with now: the engineer's idea, or the choice in an older save.
func _sim_setup(car_id: String) -> Dictionary:
	for car: Dictionary in QualifyingSim.create(_setup).state()["cars"]:
		if car["car_id"] == car_id:
			return {"gears": car["gears"], "aero": car["aero"]}
	return {"gears": "neutral", "aero": "neutral"}


## The engineer's view, which gets surer with every lap the car did in qualifying.
func _advice(car_id: String) -> Dictionary:
	var laps := 0
	for row: Dictionary in app.game.session.career.weekend.get("qualifying", {}).get("rows", []):
		if row["car_id"] == car_id:
			laps = row.get("laps", []).size()
	var found := QualifyingAdvice.race_setup(_sim, car_id, laps)
	found["who"] = RaceWeekend.engineer_name(app.game.session)
	return found


func _use_tire(car_id: String, tire: String) -> void:
	RaceWeekend.choose(app.game.session, car_id, {"start_tire": tire})
	var plans := _plans(car_id, tire)
	var before: String = app.game.session.career.weekend["cars"][car_id].get("plan_id", "")
	var kept := plans.any(func(p: Dictionary) -> bool: return p["id"] == before)
	_use_plan(car_id, before if kept else plans[0]["id"])


func _use_plan(car_id: String, plan_id: String) -> void:
	var tire: String = app.game.session.career.weekend["cars"][car_id]["start_tire"]
	for plan: Dictionary in _plans(car_id, tire):
		if plan["id"] == plan_id:
			RaceWeekend.choose(app.game.session, car_id, {"plan_id": plan_id, "plan": plan["stops"]})


## The best plan for each number of stops, and one that leaves room for rain when it may come.
func _plans(car_id: String, start_tire: String) -> Array:
	var laps: int = _setup["laps"]
	var found := []
	var options := RaceForecast.plans(_sim, car_id, start_tire)
	for i in options.size():
		var plan := options[i]
		var count: int = plan["stops"].size()
		var note := "The quickest on paper."
		if i == 0 and _sim.wetness > 0.15:
			note = "The quickest if the track stays as wet as it is now."
		elif i > 0:
			var slower := maxi(1, roundi(plan["cost"]))
			note = "About %d %s slower on paper. " % [slower, "second" if slower == 1 else "seconds"] \
				+ ("Fresher tires, but more cars to pass." if count > options[0]["stops"].size() else "Keeps your place on track, on older tires.")
		found.append({"id": "stops_%d" % count, "title": RaceWeekend.PLAN_NAMES[count], "note": note,
			"stops": plan["stops"], "stints": RaceWeekend.stints(start_tire, plan["stops"], laps)})
	if start_tire != "wet" and _forecast()["high"].max() >= RAIN_PLAN_CHANCE and not options[0]["stops"].is_empty():
		var life := RaceForecast.tire_life(_sim, car_id, start_tire)
		var lap := mini(floori((life["low"] + life["high"]) / 2.0), laps - 1)
		if lap > int(options[0]["stops"][0]["lap"]):
			var stops := [{"lap": lap, "tire": "steady"}]
			found.append({"id": "rain", "title": "Wait for rain",
				"note": "Make the first tires last. If the rain comes in time, one stop for wet tires does it all.",
				"stops": stops, "stints": RaceWeekend.stints(start_tire, stops, laps)})
	return found


func _forecast() -> Dictionary:
	if _rain.is_empty():
		var laps: int = _setup["laps"]
		var seen := EngineerForecast.create(_sim, RaceWeekend.mine(_setup)[0]["car_id"]).rain()
		_rain = {"low": seen["low"], "high": seen["high"], "words": "%s's view. %s" % [RaceWeekend.engineer_name(app.game.session), seen["words"]],
			"marks": [{"x": 0, "text": "Lap 1"}, {"x": floori(laps / 2.0), "text": "Lap %d" % (floori(laps / 2.0) + 1)}, {"x": laps - 1, "text": "Lap %d" % laps}]}
	return _rain


# --- Practice -----------------------------------------------------------------------------------

## One choice for the whole team. It can't be changed afterwards, or the player could look at every
## forecast at its narrowest in turn.
func _practice() -> Dictionary:
	var career := app.game.session.career
	var focus: String = career.weekend["cars"][RaceWeekend.mine(_setup)[0]["car_id"]].get("practice_id", "")
	var options := []
	for id: String in RaceWeekend.PRACTICE:
		options.append({"id": id, "title": RaceWeekend.PRACTICE[id]["title"], "note": RaceWeekend.PRACTICE[id]["note"]})
	return {"done": focus != "" or career.weekend.has("grid"), "focus": focus, "options": options}


func _run_practice(focus: String) -> void:
	if _practice()["done"]:
		return
	for entry: Dictionary in RaceWeekend.mine(_setup):
		var runs: Dictionary = RaceWeekend.PRACTICE[focus]["runs"].duplicate()
		RaceWeekend.choose(app.game.session, entry["car_id"], {"practice_id": focus, "practice": runs})
	# The engineer looks again with what was learned.
	_ask_again()
	_rain = {}
	# New ranges can move or remove the plan that waits for rain, so book each car's plan again.
	for entry: Dictionary in RaceWeekend.mine(_setup):
		_use_tire(entry["car_id"], app.game.session.career.weekend["cars"][entry["car_id"]]["start_tire"])


func _demands(track: Dictionary) -> Array:
	var demands: Dictionary = track["demands"]
	var ease := 0.0
	for zone: Dictionary in track["overtaking_zones"]:
		ease = maxf(ease, zone["ease"])
	ease = clampf(ease - (float(demands["dirty_air"]) - 1.0) * 0.4, 0.05, 1.0)
	var found := [
		_level("Tire wear", (float(demands["tire_wear"]) - 0.6) / 1.1, ["Low", "Medium", "High"]),
		{"title": "What counts", "word": "Power" if demands["power"] > 0.55 else ("Grip" if demands["power"] < 0.45 else "Power and grip"), "value": demands["power"]},
		_level("Passing", ease, ["Hard", "Possible", "Easy"]),
	]
	# Only worth a line when this track is unusual.
	for extra: Array in [["fuel_use", "Fuel use"], ["cooling", "Engine heat"], ["reliability", "Strain on the car"]]:
		if float(demands[extra[0]]) >= 1.15:
			found.append(_level(extra[1], clampf(float(demands[extra[0]]) - 0.4, 0.0, 1.0), ["High", "High", "Very high"]))
	return found


static func _level(title: String, value: float, words: Array) -> Dictionary:
	value = clampf(value, 0.05, 1.0)
	return {"title": title, "word": words[0 if value < 0.36 else (1 if value < 0.62 else 2)], "value": value}


## The one thing that sets this driver apart from their own average.
static func _driver_note(driver: Dictionary) -> String:
	var words := {"speed": ["Quick over a lap", "Not the quickest"], "tire_care": ["Easy on tires", "Hard on tires"],
		"racecraft": ["Good at passing", "Struggles to pass"], "wet": ["Strong in the rain", "Weak in the rain"],
		"nerve": ["Calm under pressure", "Makes mistakes"]}
	var mean := 0.0
	for skill: String in words:
		mean += float(driver[skill]) / words.size()
	var most := ""
	for skill: String in words:
		if most == "" or absf(driver[skill] - mean) > absf(driver[most] - mean):
			most = skill
	return words[most][0 if driver[most] >= mean else 1]
