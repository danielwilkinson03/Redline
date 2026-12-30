extends TestCase
## Drivers who talk back: what they claim, what the answers do, and what it does to trust.

const Field := preload("res://tests/race/race_field.gd")
const Radio := preload("res://core/race/driver_radio.gd")


func _dry(race_seed: int, honesty: float, plan: Array = [], trust := 50.0) -> RaceSim:
	var setup := Field.setup(race_seed)
	Field.set_weather(setup, 0.0)
	for i in [8, 9]:
		Field.give_player(setup, i, "steady", plan)
		setup["entries"][i]["driver"]["honesty"] = honesty
		setup["entries"][i]["driver"]["trust"] = trust
		setup["entries"][i]["car"]["reliability"] = 100
	return RaceSim.create(setup)


## Plays until this car's driver asks something of this kind. Returns false if that never happens.
func _until_asked(sim: RaceSim, car: RefCounted, kind: String) -> bool:
	while not sim.is_finished():
		sim.advance(1.0)
		if car.ask.get("kind", "") == kind:
			return true
	return false


func _answer(car: RefCounted, value: String) -> Dictionary:
	return {"type": "answer", "car_id": car.car_id, "value": value}


func test_honest_drivers_are_right_more_often() -> void:
	var share := {}
	for honesty: float in [35.0, 95.0]:
		var right := 0
		var wrong := 0
		for race_seed in 14:
			var sim := _dry(race_seed, honesty, [{"lap": 6, "tire": "steady"}])
			sim.run_to_end()
			for i in [8, 9]:
				right += sim.cars[i].radio_right
				wrong += sim.cars[i].radio_wrong
		check(right + wrong >= 8, "honesty %d said only %d things" % [honesty, right + wrong])
		share[honesty] = float(right) / maxi(1, right + wrong)
	check(share[95.0] >= 0.9, "an honest driver was right only %.2f of the time" % share[95.0])
	check_between(share[35.0], 0.2, 0.8, "an unreliable driver")


func test_agreeing_to_stop_books_the_stop() -> void:
	var sim := _dry(3, 95.0)
	var car := sim.cars[8]
	check(_until_asked(sim, car, "tires"), "nobody mentioned worn tires")
	check_equal(sim.state()["cars"][car.position - 1]["radio"], {"kind": "tires", "other_id": ""})
	check(sim.command(_answer(car, "agree").merged({"tire": "sprint"})), "the answer was taken")
	check(not sim.command(_answer(car, "agree")), "a question is answered once")
	check_equal(car.pit_tire, 0)
	check(car.trust_change > 0.0, "being listened to builds trust")
	sim.advance(90.0)
	check_equal(car.stops, 1)
	check_equal(car.radio_right, 1, "the crew checked the tires")


func test_ignoring_a_driver_who_was_right_costs_trust() -> void:
	var sim := _dry(3, 95.0)
	var car := sim.cars[8]
	_until_asked(sim, car, "tires")
	check(sim.command(_answer(car, "refuse")), "the answer was taken")
	check_equal(car.pit_tire, -1)
	sim.run_to_end()
	check(sim.result()["classification"][car.position - 1]["trust_change"] < 0.0, "trust should fall")


func test_staying_out_puts_the_stop_off_one_lap() -> void:
	var asked := 0
	for race_seed in 4:
		var sim := _dry(race_seed, 95.0, [{"lap": 3, "tire": "sprint"}])
		var car := sim.cars[8]
		if not _until_asked(sim, car, "stay"):
			continue
		asked += 1
		sim.command({"type": "pit", "car_id": car.car_id, "tire": "sprint", "crew": "quick"})
		check(sim.command(_answer(car, "agree")), "the answer was taken")
		check_equal(car.pit_tire, -1, "the stop is off for now")
		sim.advance(150.0)
		var stops := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "pit_stop" and e["car_id"] == car.car_id)
		check_equal(stops.size(), 1)
		check_equal(stops[0]["lap"], 4)
		check_equal(stops[0]["data"]["crew"], "quick", "the crew keeps its orders")
	check(asked > 0, "nobody asked to stay out")


func test_arguing_with_team_orders() -> void:
	var given_in := 0
	var argued := 0
	for race_seed in 14:
		var sim := _dry(race_seed, 60.0, [], 0.0)
		sim.advance(45.0)
		var first := sim.cars[8] if sim.cars[8].position < sim.cars[9].position else sim.cars[9]
		sim.command({"type": "order", "car_id": first.car_id, "value": "let_by"})
		if first.ask.is_empty():
			continue
		argued += 1
		check_equal(first.ask["kind"], "swap")
		if race_seed % 2 == 0:
			sim.command(_answer(first, "agree"))
			check_equal(first.yield_to, -1, "the order is dropped")
			check(first.trust_change > 0.0, "and trust grows")
		else:
			sim.command(_answer(first, "refuse"))
			given_in += int(first.yield_to >= 0)
			check(first.trust_change < 0.0, "insisting costs trust")
	check(argued >= 4, "a driver with no trust argues, got %d" % argued)
	check(given_in >= 1, "told twice, some give in")


func test_a_driver_held_back_can_be_released() -> void:
	var asked := 0
	for race_seed in 8:
		var sim := _dry(race_seed, 60.0)
		sim.cars[9].rating_loss = -3.0
		sim.cars[8].rating_loss = 1.0
		sim.command({"type": "order", "car_id": "t5_1", "value": "hold"})
		if _until_asked(sim, sim.cars[9], "release"):
			asked += 1
			check(sim.command(_answer(sim.cars[9], "agree")), "the answer was taken")
			check(not sim._holds.has("t5"), "the hold is over")
	check(asked > 0, "nobody asked to be let past")


func test_questions_waiting_survive_a_save_and_a_replay() -> void:
	var sim := _dry(3, 95.0)
	_until_asked(sim, sim.cars[8], "tires")
	var again := RaceSim.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
	check_equal(again.cars[8].ask, sim.cars[8].ask)
	for race: RaceSim in [sim, again]:
		race.command(_answer(race.cars[8], "agree"))
		race.run_to_end()
	check_equal(Field.fingerprint(again.result()), Field.fingerprint(sim.result()))
	# The debrief replays a race from its setup and its calls alone.
	var replay := RaceSim.create(sim.setup)
	for call_: Dictionary in sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "call"):
		while replay.t < call_["t"]:
			replay.advance(RaceSim.DT)
		check(replay.command(call_["data"]), "the replay took the same call")
	replay.run_to_end()
	check_equal(Field.fingerprint(replay.result()), Field.fingerprint(sim.result()))


func test_a_race_saved_before_drivers_spoke_still_runs() -> void:
	var sim := _dry(3, 60.0)
	sim.advance(100.0)
	var old: Dictionary = bytes_to_var(var_to_bytes(sim.to_dict()))
	old["version"] = 1
	for car: Dictionary in old["cars"]:
		for field: String in RaceSim.Car.ADDED_IN_2:
			car.erase(field)
	var again := RaceSim.from_dict(old)
	check(again != null, "the old race loads")
	again.run_to_end()
	check_shape("race_result", again.result())
