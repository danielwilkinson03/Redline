extends Control
## Smoothness test: one minute of a real race, with the same 3D view and the same rules
## as the game, a frame rate counter, and a plain verdict at the end.
##
## "Worst case" is heavy rain on a soaked road, at the highest picture quality, on the
## track with the most detailed 3D model. Change WORST_TRACK when a heavier one is made.

const TARGET_FPS := 60.0
const TRACK := "cinder_quay"
const WORST_TRACK := "aurel_crown"
const SERIES := "foundry_cup"
const CAMERAS: Array[String] = ["overhead", "high", "chase", "trackside", "map"]
const CAMERA_SECONDS := 10.0
## The space the race screen leaves for the 3D view on a Pixel 9 Pro.
const VIEW_HEIGHT := 1600.0

## Every camera is shown once before timing starts, because the first look at anything
## new can be slow and would hide how the rest of the race runs.
@export var warmup_seconds := 6.0
@export var test_seconds := 60.0
@export var worst_case := false

var _view: RaceView
var _sim: RaceSim
var _screens: Array[RID] = []
var _recorder := FrameRecorder.new()
var _running := false
var _elapsed := 0.0
var _camera := ""
var _last_frame_usec := 0
var _recent_frames := 0
var _label_timer := 0.0
var _gpu_ms_sum := 0.0
var _rules_usec_sum := 0

var _fps_label := Label.new()
var _status_label := Label.new()
var _verdict_label := Label.new()
var _detail_label := Label.new()
var _choices := HBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_screen()
	_start(worst_case)


func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


# --- Running the test ---------------------------------------------------------

func _start(worst: bool) -> void:
	worst_case = worst
	var race := _make_race()
	_sim = RaceSim.create(race)
	_view.setup(race)
	_view.set_quality("high" if worst else "medium")
	# From the middle of the field, so there are cars both ahead and behind.
	_view.follow(_sim.state()["cars"][9]["car_id"])
	_recorder = FrameRecorder.new()
	_gpu_ms_sum = 0.0
	_rules_usec_sum = 0
	_elapsed = 0.0
	_camera = ""
	_running = true
	_last_frame_usec = Time.get_ticks_usec()
	_verdict_label.text = ""
	_detail_label.text = ""
	_choices.hide()


## A full field of the game's own teams.
func _make_race() -> Dictionary:
	var world := {}
	for list: String in ["teams", "drivers", "staff", "sponsors"]:
		world[list] = _read("res://data/%s.json" % list)[list]
	var series: Array = []
	for item: Dictionary in _read("res://data/series.json")["series"]:
		series.append({"id": item["id"], "tier": int(item["tier"]), "team_count": 10})
	var teams := TeamWorld.create(1, series, world)
	var in_series: Array = world["teams"].filter(
		func(team: Dictionary) -> bool: return team["series_id"] == SERIES)
	teams.set_player_team(in_series[0]["id"])
	var track := _read("res://data/tracks/%s.json" % (WORST_TRACK if worst_case else TRACK))
	return {
		"race_id": "smoothness_test", "series_id": SERIES, "seed": 1, "laps": int(track["race_laps"]),
		"rules": {}, "player_team_id": in_series[0]["id"], "track": track,
		"entries": teams.race_entries(in_series.map(func(team: Dictionary) -> String: return team["id"])),
	}


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _process(delta: float) -> void:
	# Godot smooths delta, which would hide stutters, so time frames directly.
	var now := Time.get_ticks_usec()
	var frame_seconds := (now - _last_frame_usec) / 1000000.0
	_last_frame_usec = now
	_update_counter(frame_seconds)
	# The frame that just ended belongs to the camera it was drawn with.
	if _running and _elapsed > warmup_seconds:
		_recorder.add(frame_seconds, _camera)
		for screen in _screens:
			_gpu_ms_sum += RenderingServer.viewport_get_measured_render_time_gpu(screen)
	if _running:
		# One long load must not use up the warm-up before every camera has had its turn.
		_elapsed += minf(frame_seconds, 0.1) if _elapsed < warmup_seconds else frame_seconds
	if _running and _elapsed >= warmup_seconds + test_seconds:
		_finish()
	_show_camera()
	_show_race(delta)


func _show_race(delta: float) -> void:
	var before := Time.get_ticks_usec()
	_sim.advance(minf(delta, 0.1))
	_sim.take_events()
	var state := _sim.state()
	if _running and _elapsed > warmup_seconds:
		_rules_usec_sum += Time.get_ticks_usec() - before
	if worst_case:
		state["rain"] = 1.0
		state["wetness"] = 1.0
	_view.show_state(state)


