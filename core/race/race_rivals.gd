extends RefCounted
## Decisions for computer-run cars. They see only what is true now: no peeking at coming weather,
## luck or the player's plans. They never get extra speed.
##
## Habits tilt their choices. What a team has learned about the player in earlier races (`read`)
## lets it guess when the player will stop, from laps on the tires, which anyone can count.
##
## A `style` is a team's signature:
##   fast_start    spends tires and fuel in the first laps
##   late_charge   drives gently early and attacks in the last third
##   flat_out      attacks whenever there is fuel for it
##   contrary      avoids doing what the leader does
##   one_less      goes a long way to save a stop
##   stubborn      speeds up when someone is close behind

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")

const EARLY_S := 3.0  # seconds a lap that the keenest early stoppers lean by, at twice this end to end
const NEAR_S := 3.0  # a car this close can win or lose the place through the pits
const LEAST_READ := 0.2  # how sure a team must be before it acts on a guess
const DUE_FROM := -0.4  # laps until the player's usual stop: due now, or on the next lap
const DUE_TO := 1.2
# The most seconds a fully sure team gives away by its own reckoning. Any more and it loses places,
# however well it has guessed: measured over a few hundred simulated races.
const FIRST_COST_S := 0.8
const WAIT_COST_S := 0.6


static func start_tire(sim: RaceSim, car: Car) -> int:
	var best := Rules.Tire.STEADY
	var low := INF
	for plan in RacePlanner.suggest(sim.track, sim.laps, car.wear_factor, sim.wetness, sim.pit_loss):
		var tire := Rules.tire_index(plan["start_tire"])
		# Close calls split the field, and aggressive teams lean toward the faster tire.
		var cost: float = plan["cost"] + 3.0 * Rolls.bell(sim.race_seed, Rolls.Stream.AI_PLAN, car.index, tire)
		if tire == Rules.Tire.SPRINT:
			cost -= (car.aggression - 0.5) * 3.0
			if car.style in ["fast_start", "contrary"]:
				cost -= 1.2
		if car.style == "one_less":
			cost += 5.0 * plan["stops"].size()
		if cost < low:
			low = cost
			best = tire
	return best


static func think(sim: RaceSim, car: Car) -> void:
	if car.dist < 0.0:
		return
	_choose_pace(sim, car)
	_order_teammate(sim, car)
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
	if car.style == "one_less":
		cost += 5.0
		cost_now += 5.0
	var late := (car.early_pit - 0.5) * EARLY_S + _contrary(sim, car) + 0.5 * Rolls.bell(sim.race_seed, Rolls.Stream.AI_PLAN, car.index, 10 + car.stops)
	var best := RacePlanner.best_from_here(track, car.tire, car.wear, car.wear_factor, expected, laps_left, cost_now, cost, late)
	var target: Car = null if sim.safety_car else _about_to_stop(sim, car)
	var costs := PackedFloat32Array()
	if target != null and laps_left > 4:
		costs = RacePlanner.costs_of_stopping(track, car.tire, car.wear, car.wear_factor, expected, laps_left, cost_now, cost, 6)
	var first := false  # stopping before the player on purpose
	if not costs.is_empty() and best["stint"] != 1 and costs[0] - _least(costs) < FIRST_COST_S * car.read:
		first = true
		best = {"stint": 1, "tire": RacePlanner.fresh_plans(track, car.wear_factor, expected, laps_left - 1, cost)["tire"][laps_left - 1],
			"cost": costs[0], "stay_cost": best["stay_cost"]}
	if best["stint"] != 1:
		return
	# Changing between dry and wet tires is a gamble; some teams wait to be sure.
	var weather_call: bool = (best["tire"] == Rules.Tire.WET) != (car.tire == Rules.Tire.WET)
	var sure := (7.0 - 10.0 * car.rain_gamble) if weather_call else 0.0
	if weather_call and best["tire"] == Rules.Tire.WET and _player_on_wets(sim):
		sure -= 5.0 * car.read_rain
	if best["stay_cost"] - best["cost"] < sure:
		return
	# Let the player stop first and use the clear track, if another lap costs next to nothing.
	if not weather_call and not first and not sim.safety_car:
		if car.wait_lap == car.laps_done:
			return
		if costs.size() > 1 and car.wait_lap < car.laps_done - car.tire_age and costs[1] - costs[0] < WAIT_COST_S * car.read:
			car.wait_lap = car.laps_done
			sim._log("rival_waits", car.index, target.index, "habits")
			return
	car.pit_tire = best["tire"]
	car.pit_quick = car.crew + (car.aggression - 0.5) * 40.0 > 52.0
	car.pit_planned = false
	var why := "tires"
	if first:
		why = "habits"
	elif weather_call:
		why = "weather"
	elif sim.safety_car:
		why = "safety_car"
	sim._log("pit_call", car.index, target.index if first else -1, why, {"tire": Rules.TIRES[car.pit_tire]})


