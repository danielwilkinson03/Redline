extends TestCase
## What the player and the rivals learn about each other from race to race.

const Field := preload("res://tests/race/race_field.gd")


func _world() -> TeamWorld:
	var w := TeamWorld.create(4, [{"id": "cup", "tier": 1, "team_count": 10}])
	w.set_player_team(w.team_ids()[0])
	for t: Dictionary in w.state.teams.values():
		t.habits = {"early_pit": 0.5, "rain_gamble": 0.5, "aggression": 0.5, "team_orders": 0.5, "adapts": 0.5}
	return w


## A result where the player's two cars stop at these shares of a tire set's life, and each
## rival at its own.
func _result(w: TeamWorld, mine: Array, rivals: Dictionary = {}) -> Dictionary:
	var rows := []
	var events := []
	for entry: Dictionary in w.race_entries(w.team_ids()):
		rows.append({"car_id": entry.car_id, "team_id": entry.team_id, "driver_id": entry.driver_id,
			"position": rows.size() + 1, "dnf": false, "orders_against": 0})
		var uses: float = mine[rows.size() - 1] if entry.is_player else rivals.get(entry.team_id, 0.9)
		events.append({"t": 100.0, "lap": 5, "type": "pit_in", "car_id": entry.car_id, "data": {"tire": "steady", "used": uses}})
		events.append({"t": 110.0, "lap": 5, "type": "pit_stop", "car_id": entry.car_id, "data": {"tire": "sprint"}})
	return {"classification": rows, "events": events, "lap_log": []}


func test_rivals_learn_a_predictable_player() -> void:
	var w := _world()
	var quick: Dictionary = w.team(w.team_ids()[1])
	var slow: Dictionary = w.team(w.team_ids()[2])
	quick.habits.adapts = 0.95
	slow.habits.adapts = 0.3
	check_equal(RivalRules.reads(w, quick), {}, "nobody knows a new player")
	for race in 4:
		w.on_race_result(_result(w, [0.8, 0.82]))
	var read := RivalRules.reads(w, quick)
	check(read.sure > 0.8, "the quickest learner is nearly sure, got %.2f" % read.sure)
	check_near(read.stop, 0.81, 0.02)
	check(RivalRules.reads(w, slow).sure < read.sure, "others take longer")
	check(w.rival_notes(quick.id).reads_you != "", "and the player is told")
	check_equal(RivalRules.reads(w, w.team(w.player_team_id())), {}, "the player's own team needs no guess")


func test_varied_stops_cannot_be_read() -> void:
	var w := _world()
	for mine: Array in [[0.5, 1.0], [0.75, 1.1], [0.6, 0.95], [1.1, 0.5]]:
		w.on_race_result(_result(w, mine))
	check(RivalRules.reads(w, w.team(w.team_ids()[1])).sure < 0.15, "rivals should still be guessing")


func test_the_notebook_fills_in_with_evidence() -> void:
	var w := _world()
	var early: String = w.team_ids()[3]
	check_equal(w.rival_notes(early), {"races": 0, "notes": [] as Array[String], "reads_you": ""})
	w.on_race_result(_result(w, [0.9, 0.9], {early: 0.5}))
	check_equal(w.rival_notes(early).notes.size(), 0, "one race proves nothing")
	w.on_race_result(_result(w, [0.9, 0.9], {early: 0.5}))
	check_equal(w.rival_notes(early).notes, [RivalRules.HABITS["stops"][0]])
	check_equal(w.rival_notes(w.team_ids()[4]).notes.size(), 0, "ordinary teams get no note")


func test_races_not_watched_teach_nothing() -> void:
	var w := _world()
	var result := _result(w, [0.8, 0.8])
	result.erase("events")
	w.on_race_result(result)
	check(w.state.rival_book.is_empty() and w.state.player_book.stops.is_empty(), "nothing was seen")


func test_the_radio_record_and_trust_follow_the_race() -> void:
	var w := _world()
	var d: Dictionary = w.team_drivers(w.player_team_id())[0]
	var before: Dictionary = d.radio.duplicate()
	var same := {"position": 5, "dnf": false}
	DriverRules.after_race(d, same.merged({"radio_right": 2, "radio_wrong": 1, "trust_change": 3.0}), 5, false)
	check_equal(d.radio, {"right": before.right + 2, "wrong": before.wrong + 1})
	check_near(d.trust, 53.0, 0.001)


func test_past_records_fit_the_driver() -> void:
	var share := func(honesty: float) -> float:
		var right := 0
		var all := 0
		for i in 200:
			var record := RivalRules.past_record({"id": "x%d" % i, "age": 26, "honesty": honesty})
			right += record.right
			all += record.right + record.wrong
		return float(right) / all
	check(share.call(95.0) > share.call(35.0) + 0.2, "honest drivers have better records")
	var mixed := 0
	for i in 100:
		var record := RivalRules.past_record({"id": "x%d" % i, "age": 26, "honesty": 60.0})
		mixed += int(record.right > 0 and record.wrong > 0)
	check(mixed > 70, "most records should be mixed, got %d" % mixed)


func test_saves_from_before_this_still_load() -> void:
	var w := _world()
	var old := w.to_dict()
	old.version = 1
	old.erase("rival_book")
	old.erase("player_book")
	for t: Dictionary in old.teams.values():
		t.erase("player_read")
	for d: Dictionary in old.drivers.values():
		d.erase("radio")
	var again := TeamWorld.from_dict(TeamWorld.migrate(old, 1))
	check_equal(again.validate(), [] as Array[String])
	check(again.to_dict() == w.to_dict(), "the old save gained exactly the new fields")


func test_habits_show_in_real_races() -> void:
	# The same car, luck and field; only the habit differs.
	var used := {}
	for habit: float in [0.1, 0.9]:
		var total := 0.0
		for race_seed in 8:
			var setup := Field.setup(300 + race_seed)
			Field.set_weather(setup, 0.0)
			for entry: Dictionary in setup.entries:
				entry.habits = {"rain_gamble": 0.5, "early_pit": 0.5, "aggression": 0.5}
			setup.entries[9].habits.early_pit = habit
			setup.entries[9].car.reliability = 100
			var sim := RaceSim.create(setup)
			sim.run_to_end()
			var stops := sim.events.filter(func(e: Dictionary) -> bool: return e.type == "pit_in" and e.car_id == "t5_2")
			total += stops[0].data.used if not stops.is_empty() else 1.2
		used[habit] = total / 8.0
	check(used[0.1] > used[0.9] + 0.1, "late %.2f, early %.2f" % [used[0.1], used[0.9]])
