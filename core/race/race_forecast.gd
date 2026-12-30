class_name RaceForecast
extends RefCounted
## What the race engineer can tell the player: rain, tire life, plans and pit stops, always as a
## range. A better engineer gives a narrower one. Read-only: asking never changes a race.
##
## Rain is worked out from the real weather, blurred and shifted by an amount that shrinks as the
## moment gets closer. From far off the engineer also misses some showers and expects some that
## never come, so "likely" really does mean likely and not certain. The real weather itself never
## leaves this file.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")
const Car := preload("res://core/race/race_car.gd")

## Seconds of warning at which a forecast has lost most of its extra certainty.
const NEAR_S := 60.0
## The usual share of a race that a shower covers.
const SHOWER_SHARE := 0.33
const NEVER := -1
## What a stop costs behind the safety car, as a share of the usual loss.
const SAFETY_CAR_COST := 0.6


# --- Rain ---------------------------------------------------------------------------------------

## The chance of rain at each of `times`, in session seconds, as seen at `now`.
## Returns {low: [...], high: [...]}, each 0 to 1. Works for a RaceSim or a QualifyingSim.
static func rain(sim: RefCounted, engineer: float, reader: bool, now: float, times: Array) -> Dictionary:
	var error := float(sim.track.weather.get("forecast_error", 1.0)) * (0.6 if reader else 1.0)
	var skill := clampf(engineer / 100.0, 0.0, 1.0)
	var usual := float(sim.track.weather.get("rain_chance", 0.0)) * SHOWER_SHARE \
		* (1.0 + 0.5 * float(sim.track.weather.get("changeability", 0.3)))
	# How often a shower expected from far off really comes, and how often a real one is seen coming.
	var right := clampf((0.45 + 0.4 * skill) / maxf(error, 0.6), 0.3, 0.92)
	var showers := _expected_showers(sim, right)
	var low := []
	var high := []
	for time: float in times:
		var lead := maxf(0.0, time - now)
		var far := 1.0 - exp(-lead / NEAR_S)
		var middle := 0.0
		for shower: Dictionary in showers:
			# As it gets nearer, missed showers come into view, false alarms fade away, and what is
			# left is more certain. This way the chance shown is the share that turn out real.
			var distance := 1.0 - exp(-maxf(0.0, float(shower["start"]) - now) / NEAR_S)
			var sure := 1.0 - (1.0 - right) * distance
			if shower["roll"] < (sure if shower["real"] else distance):
				middle = maxf(middle, sure * _blurred(shower, error, skill, now, time))
		middle = maxf(middle, usual * (1.0 - right) * far)
		var doubt := clampf(0.3 - 0.2 * skill, 0.04, 0.4) * error * far * (0.35 + 0.65 * minf(1.0, usual * 5.0))
		low.append(clampf(middle - doubt, 0.0, 1.0))
		high.append(clampf(middle + doubt, 0.0, 1.0))
	return {"low": low, "high": high}


## The real showers, and perhaps one that will never come: [{start, end, real, roll, slip}].
static func _expected_showers(sim: RefCounted, right: float) -> Array[Dictionary]:
	var session_seed: int = sim.race_seed if sim is RaceSim else sim.session_seed
	var s := Rolls.Stream.WEATHER
	var found: Array[Dictionary] = []
	for i: int in sim.weather.showers.size():
		var real: Dictionary = sim.weather.showers[i]
		found.append({"start": real["start"], "end": real["end"], "real": true,
			"roll": Rolls.unit(session_seed, s, 900, i), "slip": Rolls.bell(session_seed, s, 901, i)})
	if found.is_empty():
		# False alarms are as common as they must be for `right` to be the truth.
		var chance := clampf(float(sim.track.weather.get("rain_chance", 0.0)), 0.0, 0.95)
		var alarms := chance * (1.0 - right) / (1.0 - chance)
		if Rolls.unit(session_seed, s, 902) < alarms:
			var length: float = sim.duration if sim is QualifyingSim else sim.track.lap_time * sim.laps
			var begins := Rolls.between(session_seed, s, 902, 1, 0.1, 0.85) * length
			found.append({"start": begins, "end": begins + Rolls.between(session_seed, s, 902, 2, 0.12, 0.5) * length,
				"real": false, "roll": Rolls.unit(session_seed, s, 902, 3), "slip": 0.0})
	return found


## The chance that a shower covers a moment, with its timing smeared and moved by a steady error.
static func _blurred(shower: Dictionary, error: float, skill: float, now: float, time: float) -> float:
	var begins: float = shower["start"]
	var spread := _timing_doubt(error, skill, maxf(0.0, time - now))
	var slip: float = shower["slip"] * 2.5 * _timing_doubt(error, skill, maxf(0.0, begins - now))
	return _before(begins + slip, time, spread) - _before(float(shower["end"]) + slip, time, spread)


