extends UiConnector
## Qualifying: the player picks when each car goes out, and the real session decides the grid.
## The session runs straight through once both times are chosen, so there is nothing to lose by
## leaving. The detail is kept with the weekend, so the grid can be shown again.

const RainForecast := preload("res://core/insight/rain_forecast.gd")
const InsightDoubt := preload("res://core/insight/insight_doubt.gd")

const POINTS := 7
## Two cars sent at the same moment would spoil each other's lap.
const APART_S := 9.0

const GRID_WORDS := {"weakest_first": "No qualifying: the strongest cars on paper start last.", "drawn": "No qualifying: these places were drawn at random."}

var _setup: Dictionary


func get_data() -> Dictionary:
	var session := app.game.session
	if session.career.phase != Career.RACE:
		app.go.call_deferred("home")
		return app.sample("qualifying")
	if session.live is QualifyingSim:
		_finish(session.live)
	if _setup.is_empty():
		_setup = session.career.race_setup(session.team)
	if _grid_is_set() and not session.career.weekend.has("grid"):
		# Kept from here on, so a part fitted later can't move anyone.
		var places := {}
		for entry: Dictionary in _setup["entries"]:
			places[entry["car_id"]] = entry["grid"]
		session.career.set_grid(places)
		app.game.save()
	if session.career.weekend.has("grid"):
		return _results()
	return _choices()


func on_action(name: String, payload: Dictionary) -> bool:
	match name:
		"send_window":
			return true
		"start_qualifying":
			_run(payload["windows"])
			app.refresh.call_deferred()
			return true
	return false


## Some special events have no qualifying.
func _grid_is_set() -> bool:
	return SpecialEvents.find(_setup.get("event", "")).has("grid")


func _run(windows: Dictionary) -> void:
	var session := app.game.session
	if session.career.weekend.has("grid"):
		return
	var sim: QualifyingSim = session.start_live("qualifying")
	if sim == null:
		return
	var last_sent := -APART_S
	var runs := {}
	for car_id: String in windows:
		runs[car_id] = RaceWeekend.RUNS[windows[car_id]].duplicate()
	while not sim.is_finished():
		for car_id: String in runs:
			if runs[car_id].is_empty() or sim.t < runs[car_id][0] * sim.last_call or sim.t < last_sent + APART_S:
				continue
			# Refused until the car is back in the garage and ready.
			if sim.command({"type": "send", "car_id": car_id}.merged(QualifyingAdvice.run(sim, car_id))):
				runs[car_id].pop_front()
				last_sent = sim.t
		sim.advance(1.0)
	session.career.weekend["windows"] = windows.duplicate()
	_finish(sim)


func _finish(sim: QualifyingSim) -> void:
	sim.run_to_end()
	var result: Dictionary = app.game.session.finish_live()["result"]
	app.game.session.career.weekend["qualifying"] = {"rows": result["classification"],
		"rained": result["events"].any(func(e: Dictionary) -> bool: return e["type"] == "rain_start")}
	app.game.save()


