extends RefCounted
## Basic decisions for computer-run cars. They see only what is true now: no peeking at coming
## weather, luck or the player's plans. Habits tilt their choices.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")


static func start_tire(sim: RaceSim, car: Car) -> int:
	var best := Rules.Tire.STEADY
	var low := INF
	for plan in RacePlanner.suggest(sim.track, sim.laps, car.wear_factor, sim.wetness, sim.pit_loss):
		var tire := Rules.tire_index(plan["start_tire"])
		# Close calls split the field, and aggressive teams lean toward the faster tire.
		var cost: float = plan["cost"] + 3.0 * Rolls.bell(sim.race_seed, Rolls.Stream.AI_PLAN, car.index, tire)
		if tire == Rules.Tire.SPRINT:
			cost -= (car.aggression - 0.5) * 3.0
		if cost < low:
			low = cost
			best = tire
	return best


static func think(sim: RaceSim, car: Car) -> void:
	if car.dist < 0.0:
		return
	_choose_pace(sim, car)
	if car.pit_tire < 0 and sim._can_still_pit(car):
		_consider_stop(sim, car)


static func _consider_stop(sim: RaceSim, car: Car) -> void:
	var track := sim.track
	# Count this lap as one lap, since the pit entry comes near its end.
	var laps_left := sim.laps - car.laps_done
	if laps_left < 2:
		return
	var expected := _expected_wetness(sim, car)
	var cost := sim.pit_loss
	var cost_now := cost * (0.6 if sim.safety_car else 1.0)
	if car.mate >= 0 and sim.cars[car.mate].pit_tire >= 0:
		cost_now += 3.0  # both cars in at once means one waits
	var late := (car.early_pit - 0.5) * 1.6 + 0.5 * Rolls.bell(sim.race_seed, Rolls.Stream.AI_PLAN, car.index, 10 + car.stops)
	var best := RacePlanner.best_from_here(track, car.tire, car.wear, car.wear_factor, expected, laps_left, cost_now, cost, late)
	if best["stint"] != 1:
		return
	# Changing between dry and wet tires is a gamble; some teams wait to be sure.
	var weather_call: bool = (best["tire"] == Rules.Tire.WET) != (car.tire == Rules.Tire.WET)
	var sure := (4.0 - 5.0 * car.rain_gamble) if weather_call else 0.0
	if best["stay_cost"] - best["cost"] < sure:
		return
	car.pit_tire = best["tire"]
	car.pit_quick = car.crew + (car.aggression - 0.5) * 40.0 > 52.0
	car.pit_planned = false
	var why := "tires"
	if weather_call:
		why = "weather"
	elif sim.safety_car:
		why = "safety_car"
	sim._log("pit_call", car.index, -1, why, {"tire": Rules.TIRES[car.pit_tire]})


## Where the track seems headed over the next few laps, judging only by what is falling now.
static func _expected_wetness(sim: RaceSim, car: Car) -> float:
	var trust_rain := 0.5 + 0.5 * car.rain_gamble
	var soaked := minf(1.0, sim.rain * 1.25)
	if soaked > sim.wetness:
		return lerpf(sim.wetness, soaked, trust_rain)
	return maxf(soaked, sim.wetness - 0.0045 * sim.track.drying_rate * sim.track.lap_time * 1.5 * trust_rain)


static func _choose_pace(sim: RaceSim, car: Car) -> void:
	var laps_left := sim.laps - car.dist / sim.track.length
	var spare := car.fuel - laps_left
	var pace := Rules.Pace.STEADY
	var ahead := sim._in_front(car)
	var behind := sim._behind(car)
	var fighting := (ahead != null and sim._gap(ahead, car) < 1.3) or (behind != null and sim._gap(car, behind) < 0.8)
	var mood := car.aggression + 0.35 * Rolls.bell(sim.race_seed, Rolls.Stream.AI_PACE, car.index, car.laps_done)
	if spare < -0.02 * laps_left or sim.safety_car:
		pace = Rules.Pace.SAVE
	elif car.trouble and laps_left > 2.0 and car.aggression < 0.7:
		pace = Rules.Pace.SAVE
	elif spare > 0.1 * minf(laps_left, 1.0) and (car.wear < 0.85 or laps_left < 1.5):
		if laps_left < 3.0 or (fighting and mood > 0.45):
			pace = Rules.Pace.ATTACK
	elif car.wear > 0.9 and car.pit_tire < 0:
		pace = Rules.Pace.SAVE
	if pace != car.pace:
		car.pace = pace
		sim._refresh_losses(car)
