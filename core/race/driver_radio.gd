extends RefCounted
## What the player's drivers say on the radio, and what comes of the answer.
##
## A driver judges the tires by feel. How far that feel is off depends on their honesty, stays the
## same for a whole set, and is never shown: the player sees only the record of who was right.
## Whether a claim was right is settled when it is made, but told only once the tires come off.
##
## Four things a driver can say, each waiting for an answer of "agree" or "refuse":
##   tires    these tires are nearly finished, I want to stop
##   stay     don't stop me yet, these are good for another lap
##   release  I am quicker than my teammate, let me race   (after a `hold` order)
##   swap     why should I give up this place?              (after a `let_by` order)
## No answer leaves the last order standing and costs no trust: the question may never have been shown.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")

const FEELS_DONE := 0.82  # the wear at which a driver says the tires are nearly finished
const NEARLY_DONE := 0.68  # the least wear at which that is fair to say
const FEELS_GOOD := 0.86  # the most wear a driver thinks they can stop at, one lap later
const STILL_GOOD := 0.97  # the most wear at which that turns out to be right
const NO_WARNING := 0.98  # past this, a driver who said nothing let the team down

const TRUST_LISTENED := 1.0
const TRUST_RELEASED := 2.0
const TRUST_IGNORED_RIGHT := -2.0
const TRUST_IGNORED_WRONG := 0.5
const TRUST_KEPT_BACK := -1.0
const TRUST_LIMIT := 5.0


## How worn the driver believes the tires are.
static func feel(sim: RaceSim, car: Car) -> float:
	var off := 0.04 + (100.0 - car.honesty) * 0.008
	return car.wear + off * Rolls.bell(sim.race_seed, Rolls.Stream.RADIO, car.index, car.stops)


## Called every few seconds while one of the player's cars is racing.
static func think(sim: RaceSim, car: Car) -> void:
	_drop_stale(sim, car)
	if car.dist < 0.0:
		return
	var laps_left := sim.laps - car.dist / sim.track.length
	# Near the end no driver would ask to stop, so saying nothing is no fault.
	if car.asked_tires != car.stops and car.said.is_empty() and car.wear > NO_WARNING \
			and laps_left > 2.0 and not sim.safety_car and car.pit_tire < 0 and car.ask.is_empty() \
			and _worth_a_stop(sim, car, car.wear):
		car.asked_tires = car.stops
		car.said = {"kind": "silent", "right": false, "laps": 0.0, "agreed": true, "lap": -1}
		return
	if not car.ask.is_empty() or sim.safety_car or sim.flag_time >= 0.0:
		return
	if car.pit_tire < 0:
		if car.asked_tires != car.stops and laps_left > 2.0 and sim._can_still_pit(car) and feel(sim, car) >= FEELS_DONE \
				and _worth_a_stop(sim, car, feel(sim, car)):
			car.asked_tires = car.stops
			_claim(sim, car, "tires", car.wear >= NEARLY_DONE)
	elif car.asked_stay != car.stops and sim.rain <= 0.03 and sim.wetness < 0.15 and (car.pit_tire == Rules.Tire.WET) == (car.tire == Rules.Tire.WET) \
			and sim._can_still_pit(car) and _pit_lap(sim, car) + 1 < sim.laps:
		var more := ((sim._next_pit_entry(car) - car.dist) / sim.track.length + 1.0) * sim._wear_per_lap(car)
		if feel(sim, car) + more <= FEELS_GOOD:
			car.asked_stay = car.stops
			_claim(sim, car, "stay", car.wear + more <= STILL_GOOD)


## Whether new tires now would win back what the stop costs, if the old ones are this worn.
## A driver who asked without weighing that up would talk the player into losing places.
static func _worth_a_stop(sim: RaceSim, car: Car, wear: float) -> bool:
	# A stop already planned for this lap or the next two settles it.
	for stop in car.plan:
		if car.follow_plan and int(stop["lap"]) > car.laps_done and int(stop["lap"]) <= car.laps_done + 3:
			return false
	var cost := sim.pit_loss + Rules.TRAFFIC_S
	var best := RacePlanner.best_from_here(sim.track, car.tire, wear, car.wear_factor, sim.wetness,
		sim.laps - car.laps_done, cost, cost)
	return best["stint"] == 1


