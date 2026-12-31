class_name RaceSim
extends RefCounted
## A whole race, run in small fixed steps with no screen.
## The caller passes in time: call advance(delta) to play, advance(delta * 4) to speed up,
## and nothing at all to pause. The same setup and the same calls at the same times always
## give the same race.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")
const WeatherModel := preload("res://core/race/weather_model.gd")
const Car := preload("res://core/race/race_car.gd")
const Rivals := preload("res://core/race/race_rivals.gd")
const Radio := preload("res://core/race/driver_radio.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")
const TireForecast := preload("res://core/insight/tire_forecast.gd")
const SetupAdvice := preload("res://core/insight/setup_advice.gd")

const SAVE_VERSION := 2
const DT := 0.25
const LOSS_TICKS := 4  # slow-changing losses are worked out once a second
const THINK_TICKS := 20
const CHECKPOINTS := 8  # chances of a mistake or failure on each lap
const STATUS_NAMES: Array[String] = ["racing", "pit_lane", "pit_box", "out"]
const MAX_RACE_S := 7200.0

var setup: Dictionary
var track: RoadModel
var weather: WeatherModel
var cars: Array[Car] = []
var laps: int
var race_seed: int
var tick := 0
var t := 0.0
var rain := 0.0
var wetness := 0.0
var safety_car := false
var safety_car_since := 0.0
var flag_time := -1.0  # when the winner finished
var events: Array[Dictionary] = []
var lap_log: Array[Dictionary] = []
var pit_loss: float  # seconds a normal stop costs

var _by_id := {}
var _pending := 0.0
var _events_taken := 0
var _raining := false
var _wet_told := false
var _holds := {}  # team_id -> true while its cars must not pass each other
var _race_order: Array[int] = []
var _road_order: Array[int] = []
var _road_m: PackedFloat64Array
var _keys: PackedFloat64Array
var _tank: float
var _debris_time := -1.0
var _pit_road_time: float


# --- Starting ---------------------------------------------------------------------------------

static func create(race_setup: Dictionary) -> RaceSim:
	var sim := RaceSim.new()
	sim._prepare(race_setup.duplicate(true))
	sim._line_up()
	return sim


func _prepare(race_setup: Dictionary) -> void:
	setup = race_setup
	race_seed = int(setup["seed"])
	track = RoadModel.new(setup["track"])
	laps = int(setup.get("laps", track.laps))
	_tank = Rules.fuel_load(laps, track.fuel_use)
	var lane := track.pit_lane_loss()
	pit_loss = lane + Rules.stop_time(false, 50.0) + 1.5
	_pit_road_time = track.pit_length / track.pit_limit - lane
	var expected := track.lap_time * laps * 1.04
	weather = WeatherModel.create(race_seed, track.weather, expected, track.drying_rate)
	if Rolls.unit(race_seed, Rolls.Stream.DEBRIS) < track.safety_car_chance * 0.5:
		_debris_time = Rolls.between(race_seed, Rolls.Stream.DEBRIS, 0, 1, 0.15, 0.8) * expected
	var slots := {}
	for entry: Dictionary in setup["entries"]:
		var car := _make_car(entry, cars.size())
		if not slots.has(car.team_id):
			slots[car.team_id] = slots.size()
		car.team_slot = slots[car.team_id]
		for other in cars:
			if other.team_id == car.team_id:
				car.mate = other.index
				other.mate = car.index
		cars.append(car)
		_by_id[car.car_id] = car.index
	_road_m.resize(cars.size())
	_keys.resize(cars.size())


func _make_car(entry: Dictionary, index: int) -> Car:
	var car := Car.new()
	var driver: Dictionary = entry["driver"]
	var ratings: Dictionary = entry["car"]
	var crew: Dictionary = entry.get("crew", {})
	var habits: Dictionary = entry.get("habits", {})
	car.index = index
	car.car_id = str(entry["car_id"])
	car.team_id = str(entry["team_id"])
	car.driver_id = str(driver["id"])
	car.is_player = bool(entry.get("is_player", false))
	car.tire_care = float(driver.get("tire_care", 50))
	car.racecraft = float(driver.get("racecraft", 50))
	car.wet = float(driver.get("wet", 50))
	car.nerve = float(driver.get("nerve", 50))
	car.trust = float(driver.get("trust", 50))
	car.honesty = float(driver.get("honesty", 60))
	car.cooling = float(ratings.get("cooling", 50))
	car.reliability = float(ratings.get("reliability", 50))
	car.crew = float(crew.get("pit_crew", 50))
	car.engineer = float(crew.get("engineer", 50))
	car.engineer_trait = str(crew.get("engineer_trait", ""))
	car.tire_doubt = Doubt.of_entry(entry, "tires")
	car.chief_trait = str(crew.get("chief_trait", ""))
	car.rain_gamble = float(habits.get("rain_gamble", 0.5))
	car.early_pit = float(habits.get("early_pit", 0.5))
	car.aggression = float(habits.get("aggression", 0.5))
	car.team_orders = float(habits.get("team_orders", 0.5))
	car.style = str(entry.get("style", ""))
	var reads: Dictionary = entry.get("reads", {})
	car.read = float(reads.get("sure", 0.0))
	car.read_stop = float(reads.get("stop", 0.0))
	car.read_rain = float(reads.get("rain", 0.0))
	car.grid = int(entry.get("grid", 0))
	var chosen := Rules.entry_setup(entry, SetupAdvice.best_guess(track, setup, index, weather.start_wetness))
	car.gears = chosen.x
	car.aero = chosen.y
	car.rating_loss = Rules.rating_loss(float(driver.get("speed", 50)), float(ratings.get("power", 50)),
		float(ratings.get("grip", 50)), track.power_share, track.grip_share) \
		+ 0.3 * Rolls.bell(race_seed, Rolls.Stream.FORM, index)
	# Cornering grip looks after the tires. Short gears get away well at the start.
	car.wear_factor = Rules.care_factor(car.tire_care) * (1.0 + 0.015 * car.aero)
	car.launch = 1.0 + 0.1 * Rolls.bell(race_seed, Rolls.Stream.LAUNCH, index) + (car.nerve - 50.0) * 0.0008 \
		- 0.02 * car.gears
	return car


