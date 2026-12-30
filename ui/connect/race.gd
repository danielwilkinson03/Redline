extends UiConnector
## The pit wall joined to the real race: runs the simulation, draws it, passes on the player's
## commands, and slows the race while there is something to decide.

## How fast the race runs while the player decides, against real time.
const DECIDING_SPEED := 0.12
## Seconds between updates of the words. The 3D race itself is drawn every frame.
const WORDS_EVERY := 0.1
## Race seconds between fresh advice on pit stops and weather, which takes more working out.
const ADVICE_EVERY := 2.0
## Race seconds between fresh looks at the weather, unless the rain starts or stops.
const SKY_EVERY := 10.0
const RADIO_SECONDS := 5.0
## How long a message stays when another is waiting.
const RADIO_LEAST := 2.5
## Coming back after the phone has been away for this long opens the pause panel.
var away_ms := 2000
const CAMERAS := {"auto": "Following the action", "high": "From above", "chase": "Behind the car", "trackside": "Beside the track", "map": "The whole track"}

var _sim: RaceSim
var _state := {}
var _view: RaceView
var _clock := RaceClock.new()
var _calls := RaceCalls.new()
var _call := {}
var _speed := 1
var _fixed := {}  # facts that never change during the race
var _names := {}
var _mine: Array[String] = []
var _advice := {}
var _advice_t := -INF
var _weather := {}
var _engineer: EngineerForecast
var _sky := {}
var _sky_t := -INF
var _radio: Variant = null
var _radio_left := 0.0
var _radio_waiting: Array[Array] = []
var _radio_count := 0
var _words_wait := 0.0
var _saved_lap := 0
var _last_ms := 0
var _paused := false
var _camera := "auto"
var _slows := true
var _clock_speed := 0.0


func get_data() -> Dictionary:
	if _sim == null and not _begin():
		app.go.call_deferred("home")
		return app.sample("race")
	return _data()


func on_action(name: String, payload: Dictionary) -> bool:
	if _sim == null:
		return false
	match name:
		"command":
			_command(payload)
		"call":
			# The question on screen may be a moment older than the current one.
			if payload["id"] == _call.get("id", ""):
				_answer(payload["option"])
		"pause":
			_paused = payload["on"]
			_set_pace()
			if _paused:
				_keep()
		"speed":
			_speed = int(payload["value"])
			_set_pace()
		"select_car":
			if _view != null:
				_view.follow(payload["car_id"])
		"camera":
			_camera = CAMERAS.keys()[(CAMERAS.keys().find(_camera) + 1) % CAMERAS.size()]
			if _view != null:
				_view.set_camera(_camera)
			_say("Camera: %s" % CAMERAS[_camera].to_lower())
		"leave_race":
			_keep()
		"race_done":
			_finish()
		_:
			return false
	_show()
	return true


func tick(delta: float) -> void:
	if _sim == null:
		return
	if _view == null:
		_open_view()
		return
	var now := Time.get_ticks_msec()
	if _last_ms > 0 and now - _last_ms > away_ms and _sim.t > 0.0:
		screen.pause()
	_last_ms = now
	step(delta)


## Moves the race on by one frame. Tests call it directly.
func step(delta: float) -> void:
	_set_pace()
	_sim.advance(_clock.tick(delta))
	_state = _sim.state()
	var events := _sim.take_events()
	for event: Dictionary in events:
		_hear(event)
	if _view != null:
		_view.show_events(events)
		_view.show_state(_state)
	_radio_left -= delta
	if not _radio_waiting.is_empty() and _radio_left <= RADIO_SECONDS - RADIO_LEAST:
		_say.callv(_radio_waiting.pop_front())
	elif _radio_left <= 0.0:
		_radio = null
	if not _call.is_empty() and not _calls.still_open(_call, _sim):
		_call = {}
	if _call.is_empty():
		_call = _calls.next(_sim, _state, _names_of_mine())
		if not _call.is_empty():
			screen.choose_car(_call["car_id"])
	if int(_state["lap"]) != _saved_lap:
		_saved_lap = int(_state["lap"])
		_keep()
	_words_wait -= delta
	if _words_wait <= 0.0 or not events.is_empty():
		_show()


func closing() -> void:
	_clock.halt()


# --- Starting and finishing ---------------------------------------------------------------------

## The race to run: the one under way, a new one if it is due, or null.
func _race() -> RaceSim:
	var session := app.game.session
	if session.live is RaceSim:
		return session.live
	return session.start_live("race") if session.career.weekend.has("grid") else null


## Called whenever the race should be safe from being closed.
func _keep() -> void:
	app.game.save()


func _begin() -> bool:
	_sim = _race()
	if _sim == null:
		return false
	_slows = UiSettings.get_all()["slow_for_calls"]
	var road := _sim.track
	var cars := {}
	for entry: Dictionary in _sim.setup["entries"]:
		cars[entry["car_id"]] = {"name": RaceWeekend.surname(entry["driver"]["name"]), "color": entry["color"]}
		if entry["is_player"]:
			_mine.append(entry["car_id"])
	_names = RaceWeekend.names(_sim.setup["entries"])
	_fixed = {"cars": cars, "mine": _mine, "track_points": _sim.setup["track"]["points"], "track_length_m": road.length}
	for id in _mine:
		_fixed["tires_" + id] = RaceWeekend.tire_choices(_sim, id)
	_engineer = EngineerForecast.create(_sim, _mine[0])
	_state = _sim.state()
	_saved_lap = int(_state["lap"])
	return true


