extends TestCase

const Field := preload("res://tests/race/race_field.gd")


func _run(setup: Dictionary) -> RaceSim:
	var sim := RaceSim.create(setup)
	sim.run_to_end()
	return sim


func _row(sim: RaceSim, car_id: String) -> Dictionary:
	for row: Dictionary in sim.result()["classification"]:
		if row["car_id"] == car_id:
			return row
	return {}


func _dry(race_seed: int = 3) -> Dictionary:
	var setup := Field.setup(race_seed)
	Field.set_weather(setup, 0.0)
	return setup


func test_shapes_match_the_shared_ones() -> void:
	check_shape("race_setup", Field.setup())
	var sim := RaceSim.create(Field.setup())
	check_equal(sim.state()["phase"], "grid")
	check_shape("race_state", sim.state())
	for i in 9:
		sim.advance(60.0)
		check_shape("race_state", sim.state())
	sim.run_to_end()
	check_shape("race_state", sim.state())
	check_shape("race_result", sim.result())


func test_runs_the_shared_sample_setup() -> void:
	var sim := _run(SampleData.race_setup())
	check(sim.is_finished(), "race should finish")
	check_shape("race_result", sim.result())


func test_same_seed_same_race() -> void:
	var first := _run(Field.setup(11)).result()
	check_equal(JSON.stringify(_run(Field.setup(11)).result(), "", true, true), JSON.stringify(first, "", true, true))
	check(JSON.stringify(_run(Field.setup(12)).result()) != JSON.stringify(first), "another seed should differ")


func test_playing_speed_does_not_change_the_race() -> void:
	var whole := _run(Field.setup(4)).result()
	for step: float in [0.1, 0.7, 13.0]:
		var sim := RaceSim.create(Field.setup(4))
		while not sim.is_finished():
			sim.advance(step)
		check_equal(JSON.stringify(sim.result()), JSON.stringify(whole), "step %s" % step)


func test_result_makes_sense() -> void:
	for race_seed in [1, 2]:
		var sim := _run(Field.setup(race_seed))
		var result := sim.result()
		var seen := {}
		var last_time := 0.0
		for i in 20:
			var row: Dictionary = result["classification"][i]
			seen[row["car_id"]] = true
			check_equal(row["position"], i + 1)
			if not row["dnf"]:
				var total := 0.0
				for lap: Dictionary in result["lap_log"]:
					if lap["car_id"] == row["car_id"]:
						total += lap["time"]
				check_near(total, row["time"], 0.001, "laps should add up to the finish time")
				if row["laps"] == sim.laps:
					check(row["time"] >= last_time, "finishers in time order")
					last_time = row["time"]
		check_equal(seen.size(), 20, "every car once")
		check_between(sim.flag_time / 60.0, 6.0, 8.5, "race length in minutes")


func test_leaving_and_resuming_changes_nothing() -> void:
	# Seed 4 at a rainy track, with player calls waiting, saved at many moments.
	var make := func() -> RaceSim:
		var setup := Field.setup(4, "mirewater")
		Field.set_weather(setup, 1.0, 1.0)
		Field.give_player(setup, 6, "steady", [{"lap": 6, "tire": "sprint"}])
		return RaceSim.create(setup)
	var calls := func(sim: RaceSim, second: int) -> void:
		if second == 30:
			sim.command({"type": "pace", "car_id": "t4_1", "value": "attack"})
		if second == 90:
			sim.command({"type": "pit", "car_id": "t4_1", "tire": "wet", "crew": "quick"})
		if second == 150:
			sim.command({"type": "order", "car_id": "t4_1", "value": "hold"})
	var straight: RaceSim = make.call()
	for second in 700:
		calls.call(straight, second)
		straight.advance(1.0)
	var want := Field.fingerprint(straight.result())
	# Saves use Godot's binary form, which is exact. JSON rounds the last digit, so it only comes close.
	for as_json: bool in [true, false]:
		var sim: RaceSim = make.call()
		for second in 700:
			calls.call(sim, second)
			sim.advance(1.0)
			if second % (97 if as_json else 31) == 0:
				var saved := sim.to_dict()
				if as_json:
					saved = JSON.parse_string(JSON.stringify(saved, "", true, true))
				else:
					saved = bytes_to_var(var_to_bytes(saved))
				sim = RaceSim.from_dict(saved)
		if not as_json:
			check_equal(Field.fingerprint(sim.result()), want, "as bytes")
		check_near(sim.flag_time, straight.flag_time, 0.001, "winner's time")