func _line_up() -> void:
	# Cars with a grid place take it; any others fill in behind, in the order listed.
	var order: Array[int] = []
	for car in cars:
		order.append(car.index)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ga := cars[a].grid if cars[a].grid > 0 else 1000 + a
		var gb := cars[b].grid if cars[b].grid > 0 else 1000 + b
		return ga < gb or (ga == gb and a < b))
	wetness = weather.start_wetness
	rain = weather.rain_at(0.0)
	_raining = rain > 0.03
	_wet_told = wetness > 0.25
	_race_order = order
	_road_order = order.duplicate()
	for place in order.size():
		var car := cars[order[place]]
		var entry: Dictionary = setup["entries"][car.index]
		car.grid = place + 1
		car.position = place + 1
		car.dist = -(track.grid_first + place * track.grid_gap)
		car.from_dist = car.dist
		car.lateral = 0.45 if place % 2 == 0 else -0.45
		car.from_lateral = car.lateral
		car.fuel = _tank
		for stop: Dictionary in entry.get("plan", []):
			car.plan.append({"lap": int(stop["lap"]), "tire": str(stop["tire"]), "quick": bool(stop.get("quick", false))})
		car.follow_plan = not car.plan.is_empty()
		car.tire = Rules.tire_index(str(entry.get("start_tire", "")))
		if car.tire < 0:
			car.tire = Rivals.start_tire(self, car)
		_refresh_losses(car)
	_log("race_start", -1, -1, "", {"rain": rain, "wetness": wetness})
	for car in cars:
		_queue_planned_stop(car)


# --- Playing ----------------------------------------------------------------------------------

## Plays on. After the finish the cars keep driving their slow-down lap, but nothing counts any more.
func advance(seconds: float) -> void:
	_pending += maxf(0.0, seconds)
	while _pending >= DT:
		_pending -= DT
		_step()


func run_to_end() -> void:
	while not is_finished():
		_step()
	_pending = 0.0


func is_finished() -> bool:
	if flag_time < 0.0:
		return false
	for car in cars:
		if not car.done and car.status != Car.Status.OUT:
			return false
	return true


## Carries out a call from the pit wall. Returns false if it makes no sense right now.
func command(call_: Dictionary) -> bool:
	var index: int = _by_id.get(str(call_.get("car_id", "")), -1)
	if index < 0:
		return false
	var car := cars[index]
	if car.done or car.status == Car.Status.OUT:
		return false
	var value := str(call_.get("value", ""))
	match str(call_.get("type", "")):
		"pace":
			var pace := Rules.PACES.find(value)
			if pace < 0:
				return false
			car.pace = pace
			_refresh_losses(car)
		"pit":
			var tire := Rules.tire_index(str(call_.get("tire", "")))
			if tire < 0 or not _can_still_pit(car):
				return false
			car.pit_tire = tire
			car.pit_quick = str(call_.get("crew", "careful")) == "quick"
			car.pit_planned = false
			Radio.on_pit_call(car, true)
		"cancel_pit":
			if car.pit_tire < 0 or car.status != Car.Status.RACING:
				return false
			car.pit_tire = -1
			Radio.on_pit_call(car, false)
		"answer":
			if not Radio.answer(self, car, call_):
				return false
		"order":
			if car.mate < 0 or not _give_order(car, value):
				return false
		_:
			return false
	_log("call", index, -1, str(call_["type"]), call_.duplicate())
	return true


func _can_still_pit(car: Car) -> bool:
	if car.status != Car.Status.RACING:
		return false
	return _next_pit_entry(car) < (laps - 1) * track.length + track.pit_entry - 1.0 \
		and _next_pit_entry(car) < laps * track.length


func _next_pit_entry(car: Car) -> float:
	var ahead := fposmod(track.pit_entry - car.dist, track.length)
	return car.dist + ahead


## Metres to the pit entry for a car about to stop, or INF for one that is not.
func _to_pit_entry(car: Car) -> float:
	if car.pit_tire < 0 or car.done or car.dist < 0.0 or not _can_still_pit(car):
		return INF
	return _next_pit_entry(car) - car.dist


func _give_order(car: Car, value: String) -> bool:
	var mate := cars[car.mate]
	match value:
		"none":
			_holds.erase(car.team_id)
			car.yield_to = -1
			mate.yield_to = -1
		"hold":
			_holds[car.team_id] = true
			for pair: Array in [[car, mate], [mate, car]]:
				if pair[0].passing == pair[1].index:
					pair[0].passing = -1
			car.order_counted = false
			mate.order_counted = false
			car.yield_to = -1
			mate.yield_to = -1
		"let_by":
			if mate.done or mate.status == Car.Status.OUT or mate.dist > car.dist:
				return false
			_holds.erase(car.team_id)
			var obeys := 0.4 + 0.0065 * car.trust
			if Rolls.unit(race_seed, Rolls.Stream.ORDERS, car.index, car.laps_done) < obeys:
				_yield(car)
			else:
				_log("order_refused", car.index, mate.index, "trust", {"trust": car.trust})
				Radio.set_aside(car)
				Radio.ask(self, car, "swap", mate.index)
		_:
			return false
	return true


## The car starts letting its teammate past.
func _yield(car: Car) -> void:
	car.yield_to = car.mate
	car.yield_until = t + track.lap_time * 2.5


# --- One step ---------------------------------------------------------------------------------

func _step() -> void:
	tick += 1
	t = tick * DT
	_update_weather()
	if _debris_time >= 0.0 and t >= _debris_time:
		_debris_time = -1.0
		_call_safety_car("debris", -1)
	if tick % LOSS_TICKS == 0:
		for car in cars:
			if car.status == Car.Status.RACING and not car.done:
				_refresh_losses(car)
				_count_second(car)
	for car in cars:
		if not car.done and car.status == Car.Status.RACING and (tick + car.index * 3) % THINK_TICKS == 0:
			if car.is_player:
				Radio.think(self, car)
			else:
				Rivals.think(self, car)
	_sort_road()
	for car in cars:
		car.from_dist = car.dist
		car.from_speed = car.speed
		car.from_lateral = car.lateral
	for place in _road_order.size():
		var car := cars[_road_order[place]]
		if car.status == Car.Status.RACING:
			_choose_speed(car, place)
	var driven: Array[Car] = []
	for car in cars:
		match car.status:
			Car.Status.RACING:
				if _drive(car):
					driven.append(car)
			Car.Status.PIT_LANE, Car.Status.PIT_BOX:
				_drive_pit_lane(car)
			Car.Status.OUT:
				car.lateral = move_toward(car.lateral, 1.0, 0.15)
	# Only once every car has moved: a car goes about 20 m in a step, which would look like a lead.
	for car in driven:
		if car.status == Car.Status.RACING:
			_try_passing(car, car.from_dist, car.dist)
	_sort_race()
	if t > MAX_RACE_S:  # cannot happen in a normal race; stops a broken setup from hanging the game
		flag_time = t if flag_time < 0.0 else flag_time
		for car in cars:
			if not car.done and car.status != Car.Status.OUT:
				_finish(car, t)