func _open_view() -> void:
	_view = load("res://view/race_view.tscn").instantiate()
	screen.mount_view(_view)
	_view.setup(_sim.setup)
	_view.covered_top = screen.strip_height()
	_view.car_tapped.connect(func(id: String) -> void:
		if id in _mine:
			screen.choose_car(id)
		_view.follow(id))
	_view.follow(screen.car)
	_view.show_state(_state)
	if _sim.t > 0.0 and not _sim.is_finished():
		screen.pause()  # A race picked up again waits until the player is ready.


func _finish() -> void:
	var session := app.game.session
	if session.live != _sim or not _sim.is_finished():
		return
	var team: Dictionary = session.team.team(session.career.player_team_id)
	var before: Dictionary = team["ledger"].duplicate()
	var race_id: String = _sim.setup["race_id"]
	var series := session.career.player_series()
	var done := session.finish_live()
	var earned := {}
	# The last race also ends the season, which starts a new ledger.
	var after: Dictionary = team["last_ledger" if session.career.phase == Career.SEASON_OVER else "ledger"]
	for source: String in after:
		var change := int(after[source]) - int(before.get(source, 0))
		if change != 0:
			earned[source] = change
	var points := {}
	for race: Dictionary in session.career.calendar[series]:
		if race["race_id"] == race_id:
			for row: Dictionary in race.get("order", []):
				points[row["driver_id"]] = int(row["points"])
	app.game.last_race = {"result": done["result"], "setup": _sim.setup, "earned": earned, "points": points,
		"event": _sim.setup.get("event", ""), "tier": SeasonFormat.tier(series)}
	app.game.news(done["events"])
	_keep()


# --- Decisions ----------------------------------------------------------------------------------

func _command(call_: Dictionary) -> void:
	if not _sim.command(call_):
		_say("Too late for that now." if call_["type"] == "pit" else "That can't be done right now.", true)
	elif call_["type"] == "pit" or (call_["type"] == "answer" and call_.has("tire")):
		_say("%s will stop at the end of lap %d." % [_names[call_["car_id"]], _stop(call_["car_id"])["lap"]])
	_advice_t = -INF
	_keep()


func _answer(option: String) -> void:
	if _call.is_empty():
		return
	var chosen := _call
	_call = {}
	for answer: Dictionary in chosen["options"]:
		if answer["id"] == option:
			for call_: Dictionary in answer["commands"]:
				_command(call_)


## Eases between full speed, slow and stopped.
func _set_pace() -> void:
	var speed := float(_speed)
	if _slows and screen.is_deciding():
		speed = DECIDING_SPEED
	if _clock.is_paused() != _paused:
		if _paused:
			_clock.pause()
		else:
			_clock.resume()
	# Only on a change, because each call starts the easing again.
	if speed != _clock_speed:
		_clock_speed = speed
		_clock.set_speed(speed)


# --- What the player hears ----------------------------------------------------------------------

## Shows a message at once. News of the race goes through _tell() instead.
func _say(words: String, bad := false) -> void:
	_radio_count += 1
	_radio = {"id": _radio_count, "text": words, "bad": bad}
	_radio_left = RADIO_SECONDS


## Shows a message after any that came just before it, so none is missed.
func _tell(words: String, bad := false) -> void:
	if _radio == null:
		_say(words, bad)
	else:
		_radio_waiting.append([words, bad])


func _hear(event: Dictionary) -> void:
	var id: String = event["car_id"]
	var who: String = _names.get(id, "")
	var data: Dictionary = event.get("data", {})
	match event["type"]:
		"safety_car_out":
			_tell("Safety car. Everyone slows down and closes up.")
		"safety_car_in":
			_tell("The safety car is in. Racing again.")
		"pit_call":
			if event.get("reason", "") == "habits" and event.get("other_id", "") in _mine:
				_tell("%s are stopping before %s. They seem to know when you like to stop." % [_team_of(id), _names[event["other_id"]]])
	if not id in _mine:
		return
	match event["type"]:
		"pit_stop":
			if event.get("reason", "") == "crew_error":
				_tell("Trouble in %s's stop: %.1f seconds." % [who, data["seconds"]], true)
			else:
				_tell("%s's stop took %.1f seconds." % [who, data["seconds"]])
		"pit_out":
			_tell("%s is back out in %s." % [who, Look.ordinal(int(data["position"]))])
		"order_refused":
			# The first time, the driver argues instead, as a question.
			if event.get("reason", "") == "insisted":
				_tell("%s still refuses to give up the place." % who, true)
		"order_broken":
			_tell("%s is ignoring the order to hold position." % who, true)
		"radio_checked":
			_tell(_checked_words(who, event["reason"], data))
		"mistake":
			if float(data.get("seconds", 0.0)) >= 1.0:
				_tell("%s made a mistake and lost about %.1f seconds." % [who, data["seconds"]], true)
		"trouble":
			_tell("Something is wrong with %s's car." % who, true)
		"retired":
			_tell("%s is out of the race: %s." % [who, "a crash" if data.get("cause", "") == "crash" else "the car failed"], true)


