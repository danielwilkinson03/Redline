class_name QualifyingSim
extends RefCounted
## Qualifying: a timed session of about 12 minutes. Each car may go out up to three times, for runs
## of 1 to 3 flying laps, and its fastest lap decides its place on the grid.
##
## The track gets faster as the session goes on, but late runners meet traffic and may meet rain.
## The setup can change between runs, so laps can be compared to find what suits the track.
## Works like RaceSim: advance(), command(), state(), take_events(), result(), to_dict().

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")
const WeatherModel := preload("res://core/race/weather_model.gd")
const QualifyingCrew := preload("res://core/race/qualifying_crew.gd")
const SetupAdvice := preload("res://core/insight/setup_advice.gd")

const SAVE_VERSION := 2
const DT := 0.25
const SALT := 0x51a1  # so qualifying luck and weather differ from the race's
const SESSION_S := 720.0
const ATTEMPTS := 3
const MOST_LAPS := 3
const TURNAROUND_S := 40.0  # in the garage between runs
const GREEN_TRACK_LOSS := 1.6  # how much slower the track is at the start of the session, in percent
const TRAFFIC_LOSS := 0.042  # most speed lost right behind another car
const SLOW_CAR_TRAFFIC := 0.35  # share of that behind a car on a slow lap, which moves aside
const PACE_GAIN := 0.42  # what pushing or holding back is worth on one lap, against in a race
const PUSH_MISTAKES := 1.6  # and how much likelier than in a race pushing is to go wrong
const SLOW_LAP := 0.78
const COLD_LOSS := 0.8  # first flying lap on new tires, times how hard the track is to warm them on
const FUEL_LAP_LOSS := 0.15  # for each further lap of fuel on board
const OUT_LAP_WEAR := 0.6  # tire wear on a slow lap, against a flying one
## What every car starts the session with.
const FRESH_CAR := {
	"phase": 0, "dist": 0.0, "from": 0.0, "speed": 0.0, "lateral": 0.6, "from_lateral": 0.6, "in_at": 0.0, "ready_at": 0.0,
	"runs": 0, "run_laps": 0, "lap": 0, "sent_at": -1.0, "tire": -1, "gears": 0, "aero": 0, "pace": 1, "lap_pace": 1,
	"lap_from": 0.0, "sectors": [], "top": 0.0, "traffic": 0.0, "mistake": 0.0, "delay": 0.0, "slip_at": -1.0, "wetness": 0.0,
	"laps": [], "best": -1, "auto": false, "go_at": 0.0,
}
const FORGOTTEN_GAP_S := 9.0  # between the player's cars sent out at the last call
const WHOLE: Array[String] = ["phase", "runs", "run_laps", "lap", "tire", "gears", "aero", "pace", "lap_pace", "best"]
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
		var car := FRESH_CAR.duplicate(true)
		car["gears"] = sim._fixed[i]["setup"].x
		car["aero"] = sim._fixed[i]["setup"].y
		sim._cars.append(car)
		car["go_at"] = QualifyingCrew.next_run(sim, i)
	return sim


func _prepare(race_setup: Dictionary) -> void:
	setup = race_setup
	session_seed = (int(setup["seed"]) ^ SALT) & 0xffffffff
	track = RoadModel.new(setup["track"])
	duration = SESSION_S
	last_call = duration - (track.length - track.pit_exit) / track.length * track.lap_time / SLOW_LAP - 5.0
	weather = WeatherModel.create(session_seed, track.weather, duration, track.drying_rate)
	for entry: Dictionary in setup["entries"]:
		var driver: Dictionary = entry["driver"]
		var car: Dictionary = entry["car"]
		var i := _fixed.size()
		var share: float = track.power_share
		_fixed.append({
			"car_id": str(entry["car_id"]), "team_id": str(entry["team_id"]), "driver_id": str(driver["id"]),
			"is_player": bool(entry.get("is_player", false)), "wet": float(driver.get("wet", 50)),
			"care": Rules.care_factor(float(driver.get("tire_care", 50))),
			"nerve": float(driver.get("nerve", 50)), "habits": entry.get("habits", {}),
			"loss": Rules.rating_loss(float(driver.get("speed", 50)), float(car.get("power", 50)),
				float(car.get("grip", 50)), share, track.grip_share) \
				+ 0.5 * (1.3 - float(driver.get("nerve", 50)) * 0.006) * Rolls.bell(session_seed, Rolls.Stream.FORM, i),
			"aggression": float((entry.get("habits", {}) as Dictionary).get("aggression", 0.5)),
			"setup": Rules.entry_setup(entry, SetupAdvice.best_guess(track, setup, i, weather.start_wetness)),
		})
		_by_id[_fixed[i]["car_id"]] = i


