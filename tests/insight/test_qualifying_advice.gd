extends TestCase

const Field := preload("res://tests/race/race_field.gd")
const Rules := preload("res://core/race/race_rules.gd")
const SetupAdvice := preload("res://core/insight/setup_advice.gd")


func _session(engineer: int = 50, race_seed: int = 2, track: String = "cinder_quay") -> QualifyingSim:
	var setup := Field.setup(race_seed, track)
	Field.set_weather(setup, 0.0)
	setup["entries"] = [setup["entries"][0]]
	Field.give_player(setup, 0)
	setup["entries"][0]["crew"]["engineer"] = engineer
	return QualifyingSim.create(setup)


## The share of suggestions that name the setup that is really best, and of the "certain" ones.
func _right(engineer: int, laps: int) -> Array[float]:
	var right := 0
	var certain := 0
	var certain_right := 0
	var all := 0
	for id in Field.track_ids():
		for race_seed in 12:
			var sim := _session(engineer, race_seed, id)
			var said := SetupAdvice.suggest(sim.track, sim.setup, 0, 0.0, laps)
			var best := {"gears": Rules.GEARS[roundi(Rules.ideal_gears(sim.track.gear_need, 0.0)) + 1],
				"aero": Rules.AEROS[roundi(Rules.ideal_aero(sim.track.power_share, 0.0)) + 1]}
			for which: String in best:
				all += 1
				var good := int(said[which] == best[which])
				right += good
				if said[which + "_sure"] == "certain":
					certain += 1
					certain_right += good
	return [float(right) / all, float(certain_right) / maxi(1, certain)]


func test_a_better_engineer_and_more_laps_find_the_setup() -> void:
	var weak := _right(10, 0)
	var strong := _right(95, 0)
	var learned := _right(10, 9)
	check(strong[0] > weak[0] + 0.1, "engineer: %.2f against %.2f" % [strong[0], weak[0]])
	check(learned[0] > weak[0] + 0.1, "laps: %.2f against %.2f" % [learned[0], weak[0]])
	for seen: Array[float] in [weak, strong, learned]:
		check_equal(seen[1], 1.0, "certain means certain")


func test_the_suggestion_follows_the_rain() -> void:
	var sim := _session(100, 2, "longfall")
	check_equal(QualifyingAdvice.setup(sim, "t1_1")["aero"], "straights")
	check(Rules.ideal_aero(0.55, 1.0) < Rules.ideal_aero(0.55, 0.0) - 0.4, "a wet track wants more grip")


func test_comparing_laps_says_what_was_different() -> void:
	var sim := _session()
	sim.command({"type": "send", "car_id": "t1_1", "laps": 2, "gears": "acceleration", "aero": "neutral"})
	sim.advance(230.0)
	check(sim.command({"type": "send", "car_id": "t1_1", "laps": 1, "gears": "top_speed", "aero": "neutral"}), "second run")
	sim.advance(200.0)
	var laps := sim.laps_of("t1_1")
	check_equal(laps.size(), 3)
	var seen := QualifyingAdvice.compare(sim, "t1_1", 0, 2)
	check_near(seen["seconds"], laps[2]["time"] - laps[0]["time"], 0.0001)
	check_near(seen["sectors"][0] + seen["sectors"][1] + seen["sectors"][2], seen["seconds"], 0.0001)
	var ids: Array = seen["reasons"].map(func(r: Dictionary) -> String: return r["id"])
	check("gears" in ids and "track" in ids and not "aero" in ids, str(ids))
	check(not seen["fair"], "the track had changed too")
	check("tire_age" in QualifyingAdvice.compare(sim, "t1_1", 0, 1)["reasons"].map(func(r: Dictionary) -> String: return r["id"]), "tire age")
	check(QualifyingAdvice.compare(sim, "t1_1", 1, 1)["fair"], "a lap against itself")
	check_equal(QualifyingAdvice.compare(sim, "t1_1", 0, 9), {})


func test_a_wetter_track_can_help_wet_tires() -> void:
	var sim := _session()
	for wetness: float in [0.1, 0.3]:
		sim.command({"type": "send", "car_id": "t1_1", "tire": "wet"})
		sim.advance(260.0)
		sim._cars[0]["laps"][-1]["wetness"] = wetness
	var wet: Array = QualifyingAdvice.compare(sim, "t1_1", 0, 1)["reasons"].filter(func(r: Dictionary) -> bool: return r["id"] == "wetness")
	check_equal(wet.size(), 1)
	check_equal(wet[0]["helped"], "b")


func test_fuel_for_more_laps_is_not_mistaken_for_setup() -> void:
	var sim := _session()
	for laps in [3, 1]:
		check(sim.command({"type": "send", "car_id": "t1_1", "laps": laps}), "sent out")
		sim.advance(260.0)
	var seen := QualifyingAdvice.compare(sim, "t1_1", 0, 3)
	check(seen["reasons"].any(func(r: Dictionary) -> bool: return r["id"] == "fuel" and r["helped"] == "b"), str(seen))
	check(not seen["fair"], "the fuel was different")


func test_asking_changes_nothing() -> void:
	var a := _session()
	var b := _session()
	for sim: QualifyingSim in [a, b]:
		for step in 40:
			if sim == a:
				QualifyingAdvice.setup(sim, "t1_1")
				QualifyingAdvice.run(sim, "t1_1")
			if step == 10:
				QualifyingAdvice.sky(sim, "t1_1").look(sim.t, sim.rain)
			sim.advance(20.0)
	check_equal(Field.fingerprint(a.result()), Field.fingerprint(b.result()))


func test_the_race_setup_is_the_one_chosen() -> void:
	var setup := Field.setup()
	setup["entries"][0]["gears"] = "top_speed"
	setup["entries"][0]["aero"] = "cornering"
	setup["entries"][1]["setup"] = -0.6
	setup["entries"][2]["setup"] = 0.0
	var sim := RaceSim.create(setup)
	check_equal([sim.cars[0].gears, sim.cars[0].aero], [1, -1])
	check_equal([sim.cars[1].aero, sim.cars[2].aero], [-1, 0], "a setup number from an older game")
	var again := RaceSim.from_dict(sim.to_dict())
	check_equal([again.cars[0].gears, again.cars[0].aero], [1, -1], "after reopening")
