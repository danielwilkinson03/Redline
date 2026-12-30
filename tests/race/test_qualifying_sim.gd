extends TestCase

const Field := preload("res://tests/race/race_field.gd")


func _setup(race_seed: int = 2) -> Dictionary:
	var setup := Field.setup(race_seed)
	Field.set_weather(setup, 0.0)
	return setup


func _time(sim: QualifyingSim, car_id: String) -> float:
	for row: Dictionary in sim.result()["classification"]:
		if row["car_id"] == car_id:
			return row["time"]
	return 0.0


func test_every_car_sets_a_time_and_gets_a_place() -> void:
	var sim := QualifyingSim.create(_setup())
	check_shape("qualifying_state", sim.state())
	sim.advance(90.0)
	check_shape("qualifying_state", sim.state())
	sim.run_to_end()
	var result := sim.result()
	check_equal(result["grid"].size(), 20)
	var last := 0.0
	for row: Dictionary in result["classification"]:
		check(row["time"] >= last and row["time"] > 20.0, "times in order")
		last = row["time"]
	var ready := QualifyingSim.apply_grid(_setup(), result)
	check_shape("race_setup", ready)
	check_equal(RaceSim.create(ready).state()["cars"][0]["car_id"], result["grid"][0], "pole starts first")


func test_same_seed_same_grid() -> void:
	var a := QualifyingSim.create(_setup(5))
	a.run_to_end()
	var b := QualifyingSim.create(_setup(5))
	while not b.is_finished():
		b.advance(0.37)
	check_equal(JSON.stringify(b.result()), JSON.stringify(a.result()))


func test_going_late_is_faster_on_a_dry_clear_track() -> void:
	var times: Array[float] = []
	for wait: float in [0.0, 150.0]:
		var setup := _setup()
		setup["entries"] = [setup["entries"][0]]
		Field.give_player(setup, 0)
		var sim := QualifyingSim.create(setup)
		sim.advance(wait)
		check(sim.command({"type": "send", "car_id": "t1_1"}), "sent out")
		check(not sim.command({"type": "send", "car_id": "t1_1"}), "only once")
		sim.run_to_end()
		times.append(_time(sim, "t1_1"))
	check(times[1] < times[0] - 0.1, "early %.2f, late %.2f" % times)


func test_a_forgotten_car_goes_at_the_last_call() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	var sim := QualifyingSim.create(setup)
	sim.run_to_end()
	check(_time(sim, "t1_1") > 0.0, "it still sets a time")
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "sent_out" and e.get("reason") == "last_call"), "last call")


func test_leaving_and_resuming_changes_nothing() -> void:
	var whole := QualifyingSim.create(Field.setup(7, "mirewater"))
	whole.run_to_end()
	var sim := QualifyingSim.create(Field.setup(7, "mirewater"))
	while not sim.is_finished():
		sim.advance(7.3)
		sim = QualifyingSim.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
	check_equal(Field.fingerprint(sim.result()), Field.fingerprint(whole.result()))
	check(QualifyingSim.from_dict({}) == null, "a damaged save is refused")


func test_cars_never_jump_sideways() -> void:
	var sim := QualifyingSim.create(_setup())
	var before := {}
	var worst := 0.0
	for i in 60 * 170:
		sim.advance(1.0 / 60.0)
		for car: Dictionary in sim.state()["cars"]:
			if car["on_track"]:
				worst = maxf(worst, absf(car["lateral"] - before.get(car["car_id"], car["lateral"])))
			before[car["car_id"]] = car["lateral"]
	check_between(worst, 0.001, 0.05)