func test_damaged_saves_are_refused() -> void:
	var good := RaceSim.create(Field.setup()).to_dict()
	check(RaceSim.from_dict(good) != null, "a good save loads")
	check(RaceSim.from_dict({}) == null, "empty")
	for key: String in ["setup", "cars", "weather", "race_order", "tick"]:
		var broken := good.duplicate(true)
		broken.erase(key)
		check(RaceSim.from_dict(broken) == null, "missing " + key)
	var short_cars := good.duplicate(true)
	short_cars["cars"].pop_back()
	check(RaceSim.from_dict(short_cars) == null, "a car missing")
	var bare_car := good.duplicate(true)
	bare_car["cars"][3].erase("wear")
	check(RaceSim.from_dict(bare_car) == null, "a car with a part missing")


func test_cars_move_smoothly_all_race() -> void:
	# Sampled 60 times a second, as the live view does. The middle of the race is fast-forwarded.
	var sim := RaceSim.create(_dry())
	var length := sim.track.length
	var before := {}
	var sideways := 0.0
	while sim.flag_time < 0.0 or sim.t < sim.flag_time + 45.0:
		if sim.t > 25.0 and sim.t < 90.0 or sim.t > 200.0 and sim.flag_time < 0.0 and sim.cars[sim._leader()].laps_done < sim.laps - 1:
			sim.advance(1.0)
			before = {}
			continue
		sim.advance(1.0 / 60.0)
		for car: Dictionary in sim.state()["cars"]:
			var id: String = car["car_id"]
			if before.has(id) and car["status"] != "out":
				var moved := fposmod(car["lap_m"] - before[id][0] + 50.0, length) - 50.0
				if absf(moved - car["speed"] / 60.0) > 0.4 or moved < -0.001:
					check(false, "%s moved %.2f m at %.1f m/s, %.2f s (%s)" % [id, moved, car["speed"], sim.t, car["status"]])
					return
				sideways = maxf(sideways, absf(car["lateral"] - before[id][1]))
			before[id] = [car["lap_m"], car["lateral"]]
	check_between(sideways, 0.0, 0.05, "sideways step in one frame")


func test_nothing_counts_after_the_finish() -> void:
	var sim := _run(Field.setup(4, "mirewater"))
	var result := Field.fingerprint(sim.result())
	sim.advance(200.0)
	check_equal(Field.fingerprint(sim.result()), result)


func test_calls_are_checked() -> void:
	var setup := _dry()
	Field.give_player(setup, 0)
	var sim := RaceSim.create(setup)
	sim.advance(5.0)
	check(not sim.command({"type": "pace", "car_id": "nobody", "value": "save"}), "unknown car")
	check(not sim.command({"type": "pace", "car_id": "t1_1", "value": "warp"}), "unknown pace")
	check(not sim.command({"type": "pit", "car_id": "t1_1", "tire": "square"}), "unknown tire")
	check(not sim.command({"type": "cancel_pit", "car_id": "t1_1"}), "nothing to cancel")
	check(not sim.command({"type": "dance", "car_id": "t1_1"}), "unknown call")
	check(sim.command({"type": "pit", "car_id": "t1_1", "tire": "sprint", "crew": "quick"}), "a good stop")
	check(sim.command({"type": "cancel_pit", "car_id": "t1_1"}), "cancelling it")
	sim.run_to_end()
	check_equal(_row(sim, "t1_1")["stops"], 0, "a cancelled stop never happens")


