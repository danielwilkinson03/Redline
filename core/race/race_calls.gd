class_name RaceCalls
extends RefCounted
## Spots the moments in a race when the player has a real decision to make, and puts it as one
## question with two answers. Judged from the state of the race, not from events, so a race that
## was left and resumed asks again about anything still undecided.
##
## A call is {id, car_id, kind, lap, from, text, options: [{id, title, note, commands}], urgent}.
## The first option is what the engineer or driver suggests.
## `commands` is what to pass to RaceSim.command() if that answer is chosen. `id` "stay" is always
## the answer that changes the least, and is what happens if nobody answers.

const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")
const Rivals := preload("res://core/race/race_rivals.gd")
const Radio := preload("res://core/race/driver_radio.gd")

## Race seconds to leave between calls, unless one can't wait.
const QUIET_S := 15.0
## A tire must be this much worse, in percent of a lap, before it is the wrong one for the track.
const WRONG_TIRE := 1.5
## Seconds a change of tires must promise to win over the rest of the race to be worth asking about.
const WORTH_ASKING_S := 6.0
## How wet the rain has to be making the track before dry tires stop being worth fitting.
const SOAKING := 0.35
const KINDS: Array[String] = ["surface", "safety_car", "driver", "plan", "rain", "tires", "trouble", "fuel"]
const URGENT: Array[String] = ["surface", "safety_car"]

var _asked := {}
var _last_t := -QUIET_S


## The next question for the player, or {} when there is nothing to decide.
## names: {car_id: the driver's name}, one for each of the player's cars.
func next(sim: RaceSim, state: Dictionary, names: Dictionary) -> Dictionary:
	if state["phase"] != "racing" or sim.flag_time >= 0.0:
		return {}
	var quiet: bool = sim.t - _last_t < QUIET_S
	for kind in KINDS:
		if quiet and not kind in URGENT:
			continue
		for car_id: String in names:
			var car := RaceForecast.car_of(sim, car_id)
			if car.done or car.status != Car.Status.RACING or car.dist < 0.0:
				continue
			var key := _key(kind, sim, car)
			if key == "" or _asked.has(key):
				continue
			_asked[key] = true
			_last_t = sim.t
			return _put(kind, key, sim, car, state, names[car_id])
	return {}


## False once events have answered the question: the lap is over, or the car stopped or retired.
func still_open(call_: Dictionary, sim: RaceSim) -> bool:
	var car := RaceForecast.car_of(sim, call_["car_id"])
	if car.done or car.status != Car.Status.RACING or sim.flag_time >= 0.0:
		return false
	if call_["kind"] == "driver":
		return _key("driver", sim, car) == call_["id"]
	if call_["kind"] in ["trouble", "fuel"]:
		return car.laps_done + 1 <= int(call_["lap"]) + 1
	if call_["kind"] == "safety_car" and not sim.safety_car:
		return false
	return sim._can_still_pit(car) and _pit_lap(sim, car) <= int(call_["lap"])


