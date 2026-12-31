extends TestCase

const Field := preload("res://tests/race/race_field.gd")


func _setup(race_seed: int = 2) -> Dictionary:
	var setup := Field.setup(race_seed)
	Field.set_weather(setup, 0.0)
	return setup


## One of the player's cars, alone on a dry track.
func _alone(track: String = "cinder_quay") -> QualifyingSim:
	var setup := Field.setup(2, track)
	Field.set_weather(setup, 0.0)
	setup["entries"] = [setup["entries"][0]]
	Field.give_player(setup, 0)
	return QualifyingSim.create(setup)


func _send(sim: QualifyingSim, more: Dictionary = {}) -> bool:
	return sim.command({"type": "send", "car_id": "t1_1"}.merged(more))


func _car(sim: QualifyingSim, car_id: String = "t1_1") -> Dictionary:
	for car: Dictionary in sim.state()["cars"]:
		if car["car_id"] == car_id:
			return car
	return {}


func _until(sim: QualifyingSim, phase: String) -> void:
	for i in 4000:
		if _car(sim)["phase"] == phase:
			return
		sim.advance(0.25)
	check(false, "never reached " + phase)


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
	for wait: float in [0.0, 600.0]:
		var sim := _alone()
		sim.advance(wait)
		check(_send(sim), "sent out")
		check(not _send(sim), "already out")
		sim.run_to_end()
		times.append(_time(sim, "t1_1"))
	check(times[1] < times[0] - 0.1, "early %.2f, late %.2f" % times)


func test_a_run_lasts_as_many_laps_as_asked_and_the_best_counts() -> void:
	for laps in [1, 2, 3]:
		var sim := _alone()
		check(_send(sim, {"laps": laps, "tire": "steady", "gears": "top_speed", "aero": "cornering"}), "sent out")
		_until(sim, "garage")
		var done := sim.laps_of("t1_1")
		check_equal(done.size(), laps)
		var best := INF
		for lap in done:
			best = minf(best, lap["time"])
			check_equal([lap["tire"], lap["gears"], lap["aero"]], ["steady", "top_speed", "cornering"])
			check_near(lap["sectors"][0] + lap["sectors"][1] + lap["sectors"][2], lap["time"], 0.0001, "sectors add up")
		check_equal(_car(sim)["time_s"], best)
		check_equal(_car(sim)["attempts_left"], 2)


func test_three_attempts_with_time_in_the_garage_between() -> void:
	var sim := _alone()
	for attempt in 3:
		check(_send(sim), "attempt %d" % attempt)
		_until(sim, "garage" if attempt < 2 else "done")
		check(not _send(sim), "no turnaround after attempt %d" % attempt)
		sim.advance(QualifyingSim.TURNAROUND_S + 1.0)
	check(not _send(sim), "a fourth attempt")
	check(sim.is_finished(), "nothing is left to do")
	check_equal(sim.laps_of("t1_1").size(), 3)


func test_calls_that_make_no_sense_change_nothing() -> void:
	var sim := _alone()
	for bad: Dictionary in [{"laps": 0}, {"laps": 4}, {"tire": "gravel"}, {"gears": "reverse"}, {"aero": "sideways"}]:
		check(not _send(sim, bad), "accepted %s" % bad)
	check(not sim.command({"type": "cancel_lap", "car_id": "t1_1"}), "nothing to cancel in the garage")
	check(not sim.command({"type": "auto", "car_id": "t1_1", "value": "maybe"}), "auto needs on or off")
	check_equal(_car(sim)["phase"], "garage")
	sim.advance(sim.last_call + 5.0)
	check_equal(_car(sim)["phase"], "out_lap", "sent at the last call")