func advance(seconds: float) -> void:
	_pending += maxf(0.0, seconds)
	while _pending >= DT:
		_pending -= DT
		_step()


func run_to_end() -> void:
	while not is_finished():
		_step()
	_pending = 0.0


## True once no more laps can count: the time is up, or every car has used its attempts.
func is_finished() -> bool:
	for car in _cars:
		if car["phase"] == Phase.OUT_LAP or car["phase"] == Phase.FLYING:
			return false
	if t >= duration:
		return true
	return _cars.all(func(car: Dictionary) -> bool: return car["runs"] >= ATTEMPTS)


## Carries out a call from the pit wall. Returns false, and changes nothing, if it makes no sense now.
##   {type: "send", car_id, laps?, tire?, gears?, aero?}  sends a car out for 1 to 3 flying laps
##   {type: "cancel_lap", car_id}                         gives up this lap and comes back to the garage
##   {type: "pace", car_id, value}                        how hard to push, from the next flying lap on
##   {type: "auto", car_id, value: "on" or "off"}         lets the engineer decide the rest, or stops that.
##                                                        A setup the player chose stays.
func command(call_: Dictionary) -> bool:
	var i: int = _by_id.get(str(call_.get("car_id", "")), -1)
	if i < 0 or is_finished():
		return false
	var car := _cars[i]
	match str(call_.get("type", "")):
		"send":
			var laps := int(call_.get("laps", 1))
			var tire := Rules.tire_index(str(call_.get("tire", "")))
			if not can_send(i) or laps < 1 or laps > MOST_LAPS or (call_.has("tire") and tire < 0) \
					or (call_.has("gears") and not call_["gears"] in Rules.GEARS) \
					or (call_.has("aero") and not call_["aero"] in Rules.AEROS):
				return false
			send(i, tire, laps, Rules.entry_setup({"gears": call_.get("gears", ""), "aero": call_.get("aero", "")},
				Vector2i(car["gears"], car["aero"])), "call")
			for part: String in ["gears", "aero"]:
				if call_.has(part):
					setup["entries"][i][part] = call_[part]  # the engineer keeps to it from here on
		"cancel_lap":
			if car["phase"] != Phase.OUT_LAP and car["phase"] != Phase.FLYING:
				return false
			cancel(i, "call")
		"pace":
			var pace := Rules.PACES.find(str(call_.get("value", "")))
			if pace < 0:
				return false
			car["pace"] = pace
		"auto":
			var value := str(call_.get("value", ""))
			if not value in ["on", "off"]:
				return false
			if car["auto"] and value == "off":
				car["pace"] = Rules.Pace.STEADY  # The engineer's pace goes with the engineer.
			car["auto"] = value == "on"
			car["go_at"] = QualifyingCrew.next_run(self, i)
		_:
			return false
	return true


## Whether a car can leave the garage now.
func can_send(i: int) -> bool:
	var car := _cars[i]
	return car["phase"] == Phase.GARAGE and car["runs"] < ATTEMPTS and t >= car["ready_at"] and t <= last_call


