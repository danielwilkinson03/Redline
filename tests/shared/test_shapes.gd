extends TestCase


func test_sample_race_is_valid() -> void:
	check_shape("race_setup", SampleData.race_setup())
	check_shape("track", SampleData.track())


func test_race_setup_survives_json() -> void:
	var setup := SampleData.race_setup(Shapes.MAX_SEED)
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(setup, "", true, true))
	check_shape("race_setup", loaded)
	check_equal(int(loaded.seed), Shapes.MAX_SEED)
	check_equal(loaded.track.points[7], setup.track.points[7])


func test_missing_field_is_reported() -> void:
	var setup := SampleData.race_setup()
	setup.entries[3].driver.erase("nerve")
	check_equal(Shapes.check("race_setup", setup), ["entries[3].driver.nerve is missing"] as Array[String])


func test_bad_values_are_reported() -> void:
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[0].car.power = 101)
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[0].car.power = NAN)
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[0].color = "red")
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[0].start_tire = "soft")
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[1].car_id = setup.entries[0].car_id)
	_check_rejected(func(setup: Dictionary) -> void: setup.entries[1].grid = 1)
	_check_rejected(func(setup: Dictionary) -> void: setup.entries = [])
	_check_rejected(func(setup: Dictionary) -> void: setup.laps = 2.5)
	_check_rejected(func(setup: Dictionary) -> void: setup.seed = -1)
	_check_rejected(func(setup: Dictionary) -> void: setup.track.points[5] = [0, 0, 0])
	_check_rejected(func(setup: Dictionary) -> void: setup.track.points.resize(100))
	_check_rejected(func(setup: Dictionary) -> void: setup.track.pit_lane.exit_m = 1600.0)


func test_values_json_cannot_hold_are_reported() -> void:
	_check_rejected(func(setup: Dictionary) -> void: setup.extra = Vector3.ZERO)
	_check_rejected(func(setup: Dictionary) -> void: setup.extra = {1: "a"})
	_check_rejected(func(setup: Dictionary) -> void: setup.extra = [INF])


func test_commands() -> void:
	check_shape("command", {"type": "pace", "car_id": "a", "value": "attack"})
	check_shape("command", {"type": "pit", "car_id": "a", "tire": "wet", "crew": "quick"})
	check_shape("command", {"type": "cancel_pit", "car_id": "a"})
	check(not Shapes.check("command", {"type": "pace", "car_id": "a"}).is_empty(), "pace without a value")
	check(not Shapes.check("command", {"type": "pit", "car_id": "a", "tire": "wet"}).is_empty(), "pit without a crew")
	check(not Shapes.check("command", {"type": "steer", "car_id": "a"}).is_empty(), "unknown command")


func test_save_allows_no_race() -> void:
	var save := {"format": 1, "app_version": "0.1", "saved_at": 0, "career": {}, "race": null}
	check_shape("save", save)
	save.race = 5
	check(not Shapes.check("save", save).is_empty(), "race must be a Dictionary or null")


func test_unknown_shape_is_reported() -> void:
	check_equal(Shapes.check("spaceship", {}).size(), 1)


func _check_rejected(spoil: Callable) -> void:
	var setup := SampleData.race_setup()
	spoil.call(setup)
	check(not Shapes.check("race_setup", setup).is_empty(), "spoiled setup was accepted")