func test_cancelling_a_lap() -> void:
	var sim := _alone()
	_send(sim, {"laps": 3})
	sim.advance(5.0)
	check(sim.command({"type": "cancel_lap", "car_id": "t1_1"}), "cancelled on the way out")
	check_equal(_car(sim)["phase"], "in_lap")
	check_equal(_car(sim)["attempts_left"], 3, "no flying lap began, so the attempt is kept")
	_until(sim, "garage")
	sim.advance(QualifyingSim.TURNAROUND_S)
	_send(sim, {"laps": 3})
	_until(sim, "flying")
	sim.advance(50.0)
	check(sim.command({"type": "cancel_lap", "car_id": "t1_1"}), "cancelled on the second lap")
	check(not sim.command({"type": "cancel_lap", "car_id": "t1_1"}), "already coming in")
	_until(sim, "garage")
	check_equal(sim.laps_of("t1_1").size(), 1, "the finished lap stands and the cancelled one is gone")
	check_equal(_car(sim)["attempts_left"], 2)


func test_a_lap_begun_before_the_flag_counts_and_no_other() -> void:
	var sim := _alone()
	sim.advance(sim.last_call - 1.0)
	check(_send(sim, {"laps": 3}), "just in time")
	sim.run_to_end()
	check_equal(sim.laps_of("t1_1").size(), 1)
	check(sim.t > sim.duration, "it finished after the flag")
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "flag"), "flag")


func test_the_right_setup_is_faster_where_it_should_be() -> void:
	# Longfall is nearly all straights.
	var laps: Array[Dictionary] = []
	for aero: String in ["straights", "cornering"]:
		var sim := _alone("longfall")
		_send(sim, {"aero": aero, "gears": "neutral"})
		_until(sim, "garage")
		laps.append(sim.laps_of("t1_1")[0])
	check(laps[0]["time"] < laps[1]["time"] - 0.2, "%.2f against %.2f" % [laps[0]["time"], laps[1]["time"]])
	check(laps[0]["top_speed"] > laps[1]["top_speed"], "top speed")
	for id in Field.track_ids():
		var road := _alone(id).track
		for pair: Array in [[1, 0], [0, 1]]:
			var sum := 0.0
			for c in road.cells:
				var next: float = road.times[c + 1] if c + 1 < road.cells else road.lap_time
				sum += road.setup_feel((c + 0.5) * road.cell, pair[0], pair[1]) * (next - road.times[c])
			check_near(sum / road.lap_time, 0.0, 0.001, "where a setup helps must balance out at " + id)


func test_the_engineer_can_run_the_car() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	var sim := QualifyingSim.create(setup)
	check(sim.command({"type": "auto", "car_id": "t1_1", "value": "on"}), "auto")
	sim.run_to_end()
	var laps := sim.laps_of("t1_1")
	check(laps.size() >= 2, "it only set %d laps" % laps.size())
	check(laps.any(func(l: Dictionary) -> bool: return l["at"] > sim.duration * 0.6), "it stayed in the garage late on")


func test_taking_a_car_back_drops_the_engineers_pace() -> void:
	var sim := _alone()
	sim.command({"type": "auto", "car_id": "t1_1", "value": "on"})
	sim.command({"type": "pace", "car_id": "t1_1", "value": "attack"})
	check(sim.command({"type": "auto", "car_id": "t1_1", "value": "off"}), "taken back")
	check_equal(_car(sim)["pace"], "steady")
	sim.command({"type": "pace", "car_id": "t1_1", "value": "attack"})
	sim.command({"type": "auto", "car_id": "t1_1", "value": "off"})
	check_equal(_car(sim)["pace"], "attack", "the player's own choice of pace was undone")


func test_rivals_use_the_session() -> void:
	var sim := QualifyingSim.create(_setup())
	sim.run_to_end()
	var runs := 0
	var improved := 0
	for row: Dictionary in sim.result()["classification"]:
		runs += row["runs"]
		improved += int(row["laps"].size() > 0 and row["time"] < row["laps"][0]["time"])
	check(runs >= 50, "20 cars made only %d runs" % runs)
	check(improved >= 14, "only %d cars beat their first lap" % improved)


func test_rivals_wait_for_a_wet_track_to_dry() -> void:
	var setup := _setup()
	var sim := QualifyingSim.create(setup)
	sim.weather.showers.assign([{"start": 300.0, "end": 450.0, "intensity": 0.9}])
	sim.weather.drying_rate = 3.0
	sim.run_to_end()
	var soaked := 0
	for event in sim.events:
		if event["type"] == "sent_out" and event["t"] > 370.0 and event["t"] < 450.0:
			soaked += 1
	check(soaked <= 3, "%d cars wasted a run in the rain" % soaked)
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "sent_out" and e["t"] > 520.0), "nobody went out again")


