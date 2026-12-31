class_name QualifyingAdvice
extends RefCounted
## What the engineer can tell the player during qualifying. Read-only: asking never changes the
## session. It never gives away what the game knows and the team could not, such as the best setup
## or the coming weather.

const Rules := preload("res://core/race/race_rules.gd")
const SetupAdvice := preload("res://core/insight/setup_advice.gd")
const RainForecast := preload("res://core/insight/rain_forecast.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")
const Crew := preload("res://core/race/qualifying_crew.gd")

## Differences smaller than these are not worth a word.
const SECONDS := 0.1
const WETNESS := 0.08
const TRACK_LOSS := 0.15  # percent of a lap


## The setup the engineer suggests: {gears, aero, gears_sure, aero_sure}. Each `_sure` is `certain`,
## `likely` or `guess`. It gets better with every flying lap this car finishes.
static func setup(sim: QualifyingSim, car_id: String) -> Dictionary:
	var i: int = sim._by_id[car_id]
	return SetupAdvice.suggest(sim.track, sim.setup, i, sim.wetness, sim._cars[i]["laps"].size())


## The same for a race that has not started, such as RaceSim.create(race_setup). `laps` is how many
## flying laps the car finished in qualifying.
static func race_setup(sim: RaceSim, car_id: String, laps: int) -> Dictionary:
	return SetupAdvice.suggest(sim.track, sim.setup, sim._by_id[car_id], sim.wetness, laps)


## The tire and number of flying laps the engineer would send the car out with now: {tire, laps}.
static func run(sim: QualifyingSim, car_id: String) -> Dictionary:
	var i: int = sim._by_id[car_id]
	var tire := sim.best_tire()
	return {"tire": Rules.TIRES[tire], "laps": Crew.best_laps(sim, i, tire, sim._cars[i]["laps"].is_empty())}


## The view of the sky for the rest of the session. Making it takes a moment, so keep it and call
## look(sim.t, sim.rain) for a new view. See rain_forecast.gd.
static func sky(sim: QualifyingSim, car_id: String) -> RainForecast:
	var entry: Dictionary = sim.setup["entries"][sim._by_id[car_id]]
	return RainForecast.create(sim.session_seed, sim.track.weather, sim.duration, sim.weather, Doubt.of_entry(entry, "rain"))


## Sets two of a car's laps side by side. `a` and `b` are places in sim.laps_of(car_id), from 0:
## {seconds, sectors, top_speed, reasons: [{id, helped, text}], fair}
## - `seconds`, `sectors` and `top_speed`: lap b minus lap a, so below 0 seconds means b was faster
## - `reasons`: what was different. `helped` is `a`, `b`, or empty where only the times can tell
## - `fair`: nothing but the setup was different, so the times show which setup is better
static func compare(sim: QualifyingSim, car_id: String, a: int, b: int) -> Dictionary:
	var laps := sim.laps_of(car_id)
	if a < 0 or b < 0 or a >= laps.size() or b >= laps.size():
		return {}
	var one := laps[a]
	var two := laps[b]
	var sectors: Array[float] = []
	for n: int in one["sectors"].size():
		sectors.append(two["sectors"][n] - one["sectors"][n])
	var reasons: Array[Dictionary] = []
	if one["gears"] != two["gears"]:
		reasons.append({"id": "gears", "helped": "", "text": "A different gear ratio"})
	if one["aero"] != two["aero"]:
		reasons.append({"id": "aero", "helped": "", "text": "Different aerodynamics"})
	var setups := reasons.size()
	if one["tire"] != two["tire"]:
		reasons.append({"id": "tire", "helped": "", "text": "Different tires"})
	elif one["lap"] != two["lap"]:
		reasons.append({"id": "tire_age", "helped": "", "text": "Tires at a different point in their life"})
	if one["run_laps"] - one["lap"] != two["run_laps"] - two["lap"]:
		var lighter: bool = one["run_laps"] - one["lap"] < two["run_laps"] - two["lap"]
		reasons.append({"id": "fuel", "helped": "a" if lighter else "b", "text": "One lap carried less fuel"})
	if one["pace"] != two["pace"]:
		var harder := Rules.PACES.find(one["pace"]) > Rules.PACES.find(two["pace"])
		reasons.append({"id": "pace", "helped": "a" if harder else "b", "text": "One lap was pushed harder"})
	if absf(one["wetness"] - two["wetness"]) >= WETNESS:
		var helped := ""
		if one["tire"] == two["tire"]:
			# Wet tires can be quicker on a wetter track, so judge by what the water did to these tires.
			var tire := Rules.tire_index(one["tire"])
			helped = "b" if Rules.surface_loss(tire, one["wetness"], sim.track.wet_grip) > Rules.surface_loss(tire, two["wetness"], sim.track.wet_grip) else "a"
		reasons.append({"id": "wetness", "helped": helped, "text": "One lap had a wetter track"})
	_weigh(reasons, "track", sim.green_loss(one["at"]) - sim.green_loss(two["at"]), TRACK_LOSS, "The track had more grip for the later lap")
	_weigh(reasons, "traffic", one["traffic"] - two["traffic"], SECONDS, "One lap lost more time in traffic")
	_weigh(reasons, "mistake", one["mistake"] - two["mistake"], SECONDS, "One lap had a mistake")
	return {"seconds": two["time"] - one["time"], "sectors": sectors, "top_speed": two["top_speed"] - one["top_speed"],
		"reasons": reasons, "fair": reasons.size() == setups}


## `worse` is how much more lap a suffered than lap b.
static func _weigh(reasons: Array[Dictionary], id: String, worse: float, least: float, text: String) -> void:
	if absf(worse) >= least:
		reasons.append({"id": id, "helped": "b" if worse > 0.0 else "a", "text": text})
