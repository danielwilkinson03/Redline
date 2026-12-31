extends LiveConnector
## Live qualifying joined to the real session: runs it, draws it, and passes on when each car goes
## out and with what setup. Once it is over, the same screen shows the starting grid.

const RainForecast := preload("res://core/insight/rain_forecast.gd")

const GRID_WORDS := {"weakest_first": "No qualifying: the strongest cars on paper start last.", "drawn": "No qualifying: these places were drawn at random."}
## A session is 12 minutes, so it runs faster than a race.
const SPEEDS := [1, 4, 10]
const TIRES := [
	{"id": "sprint", "title": "Soft", "tire": "sprint", "note": "The quickest"},
	{"id": "steady", "title": "Hard", "tire": "steady", "note": "Slower"},
	{"id": "wet", "title": "Wet", "tire": "wet", "note": "Rain only"},
]
## Seconds of the session between fresh looks at what the engineer would do.
const ADVICE_EVERY := 10.0
## Milliseconds of each frame spent running ahead while skipping to the end.
const SKIP_MS := 12

var _setup: Dictionary
var _helper := ""
var _forecast: RainForecast
var _weather := {}
var _weather_t := -INF
var _garage := {}
var _garage_t := -INF
var _marks := SectorMarks.new()
var _skipping := false


func get_data() -> Dictionary:
	var session := app.game.session
	if _sim != null:
		return _data()
	if session.career.phase != Career.RACE:
		app.go.call_deferred("home")
		return app.sample("qualifying").merged({"phase": "results", "result_headline": "", "result_note": "", "results": []}, true)
	if session.live is QualifyingSim and session.live.is_finished():
		_finish(session.live)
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
	_begin()
	return _data()


func on_action(name: String, payload: Dictionary) -> bool:
	if _sim == null:
		return false
	match name:
		"command":
			_command(payload)
		"skip":
			_skip()
		"qualifying_done":
			if _sim.is_finished():
				_finish(_sim)
				_sim = null
				_view = null
				app.refresh.call_deferred()
			return true
		_:
			if not _live_action(name, payload):
				return false
	_show()
	return true


# --- The session --------------------------------------------------------------------------------

func _begin() -> void:
	var session := app.game.session
	_sim = session.live if session.live is QualifyingSim else session.start_live("qualifying")
	_speed = SPEEDS[1]
	_helper = RaceWeekend.engineer_name(session)
	_meet(_sim.setup["entries"])
	_fixed.merge({"phase": "live", "title": "%s qualifying" % _sim.setup["track"]["name"], "speeds": SPEEDS})
	_forecast = QualifyingAdvice.sky(_sim, _mine[0])
	_marks.catch_up(_sim)
	_state = _sim.state()
	if _sim.t <= 0.0:
		_say("The track is open. Your fastest lap decides where you start.")


## Moves the session on by one frame. Tests call it directly.
func step(delta: float) -> void:
	if _sim == null:
		return
	if _skipping:
		run_ahead(SKIP_MS)
		return
	_set_pace()
	if not _sim.is_finished():
		_sim.advance(_clock.tick(delta))
	_state = _sim.state()
	_marks.look(_sim, _state)
	var events: Array = _sim.take_events()
	for event: Dictionary in events:
		_hear(event)
	_draw_view(events)
	_run_radio(delta)
	_words_wait -= delta
	if _words_wait <= 0.0 or not events.is_empty():
		_show()


func _command(call_: Dictionary) -> void:
	if not _sim.command(call_):
		_say("Too late for that now.", true)
		return
	if call_["type"] == "send":
		RaceWeekend.choose(app.game.session, call_["car_id"], {"gears": call_["gears"], "aero": call_["aero"]})
	elif call_["type"] == "auto" and call_["value"] == "on":
		_say("%s decides when %s goes out from here." % [_helper, _names[call_["car_id"]]])
	_garage_t = -INF
	_state = _sim.state()
	_keep()


## The engineer finishes the session for both cars, over a few frames so the phone never freezes.
func _skip() -> void:
	for id in _mine:
		_sim.command({"type": "auto", "car_id": id, "value": "on"})
	_skipping = true
	_paused = false
	_say("%s is finishing the session..." % _helper)


