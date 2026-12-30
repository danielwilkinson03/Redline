class_name RaceSound
extends Node
## Plays the sounds that go with the live race, worked out from the race state and events.
## The pit wall screen plays its own button and decision sounds.

const TOP_SPEED := 90.0
const GEARS := 7
const TEAM_VOICES := 3
## Longer than any single slow frame, so only a real pause hushes the race.
const PAUSE_AFTER_S := 0.25
## Above this speed, place changes come too fast to be worth a sound each.
const CALM_RATE := 2.5
const PLACE_GAP_S := 1.5
const RAIN_STARTS := 0.05
const CLOSE_GAP_S := 1.0
const STORM_FROM := 0.6
const THUNDER_EVERY_S := Vector2(14.0, 35.0)
## Heard whichever car it happened to, since it changes the whole race.
const RACE_NEWS := {"safety_car_out": &"alert_warning", "safety_car_in": &"alert_info", "track_dry": &"alert_info"}
## The player's own cars calling in.
const OWN_NEWS := {"tires_worn": &"radio_open", "fuel_short": &"radio_open", "order_refused": &"radio_open", "trouble": &"alert_warning"}

var _fleet: CarFleet
var _own: Array[String] = []
var _before := {}
var _phase := ""
var _raining := false
var _paused := false
var _still_for := 0.0
var _since_place := 0.0
var _best_lap := INF
var _until_thunder := 0.0
var _rate := 1.0


func build(entries: Array, places: CarPlaces, fleet: CarFleet) -> void:
	_fleet = fleet
	var teams := places.boxes.keys()
	for entry: Dictionary in entries:
		Sound.add_engine(fleet.node_of(entry["car_id"]), teams.find(entry["team_id"]) % TEAM_VOICES)
		if entry["is_player"]:
			_own.append(entry["car_id"])
	Sound.play_music(&"race")


func _exit_tree() -> void:
	Sound.stop_race()


func show_state(state: Dictionary, followed: String, at_garage: bool, rate: float, delta: float) -> void:
	_hush_when_paused(state, rate, delta)
	_since_place += delta
	_rate = rate
	_play_thunder(float(state["rain"]), rate, delta)
	var first := _before.is_empty()
	for car: Dictionary in state["cars"]:
		var id: String = car["car_id"]
		var before: Dictionary = _before.get(id, car)
		if rate > 0.0:
			var throttle := 0.0 if car["status"] == "out" else (1.0 if car["speed"] >= before["speed"] else 0.15)
			Sound.set_engine(_fleet.node_of(id), revs_at(float(car["speed"])), throttle)
		if not first and (id == followed or id in _own):
			_play_changes(car, before, id in _own, rate, state["phase"])
		_before[id] = car
	_play_race_changes(state, first)
	_set_background(state, followed, at_garage)


## What just happened, from the simulation. Small things are left out when the race is sped up.
func hear(events: Array, followed: String) -> void:
	for event: Dictionary in events:
		var type: String = event["type"]
		var car: String = event["car_id"]
		var calm := _rate < CALM_RATE
		if RACE_NEWS.has(type):
			Sound.play(RACE_NEWS[type])
		elif car not in _own and car != followed:
			continue
		elif type == "retired":
			if event.get("data", {}).get("cause", "") == "crash":
				Sound.play(&"tire_screech")
				Sound.play(&"impact")
		elif type == "mistake" and calm:
			Sound.play(&"tire_screech")
		elif type == "overtake" and calm and car == followed:
			Sound.play(&"car_pass")
		elif car in _own and OWN_NEWS.has(type):
			Sound.play(OWN_NEWS[type])


func _play_thunder(rain: float, rate: float, delta: float) -> void:
	if rain < STORM_FROM or rate <= 0.0:
		return
	_until_thunder -= delta
	if _until_thunder <= 0.0:
		_until_thunder = randf_range(THUNDER_EVERY_S.x, THUNDER_EVERY_S.y)
		Sound.play(&"thunder")


## Climbs through each gear in turn, so an accelerating car is heard changing up.
static func revs_at(speed: float) -> float:
	var gear := clampf(speed / TOP_SPEED, 0.0, 0.999) * GEARS
	return lerpf(0.12 if gear < 1.0 else 0.55, 1.0, gear - floorf(gear))


func _hush_when_paused(state: Dictionary, rate: float, delta: float) -> void:
	_still_for = 0.0 if rate > 0.0 else _still_for + delta
	var paused: bool = _still_for > PAUSE_AFTER_S and state["phase"] == "racing"
	if paused != _paused:
		_paused = paused
		Sound.pause_race(paused)


func _play_changes(car: Dictionary, before: Dictionary, own: bool, rate: float, phase: String) -> void:
	var status: String = car["status"]
	if status != before["status"]:
		if status == "pit_box":
			Sound.play(&"pit_jack")
			Sound.play(&"pit_wheel_gun")
		elif before["status"] == "pit_box":
			Sound.play(&"pit_release")
		elif status == "out":
			Sound.play(&"alert_danger")
	var moved := int(before["position"]) - int(car["position"])
	if own and moved != 0 and phase == "racing" and status == "racing" and rate < CALM_RATE \
			and _since_place > PLACE_GAP_S:
		_since_place = 0.0
		Sound.play(&"place_gained" if moved > 0 else &"place_lost")


func _play_race_changes(state: Dictionary, first: bool) -> void:
	var phase: String = state["phase"]
	if _phase == "grid" and phase == "racing":
		Sound.play(&"start_go")
	elif _phase == "racing" and phase == "finished":
		Sound.play(&"finish")
		Sound.play(&"crowd_cheer")
	_phase = phase
	var raining := float(state["rain"]) > RAIN_STARTS
	if raining and not _raining and not first:
		Sound.play(&"alert_warning")
	_raining = raining
	var best := INF
	var holder := ""
	for car: Dictionary in state["cars"]:
		var lap := float(car["best_lap_s"])
		if lap > 0.0 and lap < best:
			best = lap
			holder = car["car_id"]
	# The first fastest lap of a race is only the first lap, so it isn't news.
	if best < _best_lap and _best_lap < INF and holder in _own and not first:
		Sound.play(&"fastest_lap")
	_best_lap = best


func _set_background(state: Dictionary, followed: String, at_garage: bool) -> void:
	Sound.set_rain(float(state["rain"]))
	Sound.set_pit_lane(1.0 if at_garage else 0.0)
	Sound.set_crowd(0.6 if state["phase"] != "racing" else 0.25)
	var tension := 0.3
	for car: Dictionary in state["cars"]:
		if car["car_id"] == followed:
			var gap := float(car["gap_ahead_s"])
			if int(car["position"]) > 1 and gap < CLOSE_GAP_S and car["status"] == "racing":
				tension = 0.6
			if at_garage:
				tension = 0.75
	var laps_left := int(state["laps"]) - int(state["lap"])
	if laps_left < 2 and state["phase"] == "racing":
		tension += 0.25
	Sound.set_race_intensity(tension if state["phase"] == "racing" else 0.0)