func test_a_forgotten_car_goes_at_the_last_call() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	var sim := QualifyingSim.create(setup)
	sim.run_to_end()
	check(_time(sim, "t1_1") > 0.0, "it still sets a time")
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "sent_out" and e.get("reason") == "last_call"), "last call")


func test_two_forgotten_cars_leave_apart() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	Field.give_player(setup, 1)
	var sim := QualifyingSim.create(setup)
	sim.run_to_end()
	var mine: Array = setup["entries"].filter(func(e: Dictionary) -> bool: return e.get("is_player", false)).map(
		func(e: Dictionary) -> String: return e["car_id"])
	check_equal(mine.size(), 2)
	var sent := []
	for event in sim.events:
		if event["type"] == "sent_out" and event["car_id"] in mine:
			sent.append(event["t"])
	check_equal(sent.size(), 2, "both go once")
	check(sent[1] - sent[0] >= 8.0, "only %.2f s apart" % (sent[1] - sent[0]))


func test_the_engineer_keeps_the_players_setup() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	setup["entries"][0].erase("setup")
	setup["entries"][0].merge({"gears": "acceleration", "aero": "straights"}, true)
	for sent: String in ["", "cornering"]:
		var sim := QualifyingSim.create(setup)
		if sent != "":
			_send(sim, {"aero": sent})
		sim.command({"type": "auto", "car_id": "t1_1", "value": "on"})
		sim.advance(200.0)
		sim = QualifyingSim.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
		sim.run_to_end()
		check(sim.laps_of("t1_1").size() >= 2, "it only set %d laps" % sim.laps_of("t1_1").size())
		for lap: Dictionary in sim.laps_of("t1_1"):
			check_equal([lap["gears"], lap["aero"]], ["acceleration", sent if sent != "" else "straights"])


func test_no_attempt_is_lost_waiting_for_a_gap() -> void:
	# Two cars here are due just before the last call, with a queue of cars passing the pit exit.
	var setup := Field.setup(5, "aurel_crown")
	Field.set_weather(setup, 0.0)
	var sim := QualifyingSim.create(setup)
	sim.advance(sim.last_call)
	for i in sim._cars.size():
		var car := sim._cars[i]
		var due: bool = car["runs"] < QualifyingSim.ATTEMPTS and maxf(car["ready_at"], car["go_at"]) < sim.last_call - 3.0
		check(car["phase"] != QualifyingSim.Phase.GARAGE or not due, "car %d missed its last attempt" % i)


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
	for i in 60 * 300:
		sim.advance(1.0 / 60.0)
		for car: Dictionary in sim.state()["cars"]:
			if car["on_track"]:
				worst = maxf(worst, absf(car["lateral"] - before.get(car["car_id"], car["lateral"])))
			before[car["car_id"]] = car["lateral"]
	check_between(worst, 0.001, 0.05)


func test_the_flag_is_always_announced() -> void:
	# The time runs out with the only car in the garage and attempts unused.
	var sim := _alone("kestrel_downs")
	_send(sim)
	sim.run_to_end()
	check_equal(sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "flag").size(), 1)
	check_equal(_car(sim)["phase"], "garage")


func test_no_fuel_for_a_lap_that_cannot_be_started() -> void:
	var sim := _alone("highglass_pass")
	check_equal(QualifyingAdvice.run(sim, "t1_1")["laps"], 2)
	sim.advance(sim.last_call - 1.0)
	check_equal(QualifyingAdvice.run(sim, "t1_1")["laps"], 1)