func test_pit_call_changes_tires() -> void:
	var setup := _dry()
	Field.give_player(setup, 0)
	var sim := RaceSim.create(setup)
	sim.advance(40.0)
	sim.command({"type": "pit", "car_id": "t1_1", "tire": "sprint"})
	sim.advance(80.0)
	var car: Dictionary = sim.state()["cars"].filter(func(c: Dictionary) -> bool: return c["car_id"] == "t1_1")[0]
	check_equal(car["tire"], "sprint")
	check_equal(car["stops"], 1)
	check(car["tire_wear"] < 0.4, "fresh tires")


func test_no_pit_stop_on_the_last_lap() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 12, "tire": "sprint"}])
	var sim := RaceSim.create(setup)
	while sim.cars[0].laps_done < sim.laps - 1:
		sim.advance(1.0)
	check(not sim.command({"type": "pit", "car_id": "t1_1", "tire": "sprint"}), "too late to stop")
	sim.run_to_end()
	check_equal(_row(sim, "t1_1")["stops"], 0)


func test_plan_is_followed() -> void:
	var setup := _dry()
	Field.give_player(setup, 4, "sprint", [{"lap": 4, "tire": "steady"}, {"lap": 9, "tire": "sprint"}])
	var sim := _run(setup)
	var laps: Array = sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "pit_in" and e["car_id"] == "t3_1") \
		.map(func(e: Dictionary) -> int: return e["lap"])
	check_equal(laps, [4, 9])


func test_pace_trades_speed_for_wear_and_fuel() -> void:
	var results := {}
	for pace: String in ["save", "steady", "attack"]:
		var setup := _dry()
		Field.give_player(setup, 0)
		var sim := RaceSim.create(setup)
		sim.command({"type": "pace", "car_id": "t1_1", "value": pace})
		sim.advance(110.0)
		results[pace] = [sim.cars[0].dist, sim.cars[0].wear, sim.cars[0].fuel]
	check(results["attack"][0] > results["steady"][0] and results["steady"][0] > results["save"][0], "attack is fastest")
	check(results["attack"][1] > results["steady"][1] and results["steady"][1] > results["save"][1], "attack wears tires most")
	check(results["attack"][2] < results["steady"][2] and results["steady"][2] < results["save"][2], "attack burns most fuel")


func test_always_attacking_runs_short_of_fuel() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 6, "tire": "steady"}])
	setup["entries"][0]["car"]["reliability"] = 100
	var sim := RaceSim.create(setup)
	sim.command({"type": "pace", "car_id": "t1_1", "value": "attack"})
	sim.run_to_end()
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "fuel_short" and e["car_id"] == "t1_1"), "should run short")


func test_hold_order_stops_teammates_racing() -> void:
	for race_seed in 5:
		var setup := _dry(race_seed)
		Field.give_player(setup, 2)
		Field.give_player(setup, 3)
		var sim := RaceSim.create(setup)
		check(sim.command({"type": "order", "car_id": "t2_1", "value": "hold"}), "order taken")
		sim.run_to_end()
		var broken := sim.events.filter(func(e: Dictionary) -> bool:
			return e["type"] == "overtake" and e["car_id"].begins_with("t2_") and e["other_id"].begins_with("t2_") and e["reason"] != "mistake")
		check(broken.is_empty(), "teammates passed each other in seed %d" % race_seed)