func _show_camera() -> void:
	var step := int(maxf(_elapsed - warmup_seconds, 0.0) / CAMERA_SECONDS)
	if _elapsed < warmup_seconds:
		step = int(_elapsed / warmup_seconds * CAMERAS.size())
	var wanted := CAMERAS[step % CAMERAS.size()]
	if wanted != _camera:
		_camera = wanted
		_view.set_camera(wanted)


## If the phone sleeps or the app is switched away, the long gap is not a slow
## frame, so the minute starts again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _running:
		_start.call_deferred(worst_case)


func _finish() -> void:
	_running = false
	var smooth := _recorder.is_smooth(TARGET_FPS)
	_verdict_label.text = "SMOOTH" if smooth else "NOT SMOOTH ENOUGH"
	_verdict_label.modulate = Color("7dff5c") if smooth else Color("ffa23a")
	var frames := maxi(_recorder.count(), 1)
	var drawing := "%.1f ms" % (_gpu_ms_sum / frames) if _gpu_ms_sum > 0.0 else "time not reported"
	var refresh := DisplayServer.screen_get_refresh_rate()
	var refresh_text := " at %.0f Hz" % refresh if is_finite(refresh) and refresh > 0.0 else ""
	_detail_label.text = "\n".join([
		"%s, %d cars, %d seconds" % [_name(), _sim.state()["cars"].size(), roundi(test_seconds)],
		"Average: %.0f frames per second" % _recorder.average_fps(),
		"Slowest 1%%: %.0f frames per second" % _recorder.low_fps(),
		"Held 60 for %.1f%% of the time" % (_recorder.on_time_share(TARGET_FPS) * 100.0),
		"Slow frames: %s" % _slow_frames(),
		"Longest frame: %.0f ms" % (_recorder.longest() * 1000.0),
		"Drawing %s, race rules %.1f ms per frame" % [drawing, _rules_usec_sum / 1000.0 / frames],
		"Screen: %d x %d%s" % [get_window().size.x, get_window().size.y, refresh_text],
	])
	_status_label.text = "Done. A screenshot of this is all Claude needs."
	_choices.show()


func _name() -> String:
	return "Worst case" if worst_case else "Normal race"


## How many frames were late, and which cameras they came from.
func _slow_frames() -> String:
	var late := _recorder.late_by_moment(TARGET_FPS)
	var parts: Array[String] = []
	var total := 0
	for camera in CAMERAS:
		if late.get(camera, 0) > 0:
			total += late[camera]
			parts.append("%s %d" % [camera, late[camera]])
	return "none" if total == 0 else "%d (%s)" % [total, ", ".join(parts)]


# --- On-screen text -----------------------------------------------------------

func _build_screen() -> void:
	var back := ColorRect.new()
	back.color = Color("0a0f14")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_view = preload("res://view/race_view.tscn").instantiate()
	add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_view.offset_bottom = VIEW_HEIGHT
	_screens.append(get_viewport().get_viewport_rid())
	for screen: SubViewport in _view.find_children("*", "SubViewport", true, false):
		_screens.append(screen.get_viewport_rid())
	for screen in _screens:
		RenderingServer.viewport_set_measure_render_time(screen, true)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_left", 56)
	top.add_theme_constant_override("margin_top", 140)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style(_fps_label, 104)
	top.add_child(_fps_label)
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	var panel := MarginContainer.new()
	for edge: String in ["left", "right", "top"]:
		panel.add_theme_constant_override("margin_" + edge, 56)
	panel.add_theme_constant_override("margin_bottom", 80)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = VIEW_HEIGHT
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)
	_style(_status_label, 48)
	column.add_child(_status_label)
	_style(_verdict_label, 84)
	column.add_child(_verdict_label)
	_style(_detail_label, 46)
	_detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_detail_label)

	_choices.add_theme_constant_override("separation", 28)
	column.add_child(_choices)
	_choices.add_child(_make_button("Normal race", _start.bind(false)))
	_choices.add_child(_make_button("Worst case", _start.bind(true)))
	column.add_child(_make_button("Back to the game", _leave))


func _leave() -> void:
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 150
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 50)
	button.pressed.connect(action)
	return button


func _style(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 16)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _update_counter(frame_seconds: float) -> void:
	_recent_frames += 1
	_label_timer += frame_seconds
	if _label_timer < 0.5:
		return
	_fps_label.text = "%.0f frames per second" % (_recent_frames / _label_timer)
	_recent_frames = 0
	_label_timer = 0.0
	if _running:
		var left := ceili(warmup_seconds + test_seconds - _elapsed)
		_status_label.text = "%s. %d seconds left." % [_name(), left]
