extends RefCounted
## Runs a car's qualifying for its team: every rival, and any player's car left to the engineer.
## It sees only what is true now. It never knows of coming rain, traffic or luck.
##
## The usual shape is a safe early lap, a second try, and the last attempt near the end, when the
## track is fastest. Attempts are kept back while the track is worse than on the car's best lap.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const SetupAdvice := preload("res://core/insight/setup_advice.gd")

## When each attempt starts, as shares of the time up to the last call.
const SLOTS: Array[Array] = [[0.03, 0.26], [0.36, 0.62], [0.70, 0.98]]
const WORSE_TRACK := 0.8  # percent of a lap
const LOOK_AGAIN_S := 15.0
const GAP_WAIT_S := 20.0  # longest wait for a gap in the traffic
const LEAVE_BY_S := 15.0  # this close to the last call nobody waits for a gap, or the attempt would be lost
const GAP_M := 130.0
const APART_S := 2.5  # cars never leave closer together than this, unless one has no time yet


## When a car means to go out next. Teams that gamble on the weather leave it later.
static func next_run(sim: QualifyingSim, i: int) -> float:
	var car := sim._cars[i]
	var run: int = car["runs"]
	if run >= sim.ATTEMPTS:
		return sim.duration
	var gamble := float((sim._fixed[i]["habits"] as Dictionary).get("rain_gamble", 0.5))
	var draw := clampf(Rolls.unit(sim.session_seed, Rolls.Stream.QUALI, i, 20 + run) * 0.8 + 0.2 * gamble, 0.0, 1.0)
	return maxf(car["ready_at"], lerpf(SLOTS[run][0], SLOTS[run][1], draw) * sim.last_call)


## Called each step while the car could go out.
static func think(sim: QualifyingSim, i: int) -> void:
	var car := sim._cars[i]
	var no_time: bool = car["laps"].is_empty()
	var last_chance: bool = sim.t > sim.last_call - sim.DT
	var hurry: bool = no_time and sim.rain > 0.03 and sim.wetness < 0.15
	if not (no_time and last_chance):
		if sim.t < car["go_at"] and not hurry:
			return
		if _just_sent(sim):
			return
		if not no_time and _track_loss(sim, sim.best_tire(), sim.wetness, sim.t) > _best_lap_loss(sim, car) + WORSE_TRACK:
			car["go_at"] = sim.t + LOOK_AGAIN_S
			return
		if sim.t < minf(car["go_at"] + GAP_WAIT_S, sim.last_call - LEAVE_BY_S) and _busy_exit(sim):
			return
	var tire := sim.best_tire()
	var advice := SetupAdvice.suggest(sim.track, sim.setup, i, sim.wetness, car["laps"].size())
	# The engineer only fills in what the player left open, so the car races as it qualified.
	var chosen: Dictionary = sim.setup["entries"][i] if sim._fixed[i]["is_player"] else {}
	# Later attempts have a time in the bank, so a bold team pushes.
	var bold: bool = Rolls.unit(sim.session_seed, Rolls.Stream.QUALI, i, 40 + int(car["runs"])) < sim._fixed[i]["aggression"]
	car["pace"] = Rules.Pace.ATTACK if not no_time and bold else Rules.Pace.STEADY
	sim.send(i, tire, best_laps(sim, i, tire, no_time), Rules.entry_setup(chosen, Rules.entry_setup(advice, Vector2i.ZERO)),
		"last_call" if last_chance else ("rain" if hurry and sim.t < car["go_at"] else "plan"))


## With a time already set and no laps left in this run, a spoiled lap is not worth finishing.
static func after_mistake(sim: QualifyingSim, i: int) -> void:
	var car := sim._cars[i]
	if car["best"] >= 0 and car["lap"] >= car["run_laps"] and car["mistake"] > 0.6:
		sim.cancel(i, "mistake")


## How many flying laps suit these tires here. A second lap is worth it where tires warm up slowly,
## and for a car with no time yet, in case something spoils the first.
static func best_laps(sim: QualifyingSim, i: int, tire: int, no_time: bool) -> int:
	if not sim.time_for_two():
		return 1
	return 2 if no_time or sim.run_loss(i, 2, 2, tire) < sim.run_loss(i, 1, 1, tire) else 1


static func _track_loss(sim: QualifyingSim, tire: int, wetness: float, when: float) -> float:
	return Rules.TIRE_FRESH[tire] + Rules.surface_loss(tire, wetness, sim.track.wet_grip) + sim.green_loss(when)


static func _best_lap_loss(sim: QualifyingSim, car: Dictionary) -> float:
	var best: Dictionary = car["laps"][car["best"]]
	return _track_loss(sim, Rules.tire_index(best["tire"]), best["wetness"], best["at"])


static func _just_sent(sim: QualifyingSim) -> bool:
	return sim._cars.any(func(car: Dictionary) -> bool: return car["sent_at"] >= 0.0 and sim.t - car["sent_at"] < APART_S)


static func _busy_exit(sim: QualifyingSim) -> bool:
	for other in sim._cars:
		if other["phase"] != sim.Phase.GARAGE and other["phase"] != sim.Phase.DONE:
			var gap := fposmod(other["dist"] - sim.track.pit_exit + GAP_M, sim.track.length)
			if gap < GAP_M * 2.0:
				return true
	return false
