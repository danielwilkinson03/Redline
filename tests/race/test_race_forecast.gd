extends TestCase
## What the engineer says has to hold up against what the race then does.

const Field := preload("res://tests/race/race_field.gd")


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
			EngineerForecast.create(asked, "t3_1").outlook()
			RaceForecast.stop(asked, "t3_1")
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
			for event: Dictionary in sim.take_events():
				if event["type"] == "pit_in" and event["car_id"] == id:
					places = RaceForecast.stop(sim, id)["places"]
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


## A stop called early for rain must not be followed by advice to swap the same good tires again.
func test_good_tires_are_kept_when_the_planned_ones_are_wrong() -> void:
	var sim: RaceSim
	for worn: bool in [false, true]:
		var setup := Field.setup(3, "mirewater")
		Field.set_weather(setup, 1.0)
		Field.give_player(setup, 6, "wet", [{"lap": 3, "tire": "steady"}])
		sim = RaceSim.create(setup)
		var car := RaceForecast.car_of(sim, "t4_1")
		while car.pit_tire < 0:
			sim.advance(0.5)
		sim.wetness = 0.7
		sim.rain = 0.7
		car.wear = 1.2 if worn else 0.3
		var call_ := RaceCalls._put("plan", "test", sim, car, sim.state(), "Test")
		check_equal(call_["options"][0]["id"], "pit" if worn else "stay")
		check_equal(call_["text"].contains("I would stay out"), not worn, call_["text"])
		check(sim.command(call_["options"][0]["commands"][0]), "refused")
		check_equal(car.pit_tire, RaceCalls.Rules.Tire.WET if worn else -1)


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
			check_equal(call_["options"].filter(func(option: Dictionary) -> bool: return option["id"] == "stay").size(), 1)
			check(calls.still_open(call_, sim), "%s was closed as it opened" % call_["kind"])
			for command: Dictionary in call_["options"][i % 2]["commands"]:
				check_shape("command", command)
				check(sim.command(command), "%s was refused" % [command])
	check_between(asked / 8.0, 0.5, 6.0, "calls for one car in a race")


## Stopping whenever an honest driver asks must not throw places away.
func test_listening_to_an_honest_driver_costs_nothing() -> void:
	var ahead := 0.0
	for i in 16:
		var places := []
		for listens: bool in [false, true]:
			var setup := Field.setup(i * 17 + 2, ["cinder_quay", "mirewater", "harrow_stone", "longfall"][i % 4])
			var advice: Dictionary = RaceSim.create(setup).suggest_plans("t4_1")[0]
			Field.give_player(setup, 6, advice["start_tire"], advice["stops"])
			setup["entries"][6]["car"]["reliability"] = 100
			setup["entries"][6]["driver"]["honesty"] = 95
			var sim := RaceSim.create(setup)
			while not sim.is_finished():
				sim.advance(2.0)
				if listens and sim.cars[6].ask.get("kind", "") == "tires":
					sim.command({"type": "answer", "car_id": "t4_1", "value": "agree"})
			places.append(sim.cars[6].position)
		ahead += float(places[0] - places[1]) / 16.0
	check(ahead > -0.5, "listening costs %.1f places a race" % -ahead)