func test_cars_never_leave_the_garage_in_a_pile() -> void:
	for case: Array in [[5, "highglass_pass", 0.0], [5, "mirewater", 1.0], [3, "cinder_quay", 1.0]]:
		var setup := Field.setup(case[0], case[1])
		Field.set_weather(setup, case[2])
		var sim := QualifyingSim.create(setup)
		sim.run_to_end()
		var last := -99.0
		for event in sim.events:
			if event["type"] == "sent_out":
				check(event["t"] - last >= 2.5, "%s: two cars left within %.2f s at %.0f" % [case, event["t"] - last, event["t"]])
				last = event["t"]


func test_a_late_cancel_still_leaves_a_chance_or_a_warning() -> void:
	var sim := _alone()
	sim.advance(sim.last_call - 60.0)
	_send(sim)
	sim.advance(1.0)
	check(not _car(sim)["cancel_is_final"], "there was time to come back")
	sim.command({"type": "cancel_lap", "car_id": "t1_1"})
	sim.run_to_end()
	check_equal(sim.laps_of("t1_1").size(), 1, "it was not sent again")
	sim = _alone()
	sim.advance(sim.last_call - 20.0)
	_send(sim)
	sim.advance(1.0)
	check(_car(sim)["cancel_is_final"], "no warning")


func test_leaving_during_a_players_run_changes_nothing() -> void:
	var results: Array[String] = []
	for reopen: bool in [false, true]:
		var setup := Field.setup(9, "mirewater")
		Field.give_player(setup, 0)
		var sim := QualifyingSim.create(setup)
		for second in 760:
			if second == 20 or second == 330:
				_send(sim, {"laps": 3, "gears": "acceleration", "aero": "straights"})
			if second == 150:
				sim.command({"type": "cancel_lap", "car_id": "t1_1"})
			if second == 200:
				sim.command({"type": "pace", "car_id": "t1_1", "value": "attack"})
			sim.advance(1.0)
			if reopen and second % 23 == 0:
				sim = QualifyingSim.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
		results.append(Field.fingerprint(sim.result()))
	check_equal(results[1], results[0])


## Every stage a car could be at in the first version, when each had a single lap.
func test_a_session_from_version_1_carries_on() -> void:
	var setup := _setup()
	Field.give_player(setup, 0)
	setup["entries"][0]["setup"] = 0.6
	var fresh := QualifyingSim.create(setup)
	var length: float = fresh.track.length
	var cars := []
	for i in 20:
		var phase := i % 5
		cars.append({"phase": phase, "dist": [0.0, -500.0, length * 0.8, length + 200.0, length + 1900.0][phase], "from": 0.0,
			"speed": 0.0 if phase in [0, 4] else 60.0, "tire": -1 if phase == 0 else 0, "pace": 1, "time": 33.0 + i * 0.01 if phase >= 3 else 0.0,
			"lap_from": 80.0, "traffic": 0.1, "mistake": 0.0, "delay": 0.0, "sent_at": 40.0, "wetness": 0.0, "slip_at": -1.0,
			"lateral": 0.0, "from_lateral": 0.0, "go_at": 120.0})
	var saved := {"version": 1, "phase": "qualifying", "setup": setup, "cars": cars, "tick": 440, "pending": 0.0, "rain": 0.0,
		"wetness": 0.0, "weather": fresh.weather.to_dict(), "events": [], "events_taken": 0, "raining": false}
	var sim := QualifyingSim.from_dict(saved)
	check(sim != null, "it would not load")
	if sim == null:
		return
	check_equal(sim.t, 110.0)
	check_shape("qualifying_state", sim.state())
	check_equal(_car(sim)["aero"], "straights", "the old setup number is understood")
	check_equal(_car(sim, "t2_2")["time_s"], 33.03, "a time already set is kept")
	check_equal(_car(sim, "t2_2")["attempts_left"], 2)
	check_equal(_car(sim)["attempts_left"], 3)
	check_equal(saved["cars"][3]["time"], 33.03, "the save itself was changed")
	for car in sim._cars:
		check(car["phase"] != 0 or car["go_at"] >= sim.t or car["runs"] == 0, "its next run is planned afresh")
	sim.run_to_end()
	for row: Dictionary in sim.result()["classification"]:
		check(row["time"] > 20.0 and row["time"] < 60.0, "%s has time %.1f" % [row["car_id"], row["time"]])