static func _claim(sim: RaceSim, car: Car, kind: String, right: bool) -> void:
	# An earlier claim about the same set has been overtaken by this one, so it counts now.
	_count(car)
	# `lap` is how many laps were done when the player answered, or -1.
	car.said = {"kind": kind, "right": right, "agreed": false, "lap": -1,
		"laps": maxf(0.0, (0.95 - car.wear) / sim._wear_per_lap(car))}
	ask(sim, car, kind)


## Puts a question to the player. `other` is the teammate it is about, or -1.
static func ask(sim: RaceSim, car: Car, kind: String, other: int = -1) -> void:
	if not car.is_player:
		return
	car.ask = {"kind": kind, "other": other, "until": sim.t + sim.track.lap_time}
	sim._log("radio", car.index, other, kind)


## Makes way for a more pressing question. A claim not yet answered can be made again later.
static func set_aside(car: Car) -> void:
	if car.ask.get("kind", "") in ["tires", "stay"]:
		car.said = {}
		if car.ask["kind"] == "tires":
			car.asked_tires = -1
		else:
			car.asked_stay = -1
	car.ask = {}


## Questions close by themselves once events have overtaken them.
static func _drop_stale(sim: RaceSim, car: Car) -> void:
	if car.ask.is_empty():
		return
	var open: bool = sim.t < float(car.ask["until"])
	match car.ask["kind"]:
		"tires":
			open = open and car.pit_tire < 0 and sim._can_still_pit(car)
		"stay":
			open = car.pit_tire >= 0 and sim._can_still_pit(car)
		"release":
			var mate := sim.cars[car.mate]
			open = open and sim._holds.has(car.team_id) and mate.position < car.position and _on_track(mate)
		"swap":
			var mate := sim.cars[car.mate]
			open = open and mate.position > car.position and _on_track(mate)
	if not open:
		car.ask = {}


static func _on_track(car: Car) -> bool:
	return not car.done and car.status != Car.Status.OUT


## The player's answer. Returns false if there is nothing to answer any more.
static func answer(sim: RaceSim, car: Car, call_: Dictionary) -> bool:
	_drop_stale(sim, car)
	var value := str(call_.get("value", ""))
	if car.ask.is_empty() or value not in ["agree", "refuse"]:
		return false
	var agree := value == "agree"
	match car.ask["kind"]:
		"tires":
			if agree:
				var tire := Rules.tire_index(str(call_.get("tire", "")))
				car.pit_tire = tire if tire >= 0 else next_tire(sim, car)
				car.pit_quick = str(call_.get("crew", "careful")) == "quick"
				car.pit_planned = false
			_heard(car, agree)
		"stay":
			if agree:
				_put_off_stop(sim, car)
			_heard(car, agree)
		"release":
			if agree:
				sim._holds.erase(car.team_id)
				car.orders_against = maxi(0, car.orders_against - 1)  # the order they were held by is gone
				_reward(car, TRUST_RELEASED)
			else:
				car.trust_change += TRUST_KEPT_BACK
				# A driver who doesn't trust the team may race anyway.
				var defies := (45.0 - car.trust) / 60.0
				if Rolls.unit(sim.race_seed, Rolls.Stream.RADIO, car.index, 1000 + car.laps_done) < defies:
					sim._holds.erase(car.team_id)
					sim._log("order_broken", car.index, car.mate, "trust")
		"swap":
			if agree:
				_reward(car, TRUST_LISTENED)
			else:
				# Told twice, most give in, and remember it.
				car.trust_change += TRUST_KEPT_BACK
				var obeys := 0.6 + 0.004 * car.trust
				if Rolls.unit(sim.race_seed, Rolls.Stream.RADIO, car.index, 2000 + car.laps_done) < obeys:
					sim._yield(car)
				else:
					sim._log("order_refused", car.index, car.mate, "insisted", {"trust": car.trust})
	car.ask = {}
	return true


