class_name EngineerForecast
extends RefCounted
## What a car's engineer can honestly say about the rest of the race, always as a range.
##
## It uses what the player can see (gaps, tires, crew ratings, whether it is raining now) and the
## engineer's own error. It never uses coming mistakes, failures, safety cars, pit errors or rivals'
## plans. Coming weather only enters through RainForecast's blurry readings.
## Better engineers, their traits and practice runs make every range narrower.

const Rules := preload("res://core/race/race_rules.gd")
const Rolls := preload("res://core/race/race_rolls.gd")
const Car := preload("res://core/race/race_car.gd")
const Rain := preload("res://core/insight/rain_forecast.gd")
const Tires := preload("res://core/insight/tire_forecast.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")

const LAP_SPREAD := 1.04  # a normal race lap against the track's ideal one
const USUAL_PACE := 1.06  # the same for the whole field, before there are laps to go by
const SAFETY_CAR_PACE := 2.0  # the queue behind the safety car
const RESTART_PACE := 1.2  # the field gathering speed again
const SETTLING_S := 2.0  # lost slowing for the pits and getting back up to speed, set from many races

var _sim: RaceSim
var _car: Car
var _doubt := {}
var _rain: Rain


## Null if the car isn't in the race. Make one for each of the player's cars and keep it.
## Before the race, make it from RaceSim.create(setup) which knows the sky at the start.
static func create(sim: RaceSim, car_id: String) -> EngineerForecast:
	for car in sim.cars:
		if car.car_id != car_id:
			continue
		var f := EngineerForecast.new()
		f._sim = sim
		f._car = car
		for topic in Doubt.TOPICS:
			f._doubt[topic] = Doubt.of_entry(sim.setup["entries"][car.index], topic)
		return f
	return null


# --- Rain -------------------------------------------------------------------------------------

## The chance of rain on each lap still to come:
## {first_lap, low: [], high: [], change: {to, low, high, from_lap, until_lap}, words}.
## `change` is the next switch between dry and rain, and is empty when none is at all likely.
func rain() -> Dictionary:
	if _rain == null:
		_rain = Rain.create(_sim.race_seed, _sim.track.weather, _sim.track.lap_time * _sim.laps * LAP_SPREAD, _sim.weather, _doubt["rain"])
	var now := _sim.t
	var view := _rain.look(now, _sim.rain)
	var done := clampf(_leader_laps(), 0.0, _sim.laps)
	var lap_s := _sim.track.lap_time * LAP_SPREAD
	var first := floori(done) + 1
	var low: Array[float] = []
	var high: Array[float] = []
	for lap in range(first, _sim.laps + 1):
		var at := maxf(now, 0.0) + maxf(0.0, lap - 0.5 - done) * lap_s
		low.append(snappedf(Rain.value_at(view, "low", at), 0.01))
		high.append(snappedf(Rain.value_at(view, "high", at), 0.01))
	var change := {}
	var next: Dictionary = view["change"]
	if not next.is_empty():
		var room: float = 0.35 * _doubt["rain"] * sqrt(maxf(0.0, next["chance"] * (1.0 - next["chance"])))
		change = {
			"to": next["to"],
			"low": snappedf(maxf(0.0, next["chance"] - room), 0.01), "high": snappedf(minf(1.0, next["chance"] + room), 0.01),
			"from_lap": clampi(floori(done + (next["from_s"] - maxf(now, 0.0)) / lap_s) + 1, first, _sim.laps),
			"until_lap": clampi(floori(done + (next["until_s"] - maxf(now, 0.0)) / lap_s) + 1, first, _sim.laps),
		}
	return {"first_lap": first, "low": low, "high": high, "change": change, "words": _rain_words(change)}


## The next change in a few words' worth of facts, for the live race:
## {raining, change: "none", "possible" or "likely", from_lap, to_lap}, in laps from now.
func outlook() -> Dictionary:
	var view := rain()
	var next: Dictionary = view["change"]
	var chance: float = 0.0 if next.is_empty() else (next["low"] + next["high"]) / 2.0
	var found := {"raining": _sim.rain > Rain.RAINING, "change": "none", "from_lap": 0, "to_lap": 0}
	if chance >= 0.2:
		found["change"] = "likely" if chance >= 0.6 else "possible"
		found["from_lap"] = maxi(1, next["from_lap"] - view["first_lap"])
		found["to_lap"] = maxi(found["from_lap"], next["until_lap"] - view["first_lap"])
	return found


