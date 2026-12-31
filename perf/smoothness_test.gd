extends Control
## Smoothness test: one minute of a real race on the game's own race screen, with everything
## on it, a frame rate counter, and a plain verdict at the end.
##
## "Worst case" is heavy rain on a soaked road, at the highest picture quality, on the
## track with the most detailed 3D model. Change WORST_TRACK when a heavier one is made.

const SmoothnessGame := preload("res://perf/smoothness_game.gd")
const TARGET_FPS := 60.0
const TRACK := "cinder_quay"
const WORST_TRACK := "aurel_crown"
## The view from above is what players see unless they change it, so it gets half the time.
const CAMERAS: Array[String] = ["overhead", "high", "overhead", "chase", "overhead", "trackside"]
const CAMERA_SECONDS := 10.0

## Every camera is shown once before timing starts, because the first look at anything
## new can be slow and would hide how the rest of the race runs.
@export var warmup_seconds := 9.0
@export var test_seconds := 60.0
@export var worst_case := false

var _app: UiApp
var _game: SmoothnessGame
var _tips_were_muted := HelpLayer.muted
var _screens: Array[RID] = []
var _recorder := FrameRecorder.new()
var _running := false
var _elapsed := 0.0
var _camera := ""
var _followed := ""
var _last_frame_usec := 0
var _recent_frames := 0
var _label_timer := 0.0
var _gpu_ms_sum := 0.0
var _game_usec_sum := 0

var _fps_label := Label.new()
var _status_label := Label.new()
var _verdict_label := Label.new()
var _detail_label := Label.new()
var _counter := VBoxContainer.new()
var _results := Control.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	HelpLayer.muted = true
	_build_screen()
	_start(worst_case)


func _exit_tree() -> void:
	_close_race()
	get_tree().quit_on_go_back = true
	HelpLayer.muted = _tips_were_muted
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


# --- Running the test ---------------------------------------------------------

func _start(worst: bool) -> void:
	worst_case = worst
	_close_race()
	_open_race()
	_recorder = FrameRecorder.new()
	_gpu_ms_sum = 0.0
	_game_usec_sum = 0
	_elapsed = 0.0
	_camera = ""
	_running = true
	_last_frame_usec = Time.get_ticks_usec()
	_results.hide()
	_counter.show()


## Opens the real race screen, but with this test's race and folder instead of the player's.
func _open_race() -> void:
	_app = UiApp.new()
	_app.current = "smoothness_test"  # Anything but "", so it doesn't open the menu.
	add_child(_app)
	move_child(_app, 0)
	# Moved on from _process here, to time it.
	_app.set_process(false)
	_game = SmoothnessGame.new()
	_app.game = _game
	_game.app = _app
	_game.opened()
	_game.start_race(WORST_TRACK if worst_case else TRACK, worst_case)
	_app.go("race")
	var race := _app.connector as LiveConnector
	race.skip_lights()
	race.away_ms = 1 << 40  # A slow frame is for the results, not a reason to pause.
	race.tick(0.0)  # Opens the 3D view.
	race._view.set_quality("high" if worst_case else "medium")
	# From the middle of the field, so there are cars both ahead and behind.
	_followed = _game.session.live.state()["cars"][9]["car_id"]
	race._view.follow(_followed)
	_screens = [get_viewport().get_viewport_rid()]
	for screen: SubViewport in race._view.find_children("*", "SubViewport", true, false):
		_screens.append(screen.get_viewport_rid())
	for screen in _screens:
		RenderingServer.viewport_set_measure_render_time(screen, true)


func _close_race() -> void:
	if _app == null:
		return
	_screens.clear()
	_app.free()
	_app = null
	# The app hands the back button to Android as it goes, but here it leads to the game.
	get_tree().quit_on_go_back = false
	_game.clean_up()
	_game = null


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
	if _running:
		_show_camera()
		_show_race(delta)


func _show_race(delta: float) -> void:
	var before := Time.get_ticks_usec()
	_app._process(delta)
	# A question hides the race until it is answered, so answer at once.
	var question: Variant = _app.screen.data.get("call")
	if question != null:
		_app.screen.act("call", {"id": question.id, "option": question.options[0].id, "car_id": question.car_id})
		(_app.connector as LiveConnector)._view.follow(_followed)  # The question moved it.
	if _elapsed > warmup_seconds:
		_game_usec_sum += Time.get_ticks_usec() - before


func _show_camera() -> void:
	var step := int(maxf(_elapsed - warmup_seconds, 0.0) / CAMERA_SECONDS)
	if _elapsed < warmup_seconds:
		step = int(_elapsed / warmup_seconds * CAMERAS.size())
	var wanted := CAMERAS[step % CAMERAS.size()]
	if wanted != _camera:
		_camera = wanted
		(_app.connector as LiveConnector)._view.set_camera(wanted)


## If the phone sleeps or the app is switched away, the long gap is not a slow
## frame, so the minute starts again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _running:
		_start.call_deferred(worst_case)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave.call_deferred()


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
		"%s, %d cars, %d seconds" % [_name(), _game.session.live.state()["cars"].size(), roundi(test_seconds)],
		"Average: %.0f frames per second" % _recorder.average_fps(),
		"Slowest 1%%: %.0f frames per second" % _recorder.low_fps(),
		"Held 60 for %.1f%% of the time" % (_recorder.on_time_share(TARGET_FPS) * 100.0),
		"Slow frames: %s" % _slow_frames(),
		"Longest frame: %.0f ms" % (_recorder.longest() * 1000.0),
		"Drawing %s, game %.1f ms per frame" % [drawing, _game_usec_sum / 1000.0 / frames],
		"Screen: %d x %d%s" % [get_window().size.x, get_window().size.y, refresh_text],
	])
	_counter.hide()
	_results.show()
	_close_race()


func _name() -> String:
	return "Worst case" if worst_case else "Normal race"


## How many frames were late, and which cameras they came from.
func _slow_frames() -> String:
	var late := _recorder.late_by_moment(TARGET_FPS)
	var parts: Array[String] = []
	var total := 0
	for camera: String in late:
		if late[camera] > 0:
			total += late[camera]
			parts.append("%s %d" % [camera, late[camera]])
	return "none" if total == 0 else "%d (%s)" % [total, ", ".join(parts)]


# --- On-screen text -----------------------------------------------------------

func _build_screen() -> void:
	# Over the race screen, so a stray touch can't pause or change the race.
	var guard := Control.new()
	guard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(guard)
	_style(_fps_label, 80)
	_style(_status_label, 44)
	for label: Label in [_fps_label, _status_label]:
		_counter.add_child(label)
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_counter)
	_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_counter.offset_left = 40
	# Under the race screen's line about the weather.
	_counter.offset_top = 880

	var back := ColorRect.new()
	back.color = Color("0a0f14")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results.add_child(back)
	add_child(_results)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 56)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 40)
	_results.add_child(column)
	var note := Label.new()
	note.text = "Done. A screenshot of this is all Claude needs."
	for pair: Array in [[note, 48], [_verdict_label, 100], [_detail_label, 50]]:
		_style(pair[0], pair[1])
		column.add_child(pair[0])
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 28)
	column.add_child(choices)
	choices.add_child(_make_button("Normal race", _start.bind(false)))
	choices.add_child(_make_button("Worst case", _start.bind(true)))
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