static func _timing_doubt(error: float, skill: float, lead: float) -> float:
	return 2.0 + lead * (0.35 - 0.2 * skill) * error


## The chance that something expected at `moment` has happened by `time`.
static func _before(moment: float, time: float, spread: float) -> float:
	return 1.0 / (1.0 + exp(clampf(-(time - moment) / (spread * 0.55), -40.0, 40.0)))


## The next change in the weather, in laps from now:
## {raining, change: "none", "possible" or "likely", from_lap, to_lap}. While it rains, the change
## is the rain stopping.
static func outlook(sim: RaceSim, engineer: float, reader: bool) -> Dictionary:
	var left := maxi(1, sim.laps - sim.cars[sim._leader()].laps_done)
	var times := []
	for lap in left + 1:
		times.append(sim.t + lap * sim.track.lap_time)
	var seen := rain(sim, engineer, reader, sim.t, times)
	var raining := sim.rain > 0.03
	var first := NEVER
	var sure := NEVER
	for lap in range(1, left + 1):
		var at_least: float = 1.0 - seen["high"][lap] if raining else seen["low"][lap]
		var at_most: float = 1.0 - seen["low"][lap] if raining else seen["high"][lap]
		if first == NEVER and at_most >= 0.4:
			first = lap
		if sure == NEVER and at_least >= 0.4:
			sure = lap
	if first == NEVER:
		return {"raining": raining, "change": "none", "from_lap": 0, "to_lap": 0}
	return {"raining": raining, "change": "possible" if sure == NEVER else "likely",
		"from_lap": first, "to_lap": sure if sure != NEVER else left}


# --- Tires and plans ----------------------------------------------------------------------------

## How many laps a new set should last this car at a steady pace: {low, high}, whole laps.
static func tire_life(sim: RaceSim, car_id: String, tire: String) -> Dictionary:
	var car := car_of(sim, car_id)
	var kind := Rules.tire_index(tire, Rules.Tire.STEADY)
	var laps := 0.95 / (_wear_per_lap(sim, car, kind))
	var spread := (0.34 - car.engineer * 0.0028) * (0.6 if car.engineer_trait == "tire_reader" else 1.0) * 0.5
	var low := maxi(1, floori(laps / (1.0 + spread)))
	return {"low": low, "high": maxi(low, ceili(laps * (1.0 + spread)))}


static func _wear_per_lap(sim: RaceSim, car: Car, tire: int) -> float:
	# Wet tires are only ever chosen for a wet track, so that is what their life is quoted for.
	var wetness := maxf(sim.wetness, 0.5) if tire == Rules.Tire.WET else sim.wetness
	return Rules.wear_per_m(tire, sim.track.tire_wear, sim.track.race_m) * sim.track.length \
		* car.wear_factor * Rules.surface_wear(tire, wetness)


## The best plan for each number of stops from a given starting tire, quickest first:
## [{stops: [{lap, tire}], cost}]. `cost` is seconds slower than the best of them. A plan far
## slower than the best is left out.
static func plans(sim: RaceSim, car_id: String, start_tire: String, worst := 25.0) -> Array[Dictionary]:
	var car := car_of(sim, car_id)
	var laps := sim.laps
	var tables: Array[PackedFloat32Array] = []
	for tire in 3:
		tables.append(RacePlanner.stint_costs(sim.track, tire, 0.0, car.wear_factor, sim.wetness, laps))
	var first := tables[Rules.tire_index(start_tire, Rules.Tire.STEADY)]
	# best[n][l]: the quickest way to run the last l laps with n more stops, starting on new tires.
	var best: Array[Array] = []
	for more in 3:
		var row := []
		for left in laps + 1:
			var pick := {"cost": INF, "stops": []}
			for tire in 3:
				if more == 0:
					if tables[tire][left] < pick["cost"]:
						pick = {"cost": tables[tire][left], "tire": tire, "stops": []}
					continue
				for stint in range(1, left):
					var after: Dictionary = best[more - 1][left - stint]
					var cost: float = tables[tire][stint] + sim.pit_loss + after["cost"]
					if cost < pick["cost"]:
						pick = {"cost": cost, "tire": tire,
							"stops": [{"lap": stint, "tire": Rules.TIRES[after["tire"]]}] + _later(after["stops"], stint)}
			row.append(pick)
		best.append(row)
	var found: Array[Dictionary] = [{"stops": [], "cost": first[laps]}]
	for more in 3:
		var pick := {"cost": INF, "stops": []}
		for stint in range(1, laps):
			var after: Dictionary = best[more][laps - stint]
			var cost: float = first[stint] + sim.pit_loss + after["cost"]
			if cost < pick["cost"]:
				pick = {"cost": cost, "stops": [{"lap": stint, "tire": Rules.TIRES[after["tire"]]}] + _later(after["stops"], stint)}
		if pick["cost"] < INF:
			found.append(pick)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	var quickest: float = found[0]["cost"]
	for plan in found:
		plan["cost"] -= quickest
	return found.filter(func(plan: Dictionary) -> bool: return plan["cost"] <= worst)