func send(i: int, tire: int, laps: int, chosen: Vector2i, why: String) -> void:
	var car := _cars[i]
	car["tire"] = tire if tire >= 0 else best_tire()
	car["gears"] = chosen.x
	car["aero"] = chosen.y
	car["run_laps"] = laps
	car["lap"] = 0
	car["phase"] = Phase.OUT_LAP
	car["dist"] = track.pit_exit - track.length
	car["from"] = car["dist"]
	car["speed"] = track.pit_limit
	car["sent_at"] = t
	_log("sent_out", i, why, {"tire": Rules.TIRES[car["tire"]], "laps": laps})


## Gives up the lap. On the way out no flying lap has begun, so that attempt can be used again.
func cancel(i: int, why: String) -> void:
	_log("lap_cancelled", i, why)
	_head_in(i)


## The quicker tire for one lap on the track as it is now.
func best_tire() -> int:
	var wet := Rules.surface_loss(Rules.Tire.WET, wetness, track.wet_grip) + Rules.TIRE_FRESH[Rules.Tire.WET]
	var dry := Rules.surface_loss(Rules.Tire.SPRINT, wetness, track.wet_grip) + Rules.TIRE_FRESH[Rules.Tire.SPRINT]
	return Rules.Tire.WET if wet < dry else Rules.Tire.SPRINT


func _step() -> void:
	var time_up := t < duration and t + DT >= duration and not is_finished()
	tick += 1
	t = tick * DT
	if time_up:
		events.append({"t": t, "lap": 1, "type": "flag", "car_id": ""})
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
		if car["phase"] == Phase.OUT_LAP and t >= duration:
			_head_in(i)
		elif car["phase"] == Phase.GARAGE and can_send(i):
			if car["auto"] or not _fixed[i]["is_player"]:
				QualifyingCrew.think(self, i)
			elif car["laps"].is_empty() and t > last_call - DT - FORGOTTEN_GAP_S * _forgotten_after(i):
				# Nobody is left without a time by accident, or sent out right behind a team mate.
				send(i, -1, 1, Vector2i(car["gears"], car["aero"]), "last_call")
	# Work out every car's speed from where all of them were, then move them together.
	var speeds: Array[float] = []
	for i in _cars.size():
		speeds.append(_speed(i))
	for i in _cars.size():
		_move(i, speeds[i])


## How many more of the player's cars still wait in the garage without a time.
func _forgotten_after(i: int) -> int:
	var count := 0
	for j in range(i + 1, _cars.size()):
		if _fixed[j]["is_player"] and not _cars[j]["auto"] and _cars[j]["phase"] == Phase.GARAGE and _cars[j]["laps"].is_empty():
			count += 1
	return count


func _speed(i: int) -> float:
	var car := _cars[i]
	if car["phase"] == Phase.GARAGE or car["phase"] == Phase.DONE:
		return 0.0
	var road := track.speed_at(car["dist"] + car["speed"] * DT)
	if car["phase"] != Phase.FLYING:
		return minf(road * SLOW_LAP, car["speed"] + 25.0 * DT)
	var free := road / (1.0 + (_loss(i) + track.setup_feel(car["dist"], car["gears"], car["aero"])) * 0.01)
	if car["slip_at"] >= 0.0 and car["dist"] >= car["slip_at"]:
		car["slip_at"] = -1.0
		car["delay"] = car["mistake"]
		_log("mistake", i, "pace" if car["lap_pace"] == Rules.Pace.ATTACK else "driver", {"seconds": snappedf(car["mistake"], 0.1)})
		if car["auto"] or not _fixed[i]["is_player"]:
			QualifyingCrew.after_mistake(self, i)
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
			worst = maxf(worst, (1.0 - gap / reach) * (1.0 if other["phase"] == Phase.FLYING else SLOW_CAR_TRAFFIC))
	car["traffic"] += worst * TRAFFIC_LOSS * track.dirty_air * DT
	return minf(free * (1.0 - worst * TRAFFIC_LOSS * track.dirty_air), car["speed"] + 27.0 * DT)