func _update_weather() -> void:
	rain = weather.rain_at(t)
	wetness = weather.next_wetness(wetness, rain, DT)
	if (rain > 0.03) != _raining:
		_raining = not _raining
		_log("rain_start" if _raining else "rain_stop", -1, -1, "", {"wetness": snappedf(wetness, 0.01)})
	if not _wet_told and wetness > 0.3:
		_wet_told = true
		_log("track_wet")
	elif _wet_told and wetness < 0.2:
		_wet_told = false
		_log("track_dry")


## Works out how far off the pace a car is, and why.
func _refresh_losses(car: Car) -> void:
	var l := car.losses
	var warm := maxf(0.0, 1.0 - car.tire_m / (track.length * 0.6)) if car.stops > 0 else 0.0
	# On a track that gains grip as it is used, sprint tires cannot show their full speed early on.
	var dusty := maxf(0.0, track.evolution - 1.0) * (1.0 - clampf(car.dist / (laps * track.length), 0.0, 1.0))
	l[Rules.Loss.TIRES] = Rules.tire_loss(car.tire, car.wear) + 1.3 * track.tire_warmup * warm \
		- Rules.TIRE_FRESH[car.tire] * minf(0.6, 0.6 * dusty)
	l[Rules.Loss.SURFACE] = Rules.surface_loss(car.tire, wetness, track.wet_grip) \
		- (car.wet - 50.0) * Rules.WET_PER_POINT * wetness
	l[Rules.Loss.PACE] = Rules.PACE_LOSS[car.pace]
	l[Rules.Loss.FUEL] = Rules.FUEL_WEIGHT * track.fuel_use * car.fuel / _tank \
		+ (Rules.FUEL_SHORT_LOSS if car.fuel_short else 0.0)
	l[Rules.Loss.TROUBLE] = Rules.TROUBLE_LOSS if car.trouble else 0.0
	l[Rules.Loss.SETUP] = Rules.setup_loss(car.gears, car.aero, track.gear_need, track.power_share, wetness)
	var noise := 0.35 * (1.4 - car.nerve * 0.008) * Rolls.bell(race_seed, Rolls.Stream.LAP_NOISE, car.index, car.laps_done)
	var total := car.rating_loss + noise
	for cause: int in [Rules.Loss.TIRES, Rules.Loss.SURFACE, Rules.Loss.PACE, Rules.Loss.FUEL, Rules.Loss.TROUBLE, Rules.Loss.SETUP]:
		total += l[cause]
	car.base_loss = total


## Adds the last second's losses to the lap's tally, and warms or cools the engine.
func _count_second(car: Car) -> void:
	for cause: int in [Rules.Loss.TIRES, Rules.Loss.SURFACE, Rules.Loss.PACE, Rules.Loss.FUEL, Rules.Loss.TROUBLE, Rules.Loss.SETUP]:
		car.lap_lost[cause] += car.losses[cause] * 0.01 * DT * LOSS_TICKS
	# Engine heat drifts toward a level set by how hard and how close the car is running.
	var close := 0.18 * track.dirty_air if car.gap_m < car.speed * 1.0 else 0.0
	var aim := 0.45 + 0.35 * (track.cooling - 1.0) + 0.012 * (track.air_temp - 22.0) - (car.cooling - 50.0) * 0.004 \
		+ close + 0.12 * (car.pace - 1)
	car.heat = clampf(car.heat + (aim - car.heat) * 0.04, 0.0, 1.0)


func _choose_speed(car: Car, place: int) -> void:
	var road := track.speed_at(car.dist + car.speed * DT)
	var free := road / (1.0 + car.base_loss * 0.01)
	if safety_car:
		free *= 0.55 if car.index == _leader() else 0.88
	elif car.done:
		free *= 0.7
	if car.delay > 0.0:
		car.delay = maxf(0.0, car.delay - DT * 0.5)
		free *= 0.5
		car.lap_lost[Rules.Loss.MISTAKE] += DT * 0.5
	if car.yield_to >= 0:
		var mate := cars[car.yield_to]
		if t > car.yield_until or mate.done or mate.status == Car.Status.OUT or mate.dist > car.dist + 20.0:
			car.yield_to = -1
		elif _gap(car, mate) < 4.0:
			free *= 0.955
	if car.yield_time > 0.0:
		car.yield_time -= DT
		free *= 0.985
	var wanted := free
	var side := 0.0
	var ahead := _car_ahead(car, place)
	if ahead != null:
		var gap := fposmod(ahead.dist - car.dist, track.length)
		car.gap_m = gap
		if car.passing == ahead.index:
			wanted *= 1.07
			side = 0.55 if car.index % 2 == 0 else -0.55
		else:
			var close := car.speed * 1.2
			if gap < close and not safety_car:
				wanted *= 1.0 - 0.006 * track.dirty_air * (1.0 - gap / close)
			var room := 6.0 + car.speed * 0.26
			var limit := ahead.speed + (gap - room) / 1.2
			if limit < wanted:
				wanted = maxf(0.0, limit)
				car.held_time += DT
			else:
				car.held_time = maxf(0.0, car.held_time - DT)
	else:
		car.gap_m = 1.0e6
	if free > 1.0 and car.speed > 1.0:
		var lost := (1.0 - minf(1.0, wanted / free)) * DT
		car.lap_lost[Rules.Loss.SAFETY_CAR if safety_car else Rules.Loss.TRAFFIC] += lost
	if safety_car:
		car.lap_lost[Rules.Loss.SAFETY_CAR] += (0.45 if car.index == _leader() else 0.12) * DT
	var pull := 27.0 * car.launch * (1.0 - pow(car.speed / 104.0, 2.0))
	var to_entry := _to_pit_entry(car)
	if to_entry < 200.0:
		# Brake for the pit lane, on its side of the road.
		wanted = minf(wanted, sqrt(track.pit_limit * track.pit_limit + 2.0 * 36.0 * maxf(0.0, to_entry - car.speed * DT)))
		if to_entry < 100.0:
			side = 0.7 * track.pit_side
	car.speed = clampf(wanted, maxf(0.0, car.from_speed - 65.0 * DT), car.from_speed + pull * DT)
	if t < 0.5 * (2.0 - car.launch):
		car.speed = 0.0
	if t > 6.0 or side != 0.0:
		car.lateral = move_toward(car.lateral, side, 0.12)