## The player's car this team expects to stop on the lap ahead, or null. The guess comes from the
## player's past stops, so a player who varies them sends rivals the wrong way.
static func _about_to_stop(sim: RaceSim, car: Car) -> Car:
	if car.read < LEAST_READ or sim.safety_car or sim.wetness > 0.15 or car.tire == Rules.Tire.WET:
		return null
	for other in sim.cars:
		if not other.is_player or other.status != Car.Status.RACING or other.done or other.tire == Rules.Tire.WET:
			continue
		if absf(sim._gap(car, other)) > NEAR_S:
			continue
		var per_lap := Rules.wear_per_m(other.tire, sim.track.tire_wear, sim.track.race_m) * sim.track.length
		var laps_until := (car.read_stop - sim.life_used(other)) / per_lap
		if laps_until > DUE_FROM and laps_until < DUE_TO:
			return other
	return null


static func _least(costs: PackedFloat32Array) -> float:
	var low := INF
	for cost in costs:
		low = minf(low, cost)
	return low


static func _player_on_wets(sim: RaceSim) -> bool:
	for other in sim.cars:
		if other.is_player and other.status != Car.Status.OUT and other.tire == Rules.Tire.WET:
			return true
	return false


## Contrary teams stop early if the leader is running long, and run long once it has stopped.
static func _contrary(sim: RaceSim, car: Car) -> float:
	if car.style != "contrary" or car.position == 1:
		return 0.0
	return -0.7 if sim.cars[sim._leader()].stops > car.stops else 0.8


## Teams that use team orders ask the slower car to move over, once a lap at most.
static func _order_teammate(sim: RaceSim, car: Car) -> void:
	if car.team_orders <= 0.6 or car.mate < 0 or sim.safety_car or car.team_order_lap == car.laps_done:
		return
	var mate := sim.cars[car.mate]
	if mate.position != car.position - 1 or mate.status != Car.Status.RACING or mate.done or mate.yield_to >= 0:
		return
	if car.laps_done < 1 or sim._gap(mate, car) > 1.5:
		return
	# The lead driver needs only a small edge.
	var needed := 1.6 - 1.2 * car.team_orders - (0.4 if car.rating_loss < mate.rating_loss else 0.0)
	if mate.base_loss - car.base_loss > needed:
		car.team_order_lap = car.laps_done
		sim._give_order(mate, "let_by")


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
		if laps_left < 3.0 or (fighting and mood > 0.45) or _style_attacks(sim, car, laps_left, spare):
			pace = Rules.Pace.ATTACK
		if car.style == "late_charge" and laps_left > sim.laps * 0.4 and pace == Rules.Pace.ATTACK:
			pace = Rules.Pace.STEADY  # keeps the fuel for later
	elif car.wear > 0.9 and car.pit_tire < 0:
		pace = Rules.Pace.SAVE
	elif car.style == "fast_start" and car.laps_done < sim.laps * 0.25 and spare > -0.05 * laps_left:
		pace = Rules.Pace.ATTACK
	if pace != car.pace:
		car.pace = pace
		sim._refresh_losses(car)


static func _style_attacks(sim: RaceSim, car: Car, laps_left: float, spare: float) -> bool:
	match car.style:
		"fast_start":
			return car.laps_done < sim.laps * 0.25
		"late_charge":
			return laps_left < sim.laps * 0.35 and spare > 0.05 * laps_left
		"flat_out":
			return true
		"stubborn":
			var behind := sim._behind(car)
			return behind != null and sim._gap(car, behind) < 1.5
	return false