func test_let_by_order_swaps_or_is_refused() -> void:
	var swapped := 0
	var refused := 0
	for race_seed in 12:
		var setup := _dry(race_seed)
		for i in [2, 3]:
			Field.give_player(setup, i)
			setup["entries"][i]["driver"]["trust"] = 100 if race_seed < 6 else 0
		var sim := RaceSim.create(setup)
		sim.advance(45.0)
		var first := sim.cars[2] if sim.cars[2].position < sim.cars[3].position else sim.cars[3]
		var second := sim.cars[first.mate]
		check(not sim.command({"type": "order", "car_id": second.car_id, "value": "let_by"}), "the car behind cannot yield")
		check(sim.command({"type": "order", "car_id": first.car_id, "value": "let_by"}), "the car in front can")
		sim.advance(60.0)
		swapped += first.orders_against
		refused += int(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "order_refused"))
		if race_seed < 6:
			check_equal(refused, 0, "a trusting driver obeys")
	check(swapped >= 3, "swaps should happen, got %d" % swapped)
	check(refused >= 1, "a driver with no trust sometimes refuses")


func test_safety_car_closes_the_field_and_stops_passing() -> void:
	var setup := _dry(9)
	setup["track"]["safety_car_chance"] = 1.0
	var sim: RaceSim
	for race_seed in range(9, 40):
		setup["seed"] = race_seed
		sim = _run(setup)
		if sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "safety_car_in"):
			break
	var out := false
	var seen := false
	for event in sim.events:
		if event["type"] == "safety_car_out":
			out = true
			seen = true
		elif event["type"] == "safety_car_in":
			out = false
		elif event["type"] == "overtake":
			check(not out, "passed behind the safety car")
	check(seen, "no safety car in 30 races")


func test_wet_tires_win_in_the_wet_only() -> void:
	for wet: bool in [true, false]:
		var times := {}
		for tire: String in ["wet", "steady"]:
			var setup := _dry()
			if wet:
				setup["track"]["weather"] = {"rain_chance": 0.0}
			Field.give_player(setup, 0, tire)
			var sim := RaceSim.create(setup)
			if wet:
				sim.weather.showers.append({"start": -20.0, "end": 9000.0, "intensity": 0.7})
				sim.wetness = 0.7
			sim.advance(150.0)
			times[tire] = sim.cars[0].dist
		check((times["wet"] > times["steady"]) == wet, "wet track: %s, %s" % [wet, times])


func test_one_call_does_not_change_other_luck() -> void:
	# Retirements by reliability come from the car's own rolls, so a rival's pace change leaves them alone.
	var plain := _dry(21)
	var car_ids := func(sim: RaceSim) -> Array:
		return sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "trouble").map(func(e: Dictionary) -> String: return e["car_id"])
	for entry: Dictionary in plain["entries"]:
		entry["car"]["reliability"] = 5
	Field.give_player(plain, 19)
	var first := RaceSim.create(plain)
	first.advance(100.0)
	var second := RaceSim.create(plain)
	second.command({"type": "pace", "car_id": "t10_2", "value": "save"})
	second.advance(100.0)
	check_equal(car_ids.call(second), car_ids.call(first))
	check_equal(second.weather.to_dict(), first.weather.to_dict())


func test_every_track_runs_a_full_race() -> void:
	for id in Field.track_ids():
		var sim := _run(Field.setup(6, id))
		var finished: Array = sim.result()["classification"].filter(func(row: Dictionary) -> bool: return not row["dnf"])
		check(finished.size() >= 12, "%s: only %d finished" % [id, finished.size()])
		check(sim.t < 900.0, "%s took %.0f s" % [id, sim.t])
		check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "overtake"), "%s: no overtakes" % id)


func test_suggested_plans_beat_never_stopping() -> void:
	var sim := RaceSim.create(_dry())
	var plans := sim.suggest_plans("t1_1")
	check_equal(plans.size(), 3)
	check(plans[0]["cost"] <= plans[1]["cost"], "quickest first")
	var times: Array[float] = []
	for plan: Array in [plans[0]["stops"], []]:
		var setup := _dry()
		setup["entries"][0]["car"]["reliability"] = 100
		Field.give_player(setup, 0, plans[0]["start_tire"] if not plan.is_empty() else "steady", plan)
		var car := _run(setup).cars[0]
		times.append(car.finish_time + (12 - car.laps_done) * 34.0)
	check(times[0] < times[1] - 8.0, "stopping %.1f s, not stopping %.1f s" % times)