## The nearest car on the road ahead that this one has to deal with.
func _car_ahead(car: Car, place: int) -> Car:
	var n := _road_order.size()
	for step in range(1, mini(5, n)):
		var other := cars[_road_order[posmod(place - step, n)]]
		if other.status != Car.Status.RACING or other.passing == car.index:
			continue
		if car.passing == other.index:
			return other
		if not safety_car:
			if other.done and not car.done:
				continue
			if other.delay > 0.6 or _to_pit_entry(other) < 100.0:
				continue
			# Cars being lapped move aside.
			if car.dist - other.dist > track.length * 0.5:
				continue
		return other
	return null


## Moves a car on. True if it is still racing afterwards.
func _drive(car: Car) -> bool:
	var before := car.dist
	var moved := (car.from_speed + car.speed) * 0.5 * DT
	var after := before + moved
	if car.pit_tire >= 0 and not car.done and before >= 0.0:
		var entry := _next_pit_entry(car)
		if entry <= after and entry < (laps - 1) * track.length + track.pit_entry - 1.0:
			_enter_pits(car, entry, DT * (1.0 - (entry - before) / maxf(0.001, moved)))
			return false
	car.dist = after
	if car.done:
		return false
	_use_up(car, moved)
	if floori(after / track.length) > floori(before / track.length) and after >= track.length:
		_cross_line(car, before, after)
		if car.done:
			return false
	var checkpoint := floori(after / track.length * CHECKPOINTS)
	if checkpoint > car.checkpoint and after > 0.0:
		car.checkpoint = checkpoint
		_test_luck(car)
		if car.status == Car.Status.OUT:
			return false
	return true


func _use_up(car: Car, moved: float) -> void:
	var gentle := 0.35 if safety_car else 1.0
	var close := 1.0 + 0.12 * track.dirty_air if car.gap_m < car.speed * 0.9 else 1.0
	car.wear += moved * Rules.wear_per_m(car.tire, track.tire_wear, track.race_m) * car.wear_factor \
		* Rules.PACE_WEAR[car.pace] * Rules.surface_wear(car.tire, wetness) * close * gentle
	car.tire_m += moved
	if car.wear > 0.8 and not car.worn_told:
		car.worn_told = true
		_log("tires_worn", car.index, -1, "", {"wear": snappedf(car.wear, 0.01), "tire": Rules.TIRES[car.tire]})
	var burn := Rules.FUEL_SHORT_BURN if car.fuel_short else Rules.PACE_FUEL[car.pace]
	if safety_car:
		burn *= 0.6
	elif car.gap_m < car.speed * 0.8:
		burn *= 1.0 - 0.1 * track.power_share  # the car in front punches a hole in the air
	car.fuel = maxf(0.0, car.fuel - moved / track.length * burn)
	var needed := (laps * track.length - car.dist) / track.length
	# The driver starts coasting when only that will reach the flag.
	if not car.fuel_short and car.fuel < needed * 0.87:
		car.fuel_short = true
		_log("fuel_short", car.index, -1, "pace")
	elif car.fuel_short and car.fuel > needed * 0.92:
		car.fuel_short = false


func _cross_line(car: Car, before: float, after: float) -> void:
	var line := floorf(after / track.length) * track.length
	var when := t - DT * (after - line) / maxf(0.001, after - before)
	car.laps_done += 1
	var on_old := car.old_tire >= 0
	if not on_old:
		car.tire_age += 1
	car.last_lap = when - car.lap_started
	car.lap_started = when
	if car.best_lap <= 0.0 or car.last_lap < car.best_lap:
		car.best_lap = car.last_lap
	var lost := {}
	for cause in Rules.LOSS_NAMES.size():
		if absf(car.lap_lost[cause]) >= 0.01:
			lost[Rules.LOSS_NAMES[cause]] = snappedf(car.lap_lost[cause], 0.01)
		car.lap_lost[cause] = 0.0
	lap_log.append({
		"car_id": car.car_id, "lap": car.laps_done, "t": when, "time": car.last_lap, "position": car.position,
		"tire": Rules.TIRES[car.old_tire if on_old else car.tire], "tire_age": car.old_age if on_old else car.tire_age,
		"wear": snappedf(car.old_wear if on_old else car.wear, 0.001),
		"pace": Rules.PACES[car.pace], "fuel": snappedf(car.fuel, 0.01),
		"wetness": snappedf(wetness, 0.01), "lost": lost,
	})
	car.old_tire = -1
	if safety_car and car.index == _leader() and t - safety_car_since > 50.0:
		safety_car = false
		_log("safety_car_in")
	if car.laps_done >= laps or flag_time >= 0.0:
		_finish(car, when)
		return
	if car.status == Car.Status.RACING:
		_queue_planned_stop(car)
		if car.is_player:
			Radio.think(self, car)  # so a driver objects to a planned stop as it comes up


## Lines up the stop planned for the lap that is starting, if there is one.
func _queue_planned_stop(car: Car) -> void:
	if not car.follow_plan or car.pit_tire >= 0 or not _can_still_pit(car):
		return
	for stop in car.plan:
		if stop["lap"] == car.laps_done + 1 and not (car.stops > 0 and _last_pit_lap(car) == stop["lap"]):
			car.pit_tire = Rules.tire_index(stop["tire"], Rules.Tire.STEADY)
			car.pit_quick = stop.get("quick", false)
			car.pit_planned = true
			_log("pit_planned", car.index, -1, "plan", {"tire": stop["tire"]})


func _last_pit_lap(car: Car) -> int:
	return floori(car.pit_from / track.length) + 1


## A stop the player called takes the place of one planned for the next lap or two, or for before
## the new tires are half worn: stopping again so soon only loses places.
func _drop_replaced_stops(car: Car) -> void:
	var made := _last_pit_lap(car)
	# A planned stop the player only changed the details of is still the planned one.
	if car.pit_planned or car.plan.any(func(stop: Dictionary) -> bool: return int(stop["lap"]) == made):
		return
	var kept: Array[Dictionary] = []
	for stop in car.plan:
		if stop["lap"] > made and _replaces(car, car.tire, made, stop):
			_log("plan_dropped", car.index, -1, "call", stop.duplicate())
		else:
			kept.append(stop)
	car.plan = kept


## True if stopping on lap `made` for `tire` makes a stop planned for later pointless.
func _replaces(car: Car, tire: int, made: int, stop: Dictionary) -> bool:
	var after := int(stop["lap"]) - made
	if after <= 2:
		return true
	# A change between wet and dry tires is about the weather, not wear.
	if (Rules.tire_index(stop["tire"]) == Rules.Tire.WET) != (tire == Rules.Tire.WET):
		return false
	var per_lap := Rules.wear_per_m(tire, track.tire_wear, track.race_m) * track.length * car.wear_factor
	return after <= roundi(0.5 / per_lap)


