extends "res://ui/connect/race.gd"
## The pit wall joined to a replay of a finished race (RaceReplay). It works like the real one, but
## the race belongs to nothing: it is never saved, and its result only goes to the what-if screen.

const WhatIfScreen := preload("res://ui/connect/what_if.gd")
## Milliseconds of each frame spent running ahead while skipping to the finish.
const SKIP_MS := 12

var _replay: RaceReplay
var _from := 1
var _opening := ""
var _begun := false
var _skipping := false
var _told_laps := {}  # car_id -> the last lap its real stops were mentioned on


func on_action(name: String, payload: Dictionary) -> bool:
	if _sim != null and name == "skip":
		_skipping = true
		skip_lights()
		_call = {}
		_say("Running on to the finish...")
		_show()
		return true
	return super(name, payload)


func step(delta: float) -> void:
	if _skipping:
		if _paused:
			return  # What has been skipped must not turn into news or questions.
		var until := Time.get_ticks_msec() + SKIP_MS
		while not _sim.is_finished() and Time.get_ticks_msec() < until:
			_sim.advance(RaceSim.DT)
		if not _sim.is_finished():
			return
		_skipping = false
		_sim.take_events()  # Old news by now.
		_radio_waiting.clear()
		_call = {}
	super(delta)
	_begun = _begun or not _paused
	_remind()


func _race() -> RaceSim:
	var race := app.game.last_race
	_replay = race.get("replay")
	if _replay == null or not _replay.works or not race.has("from"):
		return null
	_from = race["from"]
	return _replay.start(_from)


func _begin() -> bool:
	if not super():
		return false
	var places := {}
	for car: Dictionary in _state["cars"]:
		if car["car_id"] in _mine and car["status"] != "out":
			places[car["car_id"]] = car["position"]
	var parts := PackedStringArray(["You are on the pit wall again. %s." % WhatIfScreen.places_words(places, _names, "is")])
	var intro := "In the real race, "
	for id: String in places:
		for stop in _replay.real_stops(id):
			if stop["lap"] >= _from:
				parts.append("%s%s stopped on lap %d for %s tires." % [intro, _names[id], stop["lap"], TireMark.NAMES[stop["tire"]].to_lower()])
				intro = ""
	parts.append("Stops from your plan still happen. Any other calls you made later are yours to make again.")
	_opening = " ".join(parts)
	return true


func _open_view() -> void:
	super()
	screen.pause()  # Even at the start line, the player hears first what they are taking over.


func _keep() -> void:
	pass


func _finish() -> void:
	if _sim.is_finished():
		app.game.last_race["replayed"] = _sim.result()


func _data() -> Dictionary:
	var d := super()
	d["replay"] = {"begun": _begun, "title": "Paused" if _begun else "What if, from lap %d" % _from,
		"text": "This is a replay. Nothing in it counts." if _begun else _opening}
	return d


## Says what the player did last time, on the lap they did it.
func _remind() -> void:
	if _paused or _state["phase"] == "finished":
		return
	for id in _mine:
		var car := RaceForecast.car_of(_sim, id)
		var lap := car.laps_done + 1
		if _told_laps.get(id, 0) == lap:
			continue
		_told_laps[id] = lap
		for stop in _replay.real_stops(id):
			if stop["lap"] == lap and _state_status(id) == "racing":
				_tell("In the real race, %s stopped at the end of this lap for %s tires." % [_names[id], TireMark.NAMES[stop["tire"]].to_lower()])


func _state_status(id: String) -> String:
	for car: Dictionary in _state["cars"]:
		if car["car_id"] == id:
			return car["status"]
	return ""