func test_events_are_handed_over_once() -> void:
	var sim := RaceSim.create(Field.setup())
	sim.advance(100.0)
	var first := sim.take_events()
	check(not first.is_empty(), "something happened")
	check(sim.take_events().is_empty(), "nothing new")
	sim.run_to_end()
	check_equal(first.size() + sim.take_events().size(), sim.events.size())


func test_repeating_a_call_while_paused_changes_nothing() -> void:
	var setup := _dry()
	Field.give_player(setup, 0)
	var sim := RaceSim.create(setup)
	sim.advance(100.0)
	sim.command({"type": "pace", "car_id": "t1_1", "value": "save"})
	var heat := sim.cars[0].heat
	var lost := sim.cars[0].lap_lost.duplicate()
	for i in 50:
		sim.command({"type": "pace", "car_id": "t1_1", "value": "save"})
	check_equal(sim.cars[0].heat, heat, "engine heat")
	check_equal(sim.cars[0].lap_lost, lost, "time lost")


func test_a_stop_can_be_planned_for_any_lap() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 1, "tire": "sprint"}, {"lap": 2, "tire": "steady"}])
	var sim := _run(setup)
	var laps: Array = sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "pit_in" and e["car_id"] == "t1_1") \
		.map(func(e: Dictionary) -> int: return e["lap"])
	check_equal(laps, [1, 2])


func test_a_called_stop_replaces_the_next_planned_one() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 4, "tire": "sprint"}, {"lap": 9, "tire": "sprint"}])
	var sim := RaceSim.create(setup)
	while sim.cars[0].laps_done < 2:
		sim.advance(1.0)
	sim.command({"type": "pit", "car_id": "t1_1", "tire": "steady"})
	sim.run_to_end()
	check_equal(_row(sim, "t1_1")["stops"], 2, "laps 3 and 9 only")
	check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "plan_dropped"), "the player is told")


func test_a_called_stop_replaces_any_planned_before_the_new_tires_are_half_worn() -> void:
	for lap: int in [6, 10]:
		var setup := _dry()
		Field.give_player(setup, 0, "steady", [{"lap": lap, "tire": "steady"}])
		var sim := RaceSim.create(setup)
		while sim.cars[0].laps_done < 2:
			sim.advance(1.0)
		sim.command({"type": "pit", "car_id": "t1_1", "tire": "steady"})
		sim.run_to_end()
		check_equal(_row(sim, "t1_1")["stops"], 1 if lap == 6 else 2, "planned for lap %d" % lap)


func test_changing_a_planned_stop_keeps_the_later_ones() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 3, "tire": "steady"}, {"lap": 6, "tire": "steady"}])
	var sim := RaceSim.create(setup)
	while sim.cars[0].pit_tire < 0:
		sim.advance(1.0)
	sim.command({"type": "pit", "car_id": "t1_1", "tire": "steady", "crew": "quick"})
	sim.run_to_end()
	check_equal(_row(sim, "t1_1")["stops"], 2)


func test_gaps_hold_still_after_the_finish() -> void:
	var sim := RaceSim.create(_dry())
	while sim.flag_time < 0.0:
		sim.advance(0.25)
	sim.advance(20.0)
	var early := {}
	for car: Dictionary in sim.state()["cars"]:
		if car["status"] == "finished":
			early[car["car_id"]] = car["gap_leader_s"]
	check(early.size() > 2, "several home")
	sim.run_to_end()
	for car: Dictionary in sim.state()["cars"]:
		if early.has(car["car_id"]):
			check_near(car["gap_leader_s"], early[car["car_id"]], 0.0001, "gap stays put")
	check(sim.state()["cars"][2]["gap_leader_s"] > 0.0, "third is behind the winner")