func _finish(car: Car, when: float) -> void:
	if flag_time < 0.0:
		flag_time = when
	car.done = true
	car.finish_time = when
	_end_pass(car)
	Radio.settle(self, car)
	_log("finish", car.index)


func _test_luck(car: Car) -> void:
	if safety_car:
		return
	var n := car.checkpoint
	var s := Rolls.Stream
	var worn := 1.0 + 2.5 * clampf((car.wear - 0.8) / 0.3, 0.0, 1.0)
	var slippery := 1.0 + wetness * (2.2 - car.wet * 0.016)
	if car.tire != Rules.Tire.WET:
		slippery += 4.0 * maxf(0.0, wetness - 0.15)
	var pressed := 1.0
	var behind := _behind(car)
	if behind != null and _gap(car, behind) < 0.8:
		pressed = 1.5 - car.nerve * 0.005
	var chance := Rules.MISTAKE_PER_LAP / CHECKPOINTS * Rules.PACE_MISTAKES[car.pace] * worn * slippery * pressed \
		* (1.6 - car.nerve * 0.012)
	if car.delay <= 0.0 and Rolls.unit(race_seed, s.MISTAKE, car.index, n) < chance:
		var why := "pace" if car.pace == Rules.Pace.ATTACK else "driver"
		if worn > 1.5:
			why = "worn_tires"
		elif slippery > 1.8:
			why = "wet_track"
		elif pressed > 1.1:
			why = "pressure"
		var size := Rolls.unit(race_seed, s.MISTAKE_SIZE, car.index, n)
		if size > 0.94:
			_retire(car, "crash", why)
			return
		_slip(car, lerpf(0.4, 1.3, size / 0.7) if size < 0.7 else lerpf(2.0, 4.5, (size - 0.7) / 0.24), why)
	var stress := Rules.PACE_STRESS[car.pace] * (1.0 + 6.0 * maxf(0.0, car.heat - 0.65))
	if car.trouble:
		stress *= 2.0 if car.pace == Rules.Pace.SAVE else 7.0
	var fail := Rules.FAILURE_PER_LAP / CHECKPOINTS * track.reliability * stress * pow(2.0, (50.0 - car.reliability) / 22.0)
	if Rolls.unit(race_seed, s.FAILURE, car.index, n) < fail:
		var cause := "heat" if car.heat > 0.7 else "wear_and_tear"
		if car.trouble or Rolls.unit(race_seed, s.FAILURE_KIND, car.index, n) < 0.4:
			_retire(car, "mechanical", cause)
		else:
			car.trouble = true
			_log("trouble", car.index, -1, cause)


func _slip(car: Car, seconds: float, why: String, other: int = -1) -> void:
	car.delay += seconds
	_end_pass(car)
	if seconds > 1.9:
		car.wear += 0.05
	_log("mistake", car.index, other, why, {"seconds": snappedf(seconds, 0.1)})


func _retire(car: Car, cause: String, why: String) -> void:
	car.status = Car.Status.OUT
	car.dnf_cause = cause
	car.finish_time = t
	car.speed = 0.0
	car.passing = -1
	car.pit_tire = -1
	Radio.settle(self, car)
	_log("retired", car.index, -1, why, {"cause": cause})
	var chance := track.safety_car_chance * (1.6 if cause == "crash" else 0.4)
	if Rolls.unit(race_seed, Rolls.Stream.SAFETY_CAR, car.index) < chance:
		_call_safety_car(cause, car.index)


func _call_safety_car(why: String, index: int) -> void:
	# Too late to restart, too early to matter, or already out.
	if safety_car or flag_time >= 0.0 or t < track.lap_time * 0.5 or cars[_leader()].laps_done >= laps - 2:
		return
	safety_car = true
	safety_car_since = t
	for car in cars:
		_end_pass(car)
	_log("safety_car_out", index, -1, why)


# --- Passing ----------------------------------------------------------------------------------

func _try_passing(car: Car, before: float, after: float) -> void:
	if safety_car or car.delay > 0.0:
		return
	if car.passing >= 0:
		_continue_pass(car)
		return
	var slipped := _slipped_ahead(car)
	if slipped != null:
		_begin_pass(car, slipped, "mistake")
		return
	if car.gap_m > car.speed * 0.8 + 6.0 or after <= 0.0:
		return
	var place := _road_order.find(car.index)
	var target := _car_ahead(car, place)
	if target == null or target.passing >= 0 or target.done:
		return
	var same_team := target.team_id == car.team_id
	if target.yield_to == car.index:
		_begin_pass(car, target)
		return
	var edge := target.base_loss - car.base_loss
	var zone := track.zone_entered(before, after)
	if zone < 0:
		# A much faster car, such as one on the right tires in the rain, needs no passing zone.
		if edge > 4.0 and car.held_time > 1.5 and not (same_team and _holds.has(car.team_id)):
			_begin_pass(car, target)
		return
	if same_team and _holds.has(car.team_id):
		if edge > 0.3 and not car.order_counted:
			car.order_counted = true
			car.orders_against += 1
			_log("order_held", car.index, target.index, "order")
			if car.ask.is_empty():
				Radio.ask(self, car, "release", target.index)
		return
	var push := edge * 0.9 + (car.racecraft - target.racecraft) * 0.014 + (car.aero - target.aero) * 0.12 \
		+ (car.gears - target.gears) * 0.03 \
		+ (car.aggression - 0.5) * 0.3
	var chance := track.zone_ease[zone] / (1.0 + exp(-(push - 1.0) / 0.55))
	var n := car.laps_done * 16 + zone
	if Rolls.unit(race_seed, Rolls.Stream.OVERTAKE, car.index, n) < minf(chance, 0.95):
		_begin_pass(car, target)
	elif Rolls.unit(race_seed, Rolls.Stream.CONTACT, car.index, n) < 0.004 + 0.008 * car.aggression * (1.5 - car.racecraft * 0.01):
		_slip(car, 2.0, "contact", target.index)
		_slip(target, 1.2, "contact", car.index)


func _begin_pass(car: Car, target: Car, why: String = "") -> void:
	car.passing = target.index
	car.pass_time = 0.0
	car.pass_why = why


## Stops passing. If the car did get ahead, that counts as an overtake.
func _end_pass(car: Car) -> void:
	if car.passing < 0:
		return
	var target := cars[car.passing]
	car.passing = -1
	var lead := _moved_to(car) - _moved_to(target)
	if target.status != Car.Status.RACING or lead <= 0.0 or lead > track.length * 0.5:
		return
	var why := car.pass_why
	if target.yield_to == car.index:
		target.yield_to = -1
		target.orders_against += int(target.is_player)  # trust in the player is all this is for
		why = "order"
	_log("overtake", car.index, target.index, why if why != "" else _why_faster(car, target))


