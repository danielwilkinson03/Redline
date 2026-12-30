class_name QualifyingSim
extends RefCounted
## Qualifying: each car gets one flying lap, and the big choice is when to send it.
## The track gets faster as the session goes on, but late runners meet traffic and may meet rain.
## Works like RaceSim: advance(), command(), state(), take_events(), result(), to_dict().

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")
const WeatherModel := preload("res://core/race/weather_model.gd")

const SAVE_VERSION := 1
const DT := 0.25
const SALT := 0x51a1  # so qualifying luck and weather differ from the race's
const SESSION_LAPS := 6.0
const GREEN_TRACK_LOSS := 1.6  # how much slower the track is at the start of the session, in percent
const TRAFFIC_LOSS := 0.042  # most speed lost right behind another car
const SLOW_LAP := 0.78
const PHASES: Array[String] = ["garage", "out_lap", "flying", "in_lap", "done"]
enum Phase { GARAGE, OUT_LAP, FLYING, IN_LAP, DONE }

var setup: Dictionary
var track: RoadModel
var weather: WeatherModel
var session_seed: int
var duration: float
var last_call: float  # a car sent after this cannot start its lap in time
var tick := 0
var t := 0.0
var rain := 0.0
var wetness := 0.0
var events: Array[Dictionary] = []

var _cars: Array[Dictionary] = []  # changing facts about each car, saved as they are
var _fixed: Array[Dictionary] = []  # facts worked out from the setup
var _by_id := {}
var _pending := 0.0
var _events_taken := 0
var _raining := false


static func create(race_setup: Dictionary) -> QualifyingSim:
	var sim := QualifyingSim.new()
	sim._prepare(race_setup.duplicate(true))
	sim.wetness = sim.weather.start_wetness
	sim.rain = sim.weather.rain_at(0.0)
	sim._raining = sim.rain > 0.03
	for i in sim._fixed.size():
		sim._cars.append({
			"phase": Phase.GARAGE, "dist": 0.0, "from": 0.0, "speed": 0.0, "tire": -1, "pace": Rules.Pace.STEADY,
			"time": 0.0, "lap_from": 0.0, "traffic": 0.0, "mistake": 0.0, "delay": 0.0, "sent_at": -1.0,
			"wetness": 0.0, "slip_at": -1.0, "lateral": 0.6, "from_lateral": 0.6,
			"go_at": sim._planned_time(i),
		})
	return sim


func _prepare(race_setup: Dictionary) -> void:
	setup = race_setup
	session_seed = (int(setup["seed"]) ^ SALT) & 0xffffffff
	track = RoadModel.new(setup["track"])
	duration = track.lap_time * SESSION_LAPS
	last_call = duration - _out_lap_m() / track.length * track.lap_time / SLOW_LAP - 2.0
	weather = WeatherModel.create(session_seed, track.weather, duration, track.drying_rate)
	for entry: Dictionary in setup["entries"]:
		var driver: Dictionary = entry["driver"]
		var car: Dictionary = entry["car"]
		var i := _fixed.size()
		var share: float = track.power_share
		_fixed.append({
			"car_id": str(entry["car_id"]), "team_id": str(entry["team_id"]), "driver_id": str(driver["id"]),
			"is_player": bool(entry.get("is_player", false)), "wet": float(driver.get("wet", 50)),
			"nerve": float(driver.get("nerve", 50)), "habits": entry.get("habits", {}),
			"loss": Rules.rating_loss(float(driver.get("speed", 50)), float(car.get("power", 50)),
				float(car.get("grip", 50)), share, track.grip_share) \
				+ 0.7 * (1.3 - float(driver.get("nerve", 50)) * 0.006) * Rolls.bell(session_seed, Rolls.Stream.FORM, i),
			"setup": clampf(float(entry.get("setup", Rules.ideal_setup(share, 0.0))), -1.0, 1.0),
		})
		_by_id[_fixed[i]["car_id"]] = i


func _out_lap_m() -> float:
	return track.length - track.pit_exit


## When a computer-run team means to go. Most like the faster track late on; cautious ones go early.
func _planned_time(i: int) -> float:
	var gamble := float((_fixed[i]["habits"] as Dictionary).get("rain_gamble", 0.5))
	# Taking the better of two draws crowds the end of the session, when the track is quickest.
	var draw := maxf(Rolls.unit(session_seed, Rolls.Stream.QUALI, i), Rolls.unit(session_seed, Rolls.Stream.QUALI, i, 9))
	var share := 0.42 + 0.3 * gamble + 0.55 * (draw - 0.2)
	return clampf(share, 0.02, 0.98) * last_call


