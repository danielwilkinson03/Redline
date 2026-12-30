extends Control
## Shows a moment of a made-up race for the pictures in tests/screens.

@export var track_id := ""
@export var camera := "high"
@export var quality := "high"
@export var start_time := 40.0
@export var rain := 0.0
@export var wetness := 0.0
@export var gap_m := 26.0
@export var zoom := 1.0
## How far the view from above is zoomed in on the followed car, 0 to 1.
@export var closer := 0.0
## Laps on which the followed car stops, or 0.
@export var stop_lap := 0
@export var follow := 0
@export var covered_bottom := 0.0

var _view: RaceView
var _race: SampleRace
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_race = SampleRace.new(SampleRace.real_track(track_id) if track_id else {})
	_race.rain = rain
	_race.wetness = wetness
	_race.gap_m = gap_m
	if stop_lap > 0:
		_race.stops[follow] = stop_lap
	_view = preload("res://view/race_view.tscn").instantiate()
	add_child(_view)
	# The space the race screen leaves on a Pixel 9 Pro, with its strip across the top.
	_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_view.offset_bottom = 1600.0
	_view.covered_top = 330.0
	_view.covered_bottom = covered_bottom
	var strip := ColorRect.new()
	strip.color = Color(0.04, 0.05, 0.08, 0.78)
	strip.size = Vector2(1280, 330)
	add_child(strip)
	_view.setup(_race.setup)
	_view.set_quality(quality)
	_view.set_camera(camera)
	_view.follow(_race.setup["entries"][follow]["car_id"])
	_view.get("_camera").zoom = zoom
	if closer > 0.0:
		_view.get("_camera").overhead.zoom = closer
		_view.get("_camera").chasing = true
	_time = start_time


func _process(_delta: float) -> void:
	# Fixed steps, so every run takes the same picture.
	_time += 1.0 / 60.0
	_view.show_state_after(_race.state(_time), 1.0 / 60.0)