## Where a car is at the end of this step, even if its turn to move has not come yet.
func _moved_to(car: Car) -> float:
	return car.dist if car.dist != car.from_dist else car.dist + (car.from_speed + car.speed) * 0.5 * DT


## A car recovering from a mistake can be driven straight past, by a teammate under a hold order too.
func _slipped_ahead(car: Car) -> Car:
	for other in cars:
		if other.delay > 0.6 and other != car and other.status == Car.Status.RACING and not other.done:
			var gap := other.dist - car.dist
			if gap > 0.0 and gap < car.speed + 6.0:
				return other
	return null


func _continue_pass(car: Car) -> void:
	var target := cars[car.passing]
	car.pass_time += DT
	target.yield_time = DT * 1.5
	var lead := fposmod(car.dist - target.dist + track.length * 0.5, track.length) - track.length * 0.5
	if target.status != Car.Status.RACING or lead > 9.0 or car.pass_time > 9.0:
		_end_pass(car)


## The biggest reason one car is quicker than another right now.
func _why_faster(car: Car, other: Car) -> String:
	if other.delay > 0.0:
		return "mistake"
	var best := (other.rating_loss - car.rating_loss) * 0.6
	var why := "car_and_driver"
	for cause: int in [Rules.Loss.TIRES, Rules.Loss.SURFACE, Rules.Loss.PACE, Rules.Loss.FUEL, Rules.Loss.TROUBLE]:
		var edge := other.losses[cause] - car.losses[cause]
		if edge > best:
			best = edge
			why = Rules.LOSS_NAMES[cause]
	return why if best > 0.15 else "racecraft"


# --- Pit lane ---------------------------------------------------------------------------------

func _enter_pits(car: Car, entry: float, time_left: float) -> void:
	_use_up(car, entry - car.dist)
	car.status = Car.Status.PIT_LANE
	car.pit_from = entry
	car.pit_m = track.pit_limit * time_left
	car.dist = entry + car.pit_m / track.pit_length * track.pit_track_m
	car.pit_wait = -1.0
	car.pit_time_in = t
	car.speed = track.pit_limit
	_end_pass(car)
	car.held_time = 0.0
	car.ask = {}
	_log("pit_in", car.index, -1, "plan" if car.pit_planned else "call", {"tire": Rules.TIRES[car.tire],
		"wear": snappedf(car.wear, 0.01), "used": snappedf(life_used(car), 0.01), "position": car.position})


func _drive_pit_lane(car: Car) -> void:
	if car.status == Car.Status.PIT_BOX:
		car.speed = 0.0
		car.pit_wait -= DT
		if car.pit_wait <= 0.0:
			car.status = Car.Status.PIT_LANE
			car.pit_wait = 0.0
			if floori(car.dist / track.length) == floori(car.pit_from / track.length):
				# The lap is not over yet, and it was driven on the old set.
				car.old_tire = car.tire
				car.old_wear = car.wear
				car.old_age = car.tire_age + 1
			Radio.settle(self, car)
			car.tire = car.pit_tire
			car.pit_tire = -1
			car.wear = 0.0
			car.tire_age = 0
			car.tire_m = 0.0
			car.worn_told = false
			car.stops += 1
		return
	var box := minf(track.box_first + car.team_slot * track.box_gap, track.pit_length - 15.0)
	var to_box := INF
	if car.pit_tire >= 0:
		var mate := cars[car.mate] if car.mate >= 0 else null
		var busy := mate != null and (mate.status == Car.Status.PIT_BOX
			or (mate.status == Car.Status.PIT_LANE and mate.pit_tire >= 0 and _pit_queue_before(mate, car)))
		to_box = box - car.pit_m - (8.0 if busy else 0.0)
		if to_box <= 0.05:
			car.speed = 0.0
			if not busy:
				_start_stop(car)
			return
	var wanted := minf(track.pit_limit, sqrt(2.0 * 9.0 * maxf(0.0, to_box)) + 0.5)
	car.speed = minf(wanted, car.speed + 7.0 * DT)
	var moved := minf(car.speed * DT, to_box)
	car.lateral = move_toward(car.lateral, 0.0, 0.1)
	var before := car.dist
	car.pit_m += moved
	if car.pit_m >= track.pit_length:
		car.dist = car.pit_from + track.pit_track_m + car.pit_m - track.pit_length
		car.status = Car.Status.RACING
		car.checkpoint = floori(car.dist / track.length * CHECKPOINTS)
		car.lap_lost[Rules.Loss.PIT] += t - car.pit_time_in - _pit_road_time
	else:
		car.dist = car.pit_from + car.pit_m / track.pit_length * track.pit_track_m
	if not car.done and floori(car.dist / track.length) > floori(before / track.length):
		_cross_line(car, before, car.dist)
	if car.status == Car.Status.RACING:
		_sort_race()
		_log("pit_out", car.index, -1, "",
			{"tire": Rules.TIRES[car.tire], "position": car.position, "lane_time": snappedf(t - car.pit_time_in, 0.1)})
		if not car.done:
			_drop_replaced_stops(car)
			_queue_planned_stop(car)


## True if `first` is ahead of `second` in the queue for their shared box.
func _pit_queue_before(first: Car, second: Car) -> bool:
	return first.pit_m > second.pit_m or (first.pit_m == second.pit_m and first.index < second.index)


func _start_stop(car: Car) -> void:
	var s := Rolls.Stream
	var seconds := Rules.stop_time(car.pit_quick, car.crew) - (0.3 if car.chief_trait == "fast_hands" else 0.0) \
		+ 0.3 * Rolls.bell(race_seed, s.PIT_TIME, car.index, car.stops)
	var risk := Rules.stop_error_chance(car.pit_quick, car.crew) * (0.55 if car.chief_trait == "steady_hands" else 1.0)
	var error := Rolls.unit(race_seed, s.PIT_ERROR, car.index, car.stops * 2) < risk
	if error:
		seconds += Rolls.between(race_seed, s.PIT_ERROR, car.index, car.stops * 2 + 1, 2.5, 6.0)
	car.pit_wait = seconds
	car.status = Car.Status.PIT_BOX
	_log("pit_stop", car.index, -1, "crew_error" if error else "",
		{"seconds": snappedf(seconds, 0.1), "crew": "quick" if car.pit_quick else "careful", "tire": Rules.TIRES[car.pit_tire]})


# --- Order and gaps ---------------------------------------------------------------------------

func _leader() -> int:
	return _race_order[0]