func advance(seconds: float) -> void:
	_pending += maxf(0.0, seconds)
	while _pending >= DT:
		_pending -= DT
		_step()


func run_to_end() -> void:
	while not is_finished():
		_step()
	_pending = 0.0


func is_finished() -> bool:
	for car in _cars:
		if car["phase"] < Phase.IN_LAP:
			return false
	return true


## {type: "send", car_id, tire?} sends a car out. {type: "pace", car_id, value} sets how hard it pushes.
func command(call_: Dictionary) -> bool:
	var i: int = _by_id.get(str(call_.get("car_id", "")), -1)
	if i < 0:
		return false
	var car := _cars[i]
	match str(call_.get("type", "")):
		"send":
			if car["phase"] != Phase.GARAGE:
				return false
			_send(i, Rules.tire_index(str(call_.get("tire", ""))), "call")
		"pace":
			var pace := Rules.PACES.find(str(call_.get("value", "")))
			if pace < 0 or car["phase"] >= Phase.FLYING:
				return false
			car["pace"] = pace
		_:
			return false
	return true


func _send(i: int, tire: int, why: String) -> void:
	var car := _cars[i]
	if tire < 0:
		tire = Rules.Tire.SPRINT
		if Rules.surface_loss(Rules.Tire.WET, wetness, track.wet_grip) < Rules.surface_loss(tire, wetness, track.wet_grip) + Rules.TIRE_FRESH[tire]:
			tire = Rules.Tire.WET
	car["tire"] = tire
	car["phase"] = Phase.OUT_LAP
	car["dist"] = track.pit_exit - track.length
	car["from"] = car["dist"]
	car["speed"] = track.pit_limit
	car["sent_at"] = t
	_log("sent_out", i, why, {"tire": Rules.TIRES[tire]})


func _step() -> void:
	tick += 1
	t = tick * DT
	rain = weather.rain_at(t)
	wetness = weather.next_wetness(wetness, rain, DT)
	if (rain > 0.03) != _raining:
		_raining = not _raining
		_log("rain_start" if _raining else "rain_stop")
	for i in _cars.size():
		var car := _cars[i]
		car["from"] = car["dist"]
		car["from_lateral"] = car["lateral"]
		car["lateral"] = move_toward(car["lateral"], 0.0 if car["phase"] == Phase.FLYING else 0.6, 0.1)
		if car["phase"] == Phase.GARAGE:
			var rival: bool = not _fixed[i]["is_player"]
			# Rivals hurry out when the first drops fall, and everyone goes at the last call.
			var hurry: bool = rival and rain > 0.03 and wetness < 0.15
			if t >= last_call:
				_send(i, -1, "last_call")
			elif rival and (t >= car["go_at"] or hurry):
				_send(i, -1, "rain" if hurry and t < car["go_at"] else "plan")
	# Work out every car's speed from where all of them were, then move them together.
	var speeds: Array[float] = []
	for i in _cars.size():
		speeds.append(_speed(i))
	for i in _cars.size():
		_move(i, speeds[i])


func _speed(i: int) -> float:
	var car := _cars[i]
	if car["phase"] == Phase.GARAGE or car["phase"] == Phase.DONE:
		return 0.0
	var road := track.speed_at(car["dist"] + car["speed"] * DT)
	if car["phase"] != Phase.FLYING:
		return minf(road * SLOW_LAP, car["speed"] + 25.0 * DT)
	var free := road / (1.0 + _loss(i) * 0.01)
	if car["slip_at"] >= 0.0 and car["dist"] >= car["slip_at"]:
		car["slip_at"] = -1.0
		car["delay"] = car["mistake"]
		_log("mistake", i, "pace" if car["pace"] == Rules.Pace.ATTACK else "driver", {"seconds": snappedf(car["mistake"], 0.1)})
	if car["delay"] > 0.0:
		car["delay"] = maxf(0.0, car["delay"] - DT * 0.5)
		free *= 0.5
	# Any car just ahead spoils the air and the line.
	var worst := 0.0
	for j in _cars.size():
		var other := _cars[j]
		if j == i or other["phase"] == Phase.GARAGE or other["phase"] == Phase.DONE:
			continue
		var gap := fposmod(other["dist"] - car["dist"], track.length)
		var reach: float = car["speed"] * 1.6
		if gap < reach:
			worst = maxf(worst, 1.0 - gap / reach)
	car["traffic"] += worst * TRAFFIC_LOSS * track.dirty_air * DT
	return minf(free * (1.0 - worst * TRAFFIC_LOSS * track.dirty_air), car["speed"] + 27.0 * DT)