func _rain_words(change: Dictionary) -> String:
	var raining := _sim.rain > Rain.RAINING
	var wet_start := _sim.t == 0.0 and _sim.wetness > 0.15
	var first := ("It is raining at the start. " if raining else "The track is wet at the start. ") if wet_start else ""
	if change.is_empty():
		return first + ("The rain looks set to stay to the end." if raining else ("No more rain expected." if wet_start else "No rain expected."))
	var chance: String = _odds(change["low"], change["high"])
	var laps := _laps_words(change["from_lap"], change["until_lap"])
	if raining:
		return first + "Chance the rain stops before the end: %s. Most likely %s." % [chance, laps]
	return first + "Chance of %s: %s. If it comes, most likely %s." % ["more rain" if wet_start else "rain", chance, laps]


# --- Tires ------------------------------------------------------------------------------------

## How many laps a new set would last at a steady pace in today's conditions: {low, high}.
func tire_life(tire: String) -> Dictionary:
	var kind := Rules.tire_index(tire, Rules.Tire.STEADY)
	# Wet tires are only ever chosen for a wet track, so that is what their life is quoted for.
	return _life(kind, 0.0, Rules.Pace.STEADY, 100 + kind, maxf(_sim.wetness, 0.5) if kind == Rules.Tire.WET else _sim.wetness)


## Laps left in the set on the car at its present pace: {low, high}.
func tires_left() -> Dictionary:
	return _life(_car.tire, _car.wear, _car.pace, _car.stops, _sim.wetness)


func _life(tire: int, wear: float, pace: int, which: int, wetness: float) -> Dictionary:
	var error := Rolls.bell(_sim.race_seed, Doubt.STREAM_TIRES, _car.index, which)
	var laps := Tires.laps_left(_sim.track, tire, wear, pace, _car.wear_factor, wetness, _doubt["tires"], error)
	return {"low": laps[0], "high": laps[1]}


# --- Pit stops --------------------------------------------------------------------------------

## What a stop at the end of this lap would mean, if no rival stops at the same time:
## {stop_low, stop_high}: seconds standing still when it goes well.
## {error_low, error_high}: chance of a mistake. {error_cost_low, error_cost_high}: seconds one adds.
## {loss_low, loss_high}: seconds lost in all when it goes well.
## {rejoin_low, rejoin_high}: best and worst position on leaving the pits when it goes well.
## {behind_id, clear}: the car it would most likely come out behind, or "", and whether that one is well ahead.
func pit_stop(quick: bool) -> Dictionary:
	var doubt: float = _doubt["pit"]
	var trait_name := _car.chief_trait
	var stop := Rules.stop_time(quick, _car.crew) - (0.3 if trait_name == "fast_hands" else 0.0)
	var error := Rules.stop_error_chance(quick, _car.crew) * (0.55 if trait_name == "steady_hands" else 1.0)
	var stop_low := stop - 0.3 - 0.4 * doubt
	var stop_high := stop + 0.3 + 0.4 * doubt
	var queue := 3.0 if _mate_stops_first() else 0.0
	# Checked over many races with tools/insight/check_forecasts.gd: it holds at least 85% of the time.
	var room := 1.4 + 1.8 * doubt
	# With the safety car out, the cost hangs on whether it is still out when the car stops.
	var pace := _field_pace()
	var slowest := SAFETY_CAR_PACE if _sim.safety_car else pace
	var fastest := maxf(pace, RESTART_PACE) if _sim.safety_car else pace
	var middle := (slowest + fastest) * 0.5
	var loss_low := _loss(stop_low, slowest) - room
	var loss_high := _loss(stop_high, fastest) + queue + room
	if _sim.safety_car:
		# A car far behind may win some time back by catching the queue.
		var leader := _sim.cars[_sim._leader()]
		var behind := _sim.track.clock_at(leader.dist) - _sim.track.clock_at(_car.dist)
		loss_low -= clampf(0.25 * behind, 0.0, 5.0)
	loss_low = maxf(0.0, loss_low)  # a stop never gains time
	var out := _rejoin((loss_low + loss_high) * 0.5, middle)
	return {
		"stop_low": maxf(0.5, stop_low), "stop_high": stop_high,
		"error_low": error * (1.0 - 0.5 * doubt), "error_high": minf(1.0, error * (1.0 + 0.5 * doubt)),
		"error_cost_low": 2.5, "error_cost_high": 6.0,
		"loss_low": loss_low, "loss_high": loss_high,
		"rejoin_low": _rejoin(loss_low, middle)["place"], "rejoin_high": _rejoin(loss_high, middle)["place"],
		"behind_id": out["behind_id"], "clear": out["gap"] > 2.5,
	}