## Whether the driver was right, once the crew has looked at the old tires.
func _checked_words(who: String, about: String, data: Dictionary) -> String:
	if about == "silent":
		return "%s's old tires were finished, and they never warned you." % who
	if data["right"]:
		return "The crew checked the old tires. %s was right about them." % who
	if about == "stay":
		return "The crew checked the old tires. %s was wrong: they had nothing left." % who
	var laps := maxi(1, roundi(data["laps"]))
	return "The crew checked the old tires. %s spoke too soon, about %d %s early." % [who, laps, "lap" if laps == 1 else "laps"]


func _team_of(car_id: String) -> String:
	for entry: Dictionary in _sim.setup["entries"]:
		if entry["car_id"] == car_id:
			return entry["team_name"]
	return ""


# --- What the screen shows ----------------------------------------------------------------------

func _show() -> void:
	_words_wait = WORDS_EVERY
	screen.show_data(_data())


func _data() -> Dictionary:
	if _sim.t - _advice_t >= ADVICE_EVERY or _advice_t > _sim.t:
		_advice_t = _sim.t
		_advice = {}
		for id in _mine:
			_advice[id] = _pit(id)
		_weather = _weather_words()
	var d := _fixed.duplicate()
	var orders := {}
	var can_let_by := {}
	for id in _mine:
		orders[id] = RaceForecast.order(_sim, id)
		var booked: Variant = RaceForecast.booked(_sim, id)
		_advice[id]["booked"] = booked
		can_let_by[id] = _mine.all(func(other: String) -> bool:
			return other == id or RaceForecast.car_of(_sim, other).position > RaceForecast.car_of(_sim, id).position)
	d.merge({"quick": app.game.is_quick(), "state": _state, "weather": _weather, "paused": _paused, "speed": _speed, "orders": orders,
		"can_let_by": can_let_by, "pit": _advice, "radio": _radio, "call": _call if not _call.is_empty() else null})
	if _state["phase"] == "finished":
		d["finish"] = _finish_words()
	return d


func _names_of_mine() -> Dictionary:
	var found := {}
	for id in _mine:
		found[id] = _names[id]
	return found


func _stop(id: String) -> Dictionary:
	return RaceForecast.stop(_sim, id, _state)


func _pit(id: String) -> Dictionary:
	var info := _stop(id)
	var back := RaceCalls.places_words(info["places"])
	var ahead: String = info["behind_id"]
	var where := "with a clear track ahead" if info["clear"] or ahead == "" else "close behind %s" % _names[ahead]
	var risk := float(info["quick_risk"])
	var this_lap: bool = int(info["lap"]) == RaceForecast.car_of(_sim, id).laps_done + 1
	return {
		"hint": "%s if no one else stops" % back if info["can_stop"] else "No more stops this race",
		"rejoin": "If no one else stops, %s comes back out %s, %s." % [_names[id], back, where],
		"when": "Pit at the end of this lap" if this_lap else "Pit at the end of the next lap",
		"can_stop": info["can_stop"], "booked": info["booked"], "suggested": info["tire"],
		"careful": "About %.1f seconds" % info["careful_s"],
		"quick": "About %.1f, goes wrong %s" % [info["quick_s"], "1 time in %d" % maxi(2, roundi(1.0 / maxf(risk, 0.01)))],
		"tires": _fixed["tires_" + id],
	}


func _weather_words() -> Dictionary:
	var raining := _sim.rain > 0.03
	if _sky.is_empty() or _sim.t - _sky_t >= SKY_EVERY or raining != _sky["raining"]:
		_sky_t = _sim.t
		_sky = _engineer.outlook()
	var seen := _sky
	var wet: float = _state["wetness"]
	var now := "Raining" if raining else ("Wet track" if wet > 0.3 else ("Damp track" if wet > 0.08 else "Dry"))
	var next := ""
	if seen["change"] != "none":
		var from := int(seen["from_lap"])
		var to := int(seen["to_lap"])
		var when := "in %d %s" % [from, "lap" if from == 1 else "laps"] if from == to else "in %d to %d laps" % [from, to]
		next = "%s %s %s" % ["May stop" if raining else "Rain", "" if raining else str(seen["change"]), when]
		next = ". " + next.replace("  ", " ")
	if _state.get("safety_car", false):
		now = "Safety car. " + now
	return {"icon": "rain" if raining else ("cloud" if seen["change"] != "none" or wet > 0.08 else "sun"), "words": now + next}


func _finish_words() -> String:
	var parts := []
	for row: Dictionary in _state["cars"]:
		if row["car_id"] in _mine:
			parts.append("%s is out" % _names[row["car_id"]] if row["status"] == "out"
				else "%s finished %s" % [_names[row["car_id"]], Look.ordinal(row["position"])])
	return ". ".join(parts) + "."