func _loss(i: int) -> float:
	var car := _cars[i]
	var fixed := _fixed[i]
	var green := GREEN_TRACK_LOSS * track.evolution * maxf(0.0, 1.0 - t / duration)
	return fixed["loss"] + green + Rules.tire_loss(car["tire"], 0.05) \
		+ Rules.surface_loss(car["tire"], wetness, track.wet_grip) - (fixed["wet"] - 50.0) * Rules.WET_PER_POINT * wetness \
		+ Rules.PACE_LOSS[car["pace"]] * 0.6 + Rules.setup_loss(fixed["setup"], track.power_share, wetness)


func _move(i: int, speed: float) -> void:
	var car := _cars[i]
	if car["phase"] == Phase.GARAGE or car["phase"] == Phase.DONE:
		return
	var moved: float = (car["speed"] + speed) * 0.5 * DT
	var before: float = car["dist"]
	car["speed"] = speed
	car["dist"] = before + moved
	var line := 0.0 if car["phase"] == Phase.OUT_LAP else track.length
	if car["phase"] != Phase.IN_LAP and car["dist"] >= line:
		var when: float = t - DT * (car["dist"] - line) / maxf(0.001, moved)
		if car["phase"] == Phase.OUT_LAP:
			car["phase"] = Phase.FLYING
			car["lap_from"] = when
			car["wetness"] = wetness
			_plan_mistake(i)
			_log("flying_lap", i)
		else:
			car["phase"] = Phase.IN_LAP
			car["time"] = when - car["lap_from"]
			_log("lap_set", i, "", {"time": car["time"], "position": _order().find(i) + 1})
	elif car["phase"] == Phase.IN_LAP and car["dist"] >= track.length + track.pit_entry:
		car["phase"] = Phase.DONE
		car["speed"] = 0.0


func _plan_mistake(i: int) -> void:
	var car := _cars[i]
	var s := Rolls.Stream.QUALI
	var chance: float = 0.07 * Rules.PACE_MISTAKES[car["pace"]] * (1.6 - _fixed[i]["nerve"] * 0.012) * (1.0 + 1.5 * wetness)
	if Rolls.unit(session_seed, s, i, 1) < chance:
		car["mistake"] = Rolls.between(session_seed, s, i, 2, 0.3, 1.8)
		car["slip_at"] = Rolls.between(session_seed, s, i, 3, 0.1, 0.85) * track.length


## Fastest first; cars without a time go last, better cars ahead.
func _order() -> Array[int]:
	var order: Array[int] = []
	for i in _cars.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ta: float = _cars[a]["time"] if _cars[a]["time"] > 0.0 else INF
		var tb: float = _cars[b]["time"] if _cars[b]["time"] > 0.0 else INF
		if ta != tb:
			return ta < tb
		return a < b)
	return order


func _log(type: String, i: int = -1, reason: String = "", data: Dictionary = {}) -> void:
	if is_finished() and type != "lap_set":
		return  # the session is over; its record is closed
	var event := {"t": t, "lap": 1, "type": type, "car_id": _fixed[i]["car_id"] if i >= 0 else ""}
	if reason != "":
		event["reason"] = reason
	if not data.is_empty():
		event["data"] = data
	events.append(event)


## See "qualifying_state" in docs/ARCHITECTURE.md.
func state() -> Dictionary:
	var part := clampf(_pending / DT, 0.0, 1.0)
	var list: Array[Dictionary] = []
	var order := _order()
	var best: float = _cars[order[0]]["time"]
	for place in order.size():
		var i := order[place]
		var car := _cars[i]
		var at := lerpf(car["from"], car["dist"], part)
		var on_track: bool = car["phase"] > Phase.GARAGE and car["phase"] < Phase.DONE
		list.append({
			"car_id": _fixed[i]["car_id"], "driver_id": _fixed[i]["driver_id"], "team_id": _fixed[i]["team_id"],
			"position": place + 1, "phase": PHASES[car["phase"]], "on_track": on_track,
			"lap_m": fposmod(at, track.length) if on_track else 0.0, "lateral": lerpf(car["from_lateral"], car["lateral"], part),
			"speed": car["speed"], "tire": Rules.TIRES[car["tire"]] if car["tire"] >= 0 else "",
			"pace": Rules.PACES[car["pace"]], "time_s": car["time"],
			"gap_best_s": car["time"] - best if car["time"] > 0.0 else 0.0,
			"lap_clock_s": maxf(0.0, t - car["lap_from"]) if car["phase"] == Phase.FLYING else 0.0,
		})
	var on_road := 0
	for row in list:
		on_road += int(row["on_track"])
	return {
		"t": maxf(0.0, t - DT + part * DT) if tick > 0 else 0.0, "duration": duration, "last_call_s": last_call,
		"phase": "finished" if is_finished() else "qualifying", "rain": rain, "wetness": wetness,
		"track_gain": clampf(t / duration, 0.0, 1.0), "cars_on_track": on_road, "cars": list,
	}