## What this moment is remembered by, or "" if there is no such decision now.
static func _key(kind: String, sim: RaceSim, car: Car) -> String:
	var here := "%s|%s|%d" % [kind, car.car_id, car.stops]
	var left := sim.laps - car.dist / sim.track.length
	var can_stop := sim._can_still_pit(car)
	var free_to_stop := can_stop and car.pit_tire < 0
	var on_wets := car.tire == Rules.Tire.WET
	match kind:
		"surface":
			# A stop already booked only settles it if the new tires suit the track.
			if can_stop and (car.pit_tire < 0 or not _suits(sim, car.pit_tire)) and left > 1.5 \
					and _wrong_by(sim, car.tire) > WRONG_TIRE and not (on_wets and sim.rain > 0.03) \
					and (car.pit_tire >= 0 or _worth_changing(sim, car)):
				# Asked again two laps later if the player stays out and it is still wrong.
				return "%s|%d" % [here, car.laps_done / 2]
		"rain":
			if free_to_stop and left > 1.5 and not on_wets and sim.rain * 1.25 > SOAKING and _wrong_by(sim, car.tire) <= WRONG_TIRE \
					and _worth_changing(sim, car):
				return here
		"safety_car":
			if sim.safety_car and free_to_stop and car.tire_age >= 2 and left > 2.5 \
					and _worth_stopping(sim, car, sim.pit_loss * RaceForecast.SAFETY_CAR_COST, 1):
				return "%s|%d" % [here, roundi(sim.safety_car_since)]
		"driver":
			if not car.ask.is_empty() and sim.t < float(car.ask["until"]):
				return "%s|%s|%d" % [here, car.ask["kind"], roundi(car.ask["until"])]
		"plan":
			if can_stop and car.pit_tire >= 0 and car.pit_planned and not Radio.stop_is_settled(car):
				return "%s|%d" % [here, car.laps_done]
		"tires":
			# Judging the tires is the driver's job. The engineer steps in only once they are finished.
			if free_to_stop and not _stop_is_near(car) and left > 1.5 and car.wear > Radio.NO_WARNING \
					and _worth_stopping(sim, car, sim.pit_loss, 2):
				return here
		"trouble":
			if car.trouble and car.pace != Rules.Pace.SAVE and left > 0.7:
				return here.get_slice("|", 0) + "|" + car.car_id
		"fuel":
			if car.fuel < left * 0.96 - 0.05 and car.pace != Rules.Pace.SAVE and left > 1.0:
				return "%s|%s|%d" % [kind, car.car_id, car.laps_done / 4]
	return ""


## How much worse a tire is than the other kind for the track as it is, in percent of a lap.
static func _wrong_by(sim: RaceSim, tire: int) -> float:
	var other := Rules.Tire.STEADY if tire == Rules.Tire.WET else Rules.Tire.WET
	return Rules.surface_loss(tire, sim.wetness, sim.track.wet_grip) \
		- Rules.surface_loss(other, sim.wetness, sim.track.wet_grip)


## True if new tires of this kind are worth fitting, on the track now and as it is becoming.
static func _suits(sim: RaceSim, tire: int) -> bool:
	if tire != Rules.Tire.WET and sim.rain * 1.25 > SOAKING:
		return false
	return _wrong_by(sim, tire) <= WRONG_TIRE


static func _stop_is_near(car: Car) -> bool:
	return car.plan.any(func(planned: Dictionary) -> bool:
		return car.follow_plan and int(planned["lap"]) >= car.laps_done + 1 and int(planned["lap"]) <= car.laps_done + 3)


## True if the quickest way home, on the track as it is, has a stop within this many laps.
static func _worth_stopping(sim: RaceSim, car: Car, cost_now: float, within: int) -> bool:
	var best := RacePlanner.best_from_here(sim.track, car.tire, car.wear, car.wear_factor, sim.wetness,
		sim.laps - car.laps_done, cost_now + Rules.TRAFFIC_S, sim.pit_loss + Rules.TRAFFIC_S)
	return best["stint"] > 0 and best["stint"] <= within


## True if changing between wet and dry tires would win back what the stop costs, with the track heading where it seems to
## be now. Rain that comes too late, or a track only a little damp, is not worth a stop.
static func _worth_changing(sim: RaceSim, car: Car) -> bool:
	var cost := sim.pit_loss * (RaceForecast.SAFETY_CAR_COST if sim.safety_car else 1.0)
	var best := RacePlanner.best_from_here(sim.track, car.tire, car.wear, car.wear_factor, Rivals.expected_wetness(sim, car),
		sim.laps - car.laps_done, cost + Rules.TRAFFIC_S, sim.pit_loss + Rules.TRAFFIC_S)
	# Worn tires alone can make a stop pay, but then it is not the weather's doing.
	if (best["tire"] == Rules.Tire.WET) == (car.tire == Rules.Tire.WET):
		return false
	return best["stint"] > 0 and best["stint"] <= 2 and best["stay_cost"] - best["cost"] > WORTH_ASKING_S