## How much slower the track is than it will be at the end, in percent.
func green_loss(when: float) -> float:
	# Most of the grip comes early on, while the track is dusty.
	var left := maxf(0.0, 1.0 - when / duration)
	return GREEN_TRACK_LOSS * track.evolution * left * left


## Tire wear halfway round a flying lap of a run, counting from 1.
func wear_on_lap(i: int, lap: int, tire: int) -> float:
	var per_lap: float = Rules.wear_per_m(tire, track.tire_wear, track.race_m) * track.length * _fixed[i]["care"]
	return per_lap * (lap - 0.5 + OUT_LAP_WEAR)


## Whether a car sent out now would finish its first flying lap before the time is up, and so could
## start a second.
func time_for_two() -> bool:
	var out := (track.length - track.pit_exit) / track.length * track.lap_time / SLOW_LAP
	return t + out + track.lap_time < duration


## What a flying lap of a run loses to its tires and the fuel for the laps after it, in percent.
func run_loss(i: int, lap: int, run_laps: int, tire: int) -> float:
	return Rules.tire_loss(tire, wear_on_lap(i, lap, tire)) + FUEL_LAP_LOSS * (run_laps - lap) \
		+ (COLD_LOSS * track.tire_warmup if lap == 1 else 0.0)


func _loss(i: int) -> float:
	var car := _cars[i]
	var fixed := _fixed[i]
	var noise: float = 0.2 * (1.4 - fixed["nerve"] * 0.008) * Rolls.bell(session_seed, Rolls.Stream.LAP_NOISE, i, _moment(car, 0))
	return fixed["loss"] + noise + green_loss(t) + run_loss(i, car["lap"], car["run_laps"], car["tire"]) \
		+ Rules.surface_loss(car["tire"], wetness, track.wet_grip) - (fixed["wet"] - 50.0) * Rules.WET_PER_POINT * wetness \
		+ Rules.PACE_LOSS[car["lap_pace"]] * PACE_GAIN \
		+ Rules.setup_loss(car["gears"], car["aero"], track.gear_need, track.power_share, wetness)


## A number for one roll of the dice on one lap of one run.
static func _moment(car: Dictionary, which: int) -> int:
	return 100 + int(car["runs"]) * 32 + int(car["lap"]) * 8 + which


func _move(i: int, speed: float) -> void:
	var car := _cars[i]
	if car["phase"] == Phase.GARAGE or car["phase"] == Phase.DONE:
		return
	var moved: float = (car["speed"] + speed) * 0.5 * DT
	var before: float = car["dist"]
	car["speed"] = speed
	car["dist"] = before + moved
	if car["phase"] == Phase.IN_LAP:
		if car["dist"] >= car["in_at"]:
			_into_garage(i)
		return
	if car["phase"] == Phase.OUT_LAP:
		if car["dist"] >= 0.0:
			car["runs"] += 1
			_start_lap(i, _when(car["dist"], moved))
		return
	car["top"] = maxf(car["top"], speed)
	var sector: int = car["sectors"].size()
	var line: float = (car["lap"] - 1) * track.length + track.sector_ends[sector]
	if car["dist"] < line:
		return
	var when := _when(car["dist"] - line, moved)
	var so_far := 0.0
	for seconds: float in car["sectors"]:
		so_far += seconds
	car["sectors"].append(when - car["lap_from"] - so_far)
	if car["sectors"].size() == track.sector_ends.size():
		_finish_lap(i, when)


## The exact moment a car crossed a line it is now `past` metres beyond.
func _when(past: float, moved: float) -> float:
	return t - DT * past / maxf(0.001, moved)


