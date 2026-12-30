extends Node
## Plays every sound in the game. Loaded as the autoload `Sound`; only ui/ and view/ call it.
##
## One-shots:   Sound.play(&"ui_tap")                 any file name in assets/audio/sfx
## Music:       Sound.play_music(&"menu")             menu, weekend, race, win, result; &"" fades out
##              Sound.set_race_intensity(0.8)         0 calm, 1 tense
## Background:  Sound.set_rain(0.5)                   also set_crowd and set_pit_lane, 0 to 1
## Engines:     Sound.add_engine(car, 0)              the sound follows the car and is freed with it
##              Sound.set_engine(car, 0.7, 1.0)       revs and throttle, 0 to 1, each frame
## Race:        Sound.pause_race(true)                hushes engines and background, not music
##              Sound.stop_race()                     call when leaving the race
## Settings:    Sound.music_volume = 0.5              also effects_volume, 0 to 1; remembered

const FOLDER := "res://assets/audio/"
const RACE_LAYERS: Array[StringName] = [&"race_base", &"race_drive", &"race_tense"]
## Closing pieces play once, then the calm theme follows.
const CLOSING_MUSIC: Array[StringName] = [&"win", &"result"]
## Effects that happen on the track. They hush and end with the race, as do all pit_ and start_ effects.
const TRACK_EFFECTS: Array[StringName] = [&"car_pass", &"crowd_cheer", &"impact", &"thunder", &"tire_screech"]
const ENGINE_VOICES := 3
const MAX_ENGINES := 6
const MAX_EFFECTS := 12
const SILENT_DB := -60.0
const FADE_S := 1.2

## Distance in meters from the camera at which an engine plays at its normal level.
var engine_distance := 60.0
## Where the volumes are kept. Not part of saved games.
var settings_path := "user://audio.cfg"

var music_volume := 0.8:
	set(value):
		music_volume = clampf(value, 0.0, 1.0)
		_set_bus_volume(&"Music", music_volume)
		_settings_changed = true
var effects_volume := 0.9:
	set(value):
		effects_volume = clampf(value, 0.0, 1.0)
		_set_bus_volume(&"Effects", effects_volume)
		_settings_changed = true

var _effects: Dictionary[StringName, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_name := &""
var _race_music: AudioStreamSynchronized
var _intensity := 0.0
var _intensity_target := 0.0
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _loop_targets: Dictionary[StringName, float] = {}
var _engines: Dictionary[int, EngineSound] = {}
var _until_next_pick := 0.0
var _duck_left := 0.0
var _race_paused := false
var _settings_changed := false
var _save_wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for file in ResourceLoader.list_directory(FOLDER + "sfx"):
		if file.get_extension() in ["wav", "ogg"]:
			_effects[StringName(file.get_basename())] = load(FOLDER + "sfx/" + file)
	for i in MAX_EFFECTS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for loop_name: StringName in [&"rain_light", &"rain_heavy", &"crowd", &"pit_lane"]:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER + "loops/%s.ogg" % loop_name)
		player.bus = &"Race"
		player.volume_linear = 0.0
		add_child(player)
		_loops[loop_name] = player
		_loop_targets[loop_name] = 0.0
	_load_settings()


func _notification(what: int) -> void:
	# Android may close the app without warning once it is in the background.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		_save_settings()


func _process(delta: float) -> void:
	_update_loops(delta)
	_update_race_music(delta)
	_update_race_bus(delta)
	_until_next_pick -= delta
	if _until_next_pick <= 0.0:
		_until_next_pick = 0.15
		_pick_engines()
	if _settings_changed:
		_save_wait += delta
		if _save_wait > 0.5:
			_save_settings()


# --- one-shots ---------------------------------------------------------------

func has_effect(effect: StringName) -> bool:
	return _effects.has(effect)


func effect_names() -> Array[StringName]:
	return _effects.keys()


func play(effect: StringName) -> void:
	if not _effects.has(effect):
		push_error("Sound: no effect called '%s'" % effect)
		return
	var player := _free_player()
	player.stop()
	player.stream = _effects[effect]
	player.bus = &"Race" if _is_track_effect(effect) else &"Effects"
	player.set_meta(&"alert", effect.begins_with("alert_"))
	player.play()
	# Keep the most recently used player last, so the first is the oldest.
	_players.erase(player)
	_players.append(player)
	if effect.begins_with("alert_"):
		_duck_left = 0.9


## With every player busy, the oldest sound gives way, but never an alert if it can be helped.
func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	for player in _players:
		if not player.get_meta(&"alert", false):
			return player
	return _players[0]


func _is_track_effect(effect: StringName) -> bool:
	return effect in TRACK_EFFECTS or effect.begins_with("pit_") or effect.begins_with("start_")


# --- music -------------------------------------------------------------------