func take_events() -> Array[Dictionary]:
	var fresh := events.slice(_events_taken)
	_events_taken = events.size()
	return fresh


## grid lists car ids, pole first. classification has the detail: [{position, car_id, team_id, driver_id, time, tire, sent_at, lost: {traffic, mistake}, wetness}]
func result() -> Dictionary:
	var grid: Array[String] = []
	var rows: Array[Dictionary] = []
	for i in _order():
		var car := _cars[i]
		grid.append(_fixed[i]["car_id"])
		rows.append({
			"position": rows.size() + 1, "car_id": _fixed[i]["car_id"], "team_id": _fixed[i]["team_id"],
			"driver_id": _fixed[i]["driver_id"], "time": car["time"],
			"tire": Rules.TIRES[car["tire"]] if car["tire"] >= 0 else "", "sent_at": car["sent_at"],
			"lost": {"traffic": snappedf(car["traffic"], 0.01), "mistake": snappedf(car["mistake"], 0.01)},
			"wetness": snappedf(car["wetness"], 0.01),
		})
	return {
		"race_id": str(setup.get("race_id", "")), "track_id": track.id, "grid": grid, "classification": rows,
		"events": events.duplicate(true), "weather": weather.to_dict(),
	}


## A copy of the race setup with every car on the grid place it qualified for.
static func apply_grid(race_setup: Dictionary, qualifying_result: Dictionary) -> Dictionary:
	var places := {}
	for car_id: String in qualifying_result["grid"]:
		places[car_id] = places.size() + 1
	var ready := race_setup.duplicate(true)
	for entry: Dictionary in ready["entries"]:
		if places.has(entry["car_id"]):
			entry["grid"] = places[entry["car_id"]]
	return ready


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "phase": "qualifying", "setup": setup, "cars": _cars.duplicate(true), "tick": tick,
		"pending": _pending, "rain": rain, "wetness": wetness, "weather": weather.to_dict(),
		"events": events.duplicate(), "events_taken": _events_taken, "raining": _raining,
	}


## Rebuilds a saved session, or returns null if the save is damaged.
static func from_dict(saved: Dictionary) -> QualifyingSim:
	var d := migrate(saved, int(saved.get("version", 0)))
	for key: String in ["setup", "cars", "tick", "pending", "rain", "wetness", "weather", "events", "events_taken", "raining"]:
		if not d.has(key):
			return null
	if not RaceSim.setup_is_sound(d["setup"]) or not d["cars"] is Array or d["cars"].size() != d["setup"]["entries"].size() \
			or not d["weather"] is Dictionary or not d["weather"].has_all(["showers", "start_wetness", "drying_rate"]) \
			or not d["events"] is Array:
		return null
	var sim := QualifyingSim.new()
	sim._prepare((d["setup"] as Dictionary).duplicate(true))
	for saved_car: Variant in d["cars"]:
		if not saved_car is Dictionary or not saved_car.has_all(["phase", "dist", "from", "speed", "tire", "pace", "time",
				"lap_from", "traffic", "mistake", "delay", "sent_at", "wetness", "slip_at", "go_at", "lateral", "from_lateral"]):
			return null
		var car: Dictionary = saved_car.duplicate()
		for whole: String in ["phase", "tire", "pace"]:
			car[whole] = int(car[whole])
		sim._cars.append(car)
	sim.tick = int(d["tick"])
	sim.t = sim.tick * DT
	sim._pending = float(d["pending"])
	sim.rain = float(d["rain"])
	sim.wetness = float(d["wetness"])
	sim.weather = WeatherModel.from_dict(d["weather"])
	sim.events.assign((d["events"] as Array).duplicate(true))
	sim._events_taken = int(d["events_taken"])
	sim._raining = bool(d["raining"])
	return sim


## Brings an older save up to date. Version 1 is the first, so there is nothing to change yet.
static func migrate(d: Dictionary, _from_version: int) -> Dictionary:
	return d