func _start_lap(i: int, when: float) -> void:
	var car := _cars[i]
	car["phase"] = Phase.FLYING
	car["lap"] += 1
	car["lap_from"] = when
	car["lap_pace"] = car["pace"]
	car["wetness"] = wetness
	car["sectors"] = []
	car["top"] = 0.0
	car["traffic"] = 0.0
	car["mistake"] = 0.0
	car["delay"] = 0.0
	car["slip_at"] = -1.0
	_plan_mistake(i)
	_log("flying_lap", i, "", {"lap": car["lap"], "laps": car["run_laps"]})


func _finish_lap(i: int, when: float) -> void:
	var car := _cars[i]
	var time: float = when - car["lap_from"]
	car["laps"].append({
		"run": car["runs"], "lap": car["lap"], "run_laps": car["run_laps"], "time": time, "sectors": car["sectors"], "top_speed": car["top"],
		"tire": Rules.TIRES[car["tire"]], "gears": Rules.GEARS[car["gears"] + 1], "aero": Rules.AEROS[car["aero"] + 1],
		"pace": Rules.PACES[car["lap_pace"]], "at": when, "sent_at": car["sent_at"],
		"wetness": (car["wetness"] + wetness) * 0.5, "track_gain": clampf(when / duration, 0.0, 1.0),
		"traffic": car["traffic"], "mistake": car["mistake"] if car["slip_at"] < 0.0 else 0.0,
	})
	var improved: bool = car["best"] < 0 or time < car["laps"][car["best"]]["time"]
	if improved:
		car["best"] = car["laps"].size() - 1
	_log("lap_set", i, "", {"time": time, "position": _order().find(i) + 1, "improved": improved})
	if car["lap"] < car["run_laps"] and when < duration:
		_start_lap(i, when)
	else:
		_head_in(i)


## Slows down and comes back to the garage the next time round.
func _head_in(i: int) -> void:
	_cars[i]["phase"] = Phase.IN_LAP
	_cars[i]["in_at"] = _cars[i]["dist"] + _way_in(i)


## Metres to drive before a car can come in.
func _way_in(i: int) -> float:
	var ahead := fposmod(track.pit_entry - _cars[i]["dist"], track.length)
	# Too close to slow down for the pit lane, so it takes another lap.
	return ahead + (track.length if ahead < 150.0 else 0.0)


## Whether a car giving up its lap now would probably not get out again.
func cancel_is_final(i: int) -> bool:
	var car := _cars[i]
	if car["phase"] != Phase.OUT_LAP and car["phase"] != Phase.FLYING:
		return false
	var back := t + _way_in(i) / track.length * track.lap_time / SLOW_LAP
	return car["runs"] >= ATTEMPTS or back + (0.0 if car["laps"].is_empty() else TURNAROUND_S) > last_call - 3.0


func _into_garage(i: int) -> void:
	var car := _cars[i]
	car["speed"] = 0.0
	car["phase"] = Phase.DONE if car["runs"] >= ATTEMPTS else Phase.GARAGE
	car["ready_at"] = t + TURNAROUND_S
	if car["laps"].is_empty():
		# The crew hurries when there would be no other chance to set a time.
		car["ready_at"] = minf(car["ready_at"], last_call - 2.0 * DT)
	car["go_at"] = QualifyingCrew.next_run(self, i)
	_log("back_in", i)


func _plan_mistake(i: int) -> void:
	var car := _cars[i]
	var s := Rolls.Stream.QUALI
	var chance: float = 0.08 * Rules.PACE_MISTAKES[car["lap_pace"]] * (1.6 - _fixed[i]["nerve"] * 0.012) * (1.0 + 1.5 * wetness) \
		* (PUSH_MISTAKES if car["lap_pace"] == Rules.Pace.ATTACK else 1.0)
	if Rolls.unit(session_seed, s, i, _moment(car, 1)) < chance:
		car["mistake"] = Rolls.between(session_seed, s, i, _moment(car, 2), 0.3, 1.8)
		car["slip_at"] = (car["lap"] - 1 + Rolls.between(session_seed, s, i, _moment(car, 3), 0.1, 0.85)) * track.length