## Fades from the current piece to another. Asking for the piece already playing does nothing.
func play_music(piece: StringName) -> void:
	if piece == _music_name:
		return
	var stream: AudioStream = null
	if piece == &"race":
		stream = _make_race_music()
	elif piece != &"":
		var path := FOLDER + "music/%s.ogg" % piece
		if not ResourceLoader.exists(path):
			push_error("Sound: no music called '%s'" % piece)
			return
		stream = load(path)
	_music_name = piece
	if _music != null:
		_fade_out(_music)
		_music = null
	_race_music = stream as AudioStreamSynchronized
	if stream == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.bus = &"Music"
	add_child(_music)
	if piece in CLOSING_MUSIC:
		_music.finished.connect(play_music.bind(&"weekend"))
	else:
		_music.volume_linear = 0.0
		create_tween().bind_node(_music).tween_property(_music, "volume_linear", 1.0, FADE_S)
	_music.play()


func current_music() -> StringName:
	return _music_name


## How tense the race music sounds: 0 calm, 0.5 full drive, 1 everything.
func set_race_intensity(amount: float) -> void:
	_intensity_target = clampf(amount, 0.0, 1.0)


func _fade_out(player: AudioStreamPlayer) -> void:
	for connection in player.finished.get_connections():
		player.finished.disconnect(connection.callable)
	var tween := create_tween().bind_node(player)
	tween.tween_property(player, "volume_linear", 0.0, FADE_S)
	tween.tween_callback(player.queue_free)


func _make_race_music() -> AudioStreamSynchronized:
	var layers := AudioStreamSynchronized.new()
	layers.stream_count = RACE_LAYERS.size()
	for i in RACE_LAYERS.size():
		layers.set_sync_stream(i, load(FOLDER + "music/%s.ogg" % RACE_LAYERS[i]))
	_intensity = _intensity_target
	_set_layer_volumes(layers)
	return layers


func _update_race_music(delta: float) -> void:
	if _race_music == null or is_equal_approx(_intensity, _intensity_target):
		return
	_intensity = move_toward(_intensity, _intensity_target, delta / 2.0)
	_set_layer_volumes(_race_music)


func _set_layer_volumes(layers: AudioStreamSynchronized) -> void:
	layers.set_sync_stream_volume(1, _to_db(clampf(_intensity * 2.0, 0.0, 1.0)))
	layers.set_sync_stream_volume(2, _to_db(clampf(_intensity * 2.0 - 1.0, 0.0, 1.0)))


# --- background loops ----------------------------------------------------------

func set_rain(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	_loop_targets[&"rain_light"] = minf(1.0, amount * 2.5) * (1.0 - 0.6 * amount)
	_loop_targets[&"rain_heavy"] = clampf((amount - 0.25) / 0.75, 0.0, 1.0)


func set_crowd(amount: float) -> void:
	_loop_targets[&"crowd"] = clampf(amount, 0.0, 1.0)


func set_pit_lane(amount: float) -> void:
	_loop_targets[&"pit_lane"] = clampf(amount, 0.0, 1.0)


func _update_loops(delta: float) -> void:
	for loop_name in _loops:
		var player := _loops[loop_name]
		var target := _loop_targets[loop_name]
		if target > 0.0 and not player.playing:
			player.play()
		if player.playing:
			player.volume_linear = move_toward(player.volume_linear, target, delta)
			if target == 0.0 and player.volume_linear == 0.0:
				player.stop()


# --- engines -------------------------------------------------------------------

## Gives a car an engine sound. voice picks its character, so give teammates the same one.
func add_engine(car: Node3D, voice: int) -> void:
	remove_engine(car)
	var engine := EngineSound.new()
	engine.setup(FOLDER + "engines/engine_%d_" % posmod(voice, ENGINE_VOICES), engine_distance)
	car.add_child(engine)
	_engines[car.get_instance_id()] = engine


func set_engine(car: Node3D, revs: float, throttle: float) -> void:
	var engine: EngineSound = _find_engine(car)
	if engine != null:
		engine.revs = clampf(revs, 0.0, 1.0)
		engine.throttle = clampf(throttle, 0.0, 1.0)


func remove_engine(car: Node3D) -> void:
	var engine: EngineSound = _find_engine(car)
	if engine != null:
		engine.queue_free()
	_engines.erase(car.get_instance_id())


func _find_engine(car: Node3D) -> EngineSound:
	var engine: Variant = _engines.get(car.get_instance_id())
	return engine if is_instance_valid(engine) else null


## Only the few engines nearest the camera play. The rest would be lost in the mix.
func _pick_engines() -> void:
	var near: Array[Array] = []
	for id: int in _engines.keys():
		var engine: Variant = _engines[id]
		if not is_instance_valid(engine):
			_engines.erase(id)
			continue
		var camera: Camera3D = engine.get_viewport().get_camera_3d() if engine.is_inside_tree() else null
		if camera == null or _race_paused:
			engine.audible = false
			continue
		var distance: float = camera.global_position.distance_to(engine.global_position)
		# A playing engine keeps its place unless another is clearly nearer.
		near.append([distance * (0.85 if engine.audible else 1.0), engine])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in near.size():
		near[i][1].audible = i < MAX_ENGINES


# --- race ------------------------------------------------------------------------

func pause_race(paused: bool) -> void:
	_race_paused = paused
	_until_next_pick = 0.0


## Ends everything that belongs to the race except the music.
func stop_race() -> void:
	for id: int in _engines.keys():
		var engine: Variant = _engines[id]
		if is_instance_valid(engine):
			engine.queue_free()
	_engines.clear()
	for player in _players:
		if player.bus == &"Race":
			player.stop()
	for loop_name in _loop_targets:
		_loop_targets[loop_name] = 0.0
		if _race_paused:   # already silent, so end now rather than swell back and fade
			_loops[loop_name].stop()
			_loops[loop_name].volume_linear = 0.0
	_intensity_target = 0.0
	_race_paused = false


func _update_race_bus(delta: float) -> void:
	_duck_left = maxf(0.0, _duck_left - delta)
	var bus := AudioServer.get_bus_index(&"Race")
	var target := 1.0
	if _race_paused:
		target = 0.0
	elif _duck_left > 0.0:
		target = 0.45   # make room so an alert is heard over the cars
	var now := AudioServer.get_bus_volume_linear(bus)
	if not is_equal_approx(now, target):
		AudioServer.set_bus_volume_linear(bus, move_toward(now, target, delta * 4.0))


# --- volumes ---------------------------------------------------------------------

func _make_buses() -> void:
	if AudioServer.get_bus_index(&"Music") >= 0:
		return
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for bus: Array in [[&"Music", &"Master"], [&"Effects", &"Master"], [&"Race", &"Effects"]]:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus[0])
		AudioServer.set_bus_send(index, bus[1])


