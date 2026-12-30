extends TestCase
## The debrief must account for every place, and its "what if" answers must be trustworthy.

const Field := preload("res://tests/race/race_field.gd")


func _setup(race_seed: int, track_id := "cinder_quay") -> Dictionary:
	var setup := Field.setup(race_seed, track_id)
	setup["player_team_id"] = "t4"
	var half: int = setup["laps"] / 2
	Field.give_player(setup, 6, "sprint", [{"lap": half, "tire": "sprint"}])
	Field.give_player(setup, 7, "steady", [{"lap": half, "tire": "steady"}])
	return setup


func _race(setup: Dictionary) -> Dictionary:
	var sim := RaceSim.create(setup)
	sim.run_to_end()
	return sim.result()


func test_every_place_is_accounted_for() -> void:
	var retired := 0
	for i in 12:
		var setup := _setup(300 + i, Field.track_ids()[i])
		if i % 3 == 0:
			Field.set_weather(setup, 1.0, 1.0)
		if i % 3 == 1:
			setup["entries"][6]["car"]["reliability"] = 0
		var debrief := RaceDebrief.create(setup, _race(setup))
		var report := debrief.report()
		for car: Dictionary in report["cars"]:
			retired += int(car["status"] == "retired")
			var all := 0
			for moment in debrief.moments_of(car["car_id"]):
				all += moment["places"]
			var shown := 0
			for moment: Dictionary in report["moments"]:
				if moment["car_id"] == car["car_id"]:
					shown += moment["places"]
					check(moment["title"] != "" and moment["text"] != "", "words for each moment")
			check_equal(all, car["grid"] - car["position"], "race %d, %s, all moments" % [i, car["driver"]])
			check_equal(shown, car["grid"] - car["position"], "race %d, %s, moments shown" % [i, car["driver"]])
	check(retired > 0, "the races should include a retirement")


func test_the_report_fits_the_debrief_screen() -> void:
	var setup := _setup(41)
	var report := RaceDebrief.create(setup, _race(setup)).report()
	check(report.has_all(["headline", "cars", "field", "lines", "marks", "moments"]), "keys the screen reads")
	check_equal(report["cars"].size(), 2)
	check_equal(report["field"], 20)
	for i in 2:
		var line: Dictionary = report["lines"][i]
		check_equal(line["values"][0], report["cars"][i]["grid"], "a line starts at the grid")
		if report["cars"][i]["status"] == "finished":
			check_equal(line["values"][-1], report["cars"][i]["position"], "and ends at the finish")
	check_equal(report["marks"][0]["text"], "Start")
	check_equal(report["marks"][-1]["text"], "Finish")


func test_retiring_from_last_place_is_still_explained() -> void:
	var setup := _setup(41)
	setup["player_team_id"] = "t10"
	Field.give_player(setup, 19, "steady")
	var result := _race(setup)
	# Rewrite the last car's race as a breakdown on lap 3, with nobody left behind it to lose a place to.
	var row: Dictionary = result["classification"].filter(func(r: Dictionary) -> bool: return r["car_id"] == "t10_2")[0]
	result["classification"].erase(row)
	result["classification"].append(row)
	for i in 20:
		result["classification"][i]["position"] = i + 1
		result["classification"][i]["grid"] = i + 1
	row.merge({"dnf": true, "status": "retired", "dnf_cause": "mechanical", "laps": 2}, true)
	result["lap_log"] = result["lap_log"].filter(func(r: Dictionary) -> bool: return r["car_id"] != "t10_2" or r["lap"] < 3)
	result["events"].append({"t": 90.0, "lap": 3, "type": "retired", "car_id": "t10_2", "reason": "heat", "data": {"cause": "mechanical"}})
	var report := RaceDebrief.create(setup, result).report()
	var told: Array = report["moments"].filter(func(m: Dictionary) -> bool: return m["kind"] == "retired")
	check_equal(told.size(), 1, "the breakdown is told")
	check(told[0]["text"].contains("broke down on lap 3"), told[0]["text"])


func test_nothing_to_explain_after_a_quick_result() -> void:
	check_equal(RaceDebrief.create(_setup(41), {"classification": [{}], "lap_log": [], "events": []}), null)


func test_what_if_finds_a_wasted_stop() -> void:
	# Luck hides the waste in about one race in three, so one race can't settle this.
	var better := 0
	for i in 8:
		var setup := _setup(77 + i)
		Field.set_weather(setup, 0.0)
		# Two stops two laps apart: the first one is thrown away.
		setup["entries"][6]["plan"] = [{"lap": 5, "tire": "steady"}, {"lap": 7, "tire": "steady"}]
		var asking := RaceWhatIf.create(setup, _race(setup), [{"car_id": "t4_1", "stop": 0}])
		check(asking.prepare(), "race %d should replay exactly" % i)
		asking.put(0, asking.work_out(0))
		var verdict: String = asking.details("t4_1", 0)["verdict"]
		check(verdict != "worse", "race %d: %s" % [i, asking.answer("t4_1", 0)])
		better += int(verdict == "better")
	check(better >= 4, "only %d of 8 races found the wasted stop" % better)


func test_a_race_with_calls_replays_exactly() -> void:
	var setup := _setup(12)
	var sim := RaceSim.create(setup)
	sim.advance(33.3)
	check(sim.command({"type": "pace", "car_id": "t4_1", "value": "attack"}), "pace call")
	sim.advance(40.1)
	check(sim.command({"type": "pit", "car_id": "t4_2", "tire": "sprint", "crew": "quick"}), "pit call")
	check(sim.command({"type": "order", "car_id": "t4_1", "value": "hold"}), "team order")
	sim.advance(70.0)
	check(sim.command({"type": "pace", "car_id": "t4_1", "value": "save"}), "second pace call")
	sim.run_to_end()
	var result := sim.result()
	var asked: Array[Dictionary] = [{"car_id": "t4_2", "stop": 0}]
	check(RaceWhatIf.create(setup, result, asked).prepare(), "replay with the player's calls")

	result["lap_log"][50]["t"] += 0.5
	var damaged := RaceWhatIf.create(setup, result, asked)
	damaged.work_out_all()
	check_equal(damaged.answer("t4_2", 0), "", "no answer when the replay does not match")