static func _later(stops: Array, laps: int) -> Array:
	return stops.map(func(stop: Dictionary) -> Dictionary: return {"lap": stop["lap"] + laps, "tire": stop["tire"]})


# --- Pit stops ----------------------------------------------------------------------------------

## Everything the pit wall needs to know about stopping one of the player's cars now:
## {can_stop, lap, tire, places: {low, high}, behind_id, clear, careful_s, quick_s, quick_risk, booked}
## - `lap`: the lap at the end of which the car would come in
## - `tire`: what suits the laps left, on the track as it is now
## - `places`: where it would rejoin if no rival stops too. `behind_id`: the car it would come out behind, or "".
## - `clear`: nobody close ahead when it rejoins
## - `booked`: null, or {tire, crew, planned}
static func stop(sim: RaceSim, car_id: String, state: Dictionary) -> Dictionary:
	var car := car_of(sim, car_id)
	var out := {
		"can_stop": not car.done and sim._can_still_pit(car),
		"lap": clampi(floori(sim._next_pit_entry(car) / sim.track.length) + 1, 1, sim.laps),
		"tire": _best_tire(sim, car),
		"places": {"low": car.position, "high": car.position}, "behind_id": "", "clear": true,
		"careful_s": _stop_seconds(car, false), "quick_s": _stop_seconds(car, true),
		"quick_risk": _error_risk(car, true), "booked": booked(sim, car_id),
	}
	_find_rejoin(out, car, state)
	return out


## The stop a car is about to make, {tire, crew, planned}, or null.
static func booked(sim: RaceSim, car_id: String) -> Variant:
	var car := car_of(sim, car_id)
	if car.pit_tire < 0:
		return null
	return {"tire": Rules.TIRES[car.pit_tire], "crew": "quick" if car.pit_quick else "careful", "planned": car.pit_planned}


static func _stop_seconds(car: Car, quick: bool) -> float:
	return Rules.stop_time(quick, car.crew) - (0.3 if car.chief_trait == "fast_hands" else 0.0)


static func _error_risk(car: Car, quick: bool) -> float:
	return Rules.stop_error_chance(quick, car.crew) * (0.55 if car.chief_trait == "steady_hands" else 1.0)


static func _best_tire(sim: RaceSim, car: Car) -> String:
	var left := maxi(1, sim.laps - car.laps_done - 1)
	var after := RacePlanner.fresh_plans(sim.track, car.wear_factor, sim.wetness, left, sim.pit_loss)
	return Rules.TIRES[after["tire"][left]]


## Judged from the gaps now, as if nobody else stops. Cars already in the pits are counted from
## where they will come out.
static func _find_rejoin(out: Dictionary, car: Car, state: Dictionary) -> void:
	var loss := float(state["pit_loss_s"]) * (SAFETY_CAR_COST if state["safety_car"] else 1.0)
	var doubt := 1.0 + (100.0 - car.engineer) * 0.02
	var mine := 0.0
	for row: Dictionary in state["cars"]:
		if row["car_id"] == car.car_id:
			mine = row["gap_leader_s"]
	var best := 1
	var worst := 1
	var nearest := INF
	for row: Dictionary in state["cars"]:
		if row["car_id"] == car.car_id or row["status"] == "out":
			continue
		var lead := mine + loss - float(row["gap_leader_s"])
		if row["status"] in ["pit_lane", "pit_box"]:
			lead -= loss * 0.6  # most of its own stop is still to come
		if lead > doubt:
			best += 1
		if lead > -doubt:
			worst += 1
		if lead > 0.0 and lead < nearest:
			nearest = lead
			out["behind_id"] = row["car_id"]
	out["places"] = {"low": best, "high": worst}
	out["clear"] = nearest > 2.5


## Team orders in force: "none", "hold" or "let_by" for one car.
static func order(sim: RaceSim, car_id: String) -> String:
	var car := car_of(sim, car_id)
	if car.yield_to >= 0:
		return "let_by"
	return "hold" if sim._holds.has(car.team_id) else "none"


static func car_of(sim: RaceSim, car_id: String) -> Car:
	return sim.cars[sim._by_id[car_id]]