## Squared, so half way along a volume slider sounds about half as loud.
func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume * volume)
		AudioServer.set_bus_mute(index, volume == 0.0)


func _to_db(amount: float) -> float:
	return maxf(SILENT_DB, linear_to_db(amount))


func _load_settings() -> void:
	var file := ConfigFile.new()
	if FileAccess.file_exists(settings_path):
		file.load(settings_path)
	music_volume = _saved_volume(file, "music", music_volume)
	effects_volume = _saved_volume(file, "effects", effects_volume)
	_settings_changed = false


## A damaged file falls back to the normal volume.
func _saved_volume(file: ConfigFile, key: String, normal: float) -> float:
	var value: Variant = file.get_value("volume", key, normal)
	return value if value is float and is_finite(value) else normal


func _save_settings() -> void:
	if not _settings_changed:
		return
	_settings_changed = false
	_save_wait = 0.0
	var file := ConfigFile.new()
	file.set_value("volume", "music", music_volume)
	file.set_value("volume", "effects", effects_volume)
	file.save(settings_path)


## One car's engine: a low-rev and a high-rev loop, sped up and blended with the revs.
class EngineSound extends Node3D:
	const IDLE_RPM := 4000.0
	const TOP_RPM := 12000.0
	const LOW_RPM := 4500.0    # the speeds the two loops were made at
	const HIGH_RPM := 9000.0
	const CLOSE_BOOST_DB := 6.0  # the most a car gains by being right beside the camera
	const MIX_LEVEL := 0.25    # six engines at once must sit under the alerts

	var revs := 0.3
	var throttle := 0.0
	var audible := false
	var _low := AudioStreamPlayer3D.new()
	var _high := AudioStreamPlayer3D.new()
	var _revs_now := 0.3
	var _throttle_now := 0.0
	var _level := 0.0

	func setup(files: String, distance: float) -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_low.stream = load(files + "low.wav")
		_high.stream = load(files + "high.wav")
		for player: AudioStreamPlayer3D in [_low, _high]:
			player.bus = &"Race"
			player.unit_size = distance
			player.attenuation_filter_cutoff_hz = 20500.0
			player.panning_strength = 0.7
			add_child(player)

	func _process(delta: float) -> void:
		_level = move_toward(_level, 1.0 if audible else 0.0, delta * 4.0)
		if _level == 0.0:
			if _low.playing:
				_low.stop()
				_high.stop()
			return
		if not _low.playing:
			# Start at different points so teammates do not sound like one car.
			_low.play(randf() * 1.5)
			_high.play(randf() * 1.5)
		var follow := 1.0 - exp(-delta * 14.0)
		_revs_now = lerpf(_revs_now, revs, follow)
		_throttle_now = lerpf(_throttle_now, throttle, follow)
		var rpm := lerpf(IDLE_RPM, TOP_RPM, _revs_now)
		var blend := smoothstep(5200.0, 8800.0, rpm) * PI / 2.0
		var loudness := MIX_LEVEL * _level * lerpf(0.4, 1.0, _throttle_now) * lerpf(0.7, 1.0, _revs_now)
		_low.pitch_scale = rpm / LOW_RPM
		_high.pitch_scale = rpm / HIGH_RPM
		_low.volume_linear = loudness * cos(blend)
		_high.volume_linear = loudness * sin(blend)
		# The limit follows the volume, so a close car still answers to its throttle.
		_low.max_db = maxf(-80.0, _low.volume_db) + CLOSE_BOOST_DB
		_high.max_db = maxf(-80.0, _high.volume_db) + CLOSE_BOOST_DB
