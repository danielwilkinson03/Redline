extends TestCase
## The smoothness test must keep running the race screen players get.


func test_it_runs_the_real_race_screen_to_a_verdict() -> void:
	for worst: bool in [false, true]:
		var test: Control = load("res://perf/smoothness_test.tscn").instantiate()
		test.warmup_seconds = 0.3
		test.test_seconds = 0.6
		test.worst_case = worst
		tree.root.add_child(test)
		await tree.process_frame
		check_equal(test._app.current, "race")
		var race: LiveConnector = test._app.connector
		check_equal(race._view._camera.mode(), "overhead", "the first camera")
		check_equal(race._state["cars"].size(), 20, "cars")
		check_equal(race._sim.rain > 0.9, worst, "heavy rain")
		check_equal(race._state["cars"].filter(func(car: Dictionary) -> bool: return car["tire"] == "wet").size(), 20 if worst else 0, "cars on wet tires")
		race = null
		for frame in 2000:
			if not test._running:
				break
			await tree.process_frame
		check(not test._running, "the test should finish")
		check(test._verdict_label.text != "", "the test should give a verdict")
		check(test._app == null, "the race should be closed")
		check(not tree.quit_on_go_back, "back should lead to the game, not close it")
		test.free()
	check(not DirAccess.dir_exists_absolute("user://smoothness_test/career"), "its save should be erased")


func test_a_whole_test_answers_questions_and_never_stops() -> void:
	var test: Control = load("res://perf/smoothness_test.tscn").instantiate()
	test.worst_case = true
	tree.root.add_child(test)
	await tree.process_frame
	for second in 69 * 10:
		test._show_race(0.1)
		check(test._app.screen.data.get("call") == null, "a question was left open")
		check(not test._app.screen.data.paused, "the race was paused")
		check_equal(test._app.connector._view.followed_car(), test._followed)
	check(test._app.connector._sim.t > 60.0, "the race should have run for a minute")
	test.free()


func test_coming_back_to_the_app_starts_the_minute_again() -> void:
	var test: Control = load("res://perf/smoothness_test.tscn").instantiate()
	tree.root.add_child(test)
	await tree.process_frame
	var first: int = test._app.get_instance_id()
	test._elapsed = 30.0
	test.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await tree.process_frame
	await tree.process_frame
	check(test._elapsed < 5.0, "the minute should start again")
	check(not is_instance_id_valid(first), "the first race should be gone")
	check(test._running and test._app.current == "race", "a new race should be running")
	test.free()