## Seconds lost to the rest of the field by a stop of this length. The slower the field laps, on worn
## tires or a wet track, the less road it covers while the car is in the pits.
func _loss(stop: float, pace: float) -> float:
	var lane := _sim.track.pit_length / _sim.track.pit_limit
	return maxf(0.0, (lane + stop) / pace - (lane - _sim.track.pit_lane_loss()) + SETTLING_S)


## How a typical car laps against the track's ideal lap, from the times everyone can see. Uses each
## car's latest lap without a standing start, a safety car or a pit visit in it.
func _field_pace() -> float:
	var slow := {}  # car_id, or "" for everyone: [[from, to]] spans that say nothing about pace
	for event in _sim.events:
		var who: String = "" if event["type"] in ["safety_car_out", "safety_car_in"] else event.get("car_id", "")
		if event["type"] in ["safety_car_out", "pit_in"]:
			slow.get_or_add(who, []).append([event["t"], INF])
		elif event["type"] in ["safety_car_in", "pit_out"] and slow.has(who):
			slow[who][-1][1] = event["t"]
	var latest := {}
	for i in range(_sim.lap_log.size() - 1, -1, -1):
		var row := _sim.lap_log[i]
		var id: String = row["car_id"]
		if row["lap"] < 2 or latest.has(id):
			continue
		var spans: Array = slow.get("", []) + slow.get(id, [])
		if not spans.any(func(span: Array) -> bool: return row["t"] > span[0] and row["t"] - row["time"] < span[1]):
			latest[id] = row["time"]
	if latest.size() < 3:
		return USUAL_PACE
	var times: Array = latest.values()
	times.sort()
	return clampf(times[times.size() / 2] / _sim.track.lap_time, 1.0, 1.6)


## Where a stop that loses this much would put the car: {place, behind_id, gap}.
func _rejoin(loss: float, pace: float) -> Dictionary:
	var place := 1
	var behind := ""
	var gap := INF
	var here := _sim.track.clock_at(_car.dist) - loss
	for other in _sim.cars:
		if other == _car or other.status == Car.Status.OUT:
			continue
		var there := _sim.track.clock_at(other.dist)
		if other.status != Car.Status.RACING and not other.done:  # part of its own loss is still to come
			there -= _loss(Rules.stop_time(false, 50.0), pace) * (1.0 - clampf(other.pit_m / _sim.track.pit_length, 0.0, 1.0))
		if there > here:
			place += 1
			if there - here < gap:
				gap = there - here
				behind = other.car_id
	return {"place": place, "behind_id": behind, "gap": gap}


func _mate_stops_first() -> bool:
	if _car.mate < 0:
		return false
	var mate := _sim.cars[_car.mate]
	var ahead := _sim.track.clock_at(mate.dist) - _sim.track.clock_at(_car.dist)
	return mate.pit_tire >= 0 and ahead > 0.0 and ahead < 5.0


# --- Helpers ----------------------------------------------------------------------------------

func _leader_laps() -> float:
	var most := 0.0
	for car in _sim.cars:
		most = maxf(most, car.dist)
	return most / _sim.track.length


## "about 3 in 10" or "2 to 4 in 10", never claiming certainty.
static func _odds(low: float, high: float) -> String:
	var a := clampi(roundi(low * 10.0), 0, 9)
	var b := clampi(roundi(high * 10.0), 0, 9)
	if b == 0:
		return "less than 1 in 10"
	if a == 0:
		return "up to %d in 10" % b
	return "about %d in 10" % a if a == b else "%d to %d in 10" % [a, b]


static func _laps_words(from_lap: int, until_lap: int) -> String:
	return "on lap %d" % from_lap if from_lap == until_lap else "between laps %d and %d" % [from_lap, until_lap]
