class_name RacePlanner
extends RefCounted
## Works out how long a stint takes and which pit stops are quickest from here.
## Used by computer rivals and to suggest plans to the player. It only knows what is true now:
## it never looks at coming rain, failures or safety cars.

const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")


## cost[n] = seconds lost to tires over n laps, starting from the given wear.
static func stint_costs(track: RoadModel, tire: int, wear: float, wear_factor: float, wetness: float, laps: int) -> PackedFloat32Array:
	var costs := PackedFloat32Array([0.0])
	var per_lap: float = Rules.wear_per_m(tire, track.tire_wear, track.race_m) * track.length \
		* wear_factor * Rules.surface_wear(tire, wetness)
	var surface := Rules.surface_loss(tire, wetness, track.wet_grip)
	var total := 0.0
	for lap in laps:
		total += (Rules.tire_loss(tire, wear + per_lap * (lap + 0.5)) + surface) * 0.01 * track.lap_time
		costs.append(total)
	return costs


## Best way to run `laps` laps from the end of a pit stop.
## Returns {cost: [...], tire: [...], stint: [...]}, each indexed by laps left.
static func fresh_plans(track: RoadModel, wear_factor: float, wetness: float, laps: int, stop_cost: float) -> Dictionary:
	var tables: Array[PackedFloat32Array] = []
	for tire in 3:
		tables.append(stint_costs(track, tire, 0.0, wear_factor, wetness, laps))
	var cost := PackedFloat32Array([0.0])
	var best_tire := PackedInt32Array([Rules.Tire.STEADY])
	var best_stint := PackedInt32Array([0])
	for n in range(1, laps + 1):
		var low := INF
		var tire_pick := 0
		var stint_pick := n
		for tire in 3:
			var table := tables[tire]
			for k in range(1, n + 1):
				var c := table[k] + (stop_cost + cost[n - k] if k < n else 0.0)
				if c < low:
					low = c
					tire_pick = tire
					stint_pick = k
		cost.append(low)
		best_tire.append(tire_pick)
		best_stint.append(stint_pick)
	return {"cost": cost, "tire": best_tire, "stint": best_stint}


## From a car's present state: {stint, tire, cost, stay_cost}. stint = laps until the next stop,
## or 0 for no more stops. `late_bias` adds seconds for each lap a stop is put off.
static func best_from_here(track: RoadModel, tire: int, wear: float, wear_factor: float, wetness: float,
		laps_left: int, stop_cost_now: float, stop_cost: float, late_bias: float = 0.0) -> Dictionary:
	var here := stint_costs(track, tire, wear, wear_factor, wetness, laps_left)
	var fresh := fresh_plans(track, wear_factor, wetness, laps_left, stop_cost)
	var best := {"stint": 0, "tire": tire, "cost": here[laps_left], "stay_cost": here[laps_left]}
	for k in range(1, laps_left):
		var c: float = here[k] + (stop_cost_now if k == 1 else stop_cost) + fresh["cost"][laps_left - k] + late_bias * k
		if c < best["cost"]:
			best["stint"] = k
			best["tire"] = fresh["tire"][laps_left - k]
			best["cost"] = c
	return best


## Seconds lost over the rest of the race by stopping in 1, 2, ... `upto` laps, with no lean either way.
static func costs_of_stopping(track: RoadModel, tire: int, wear: float, wear_factor: float, wetness: float,
		laps_left: int, stop_cost_now: float, stop_cost: float, upto: int) -> PackedFloat32Array:
	var here := stint_costs(track, tire, wear, wear_factor, wetness, laps_left)
	var fresh := fresh_plans(track, wear_factor, wetness, laps_left, stop_cost)
	var costs := PackedFloat32Array()
	for k in range(1, mini(upto, laps_left - 1) + 1):
		costs.append(here[k] + (stop_cost_now if k == 1 else stop_cost) + fresh["cost"][laps_left - k])
	return costs


## One suggested plan for each starting tire, quickest first:
## [{start_tire, stops: [{lap, tire}], cost}]. cost is seconds against fresh steady tires all race.
static func suggest(track: RoadModel, laps: int, wear_factor: float, wetness: float, stop_cost: float) -> Array[Dictionary]:
	var fresh := fresh_plans(track, wear_factor, wetness, laps, stop_cost)
	var plans: Array[Dictionary] = []
	for tire in 3:
		var first := stint_costs(track, tire, 0.0, wear_factor, wetness, laps)
		var low := first[laps]
		var stint := laps
		for k in range(1, laps):
			var c: float = first[k] + stop_cost + fresh["cost"][laps - k]
			if c < low:
				low = c
				stint = k
		var stops: Array[Dictionary] = []
		var lap := stint
		while lap < laps:
			stops.append({"lap": lap, "tire": Rules.TIRES[fresh["tire"][laps - lap]]})
			lap += fresh["stint"][laps - lap]
		plans.append({"start_tire": Rules.TIRES[tire], "stops": stops, "cost": low})
	plans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	return plans
