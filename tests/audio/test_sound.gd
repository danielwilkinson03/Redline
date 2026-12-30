extends TestCase
## Plays real sounds through Godot's mixer and listens to the result.

const SETTINGS := "user://test_audio.cfg"
const SoundPlayer := preload("res://assets/audio/sound.gd")

var sound: SoundPlayer
var world: Node3D


func before_each() -> void:
	await tree.process_frame   # the first test starts before the tree is ready
	DirAccess.remove_absolute(SETTINGS)
	sound = _new_sound()
	world = Node3D.new()
	var camera := Camera3D.new()
	camera.position = Vector3(0, 80, 0)
	world.add_child(camera)
	tree.root.add_child(world)
	camera.make_current()


func after_each() -> void:
	sound.free()
	world.free()
	DirAccess.remove_absolute(SETTINGS)


func test_every_effect_plays() -> void:
	check(sound.effect_names().size() >= 25, "effects are missing")
	for effect in sound.effect_names():
		check(sound._effects[effect].get_length() > 0.01, "%s is empty" % effect)
		sound.play(effect)
		check(sound._players.any(func(p: AudioStreamPlayer) -> bool:
				return p.playing and p.stream == sound._effects[effect]), "%s did not play" % effect)


func test_loops_repeat() -> void:
	for player: AudioStreamPlayer in sound._loops.values():
		check(player.stream.loop, "%s stops at its end" % player.stream.resource_path)
	for piece in ["menu", "weekend", "race_base", "race_drive", "race_tense"]:
		check(load("res://assets/audio/music/%s.ogg" % piece).loop, "%s stops at its end" % piece)
	for piece in ["win", "result"]:
		check(not load("res://assets/audio/music/%s.ogg" % piece).loop, "%s never ends" % piece)
	for voice in SoundPlayer.ENGINE_VOICES:
		for part in ["low", "high"]:
			var stream: AudioStreamWAV = load("res://assets/audio/engines/engine_%d_%s.wav" % [voice, part])
			check_equal(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "engine %d %s" % [voice, part])
			check_near(stream.loop_end, stream.get_length() * stream.mix_rate, 2.0, "engine %d %s loop end" % [voice, part])


func test_race_layers_stay_in_step() -> void:
	var lengths: Array = SoundPlayer.RACE_LAYERS.map(func(layer: StringName) -> float:
		return load("res://assets/audio/music/%s.ogg" % layer).get_length())
	check_near(lengths[1], lengths[0], 0.0001)
	check_near(lengths[2], lengths[0], 0.0001)


func test_music_changes_and_ends() -> void:
	sound.play_music(&"menu")
	var first: AudioStreamPlayer = sound._music
	sound.play_music(&"menu")
	check(sound._music == first, "the same piece started again")
	sound.play_music(&"race")
	check(sound._race_music != null and sound._music.playing, "race music did not start")
	await _wait(SoundPlayer.FADE_S + 0.3)
	check(not is_instance_valid(first), "the menu music never went away")
	sound.play_music(&"win")
	sound._music.finished.emit()
	check_equal(sound.current_music(), &"weekend")
	sound.play_music(&"")
	check(sound._music == null, "music did not stop")


func test_intensity_brings_in_layers() -> void:
	sound.play_music(&"race")
	check(sound._race_music.get_sync_stream_volume(1) <= -60.0, "drive layer should start silent")
	sound.set_race_intensity(1.0)
	sound._process(5.0)
	check_near(sound._race_music.get_sync_stream_volume(1), 0.0, 0.01)
	check_near(sound._race_music.get_sync_stream_volume(2), 0.0, 0.01)


func test_volumes_are_separate() -> void:
	sound.play_music(&"menu")
	sound.set_rain(1.0)
	await _wait(0.8)
	check(await _peak(&"Music") > 0.005, "music is silent")
	check(await _peak(&"Effects") > 0.005, "effects are silent")
	sound.music_volume = 0.0
	await _wait(0.2)
	check(await _peak(&"Music") < 0.0001, "music still plays at zero")
	check(await _peak(&"Effects") > 0.005, "turning music off also silenced effects")
	sound.music_volume = 1.0
	sound.effects_volume = 0.0
	await _wait(0.2)
	check(await _peak(&"Music") > 0.005, "music did not come back")
	check(await _peak(&"Effects") < 0.0001, "effects still play at zero")