## Giving way over team orders builds trust once a race, or orders could be given just to take back.
static func _reward(car: Car, trust: float) -> void:
	if not car.gave_way:
		car.gave_way = true
		car.trust_change += trust


## Records the answer to a claim. A later change of mind takes back what the first answer earned.
static func _heard(car: Car, agree: bool) -> void:
	if car.said.is_empty():
		return
	car.trust_change += TRUST_LISTENED * (int(agree) - int(car.said["agreed"]))
	car.said = car.said.merged({"agreed": agree, "lap": car.laps_done}, true)


## A pit call, or calling one off, answers the driver just as well as words do, and can go back on them.
static func on_pit_call(car: Car, stopping: bool) -> void:
	var kind: String = car.said.get("kind", "")
	if car.ask.get("kind", "") in ["tires", "stay"]:
		if stopping == (kind == "tires"):
			_heard(car, true)
			car.ask = {}
	elif int(car.said.get("lap", -1)) >= 0:
		if kind == "tires" and (stopping or car.said["agreed"]):
			_heard(car, stopping)
		elif kind == "stay" and int(car.said["lap"]) == car.laps_done:
			_heard(car, not stopping)


## True if the player and driver have already settled whether to make the stop now due.
static func stop_is_settled(car: Car) -> bool:
	return car.said.get("kind", "") == "stay" and int(car.said["lap"]) >= 0 \
		and car.laps_done - int(car.said["lap"]) <= (1 if car.said["agreed"] else 0)


## The set a stop now would best be made for, with the track as it is.
static func next_tire(sim: RaceSim, car: Car) -> int:
	var laps_left := maxi(1, sim.laps - car.laps_done - 1)
	return RacePlanner.fresh_plans(sim.track, car.wear_factor, sim.wetness, laps_left, sim.pit_loss)["tire"][laps_left]


static func _pit_lap(sim: RaceSim, car: Car) -> int:
	return floori(sim._next_pit_entry(car) / sim.track.length) + 1


static func _put_off_stop(sim: RaceSim, car: Car) -> void:
	var lap := _pit_lap(sim, car) + 1
	var kept: Array[Dictionary] = [{"lap": lap, "tire": Rules.TIRES[car.pit_tire], "quick": car.pit_quick}]
	# As with any stop the player calls, it takes the place of planned ones that now come too soon.
	for stop in car.plan:
		if int(stop["lap"]) > lap and (car.pit_planned or not sim._replaces(car, car.pit_tire, lap, stop)):
			kept.append(stop)
	car.plan = kept
	car.follow_plan = true
	car.pit_tire = -1


## The tires are off, or the race is over: the crew measures the set and the claim is settled.
static func settle(sim: RaceSim, car: Car) -> void:
	car.ask = {}
	if car.said.is_empty():
		return
	sim._log("radio_checked", car.index, -1, car.said["kind"],
		{"right": car.said["right"], "agreed": car.said["agreed"], "laps": snappedf(float(car.said["laps"]), 0.1)})
	_count(car)


static func _count(car: Car) -> void:
	if car.said.is_empty():
		return
	if car.said["right"]:
		car.radio_right += 1
	else:
		car.radio_wrong += 1
	if not car.said["agreed"] and int(car.said["lap"]) >= 0:
		car.trust_change += TRUST_IGNORED_RIGHT if car.said["right"] else TRUST_IGNORED_WRONG
	car.said = {}


## For a car in the race state: {kind, other_id}, or null when the driver is waiting for nothing.
static func waiting(sim: RaceSim, car: Car) -> Variant:
	if car.ask.is_empty():
		return null
	var other := int(car.ask["other"])
	return {"kind": car.ask["kind"], "other_id": sim.cars[other].car_id if other >= 0 else ""}