## Seconds between two cars, positive when `first` is ahead.
func _gap(first: Car, second: Car) -> float:
	return track.clock_at(first.dist) - track.clock_at(second.dist)


func _behind(car: Car) -> Car:
	if car.position >= cars.size():
		return null
	var other := cars[_race_order[car.position]]
	return other if other.status == Car.Status.RACING else null


func _in_front(car: Car) -> Car:
	return cars[_race_order[car.position - 2]] if car.position > 1 else null


func _sort_race() -> void:
	for car in cars:
		var key := car.dist
		if car.done:
			key = car.laps_done * track.length + (MAX_RACE_S * 2.0 - car.finish_time) * 1.0e-5  # earlier finishers first
		elif car.status == Car.Status.OUT:
			key -= 1.0e7
		_keys[car.index] = key
	_sort_down(_race_order, _keys)
	for place in _race_order.size():
		cars[_race_order[place]].position = place + 1


## Road order, furthest round the lap first, whatever lap each car is on.
func _sort_road() -> void:
	for car in cars:
		_road_m[car.index] = fposmod(car.dist, track.length)
	_sort_down(_road_order, _road_m)


## Insertion sort: the lists are nearly in order already. Ties go to the lower index, so the
## result never depends on the order before.
static func _sort_down(order: Array[int], keys: PackedFloat64Array) -> void:
	for i in range(1, order.size()):
		var item := order[i]
		var key := keys[item]
		var j := i - 1
		while j >= 0 and (keys[order[j]] < key or (keys[order[j]] == key and order[j] > item)):
			order[j + 1] = order[j]
			j -= 1
		order[j + 1] = item


func _log(type: String, index: int = -1, other: int = -1, reason: String = "", data: Dictionary = {}) -> void:
	if is_finished() and type != "finish":
		return  # the race is over; its record is closed
	var event := {"t": t, "lap": 1, "type": type, "car_id": ""}
	if index >= 0:
		event["car_id"] = cars[index].car_id
		event["lap"] = mini(cars[index].laps_done + 1, laps)
	elif not _race_order.is_empty():
		event["lap"] = mini(cars[_leader()].laps_done + 1, laps)
	if other >= 0:
		event["other_id"] = cars[other].car_id
	if reason != "":
		event["reason"] = reason
	if not data.is_empty():
		event["data"] = data
	events.append(event)


# --- What the screens see ---------------------------------------------------------------------

## Everything the live view draws, smooth at any moment between steps.
func state() -> Dictionary:
	var part := clampf(_pending / DT, 0.0, 1.0)
	var list: Array[Dictionary] = []
	var lead := cars[_leader()]
	var now := maxf(0.0, t - DT + part * DT) if tick > 0 else 0.0
	# Once the winner is home, gaps run from the moment it crossed the line, not from its slow-down lap.
	var lead_clock := track.clock_at(_smooth_dist(lead, part))
	if lead.done:
		lead_clock = laps * track.lap_time + maxf(0.0, now - lead.finish_time)
	var gap_before := 0.0
	for index in _race_order:
		var car := cars[index]
		var at := _smooth_dist(car, part)
		var status := STATUS_NAMES[car.status]
		if car.done and car.status == Car.Status.RACING:
			status = "finished"
		var gap := 0.0
		if car.done:
			gap = car.finish_time - lead.finish_time + (laps - car.laps_done) * track.lap_time
		elif car.status != Car.Status.OUT:
			gap = maxf(0.0, lead_clock - track.clock_at(at))
		# The engineer is wrong by a steady amount for each set of tires.
		var error := Rolls.bell(race_seed, Doubt.STREAM_TIRES, index, car.stops)
		var tire_laps := TireForecast.laps_left(track, car.tire, car.wear, car.pace, car.wear_factor, wetness, car.tire_doubt, error)
		list.append({
			"car_id": car.car_id, "driver_id": car.driver_id, "team_id": car.team_id,
			"position": car.position, "lap": clampi(car.laps_done + 1, 1, laps),
			"lap_m": fposmod(at, track.length), "lateral": lerpf(car.from_lateral, car.lateral, part),
			"speed": lerpf(car.from_speed, car.speed, part), "status": status,
			"tire": Rules.TIRES[car.tire], "tire_wear": clampf(car.wear, 0.0, 1.0), "tire_age": car.tire_age,
			"fuel_laps": car.fuel, "pace": Rules.PACES[car.pace], "stops": car.stops,
			"gap_leader_s": gap, "gap_ahead_s": maxf(0.0, gap - gap_before),
			"last_lap_s": car.last_lap, "best_lap_s": car.best_lap,
			"tire_laps_low": tire_laps[0], "tire_laps_high": tire_laps[1],
			"pit_m": car.pit_m if car.status in [Car.Status.PIT_LANE, Car.Status.PIT_BOX] else -1.0,
			"pit_call": Rules.TIRES[car.pit_tire] if car.pit_tire >= 0 else "",
			"fuel_margin_laps": car.fuel - maxf(0.0, laps - car.dist / track.length),
			"trouble": car.trouble, "heat": car.heat, "mistake": car.delay > 0.0,
			"passing_id": cars[car.passing].car_id if car.passing >= 0 else "",
			"radio": Radio.waiting(self, car),
		})
		gap_before = gap
	return {
		"t": now,
		"lap": clampi(lead.laps_done + 1, 1, laps), "laps": laps,
		"phase": "finished" if is_finished() else ("racing" if tick > 2 else "grid"),
		"rain": rain, "wetness": wetness, "safety_car": safety_car, "pit_loss_s": pit_loss, "cars": list,
	}


func _smooth_dist(car: Car, part: float) -> float:
	if car.status != Car.Status.RACING:
		return lerpf(car.from_dist, car.dist, part)
	# Speed changes evenly during a step, so position follows a smooth curve through it.
	var s := part * DT
	var guess := car.from_dist + car.from_speed * s + (car.speed - car.from_speed) * s * s / (2.0 * DT)
	return clampf(guess, car.from_dist, car.dist)


## The share of a normal set's life a car has used, counting only distance. Any team can work this
## out by watching, unlike the real wear.
func life_used(car: Car) -> float:
	return car.tire_m * Rules.wear_per_m(car.tire, track.tire_wear, track.race_m)


func _wear_per_lap(car: Car) -> float:
	return Rules.wear_per_m(car.tire, track.tire_wear, track.race_m) * track.length * car.wear_factor \
		* Rules.PACE_WEAR[car.pace] * Rules.surface_wear(car.tire, wetness)


## Events since the last call.
func take_events() -> Array[Dictionary]:
	var fresh := events.slice(_events_taken)
	_events_taken = events.size()
	return fresh