static func _pit_lap(sim: RaceSim, car: Car) -> int:
	return floori(sim._next_pit_entry(car) / sim.track.length) + 1


static func _put(kind: String, key: String, sim: RaceSim, car: Car, state: Dictionary, name: String) -> Dictionary:
	if kind == "driver":
		return _put_driver(key, sim, car, state, name)
	var info := RaceForecast.stop(sim, car.car_id)
	var tire: String = info["tire"]
	if kind == "rain" or (kind == "surface" and car.tire != Rules.Tire.WET):
		tire = "wet"
	elif kind == "plan":
		tire = info["booked"]["tire"]
		if not _suits(sim, car.pit_tire):
			tire = "steady" if car.pit_tire == Rules.Tire.WET else "wet"
	var back := places_words(info["places"])
	var pit := {"id": "pit", "title": "Pit %s" % ("this lap" if int(info["lap"]) == car.laps_done + 1 else "next lap"),
		"note": "Fresh %s tires. Back out %s if no one else stops" % [Rules.TIRE_WORDS[tire], back],
		"commands": [{"type": "pit", "car_id": car.car_id, "tire": tire, "crew": "careful"}]}
	var stay := {"id": "stay", "title": "Stay out", "note": "Hold %s for now" % ordinal(car.position), "commands": []}
	var text := ""
	var keep := false
	match kind:
		"surface":
			text = "It is too wet for these tires. I am sliding everywhere." if tire == "wet" \
				else "The track is drying and the wet tires are overheating."
			stay["note"] = "Hope it dries out soon" if tire == "wet" else "Safer if more rain comes"
		"rain":
			text = "It is raining, and the track is getting wetter."
			stay["note"] = "Quicker for now, if the rain passes"
		"safety_car":
			text = "The safety car is out. Everyone is slow, so a stop now costs much less time."
			stay["note"] = "Keep %s while others stop" % ordinal(car.position)
		"plan":
			text = "The plan says stop at the end of this lap."
			pit["title"] = "Stop as planned"
			if tire == info["booked"]["tire"]:
				pit["commands"] = []
			elif _suits(sim, car.tire) and not _worth_stopping(sim, car,
					sim.pit_loss * (RaceForecast.SAFETY_CAR_COST if sim.safety_car else 1.0), 1):
				# The tires on the car already suit the track, so a stop now only loses places.
				text = "The plan says stop now, but %s tires are wrong for this track. The ones I have are still good, so I would stay out." \
					% Rules.TIRE_WORDS[info["booked"]["tire"]]
				pit["title"] = "Stop for %s tires" % Rules.TIRE_WORDS[tire]
				stay["note"] = "Keep these tires. You choose when to stop"
				keep = true
			else:
				text = "The plan says stop now, but %s tires are wrong for this track. I would take %s ones." % [Rules.TIRE_WORDS[info["booked"]["tire"]], Rules.TIRE_WORDS[tire]]
				pit["title"] = "Stop for %s tires" % Rules.TIRE_WORDS[tire]
			stay["title"] = "Stay out longer"
			if not keep:
				stay["note"] = "You choose when to stop instead"
			stay["commands"] = [{"type": "cancel_pit", "car_id": car.car_id}]
		"tires":
			var spoke: bool = car.asked_tires == car.stops and car.said.get("kind", "") != "silent"
			text = ("%s's tires are finished now. Every lap on them costs more." if spoke \
				else "%s hasn't said a word, but those tires are finished.") % name
			stay["title"] = "Stay out and save"
			stay["note"] = "Drive gently and hold %s for now" % ordinal(car.position)
			stay["commands"] = [{"type": "pace", "car_id": car.car_id, "value": "save"}]
		"trouble":
			text = "Something is wrong with the car. It may not last if I keep pushing."
			pit = {"id": "save", "title": "Nurse it home", "note": "Slower, but more likely to finish",
				"commands": [{"type": "pace", "car_id": car.car_id, "value": "save"}]}
			stay = {"id": "stay", "title": "Keep racing", "note": "Hold the pace and hope", "commands": []}
		"fuel":
			text = "We are using too much fuel. At this pace I will have to slow down before the end."
			pit = {"id": "save", "title": "Save fuel now", "note": "A little slower on every lap",
				"commands": [{"type": "pace", "car_id": car.car_id, "value": "save"}]}
			stay = {"id": "stay", "title": "Keep this pace", "note": "Slow down later instead", "commands": []}
	return {"id": key, "car_id": car.car_id, "kind": kind, "lap": int(info["lap"]) if kind not in ["trouble", "fuel"] else car.laps_done + 1,
		"from": "Your engineer" if kind == "tires" else "%s on the radio" % name, "text": text, "options": [stay, pit] if keep else [pit, stay], "urgent": kind in URGENT}


