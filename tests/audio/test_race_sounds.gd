extends TestCase
## The live race view makes the right sounds, listened to at Godot's mixer.

const FRAME := 1.0 / 60.0

var view: RaceView
var race: SampleRace
var own := ""
var rival := ""


func before_each() -> void:
	await tree.process_frame
	race = SampleRace.new(SampleRace.real_track("cinder_quay"))
	for entry: Dictionary in race.setup["entries"]:
		if entry["is_player"]:
			own = entry["car_id"]
		else:
			rival = entry["car_id"]
	view = preload("res://view/race_view.tscn").instantiate()
	view.set_deferred("size", Vector2(640, 800))
	tree.root.add_child(view)
	view.setup(race.setup)
	view.follow(own)
	view.show_state_after(race.state(30.0), FRAME)
	view.show_state_after(race.state(30.0 + FRAME), FRAME)
	_hush()


func after_each() -> void:
	view.free()
	Sound.play_music(&"")
	_hush()


func test_engines_and_music_are_heard_and_stop() -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 900:
		view.show_state(race.state(30.0 + (Time.get_ticks_msec() - from) / 1000.0))
		await tree.process_frame
	check(_level(&"Race") > 0.001, "the cars are silent")
	check(_level(&"Music") > 0.001, "the race music is silent")
	check_equal(Sound.current_music(), &"race")
	view.setup(race.setup)
	view.free()
	view = RaceView.new()
	await tree.process_frame
	check(Sound._engines.is_empty(), "engines carried on after the race")


func test_a_car_in_its_garage_is_silent_and_hidden() -> void:
	var state := race.state(31.0)
	for car: Dictionary in state["cars"]:
		car["status"] = "garage"
	view.show_state_after(state, FRAME)
	check(Sound._engines.is_empty(), "an engine runs in the garage")
	check(view._discs._discs.is_empty(), "a car in the garage is drawn")
	state = race.state(31.0 + FRAME)
	view.show_state_after(state, FRAME)
	check_equal(Sound._engines.size(), state["cars"].size(), "engines after leaving the garage")
	check_equal(view._discs._discs.size(), state["cars"].size())


func test_events_sound_right() -> void:
	var cases := [
		[{"type": "retired", "car_id": own, "data": {"cause": "crash"}}, ["tire_screech", "impact"]],
		[{"type": "retired", "car_id": own, "data": {"cause": "mechanical"}}, []],
		[{"type": "retired", "car_id": rival, "data": {"cause": "crash"}}, []],
		[{"type": "safety_car_out", "car_id": rival}, ["alert_warning"]],
		[{"type": "mistake", "car_id": own}, ["tire_screech"]],
		[{"type": "overtake", "car_id": own, "other_id": rival}, ["car_pass"]],
		[{"type": "tires_worn", "car_id": own}, ["radio_open"]],
		[{"type": "tires_worn", "car_id": rival}, []],
		[{"type": "something_new", "car_id": ""}, []],
	]
	for case: Array in cases:
		view.show_events([case[0], case[0]])
		view.show_state_after(race.state(30.0 + FRAME), 1.3)
		check_equal(_heard(), case[1], str(case[0]))
		_hush()


func test_a_crash_is_heard_before_one_alert() -> void:
	race.failures[_index_of(own)] = 30.0
	view.show_events([
		{"type": "retired", "car_id": own, "data": {"cause": "crash"}},
		{"type": "safety_car_out", "car_id": own}])
	view.show_state_after(race.state(30.0 + FRAME * 2), FRAME)
	check_equal(_heard(), ["tire_screech", "impact"], "the alert spoke over the crash")
	_hush()
	view.show_state_after(race.state(31.2), 1.0)
	check_equal(_heard(), ["alert_danger"], "only the most serious alert")
	_hush()
	view.show_state_after(race.state(32.6), 1.4)
	check(_heard().is_empty(), "a second alert followed")


func _index_of(car: String) -> int:
	return race.setup["entries"].find_custom(func(entry: Dictionary) -> bool: return entry["car_id"] == car)


func test_small_sounds_are_skipped_when_sped_up() -> void:
	view.show_state_after(race.state(31.0), 0.1)
	_hush()
	view.show_events([{"type": "mistake", "car_id": own}, {"type": "tires_worn", "car_id": own}])
	check_equal(_heard(), ["radio_open"])


func test_thunder_only_in_heavy_rain() -> void:
	race.rain = 0.4
	view.show_state_after(race.state(30.1), FRAME)
	check("thunder" not in _heard(), "thunder in light rain")
	race.rain = 0.9
	view.show_state_after(race.state(30.1 + FRAME), FRAME)
	check("thunder" in _heard(), "no thunder in a storm")
	_hush()
	view.show_state_after(race.state(30.1 + FRAME * 2), FRAME)
	check("thunder" not in _heard(), "thunder every frame")


func _heard() -> Array:
	return Sound._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing) \
			.map(func(p: AudioStreamPlayer) -> String: return p.stream.resource_path.get_file().get_basename())


func _hush() -> void:
	for player: AudioStreamPlayer in Sound._players:
		player.stop()


func _level(bus: StringName) -> float:
	return db_to_linear(AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0))