func test_volumes_are_remembered() -> void:
	sound.music_volume = 0.25
	sound.effects_volume = 0.5
	sound.free()
	sound = _new_sound()
	check_near(sound.music_volume, 0.25, 0.001)
	check_near(sound.effects_volume, 0.5, 0.001)


func test_damaged_settings_use_normal_volume() -> void:
	sound.free()
	var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
	file.store_string("[volume]\nmusic=\"loud\"\neffects=nan\n")
	file.close()
	sound = _new_sound()
	check_near(sound.music_volume, 0.8, 0.001)
	check_near(sound.effects_volume, 0.9, 0.001)


func test_only_nearest_engines_play() -> void:
	var cars: Array[Node3D] = []
	for i in 20:
		var car := Node3D.new()
		car.position = Vector3(i * 30.0, 0, 0)
		world.add_child(car)
		sound.add_engine(car, i)
		sound.set_engine(car, 0.8, 1.0)
		cars.append(car)
	await _wait(0.5)
	for i in 20:
		check_equal(sound._find_engine(cars[i]).get_child(0).playing, i < SoundPlayer.MAX_ENGINES, "car %d" % i)
	check(await _peak(&"Race") > 0.003, "engines are silent")
	cars[0].free()
	sound.pause_race(true)
	await _wait(0.6)
	check(await _peak(&"Race") < 0.0001, "engines play while the race is paused")
	sound.pause_race(false)
	sound.stop_race()
	await tree.process_frame
	check(sound._engines.is_empty(), "engines remain after the race")
	check_equal(cars[1].get_child_count(), 0)


func test_close_car_follows_throttle() -> void:
	var car := Node3D.new()
	car.position = Vector3(0, 78, 0)
	world.add_child(car)
	sound.add_engine(car, 0)
	sound.set_engine(car, 0.8, 1.0)
	await _wait(0.6)
	var loud := await _peak(&"Race")
	sound.set_engine(car, 0.8, 0.0)
	await _wait(0.6)
	check(await _peak(&"Race") < loud * 0.75, "lifting off the throttle changed nothing")


func test_leaving_a_paused_race_is_silent() -> void:
	sound.set_rain(1.0)
	sound.set_crowd(1.0)
	sound.play(&"thunder")
	await _wait(1.0)
	sound.pause_race(true)
	await _wait(0.5)
	sound.stop_race()
	await _wait(0.15)
	check(await _peak(&"Race") < 0.0001, "race sounds came back after leaving")


func test_alert_is_not_cut_off() -> void:
	sound.play(&"alert_decision")
	for i in SoundPlayer.MAX_EFFECTS * 2:
		sound.play(&"thunder")
	check(sound._players.any(func(p: AudioStreamPlayer) -> bool:
			return p.playing and p.stream == sound._effects[&"alert_decision"]), "the alert was cut off")


func test_unknown_names_do_no_harm() -> void:
	check(not sound.has_effect(&"no_such_sound"), "a missing effect was reported as present")
	sound.play_music(&"")
	sound.stop_race()
	sound.stop_race()
	check_equal(sound.current_music(), &"")


func test_rain_fades_in_and_stops() -> void:
	sound.set_rain(0.2)
	sound._process(2.0)
	check(sound._loops[&"rain_light"].playing, "light rain is silent")
	check(not sound._loops[&"rain_heavy"].playing, "light rain should not sound heavy")
	sound.set_rain(0.0)
	sound._process(2.0)
	check(not sound._loops[&"rain_light"].playing, "rain never stopped")


func _new_sound() -> SoundPlayer:
	var made := SoundPlayer.new()
	made.settings_path = SETTINGS
	tree.root.add_child(made)
	return made


func _wait(time: float) -> void:
	await tree.create_timer(time).timeout


## Loudest moment on a bus over a quarter of a second, after its volume is applied.
func _peak(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	var loudest := 0.0
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		loudest = maxf(loudest, db_to_linear(AudioServer.get_bus_peak_volume_left_db(index, 0)))
	return loudest