func test_lap_log_credits_the_tires_the_lap_was_driven_on() -> void:
	var setup := _dry()
	Field.give_player(setup, 0, "steady", [{"lap": 5, "tire": "sprint"}])
	var rows := _run(setup).lap_log.filter(func(row: Dictionary) -> bool: return row["car_id"] == "t1_1")
	check_equal(rows[4]["tire"], "steady")
	check_equal(rows[4]["tire_age"], 5)
	check(rows[4]["wear"] > rows[3]["wear"], "worn tires on the lap into the pits")
	check_equal(rows[5]["tire"], "sprint")
	check_equal(rows[5]["tire_age"], 1)


## Cars move one after another within a step, about 20 m each, so a pass has to be judged on where
## both will be at the end of it. Judged too soon, the same pass was counted again and again.
func test_a_pass_is_counted_once_and_only_when_ahead() -> void:
	for id: String in ["saffron_wells", "lantern_row"]:
		for race_seed in 3:
			var sim := RaceSim.create(Field.setup(1000 + race_seed, id))
			var by_id := {}
			for car in sim.cars:
				by_id[car.car_id] = car
			var latest := {}
			var passes := 0
			var seen := 0
			while not sim.is_finished():
				sim.advance(RaceSim.DT)
				for event: Dictionary in sim.events.slice(seen):
					if event["type"] != "overtake":
						continue
					passes += 1
					var pair := [event["car_id"], event["other_id"]]
					check(by_id[pair[0]].dist > by_id[pair[1]].dist, "%s %d: passed at %.2f while still behind" % [id, race_seed, event["t"]])
					pair.sort()
					check(latest.get(pair, "") != event["car_id"] or event["t"] - latest[[pair]] > 30.0,
						"%s %d: the same pass counted twice at %.2f" % [id, race_seed, event["t"]])
					latest[pair] = event["car_id"]
					latest[[pair]] = event["t"]
				seen = sim.events.size()
			check(passes > 0, "nobody passed anyone")


func test_places_lost_on_the_road_are_all_logged() -> void:
	# Replays the overtakes and checks that they explain each change of order between two running cars.
	# A car can slip past two at once and log only one. Measured over 60 races that is 1.3% of passes,
	# so several races are counted together: a single one has too few passes to judge a rate.
	var missed := 0
	var changes := 0
	for race_seed in [3, 5, 8, 11]:
		var sim := RaceSim.create(_dry(race_seed))
		sim.advance(10.0)
		var place := {}
		while sim.flag_time < 0.0:
			for car in sim.cars:
				place[car.index] = car.dist
			var seen := sim.events.size()
			sim.advance(10.0)
			var fresh := sim.events.slice(maxi(0, seen - 12))
			for a in sim.cars:
				for b in sim.cars:
					if a == b or a.status != 0 or b.status != 0 or a.tire_m < 1500.0 or b.tire_m < 1500.0:
						continue
					if place[a.index] < place[b.index] and a.dist > b.dist + 10.0:
						changes += 1
						if not fresh.any(func(e: Dictionary) -> bool:
								return e["type"] == "overtake" and e["car_id"] == a.car_id and e["other_id"] == b.car_id):
							missed += 1
	check(changes > 100, "some passes to check")
	check(missed <= changes / 25, "%d of %d passes not logged" % [missed, changes])


func test_hold_stops_a_pass_already_under_way() -> void:
	var sim := RaceSim.create(_dry())
	sim.advance(60.0)
	sim.cars[2].passing = 3
	sim.command({"type": "order", "car_id": "t2_2", "value": "hold"})
	check_equal(sim.cars[2].passing, -1)


func test_fastest_lap_goes_to_a_finisher() -> void:
	var sim := _run(_dry())
	sim.cars[7].status = 3
	sim.cars[7].best_lap = 1.0
	check(sim.result()["fastest_lap_driver_id"] != sim.cars[7].driver_id, "a retired car cannot hold it")
