class_name LiveConnector
extends UiConnector
## What the race and live qualifying share: the clock, the live view, the radio and the cameras.
## `_sim` is the RaceSim or QualifyingSim being run.

## How fast things run while the player decides, against real time.
const DECIDING_SPEED := 0.12
## Seconds between updates of the words. The live view itself is drawn every frame.
const WORDS_EVERY := 0.1
## Race seconds between fresh looks at the weather, unless the rain starts or stops.
const SKY_EVERY := 10.0
const RADIO_SECONDS := 5.0
## How long a message stays when another is waiting.
const RADIO_LEAST := 2.5
const CAMERAS := {"overhead": "The whole track", "auto": "Following the action", "high": "Close above", "chase": "Behind the car", "trackside": "Beside the track"}

## Coming back after the phone has been away for this long opens the pause panel.
var away_ms := 2000

var _sim: Object
var _state := {}
var _view: RaceView
var _clock := RaceClock.new()
var _speed := 1
var _fixed := {}  # facts that never change while it runs
var _names := {}
var _mine: Array[String] = []
var _radio: Variant = null
var _radio_left := 0.0
var _radio_waiting: Array[Array] = []
var _radio_count := 0
var _words_wait := 0.0
var _last_ms := 0
var _paused := false
var _camera := "overhead"
var _slows := true
var _clock_speed := 0.0


# --- For each to fill in ---

func _data() -> Dictionary:
	return {}


## Moves on by one frame. Tests call it directly.
func step(_delta: float) -> void:
	pass


## What the live view draws.
func _view_state() -> Dictionary:
	return _state


## Called whenever things should be safe from being closed.
func _keep() -> void:
	app.game.save()


# --- Shared ---

func _live_action(name: String, payload: Dictionary) -> bool:
	match name:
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
			screen.whole_track_shown(_camera != "overhead" or _view == null or _view.shows_whole_track())
			_say("Camera: %s" % CAMERAS[_camera].to_lower())
		"whole_track":
			if _view != null:
				_view.show_whole_track()
		"leave_race":
			_keep()
		_:
			return false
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


func closing() -> void:
	_clock.halt()


## Facts about the cars that never change, from the entries of a race_setup.
func _meet(entries: Array) -> void:
	var cars := {}
	for entry: Dictionary in entries:
		cars[entry["car_id"]] = {"name": RaceWeekend.surname(entry["driver"]["name"]), "color": entry["color"], "person": entry["driver"]["id"]}
		if entry["is_player"]:
			_mine.append(entry["car_id"])
	_names = RaceWeekend.names(entries)
	_fixed.merge({"cars": cars, "mine": _mine, "track_points": _sim.setup["track"]["points"], "track_length_m": _sim.track.length})
	_slows = UiSettings.get_all()["slow_for_calls"]


func _open_view() -> void:
	_view = load("res://view/race_view.tscn").instantiate()
	screen.mount_view(_view)
	_view.setup(_sim.setup)
	_view.covered_top = screen.strip_height()
	_view.covered_bottom = screen.foot_height()
	_view.car_tapped.connect(func(id: String) -> void:
		if id in _mine:
			screen.choose_car(id)
		_view.follow(id))
	_view.whole_track_shown.connect(func(whole: bool) -> void:
		screen.whole_track_shown(whole or _camera != "overhead"))
	_view.follow(screen.car)
	_view.show_state(_view_state())
	if _sim.t > 0.0 and not _sim.is_finished():
		screen.pause()  # Picked up again, it waits until the player is ready.


func _draw_view(events: Array) -> void:
	if _view != null:
		_view.show_events(events)
		_view.show_state(_view_state())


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


## Shows a message at once. News goes through _tell() instead.
func _say(words: String, bad := false, title := "Team radio") -> void:
	_radio_count += 1
	_radio = {"id": _radio_count, "title": title, "text": words, "bad": bad}
	_radio_left = RADIO_SECONDS


## Shows a message after any that came just before it, so none is missed.
func _tell(words: String, bad := false, title := "Team radio") -> void:
	if _radio == null or _radio.get("quiet", false):
		_say(words, bad, title)
	else:
		_radio_waiting.append([words, bad, title])


## Something nice to know, without a sound. It gives way to everything else.
func _mention(words: String, title := "Team radio") -> void:
	if _radio == null or _radio.get("quiet", false):
		_say(words, false, title)
		_radio["quiet"] = true


func _run_radio(delta: float) -> void:
	_radio_left -= delta
	if not _radio_waiting.is_empty() and _radio_left <= RADIO_SECONDS - RADIO_LEAST:
		_say.callv(_radio_waiting.pop_front())
	elif _radio_left <= 0.0:
		_radio = null


func _show() -> void:
	_words_wait = WORDS_EVERY
	screen.show_data(_data())


static func sky_words(raining: bool, wetness: float) -> String:
	return "Raining" if raining else ("Wet track" if wetness > 0.3 else ("Damp track" if wetness > 0.08 else "Dry"))