## Suggested plans for a car, quickest first, from what is known now. See RacePlanner.suggest().
func suggest_plans(car_id: String) -> Array[Dictionary]:
	if not _by_id.has(car_id):
		return []
	return RacePlanner.suggest(track, laps, cars[_by_id[car_id]].wear_factor, wetness, pit_loss)


## How often a driver has been right on the radio: {right, wrong}, before this race and in it so far.
func radio_record(car_id: String) -> Dictionary:
	var car := cars[_by_id[car_id]]
	var before: Dictionary = setup["entries"][car.index]["driver"].get("radio", {})
	return {"right": int(before.get("right", 0)) + car.radio_right, "wrong": int(before.get("wrong", 0)) + car.radio_wrong}


func result() -> Dictionary:
	var rows: Array[Dictionary] = []
	var pole := ""
	var fastest := ""
	var fastest_time := INF
	for index in _race_order:
		var car := cars[index]
		var out := car.status == Car.Status.OUT
		if car.grid == 1:
			pole = car.driver_id
		if not out and car.best_lap > 0.0 and car.best_lap < fastest_time:
			fastest_time = car.best_lap
			fastest = car.driver_id
		rows.append({
			"position": car.position, "car_id": car.car_id, "team_id": car.team_id, "driver_id": car.driver_id,
			"status": "retired" if out else "finished", "laps": car.laps_done,
			"time": car.finish_time, "best_lap": car.best_lap, "grid": car.grid,
			"dnf": out, "dnf_cause": car.dnf_cause, "orders_against": car.orders_against, "stops": car.stops,
			"radio_right": car.radio_right, "radio_wrong": car.radio_wrong,
			"trust_change": clampf(car.trust_change, -Radio.TRUST_LIMIT, Radio.TRUST_LIMIT),
		})
	return {
		"race_id": str(setup.get("race_id", "")), "track_id": track.id, "classification": rows,
		"pole_driver_id": pole, "fastest_lap_driver_id": fastest,
		"events": events.duplicate(true), "lap_log": lap_log.duplicate(true), "weather": weather.to_dict(),
		"wet": lap_log.any(func(row: Dictionary) -> bool: return row["wetness"] > 0.25),
	}


# --- Saving -----------------------------------------------------------------------------------

## Everything needed to carry on exactly. Treat it as read-only: it shares data with the race.
## Save with var_to_bytes(d), which keeps every digit. JSON rounds the last one, so a race resumed
## from JSON can differ very slightly.
func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for car in cars:
		list.append(car.to_dict())
	return {
		"version": SAVE_VERSION, "phase": "race", "setup": setup, "cars": list, "tick": tick, "pending": _pending,
		"rain": rain, "wetness": wetness, "weather": weather.to_dict(), "safety_car": safety_car,
		"safety_car_since": safety_car_since, "flag_time": flag_time,
		"events": events.duplicate(), "lap_log": lap_log.duplicate(), "events_taken": _events_taken,
		"raining": _raining, "wet_told": _wet_told, "holds": _holds.keys(), "debris_time": _debris_time,
		"race_order": _race_order.duplicate(), "road_order": _road_order.duplicate(),
	}


## Rebuilds a saved race, or returns null if the save is damaged.
static func from_dict(saved: Dictionary) -> RaceSim:
	var d := migrate(saved, int(saved.get("version", 0)))
	if not _save_is_sound(d):
		return null
	var sim := RaceSim.new()
	sim._prepare((d["setup"] as Dictionary).duplicate(true))
	for i in sim.cars.size():
		sim.cars[i].load_dict(d["cars"][i])
	sim.tick = int(d["tick"])
	sim.t = sim.tick * DT
	sim._pending = float(d["pending"])
	sim.rain = float(d["rain"])
	sim.wetness = float(d["wetness"])
	sim.weather = WeatherModel.from_dict(d["weather"])
	sim.safety_car = bool(d["safety_car"])
	sim.safety_car_since = float(d["safety_car_since"])
	sim.flag_time = float(d["flag_time"])
	sim.events.assign((d["events"] as Array).duplicate(true))
	sim.lap_log.assign((d["lap_log"] as Array).duplicate(true))
	sim._events_taken = int(d["events_taken"])
	sim._raining = bool(d["raining"])
	sim._wet_told = bool(d["wet_told"])
	for team_id: String in d["holds"]:
		sim._holds[team_id] = true
	sim._debris_time = float(d["debris_time"])
	for index: float in d["race_order"]:
		sim._race_order.append(int(index))
	for index: float in d["road_order"]:
		sim._road_order.append(int(index))
	return sim


static func _save_is_sound(d: Dictionary) -> bool:
	if not d.has_all(["setup", "cars", "tick", "pending", "rain", "wetness", "weather", "safety_car",
			"safety_car_since", "flag_time", "events", "lap_log", "events_taken", "raining", "wet_told",
			"holds", "debris_time", "race_order", "road_order"]):
		return false
	if not setup_is_sound(d["setup"]):
		return false
	for key: String in ["cars", "events", "lap_log", "holds", "race_order", "road_order"]:
		if not d[key] is Array:
			return false
	var count: int = d["setup"]["entries"].size()
	if d["cars"].size() != count or d["race_order"].size() != count or d["road_order"].size() != count:
		return false
	for car: Variant in d["cars"]:
		if not car is Dictionary or not car.has_all(Car.SAVED) or not car.has_all(["plan", "losses", "lap_lost"]):
			return false
	return d["weather"] is Dictionary and d["weather"].has_all(["showers", "start_wetness", "drying_rate"])


## Whether a setup holds enough to run at all. Used on saves, which can be damaged.
static func setup_is_sound(value: Variant) -> bool:
	if not value is Dictionary or not value.has_all(["seed", "track", "entries"]):
		return false
	if not value["track"] is Dictionary or not value["entries"] is Array or value["entries"].is_empty():
		return false
	if float(value["track"].get("length_m", 0.0)) < 100.0:
		return false
	for entry: Variant in value["entries"]:
		if not entry is Dictionary or not entry.has_all(["car_id", "team_id", "driver", "car"]):
			return false
		if not entry["driver"] is Dictionary or not entry["driver"].has("id") or not entry["car"] is Dictionary:
			return false
	return true


## Brings a race saved by an older version up to date, one version at a time.
static func migrate(d: Dictionary, from_version: int) -> Dictionary:
	if from_version < 2 and d.get("cars") is Array:
		d = d.duplicate()
		d["cars"] = d["cars"].map(func(car: Variant) -> Variant:
			return car.merged(Car.ADDED_IN_2.duplicate(true)) if car is Dictionary else car)
		d["version"] = 2
	return d