## What a driver wants, as DriverRadio put it. They may be wrong, so their record comes with it.
static func _put_driver(key: String, sim: RaceSim, car: Car, state: Dictionary, name: String) -> Dictionary:
	var said := func(value: String) -> Dictionary: return {"type": "answer", "car_id": car.car_id, "value": value}
	var agree := {"id": "agree", "commands": [said.call("agree")]}
	var stay := {"id": "stay", "commands": [said.call("refuse")]}
	var text := ""
	var trust := record_words(name, sim.radio_record(car.car_id))
	match car.ask["kind"]:
		"tires":
			var info := RaceForecast.stop(sim, car.car_id)
			text = "These tires are nearly finished. I want to stop."
			agree["title"] = "Pit %s" % ("this lap" if int(info["lap"]) == car.laps_done + 1 else "next lap")
			agree["note"] = "Fresh %s tires. Back out %s if no one else stops" % [Rules.TIRE_WORDS[info["tire"]], places_words(info["places"])]
			agree["commands"][0].merge({"tire": info["tire"], "crew": "careful"})
			stay["title"] = "Stay out"
			stay["note"] = "Hold %s for now. Costs trust if they are right" % ordinal(car.position)
		"stay":
			text = "Don't bring me in yet. These tires are good for another lap."
			agree["title"] = "One more lap"
			agree["note"] = "Stop a lap later than planned"
			stay["title"] = "Stop now"
			stay["note"] = "Costs trust if they are right"
		"release":
			text = "I'm quicker than the car in front. Let me race."
			trust = trust_words(name, car)
			agree["title"] = "Let them race"
			agree["note"] = "Builds trust, but they may fight each other"
			stay["title"] = "Hold positions"
			stay["note"] = "Costs trust, and a driver who has little may race anyway"
		"swap":
			text = "Why should I give up this place? I earned it."
			trust = trust_words(name, car)
			agree["title"] = "Keep the place"
			agree["note"] = "Drops the order and builds trust"
			stay["title"] = "Insist"
			stay["note"] = "They will probably give in, but it costs trust"
	return {"id": key, "car_id": car.car_id, "kind": "driver", "lap": car.laps_done + 1, "from": "%s on the radio" % name,
		"text": text, "trust": trust, "options": [agree, stay], "urgent": false}


## A driver's radio record in words, such as "Okafor has been right 4 times out of 5."
static func record_words(name: String, record: Dictionary) -> String:
	var all := int(record["right"]) + int(record["wrong"])
	if all == 0:
		return "%s has no record on the radio yet." % name
	return "%s has been right %d %s out of %d." % [name, int(record["right"]), "time" if int(record["right"]) == 1 else "times", all]


static func trust_words(name: String, car: Car) -> String:
	var trust := car.trust + car.trust_change
	return "%s's trust in you is %s." % [name, "good" if trust >= 65.0 else ("fair" if trust >= 40.0 else "low")]


static func places_words(places: Dictionary) -> String:
	var low := int(places["low"])
	var high := int(places["high"])
	if low == high:
		return ordinal(low)
	return "%s %s %s" % [ordinal(low), "or" if high == low + 1 else "to", ordinal(high)]


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
