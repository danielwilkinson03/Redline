extends TestCase
## What the engineer says has to hold up against what the race then does.

const Field := preload("res://tests/race/race_field.gd")


func test_likely_rain_comes_more_often_than_unlikely_rain() -> void:
	var said := [0.0, 0.0, 0.0]
	var came := [0.0, 0.0, 0.0]
	var count := [0, 0, 0]
	var setup := Field.setup(1, "mirewater")
	for i in 400:
		setup["seed"] = i * 7919 + 1
		var sim := RaceSim.create(setup)
		var times := [60.0, 160.0, 260.0, 360.0]
		var seen := RaceForecast.rain(sim, 70.0, false, 0.0, times)
		for t in times.size():
			var middle: float = (seen["low"][t] + seen["high"][t]) / 2.0
			var third := 0 if middle < 0.25 else (1 if middle < 0.5 else 2)
			said[third] += middle
			came[third] += float(sim.weather.rain_at(times[t]) > 0.03)
			count[third] += 1
	for third in 3:
		check(count[third] > 40, "too few to judge: %s" % [count])
		check_near(came[third] / count[third], said[third] / count[third], 0.2, "group %d" % third)
	check(came[2] < count[2], "the forecast gives the real weather away")


func test_better_engineers_and_nearer_rain_narrow_the_range() -> void:
	var sim := RaceSim.create(Field.setup(3, "mirewater"))
	var width := func(engineer: float, reader: bool, now: float) -> float:
		var seen := RaceForecast.rain(sim, engineer, reader, now, [300.0])
		return seen["high"][0] - seen["low"][0]
	check(width.call(90.0, false, 0.0) < width.call(20.0, false, 0.0), "skill does not help")
	check(width.call(50.0, true, 0.0) < width.call(50.0, false, 0.0), "reading rain does not help")
	check(width.call(50.0, false, 290.0) < width.call(50.0, false, 0.0), "waiting does not help")
	var now := RaceForecast.rain(sim, 20.0, false, 300.0, [300.0])
	check_near(now["high"][0], now["low"][0], 0.01, "the weather right now is not in doubt")


func test_asking_never_changes_the_race() -> void:
	var setup := Field.setup(11, "fernhollow")
	Field.give_player(setup, 4)
	var plain := RaceSim.create(setup)
	plain.run_to_end()
	var asked := RaceSim.create(setup)
	var calls := RaceCalls.new()
	while not asked.is_finished():
		asked.advance(0.5)
		var state := asked.state()
		calls.next(asked, state, {"t3_1": "Test"})
		if roundi(asked.t) % 10 == 0:
			RaceForecast.outlook(asked, 50.0, false)
			RaceForecast.stop(asked, "t3_1", state)
			RaceForecast.plans(asked, "t3_1", "steady")
	check_equal(Field.fingerprint(asked.result()), Field.fingerprint(plain.result()))


func test_plans_add_up_and_the_quickest_agrees_with_the_planner() -> void:
	for track: String in ["cinder_quay", "harrow_stone", "thimble_ring"]:
		var sim := RaceSim.create(Field.setup(2, track))
		for suggestion: Dictionary in sim.suggest_plans("t1_1"):
			var plans := RaceForecast.plans(sim, "t1_1", suggestion["start_tire"])
			check_equal(plans[0]["cost"], 0.0)
			check_equal(plans[0]["stops"].size(), suggestion["stops"].size(), "%s from %s" % [track, suggestion["start_tire"]])
			for plan in plans:
				var last := 0
				for stop: Dictionary in plan["stops"]:
					check(stop["lap"] > last and stop["lap"] < sim.laps, "a stop on lap %s" % stop["lap"])
					last = stop["lap"]


func test_the_rejoin_range_holds_when_rivals_stay_out() -> void:
	var held := 0
	var stops := 0
	for i in 12:
		var setup := Field.setup(i * 7 + 1, ["cinder_quay", "lantern_row"][i % 2])
		Field.set_weather(setup, 0.0)
		Field.give_player(setup, i, "steady", [{"lap": 2, "tire": "steady"}])
		var id: String = setup["entries"][i]["car_id"]
		var sim := RaceSim.create(setup)
		var places := {}
		var rival_stopped := false
		while not sim.is_finished() and sim.t < 150.0:
			sim.advance(0.25)
			var state := sim.state()
			for event: Dictionary in sim.take_events():
				if event["type"] == "pit_in" and event["car_id"] == id:
					places = RaceForecast.stop(sim, id, state)["places"]
				elif event["type"] == "pit_in":
					rival_stopped = true
				elif event["type"] == "pit_out" and event["car_id"] == id and not rival_stopped:
					stops += 1
					held += int(event["data"]["position"] >= places["low"] and event["data"]["position"] <= places["high"])
	check(stops >= 8, "only %d clean stops" % stops)
	check(held >= stops * 0.8, "held %d of %d" % [held, stops])


func test_a_planned_stop_for_the_wrong_tires_offers_the_right_ones() -> void:
	var offered := 0
	for i in 12:
		var setup := Field.setup(i * 13 + 3, "mirewater")
		Field.set_weather(setup, 1.0)
		Field.give_player(setup, 6, "steady", [{"lap": 2, "tire": "steady"}])
		var sim := RaceSim.create(setup)
		var calls := RaceCalls.new()
		while not sim.is_finished() and RaceForecast.car_of(sim, "t4_1").laps_done < 3:
			sim.advance(0.5)
			var call_ := calls.next(sim, sim.state(), {"t4_1": "Test"})
			var car := RaceForecast.car_of(sim, "t4_1")
			if call_.is_empty() or car.pit_tire < 0 or RaceCalls._suits(sim, car.pit_tire):
				continue
			offered += 1
			check_equal(call_["options"][0]["commands"][0]["tire"], "wet", call_["kind"])
			check(call_["options"][0]["note"].contains("wet"), call_["options"][0]["note"])
			check(sim.command(call_["options"][0]["commands"][0]), "refused")
	check(offered >= 2, "only came up %d times" % offered)


func test_a_safety_car_call_closes_when_it_goes_in() -> void:
	var setup := Field.setup(4)
	Field.give_player(setup, 6)
	var sim := RaceSim.create(setup)
	sim.advance(20.0)
	var call_ := {"car_id": "t4_1", "kind": "safety_car", "lap": 9}
	sim.safety_car = true
	check(RaceCalls.new().still_open(call_, sim), "closed too soon")
	sim.safety_car = false
	check(not RaceCalls.new().still_open(call_, sim), "still promising a cheap stop")


func test_calls_are_few_and_every_answer_is_a_real_command() -> void:
	var asked := 0
	for i in 8:
		var setup := Field.setup(i * 31 + 5, ["cinder_quay", "mirewater", "harrow_stone", "longfall"][i % 4])
		Field.give_player(setup, 6)
		var sim := RaceSim.create(setup)
		var calls := RaceCalls.new()
		while not sim.is_finished():
			sim.advance(0.5)
			var call_ := calls.next(sim, sim.state(), {"t4_1": "Test"})
			if call_.is_empty():
				continue
			asked += 1
			check_equal(call_["options"][1]["id"], "stay")
			check(calls.still_open(call_, sim), "%s was closed as it opened" % call_["kind"])
			for command: Dictionary in call_["options"][i % 2]["commands"]:
				check_shape("command", command)
				check(sim.command(command), "%s was refused" % [command])
	check_between(asked / 8.0, 0.5, 6.0, "calls for one car in a race")