## Runs a skipped session on for this many milliseconds. Tests call it to finish at once.
func run_ahead(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while _skipping and not _sim.is_finished():
		_sim.advance(QualifyingSim.DT)
		if Time.get_ticks_msec() >= until:
			break
	if not _sim.is_finished():
		return
	_skipping = false
	_sim.take_events()  # Old news by now.
	_radio_waiting.clear()
	_state = _sim.state()
	_marks.look(_sim, _state)
	_draw_view([])
	_keep()
	_show()


func _finish(sim: QualifyingSim) -> void:
	var session := app.game.session
	if session.live != sim:
		return
	for id: String in RaceWeekend.names(RaceWeekend.mine(sim.setup)):
		# The race starts from the setup last used, whoever chose it.
		for car: Dictionary in sim.state()["cars"]:
			if car["car_id"] == id:
				RaceWeekend.choose(session, id, {"gears": car["gears"], "aero": car["aero"]})
	var result: Dictionary = session.finish_live()["result"]
	session.career.weekend["qualifying"] = {"rows": result["classification"],
		"rained": result["events"].any(func(e: Dictionary) -> bool: return e["type"] == "rain_start")}
	app.game.save()


func _open_view() -> void:
	super()
	UiSound.music("weekend")


## A session has no race order or gaps, so the live view gets the nearest thing to them.
func _view_state() -> Dictionary:
	var cars := []
	for car: Dictionary in _state["cars"]:
		var out: bool = car["on_track"]
		cars.append({"car_id": car["car_id"], "driver_id": car["driver_id"], "team_id": car["team_id"], "position": car["position"],
			"lap": 1, "lap_m": car["lap_m"] if out else _sim.track.pit_exit, "lateral": car["lateral"], "speed": car["speed"],
			"status": "racing" if out else "garage", "tire": car["tire"] if car["tire"] != "" else "sprint", "pace": car["pace"],
			"gap_ahead_s": 99.0, "best_lap_s": car["time_s"]})
	return {"t": _state["t"], "lap": 1, "laps": 99, "phase": "finished" if _state["phase"] == "finished" else "racing",
		"rain": _state["rain"], "wetness": _state["wetness"], "cars": cars}


# --- What the player hears ----------------------------------------------------------------------

func _hear(event: Dictionary) -> void:
	var id: String = event["car_id"]
	var who: String = _names.get(id, "")
	var data: Dictionary = event.get("data", {})
	if event["type"] in ["rain_start", "rain_stop"]:
		_weather_t = -INF
		_garage_t = -INF
	match event["type"]:
		"rain_start":
			_tell("It has started to rain.", true)
		"rain_stop":
			_tell("The rain has stopped.")
		"flag":
			_tell("Time is up. Laps already under way still count.")
		"lap_set":
			if id in _mine:
				_tell("%s: %s, %s%s." % [who, LiveScreen.lap_words(data["time"]), Look.ordinal(int(data["position"])), "" if data["improved"] else ", no faster than before"])
				_garage_t = -INF
				_keep()
			elif data["improved"] and int(data["position"]) == 1:
				_mention("%s goes fastest with %s." % [who, LiveScreen.lap_words(data["time"])])
	if not id in _mine:
		return
	match event["type"]:
		"sent_out":
			if event.get("reason", "") == "last_call":
				_tell("%s had no time yet, so the crew has sent them out for a last try." % who, true)
			else:
				_tell("%s is on the way out." % who)
		"flying_lap":
			_tell("%s is starting a flying lap." % who)
		"lap_cancelled":
			_tell("%s gives up the lap and is coming in." % who)
		"mistake":
			_tell("%s made a mistake and lost about %.1f seconds." % [who, data["seconds"]], true)
		"back_in":
			_garage_t = -INF


# --- What the screen shows ----------------------------------------------------------------------

func _data() -> Dictionary:
	if _sim.t - _garage_t >= ADVICE_EVERY or _garage.is_empty():
		_garage_t = _sim.t
		_garage = {}
		for id in _mine:
			_garage[id] = _garage_of(id)
	if _sim.t - _weather_t >= SKY_EVERY or _weather.is_empty():
		_weather_t = _sim.t
		_weather = _weather_words()
	var state := _state.duplicate()
	state["cars"] = _state["cars"].map(func(car: Dictionary) -> Dictionary:
		return car.merged({"mark": _marks.mark_of(car["car_id"]), "split": _marks.split_of(car) if car["car_id"] in _mine else ""}))
	var d := _fixed.duplicate()
	d.merge({"quick": app.game.is_quick(), "state": state, "weather": _weather, "paused": _paused, "speed": _speed,
		"radio": _radio, "garage": _garage})
	if _state["phase"] == "finished":
		d["finish"] = _finish_words()
	return d


## What the Setup page needs for one car.
func _garage_of(id: String) -> Dictionary:
	var advice := QualifyingAdvice.setup(_sim, id)
	advice["who"] = _helper
	var run := QualifyingAdvice.run(_sim, id)
	var laps: Array = _sim.laps_of(id)
	var now := {}
	for car: Dictionary in _state["cars"]:
		if car["car_id"] == id:
			now = car
	# The first run starts from the engineer's idea, and later ones from what the car has.
	var chosen: Dictionary = advice if now["tire"] == "" else now
	var best := INF
	for lap: Dictionary in laps:
		best = minf(best, lap["time"])
	var previous := []
	for i in laps.size():
		var lap: Dictionary = laps[i]
		previous.push_front({"lap": i + 1, "time": LiveScreen.lap_words(lap["time"]), "tire": TireMark.NAMES[lap["tire"]],
			"gears": SetupChoices.GEARS[lap["gears"]], "aero": SetupChoices.AEROS[lap["aero"]], "best": lap["time"] == best})
	return {"gears": chosen["gears"], "aero": chosen["aero"], "advice": advice, "tires": TIRES, "tire": run["tire"], "laps": run["laps"],
		"previous": previous, "compared": _compared(id, laps)}


## The latest lap beside the best of those before it, and whether that shows what the setup is worth.
func _compared(id: String, laps: Array) -> String:
	if laps.size() < 2:
		return ""
	var latest := laps.size() - 1
	var other := 0
	for i in latest:
		if laps[i]["time"] < laps[other]["time"]:
			other = i
	var found := QualifyingAdvice.compare(_sim, id, other, latest)
	var words := "Lap %d was %.2f seconds %s than lap %d. " % [latest + 1, absf(found["seconds"]), "faster" if found["seconds"] < 0.0 else "slower", other + 1]
	var others: Array = found["reasons"].filter(func(r: Dictionary) -> bool: return r["id"] not in ["gears", "aero"])
	if found["reasons"].is_empty():
		return words + "Nothing was changed between them."
	if found["fair"]:
		return words + "Only the setup was different, so that is what it was worth."
	return words + "Bear in mind: " + ", ".join(others.map(func(r: Dictionary) -> String: return r["text"].left(1).to_lower() + r["text"].substr(1))) + "."


func _weather_words() -> Dictionary:
	var raining: bool = _sim.rain > 0.03
	var change: Dictionary = _forecast.look(_sim.t, _sim.rain)["change"]
	var words := sky_words(raining, _state["wetness"])
	if not change.is_empty():
		var from := maxi(0, floori((change["from_s"] - _sim.t) / 60.0))
		var until := maxi(from + 1, ceili((change["until_s"] - _sim.t) / 60.0))
		var likely := "likely" if change["chance"] >= 0.6 else "possible"
		var what := "May stop" if raining else "Rain " + likely
		words += ". %s in %d to %d minutes" % [what, from, until] if from > 0 else ". %s within %d minute%s" % [what, until, "" if until == 1 else "s"]
	return {"icon": "rain" if raining else ("cloud" if not change.is_empty() or _state["wetness"] > 0.08 else "sun"), "words": words}


func _finish_words() -> String:
	return ". ".join(_mine.map(func(id: String) -> String:
		for car: Dictionary in _state["cars"]:
			if car["car_id"] == id:
				return "%s starts %s" % [_names[id], Look.ordinal(int(car["position"]))]
		return "")) + "."


# --- The grid -----------------------------------------------------------------------------------

## Some special events have no qualifying.
func _grid_is_set() -> bool:
	return SpecialEvents.find(_setup.get("event", "")).has("grid")


func _results() -> Dictionary:
	var career := app.game.session.career
	var grid: Dictionary = career.weekend["grid"]
	var detail: Dictionary = career.weekend.get("qualifying", {"rows": [], "rained": false})
	var by_car := {}
	for row: Dictionary in detail["rows"]:
		by_car[row["car_id"]] = row
	var entries: Array = _setup["entries"].duplicate()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return grid[a["car_id"]] < grid[b["car_id"]])
	var tires := {}
	for car: Dictionary in RaceSim.create(_setup).state()["cars"]:
		tires[car["car_id"]] = car["tire"]
	var standing := {}
	# A special event counts for no championship.
	if not _setup.has("event"):
		var table := career.standings(career.player_series(), "drivers")
		if not table.is_empty() and int(table[0]["points"]) > 0:
			for row: Dictionary in table:
				standing[row["id"]] = int(row["position"])
	var rows := []
	var mine := []
	var pole := 0.0
	for entry: Dictionary in entries:
		var row: Dictionary = by_car.get(entry["car_id"], {})
		var time := float(row.get("time", 0.0))
		var first := rows.is_empty()
		if first:
			pole = time
		var gap := "No time" if time <= 0.0 else (LiveScreen.lap_words(time) if first else "+%.2f" % (time - pole))
		rows.append({"pos": int(grid[entry["car_id"]]), "name": entry["driver"]["name"], "person": entry["driver"]["id"],
			"team": entry["team_name"], "tire": tires[entry["car_id"]], "standing": standing.get(entry["driver"]["id"], 0), "color": entry["color"],
			"mine": entry["is_player"], "gap": gap if not row.is_empty() else ""})
		if entry["is_player"]:
			mine.append([RaceWeekend.surname(entry["driver"]["name"]), int(grid[entry["car_id"]]), row])
	return {
		"phase": "results", "track": _setup["track"]["name"],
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