func _choices() -> Dictionary:
	var sim := QualifyingSim.create(_setup)
	var helper := RaceWeekend.engineer_name(app.game.session)
	var mine := RaceWeekend.mine(_setup)
	var times := []
	for i in POINTS:
		times.append(sim.last_call * i / (POINTS - 1.0))
	var skill := float(mine[0]["crew"]["engineer"])
	var sky := RainForecast.create(sim.session_seed, sim.track.weather, sim.duration, sim.weather, InsightDoubt.of_entry(mine[0], "rain"))
	var rain: Dictionary = sky.at(times, 0.0, sim.rain)
	var low := []
	var high := []
	for i in POINTS:
		var to_go := 1.0 - i / (POINTS - 1.0)
		var gain := 0.9 - 0.7 * to_go * to_go
		var doubt := (0.02 + 0.07 * (1.0 - skill / 100.0)) * (0.4 + i / (POINTS - 1.0))
		low.append(clampf(gain - doubt - 0.7 * rain["high"][i], 0.02, 1.0))
		high.append(clampf(gain + doubt - 0.7 * rain["low"][i], 0.05, 1.0))
	var worst: float = rain["high"].max()
	var words := "%s expects it to stay dry, so the track should be fastest at the end." % helper
	var headline := "The track gets faster as cars run on it"
	if rain["low"][0] > 0.5:
		headline = "It is wet out there"
		words = "%s expects rain early on. The track may be better later if it dries." % helper
	elif worst >= 0.3:
		headline = "The track gets faster, unless it rains"
		words = "The band is what %s expects. It is wide where a shower may arrive." % helper
	return {
		"phase": "choose", "headline": headline,
		"grip": {"low": low, "high": high, "words": words,
			"marks": [["early", "Early"], ["middle", "Middle"], ["late", "Late"]].map(func(m: Array) -> Dictionary:
				# Where the last of that choice's three runs begins.
				return {"x": RaceWeekend.RUNS[m[0]][-1] * (POINTS - 1.0), "text": m[1]})},
		"cars": mine.map(func(e: Dictionary) -> Dictionary:
			return {"car_id": e["car_id"], "driver": RaceWeekend.surname(e["driver"]["name"]), "color": e["color"], "window": ""}),
		"windows": [
			{"id": "early", "title": "Early", "note": "Clear track, but slow"},
			{"id": "middle", "title": "Middle", "note": "In between: some grip, some traffic"},
			{"id": "late", "title": "Late", "note": "Usually the fastest track, but the busiest"},
		],
	}


func _results() -> Dictionary:
	var career := app.game.session.career
	var grid: Dictionary = career.weekend["grid"]
	var detail: Dictionary = career.weekend.get("qualifying", {"rows": [], "rained": false})
	var by_car := {}
	for row: Dictionary in detail["rows"]:
		by_car[row["car_id"]] = row
	var entries: Array = _setup["entries"].duplicate()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return grid[a["car_id"]] < grid[b["car_id"]])
	var rows := []
	var mine := []
	var pole := 0.0
	for entry: Dictionary in entries:
		var row: Dictionary = by_car.get(entry["car_id"], {})
		var time := float(row.get("time", 0.0))
		var first := rows.is_empty()
		if first:
			pole = time
		var gap := "No time" if time <= 0.0 else (lap_words(time) if first else "+%.2f" % (time - pole))
		rows.append({"pos": int(grid[entry["car_id"]]), "name": entry["driver"]["name"], "color": entry["color"],
			"mine": entry["is_player"], "gap": gap if not row.is_empty() else ""})
		if entry["is_player"]:
			mine.append([RaceWeekend.surname(entry["driver"]["name"]), int(grid[entry["car_id"]]), row])
	return {
		"phase": "results", "title": "The grid" if _grid_is_set() else "Qualifying",
		"result_headline": "%s starts %s" % [mine[0][0], Look.ordinal(mine[0][1])],
		"result_note": GRID_WORDS[SpecialEvents.find(_setup["event"])["grid"]] if _grid_is_set() else " ".join(mine.map(func(m: Array) -> String: return _why(m, detail["rained"], m == mine[0]))),
		"results": rows,
	}


## What helped or hurt one car, from what really happened on its lap.
static func _why(who: Array, rained: bool, leading: bool) -> String:
	var row: Dictionary = who[2]
	var start := "" if leading else "%s starts %s. " % [who[0], Look.ordinal(who[1])]
	if row.is_empty():
		return start.strip_edges()
	var lost: Dictionary = row["lost"]
	if float(lost["mistake"]) >= 0.3:
		return start + "%s made a mistake that cost about %.1f seconds." % [who[0], lost["mistake"]]
	if float(row["wetness"]) > 0.15:
		return start + "%s ran on a wet track." % who[0]
	if float(lost["traffic"]) >= 0.15:
		return start + "%s lost about %.1f seconds in traffic." % [who[0], lost["traffic"]]
	return start + ("%s had a clean lap on a dry track." if rained else "%s had a clean lap.") % who[0]


static func lap_words(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d:%04.1f" % [minutes, seconds - minutes * 60.0] if minutes > 0 else "%.1f" % seconds
