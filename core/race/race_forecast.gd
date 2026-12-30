class_name RaceForecast
extends RefCounted
## Plans, pit stops and orders, worked out for the screens. Read-only: asking never changes a race.
## The ranges themselves come from EngineerForecast, which also covers rain.

const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")

## What a stop costs behind the safety car, as a share of the usual loss.
const SAFETY_CAR_COST := 0.6


# --- Tires and plans ----------------------------------------------------------------------------

## How many laps a new set should last this car at a steady pace: {low, high}, whole laps.
static func tire_life(sim: RaceSim, car_id: String, tire: String) -> Dictionary:
	var life := EngineerForecast.create(sim, car_id).tire_life(tire)
	var low := maxi(1, floori(life["low"]))
	return {"low": low, "high": maxi(low, ceili(life["high"]))}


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
	_find_rejoin(out, sim, car, state)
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
static func _find_rejoin(out: Dictionary, sim: RaceSim, car: Car, state: Dictionary) -> void:
	var loss := float(state["pit_loss_s"]) * (SAFETY_CAR_COST if state["safety_car"] else 1.0)
	var mine := 0.0
	for row: Dictionary in state["cars"]:
		if row["car_id"] == car.car_id:
			mine = row["gap_leader_s"]
	var nearest := INF
	for row: Dictionary in state["cars"]:
		if row["car_id"] == car.car_id or row["status"] == "out":
			continue
		var lead := mine + loss - float(row["gap_leader_s"])
		if row["status"] in ["pit_lane", "pit_box"]:
			lead -= loss * 0.6  # most of its own stop is still to come
		if lead > 0.0 and lead < nearest:
			nearest = lead
			out["behind_id"] = row["car_id"]
	var range_ := EngineerForecast.create(sim, car.car_id).pit_stop(false)
	out["places"] = {"low": range_["rejoin_low"], "high": range_["rejoin_high"]}
	out["clear"] = nearest > 2.5


## Team orders in force: "none", "hold" or "let_by" for one car.
static func order(sim: RaceSim, car_id: String) -> String:
	var car := car_of(sim, car_id)
	if car.yield_to >= 0:
		return "let_by"
	return "hold" if sim._holds.has(car.team_id) else "none"


static func car_of(sim: RaceSim, car_id: String) -> Car:
	return sim.cars[sim._by_id[car_id]]