func best_time(i: int) -> float:
	var car := _cars[i]
	return car["laps"][car["best"]]["time"] if car["best"] >= 0 else 0.0


## Fastest first; cars without a time go last, better cars ahead.
func _order() -> Array[int]:
	var order: Array[int] = []
	for i in _cars.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ta := best_time(a) if _cars[a]["best"] >= 0 else INF
		var tb := best_time(b) if _cars[b]["best"] >= 0 else INF
		if ta != tb:
			return ta < tb
		return a < b)
	return order


func _log(type: String, i: int = -1, reason: String = "", data: Dictionary = {}) -> void:
	if is_finished():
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
	var best := best_time(order[0])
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
			"pace": Rules.PACES[car["pace"]], "time_s": best_time(i),
			"gap_best_s": best_time(i) - best if car["best"] >= 0 else 0.0,
			"lap_clock_s": maxf(0.0, t - car["lap_from"]) if car["phase"] == Phase.FLYING else 0.0,
			"last_lap_s": car["laps"][-1]["time"] if not car["laps"].is_empty() else 0.0,
			"sectors": car["sectors"].duplicate() if car["phase"] == Phase.FLYING else [],
			"laps_set": car["laps"].size(), "run_lap": car["lap"] if car["phase"] == Phase.FLYING else 0, "run_laps": car["run_laps"],
			"attempts_left": ATTEMPTS - car["runs"], "ready_s": maxf(0.0, car["ready_at"] - t) if car["phase"] == Phase.GARAGE else 0.0,
			"can_send": can_send(i), "cancel_is_final": cancel_is_final(i), "auto": car["auto"],
			"gears": Rules.GEARS[car["gears"] + 1], "aero": Rules.AEROS[car["aero"] + 1],
		})
	var on_road := 0
	for row in list:
		on_road += int(row["on_track"])
	return {
		"t": maxf(0.0, t - DT + part * DT) if tick > 0 else 0.0, "duration": duration, "last_call_s": last_call,
		"phase": "finished" if is_finished() else "qualifying", "rain": rain, "wetness": wetness,
		"track_gain": clampf(t / duration, 0.0, 1.0), "cars_on_track": on_road, "cars": list,
	}


## Every lap a car has finished, in order: [{run, lap, run_laps, time, sectors, top_speed, tire, gears, aero, pace,
## at, sent_at, wetness, track_gain, traffic, mistake}]. A cancelled lap is not in it.
func laps_of(car_id: String) -> Array[Dictionary]:
	var laps: Array[Dictionary] = []
	if _by_id.has(car_id):
		laps.assign((_cars[_by_id[car_id]]["laps"] as Array).duplicate(true))
	return laps


func take_events() -> Array[Dictionary]:
	var fresh := events.slice(_events_taken)
	_events_taken = events.size()
	return fresh


