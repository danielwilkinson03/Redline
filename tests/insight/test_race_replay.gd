extends TestCase
## A replay must start from exactly what happened, and must never reach back into it.

const Field := preload("res://tests/race/race_field.gd")


func _race(race_seed: int) -> Array:
	var setup := Field.setup(race_seed, "cinder_quay")
	setup["player_team_id"] = "t4"
	Field.give_player(setup, 6, "sprint", [{"lap": setup["laps"] / 2, "tire": "sprint"}])
	Field.give_player(setup, 7, "steady", [{"lap": setup["laps"] / 2, "tire": "steady"}])
	var sim := RaceSim.create(setup)
	sim.advance(33.3)
	sim.command({"type": "pace", "car_id": "t4_1", "value": "attack"})
	sim.advance(60.1)
	sim.command({"type": "pit", "car_id": "t4_2", "tire": "sprint", "crew": "quick"})
	sim.run_to_end()
	return [setup, sim.result()]


func _ready_replay(race: Array) -> RaceReplay:
	var replay := RaceReplay.create(race[0], race[1])
	replay.put(replay.prepare())
	check(replay.works, "the race should replay exactly")
	return replay


func test_the_same_calls_from_any_lap_give_the_same_result() -> void:
	var race := _race(12)
	var replay := _ready_replay(race)
	check_equal(replay.moments().size(), int(race[0]["laps"]))
	for lap: int in [1, 4, replay.moments().size()]:
		var sim := replay.start(lap)
		check_equal(sim.take_events().size(), 0, "old news is told again")
		# Make the calls the real race still had to come.
		var rerun := RaceRerun.create(race[0], race[1])
		var done := rerun.calls.filter(func(c: Dictionary) -> bool: return c["t"] < sim.t).size()
		while not sim.is_finished():
			done = rerun.make_calls(sim, done)
			sim.advance(RaceSim.DT)
		check_equal(sim.result()["classification"], race[1]["classification"], "from lap %d" % lap)
		for car in replay.compare(sim.result()):
			check_equal([car["gained"], car["replay"]], [0, car["real"]])


func test_each_moment_starts_on_its_lap() -> void:
	var race := _race(12)
	var replay := _ready_replay(race)
	for moment in replay.moments():
		var sim := replay.start(moment["lap"])
		var laps := []
		for car in sim.cars:
			if car.car_id in replay.player_cars():
				check_equal(moment["places"][car.car_id], car.position, "the place shown before taking over")
				laps.append(car.laps_done + 1)
		check_equal(laps.max(), moment["lap"])


func test_a_replay_changes_neither_the_race_nor_the_next_replay() -> void:
	var race := _race(31)
	var before := var_to_bytes(race)
	var replay := _ready_replay(race)
	var ends := []
	for i in 2:
		var sim := replay.start(5)
		check(sim.command({"type": "pit", "car_id": "t4_1", "tire": "wet", "crew": "quick"}), "pit call")
		sim.command({"type": "pace", "car_id": "t4_2", "value": "save"})
		sim.run_to_end()
		ends.append(sim.result())
	check(ends[0]["classification"] != race[1]["classification"], "the calls made no difference")
	check(ends[0] == ends[1], "a second replay started from somewhere else")
	check(var_to_bytes(race) == before, "the real race changed")
	var stops: Array = replay.compare(ends[0]).filter(func(c: Dictionary) -> bool: return c["car_id"] == "t4_1")[0]["replay"]["stops"]
	check_equal([stops[0]["lap"], stops[0]["tire"]], [5, "wet"])


func test_a_retired_car_cannot_be_taken_over_after_it_stopped() -> void:
	var seen := 0
	for i in 12:
		var setup := Field.setup(500 + i, "cinder_quay")
		setup["player_team_id"] = "t4"
		for n: int in [6, 7]:
			Field.give_player(setup, n, "steady", [{"lap": 9, "tire": "steady"}])
			setup["entries"][n]["car"]["reliability"] = 0
		var sim := RaceSim.create(setup)
		sim.run_to_end()
		var result := sim.result()
		var out: Array = result["classification"].filter(func(r: Dictionary) -> bool: return r["team_id"] == "t4" and r["dnf"])
		if out.is_empty():
			continue
		var replay := _ready_replay([setup, result])
		for moment in replay.moments():
			var sim_at := replay.start(moment["lap"])
			var running := sim_at.cars.filter(func(c: RefCounted) -> bool: return c.car_id in replay.player_cars() and c.status != RaceReplay.Car.Status.OUT)
			check(not running.is_empty(), "lap %d has nothing to control" % moment["lap"])
			check_equal(running.map(func(c: RefCounted) -> String: return c.car_id), _in_grid_list(sim_at, moment["places"]), "lap %d" % moment["lap"])
		seen += 1
	check(seen > 3, "only %d races had a retirement" % seen)


## The ids in `places`, in the order the race lists its cars.
func _in_grid_list(sim: RaceSim, places: Dictionary) -> Array:
	return sim.cars.filter(func(c: RefCounted) -> bool: return places.has(c.car_id)).map(func(c: RefCounted) -> String: return c.car_id)


func test_a_race_that_cannot_be_rebuilt_is_refused() -> void:
	var race := _race(12)
	race[1]["lap_log"][50]["t"] += 0.5
	var replay := RaceReplay.create(race[0], race[1])
	replay.put(replay.prepare())
	check(replay.ready and not replay.works, "a wrong replay was accepted")