## grid lists car ids, pole first. classification has the detail, about each car's best lap unless it says
## otherwise: [{position, car_id, team_id, driver_id, time, tire, gears, aero, sent_at, lost: {traffic, mistake}, wetness,
## runs, laps}]. laps is as in laps_of(). A car that never finished a lap has time 0.
func result() -> Dictionary:
	var grid: Array[String] = []
	var rows: Array[Dictionary] = []
	for i in _order():
		var car := _cars[i]
		var best: Dictionary = car["laps"][car["best"]] if car["best"] >= 0 else {}
		grid.append(_fixed[i]["car_id"])
		rows.append({
			"position": rows.size() + 1, "car_id": _fixed[i]["car_id"], "team_id": _fixed[i]["team_id"],
			"driver_id": _fixed[i]["driver_id"], "time": best_time(i), "tire": best.get("tire", ""),
			"gears": best.get("gears", Rules.GEARS[car["gears"] + 1]), "aero": best.get("aero", Rules.AEROS[car["aero"] + 1]),
			"sent_at": best.get("sent_at", -1.0),
			"lost": {"traffic": snappedf(best.get("traffic", 0.0), 0.01), "mistake": snappedf(best.get("mistake", 0.0), 0.01)},
			"wetness": snappedf(best.get("wetness", 0.0), 0.01), "runs": car["runs"], "laps": car["laps"].duplicate(true),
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
		if not saved_car is Dictionary or not saved_car.has_all(FRESH_CAR.keys()) or not saved_car["laps"] is Array:
			return null
		var car: Dictionary = saved_car.duplicate(true)
		for whole in WHOLE:
			car[whole] = int(car[whole])
		if car["best"] >= car["laps"].size():
			return null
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
	for i in sim._cars.size():
		if sim._cars[i]["go_at"] < 0.0:  # from migrate()
			sim._cars[i]["go_at"] = QualifyingCrew.next_run(sim, i)
	return sim


## Brings an older save up to date. In version 1 each car had one lap in a session of a few minutes.
## Such a session carries on as a full one, with every lap kept and the attempts still unused.
static func migrate(d: Dictionary, from_version: int) -> Dictionary:
	if from_version >= 2 or not d.get("cars") is Array or not d.has_all(["tick", "wetness"]) or not RaceSim.setup_is_sound(d.get("setup")):
		return d
	d = d.duplicate()
	var road := RoadModel.new(d["setup"]["track"])
	var entries: Array = d["setup"]["entries"]
	var cars := []
	for i: int in d["cars"].size():
		var old: Variant = d["cars"][i]
		if not old is Dictionary or i >= entries.size():
			return d
		var car: Dictionary = old.merged(FRESH_CAR.duplicate(true))
		var chosen := Rules.entry_setup(entries[i], SetupAdvice.best_guess(road, d["setup"], i, float(d["wetness"])))
		car["gears"] = chosen.x
		car["aero"] = chosen.y
		car["lap_pace"] = car["pace"]
		car["in_at"] = road.length + road.pit_entry
		car["run_laps"] = 1
		car["go_at"] = -1.0  # planned for a much shorter session, so from_dict() plans it again
		# Its attempt is used once the flying lap has begun.
		car["runs"] = 1 if int(car["phase"]) >= Phase.FLYING else 0
		car["lap"] = car["runs"]
		if int(car["phase"]) == Phase.FLYING:
			# Sector times were not kept, so share out the time so far by distance.
			var clock: float = float(d["tick"]) * DT - car["lap_from"]
			for end in road.sector_ends:
				if car["dist"] >= end:
					car["sectors"].append(clock * (end - (road.sector_ends[car["sectors"].size() - 1] if car["sectors"].size() > 0 else 0.0)) / car["dist"])
		if int(car["phase"]) == Phase.DONE:
			car["phase"] = Phase.GARAGE
		if float(car.get("time", 0.0)) > 0.0:
			car["best"] = 0
			var part: float = car["time"] / road.length
			car["laps"] = [{
				"run": 1, "lap": 1, "run_laps": 1, "time": car["time"], "top_speed": 0.0,
				"sectors": [part * road.sector_ends[0], part * (road.sector_ends[1] - road.sector_ends[0]), part * (road.length - road.sector_ends[1])],
				"tire": Rules.TIRES[int(car["tire"])], "gears": Rules.GEARS[chosen.x + 1], "aero": Rules.AEROS[chosen.y + 1],
				"pace": Rules.PACES[int(car["pace"])], "at": car["lap_from"] + car["time"], "sent_at": car["sent_at"],
				"wetness": car["wetness"], "track_gain": clampf((car["lap_from"] + car["time"]) / SESSION_S, 0.0, 1.0),
				"traffic": car["traffic"], "mistake": car["mistake"],
			}]
		car.erase("time")
		cars.append(car)
	d["cars"] = cars
	d["version"] = 2
	return d
