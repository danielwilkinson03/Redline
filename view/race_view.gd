class_name RaceView
extends Control
## The live race, from above or close up. It fills whatever space its parent gives it, and only draws what it
## is told. It never decides anything about the race.
##
##     var view: RaceView = preload("res://view/race_view.tscn").instantiate()
##     slot.add_child(view)
##     view.setup(race_setup)
##     # Each frame, with a RaceClock turning pause and speed into race time:
##     sim.advance(clock.tick(delta))
##     view.show_events(sim.take_events())
##     view.show_state(sim.state())

## Someone tapped a car. The view does not follow it unless told to.
signal car_tapped(car_id: String)
## The view from above went from showing the whole circuit to a part of it, or back. A
## screen can offer a way back while it shows a part, and call show_whole_track().
signal whole_track_shown(whole: bool)

const SKY_SHADER := preload("res://view/shaders/sky.gdshader")
const RAIN_SHADER := preload("res://view/shaders/rain.gdshader")
const MINIATURE_SHADER := preload("res://view/shaders/miniature.gdshader")
const MAX_COVERED := 0.5
## Size in meters of the box of falling rain around the camera, by shot. It stays fixed
## within a shot, because resizing it scrambles the streaks.
const RAIN_BOX := {"high": 160.0, "chase": 28.0, "pit": 28.0, "trackside": 45.0}
const RAIN_STREAKS := 700
## From higher than this, falling rain would be out of scale.
const RAIN_VISIBLE_M := 320.0
const TAP_REACH := 110.0
const TAP_SLIP := 24.0
const DOUBLE_TAP_S := 0.35
const DOUBLE_TAP_REACH := 90.0
## How close a double tap brings the view from above, where 1 is as close as it goes.
const DOUBLE_TAP_ZOOM := 0.75
## Where the race is heard from in the view from above: over the followed car, higher when
## zoomed out so the cars are quieter.
const EAR_CLOSE_M := 18.0
const EAR_FAR_M := 70.0
## Close-up moments worth cutting to when they happen to the followed car.
const CLOSE_EVENTS := ["overtake"]
## What each level turns on. `sharpness` is the share of the screen's own resolution.
const QUALITY := {
	"low": {"sharpness": 0.6, "smooth_edges": Viewport.MSAA_DISABLED, "glow": false, "spray": false, "soft": 0.0},
	"medium": {"sharpness": 0.75, "smooth_edges": Viewport.MSAA_2X, "glow": true, "spray": true, "soft": 1.0},
	"high": {"sharpness": 1.0, "smooth_edges": Viewport.MSAA_4X, "glow": true, "spray": true, "soft": 1.0},
}

## How much of the top, in design pixels, is hidden behind something such as the lap
## counter. The cameras aim for the part that shows.
var covered_top := 0.0:
	set(value):
		covered_top = value
		_fit()
## The same at the bottom, such as for a few rows of timing. Only the view from above
## makes room for it.
var covered_bottom := 0.0:
	set(value):
		covered_bottom = value
		_fit()

var _screen := SubViewport.new()
var _picture := TextureRect.new()
var _tags := CarTags.new()
var _discs := CarDiscs.new()
var _world := Node3D.new()
var _camera := RaceCamera.new()
var _fleet: CarFleet
var _crews: PitCrews
var _sound: RaceSound
var _made_track: TrackModel
var _plain_track: GeneratedTrack
var _places: CarPlaces
var _track_id := ""
## Made the first time the view from above is shown.
var _daylight: Daylight
var _by_day := false
var _was_whole := true
var _miniature := ShaderMaterial.new()
var _ear := AudioListener3D.new()
var _environment := Environment.new()
var _sky_look := ShaderMaterial.new()
var _rain_node := MultiMeshInstance3D.new()
var _rain_look := ShaderMaterial.new()
var _quality := "medium"
var _followed := ""
var _known_time := -1.0
var _last_frame := 0
var _rate := 0.0
var _moment := 0.0
var _rain := 0.0
## The rain the sky was last drawn for. Changing the sky is costly, so it moves in steps.
var _clouds := 0.0
var _wetness := 0.0
var _touches := {}
var _tap_from := Vector2.INF
## The car being tapped right now, while the screen is told about it.
var _picked := ""
var _last_tap := Vector2.INF
var _last_tap_ms := 0


func _init() -> void:
	clip_contents = true
	_screen.own_world_3d = true
	_screen.audio_listener_enable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_screen)
	_picture.texture = _screen.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_miniature.shader = MINIATURE_SHADER
	add_child(_discs)
	add_child(_tags)
	for layer: Control in [_picture, _discs, _tags]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_world)
	_screen.add_child(_camera)
	_screen.add_child(_ear)
	_build_sky()
	_build_rain()
	resized.connect(_fit)


func _ready() -> void:
	_fit()


## Builds the track and cars for a race_setup. Call again to show a different race.
func setup(race: Dictionary) -> void:
	_show_day(false)
	for old in _world.get_children():
		_world.remove_child(old)
		old.queue_free()
	_made_track = null
	_plain_track = null
	_known_time = -1.0
	_daylight = null
	_picked = ""
	_was_whole = true
	var places := CarPlaces.new(race)
	_places = places
	var track_id: String = race["track"]["id"]
	_track_id = track_id
	if TrackModel.exists(track_id):
		_made_track = TrackModel.create(track_id)
		_paint_garages(race["entries"], places)
		_world.add_child(_made_track)
	else:
		_plain_track = GeneratedTrack.new()
		_plain_track.build(race, places)
		_world.add_child(_plain_track)
	_fleet = CarFleet.new()
	_fleet.build(race["entries"], places)
	_world.add_child(_fleet)
	_crews = PitCrews.new()
	_crews.build(race["entries"], places)
	_world.add_child(_crews)
	_sound = RaceSound.new()
	_sound.build(race["entries"], places, _fleet)
	_world.add_child(_sound)
	_tags.queue_free()
	_tags = CarTags.new()
	_tags.build(race["entries"])
	_discs.queue_free()
	_discs = CarDiscs.new()
	_discs.build(race["entries"])
	for layer: Control in [_discs, _tags]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camera.build(places)
	_followed = race["entries"][0]["car_id"]
	for entry: Dictionary in race["entries"]:
		if entry["is_player"]:
			_followed = entry["car_id"]
			break
	_set_night(race["track"].get("scenery", {}))
	set_quality(_quality)
	_show_day(_camera.mode() == "overhead")


## Draws one race_state. Call it every frame, including while paused.
func show_state(state: Dictionary) -> void:
	var now := Time.get_ticks_usec()
	var delta := clampf((now - _last_frame) / 1000000.0, 0.0, 0.1)
	_last_frame = now
	show_state_after(state, delta)


## The same, for a caller that already knows how many seconds passed since the last call.
func show_state_after(state: Dictionary, delta: float) -> void:
	if _fleet == null:
		push_error("Call setup() before show_state()")
		return
	if not is_inside_tree():
		return
	var race_time := float(state["t"])
	var fresh := _known_time < 0.0 or race_time < _known_time
	var moved := 0.0 if fresh else race_time - _known_time
	_known_time = race_time
	# Averaged over several frames, because one slow frame makes a single reading jump.
	if moved <= 0.0:
		_rate = 0.0
	elif delta > 0.0:
		_rate = lerpf(_rate, moved / delta, 1.0 - exp(-delta * 8.0))
	# Effects slow down and stop with the race, but don't go wild when it is sped up.
	var seconds := minf(moved, delta * 1.5)
	_moment += seconds
	_show_day(_camera.mode() == "overhead")
	_show_weather(state, 1.0 if fresh else 1.0 - exp(-delta * 2.0))
	var cars: Array = state["cars"]
	_fleet.show_cars(cars, race_time, seconds)
	_crews.show_cars(cars, seconds)
	var followed: Dictionary = cars[0]
	for car: Dictionary in cars:
		if car["car_id"] == _followed:
			followed = car
	_camera.follow(followed, _fleet.place_of(followed["car_id"]), _rate, delta)
	_sound.show_state(state, _followed, _camera.shot() == "pit", _rate, delta)
	if _by_day:
		_show_from_above(cars, delta)
		return
	var distance := _camera.global_position.distance_to(_fleet.place_of(followed["car_id"]).origin)
	_rain_node.visible = _rain > 0.02 and distance < RAIN_VISIBLE_M
	_rain_look.set_shader_parameter("reach", RAIN_BOX.get(_camera.shot(), 160.0))
	# Haze is for depth near the road. Looking down from far above, it would only dim the map.
	_environment.fog_density = (0.0005 + 0.0014 * _rain) * minf(150.0 / maxf(distance, 1.0), 1.0)
	_tags.show_cars(cars, _followed, _camera, _fleet, size.x / maxf(_screen.size.x, 1.0))


## Lets "auto" and the sound react to what just happened.
func show_events(events: Array) -> void:
	if _sound == null:
		push_error("Call setup() before show_events()")
		return
	_sound.hear(events, _followed)
	for event: Dictionary in events:
		if event["car_id"] == _followed and event["type"] in CLOSE_EVENTS:
			_camera.look_closer()


## In the view from above, once zoomed in, this also keeps the car in the middle if the
## player just tapped it or the view was already keeping up with a car. Otherwise the
## player has dragged the view somewhere, and it stays there.
func follow(car_id: String) -> void:
	if _fleet != null and _fleet.has_car(car_id):
		var overhead := _camera.overhead
		if overhead.zoom > 0.0 and (_camera.chasing or car_id == _picked):
			_camera.chasing = true
			var spot := _fleet.place_of(car_id).origin
			overhead.go_to(overhead.zoom, Vector2(spot.x, spot.z))
		_followed = car_id
		_picked = ""


func followed_car() -> String:
	return _followed


## "overhead" is the usual view: the whole circuit from above, by day, with the cars as
## colored discs. The player can drag it, pinch it and double tap it. The others show the
## race close up, at night: "auto", "high", "chase" or "trackside". "map", an older name for
## the whole track, still works.
func set_camera(mode: String) -> void:
	_camera.set_mode("overhead" if mode == "map" else mode)


## False while the view from above shows only a part of the circuit.
func shows_whole_track() -> bool:
	return _was_whole


## Zooms the view from above back out.
func show_whole_track() -> void:
	_camera.chasing = false
	_camera.overhead.show_whole()


## "low", "medium" or "high".
func set_quality(level: String) -> void:
	if not QUALITY.has(level):
		push_error("There is no quality called %s" % level)
		return
	_quality = level
	var choice: Dictionary = QUALITY[level]
	_screen.msaa_3d = choice["smooth_edges"]
	_environment.glow_enabled = choice["glow"] and not _by_day
	if _fleet != null:
		_fleet.spray_enabled = choice["spray"]
	_fit()


func _fit() -> void:
	_camera.covered = clampf(covered_top / maxf(size.y, 1.0), 0.0, MAX_COVERED)
	_camera.covered_below = clampf(covered_bottom / maxf(size.y, 1.0), 0.0, MAX_COVERED - 0.1)
	var sharpness: float = QUALITY[_quality]["sharpness"]
	# Sizes here are in design units, and the phone may use more or fewer real pixels.
	var pixels := size * get_viewport_transform().get_scale() * sharpness if is_inside_tree() else size * sharpness
	_screen.size = Vector2i(pixels).max(Vector2i(2, 2))


func _paint_garages(entries: Array, places: CarPlaces) -> void:
	var teams := places.boxes.keys()
	for entry: Dictionary in entries:
		var garage := teams.find(entry["team_id"])
		if garage < _made_track.pit_boxes.size():
			var paint := TeamPaint.new(entry)
			_made_track.set_team(garage, paint.primary, paint.secondary, paint.ribbon)


# --- The view from above -------------------------------------------------------

## Switches the whole scene between the night race and the daylight view from above.
func _show_day(on: bool) -> void:
	if on and _daylight == null:
		_daylight = Daylight.new()
		_daylight.build(_track_id, _places, _made_track)
		_world.add_child(_daylight)
	if on == _by_day:
		return
	_by_day = on
	_daylight.show_day(on)
	if _plain_track != null:
		_plain_track.visible = not on
	_fleet.visible = not on
	_crews.visible = not on
	_tags.visible = not on
	_discs.visible = on
	_picture.material = _miniature if on else null
	_environment.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	_environment.background_color = Color("9fb3bd")
	_environment.fog_enabled = not on
	_environment.glow_enabled = QUALITY[_quality]["glow"] and not on
	_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if on else Environment.TONE_MAPPER_FILMIC
	if on:
		_rain_node.visible = false
		_ear.make_current()
	else:
		_ear.clear_current()


func _show_from_above(cars: Array, delta: float) -> void:
	var overhead := _camera.overhead
	var shrink := size.x / maxf(_screen.size.x, 1.0)
	var spots := {}
	for id in _fleet.car_ids():
		spots[id] = _camera.unproject_position(_fleet.place_of(id).origin) * shrink
	var open := Rect2(0, size.y * _camera.covered, size.x,
			size.y * (1.0 - _camera.covered - _camera.covered_below))
	var pixels_per_m := minf(size.x, size.y) / (2.0 * tan(deg_to_rad(OverheadCamera.FOV) / 2.0) * overhead.depth())
	_discs.show_cars(cars, spots, _followed, pixels_per_m, overhead.tilt(), open, delta)
	var car := _fleet.place_of(_followed).origin
	_ear.global_transform = Transform3D(_camera.global_basis,
			car + Vector3.UP * lerpf(EAR_FAR_M, EAR_CLOSE_M, overhead.zoom))
	_miniature.set_shader_parameter("strength", QUALITY[_quality]["soft"])
	_miniature.set_shader_parameter("sharp_middle", open.get_center() / size)
	_miniature.set_shader_parameter("sharp_reach", open.size / size / 2.0 * lerpf(1.0, 0.75, overhead.zoom))
	_miniature.set_shader_parameter("rain", _rain)
	_miniature.set_shader_parameter("moment", _moment)
	_miniature.set_shader_parameter("shape", size.x / size.y)
	var whole := overhead.zoom < 0.02
	if whole != _was_whole:
		_was_whole = whole
		whole_track_shown.emit(whole)


# --- Sky and weather ----------------------------------------------------------

func _build_sky() -> void:
	_sky_look.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = _sky_look
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	_environment.sky = sky
	_environment.background_mode = Environment.BG_SKY
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("8fa6cc")
	_environment.ambient_light_energy = 0.55
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.glow_intensity = 0.55
	_environment.glow_bloom = 0.02
	_environment.fog_enabled = true
	_environment.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = _environment
	_screen.add_child(holder)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, 35, 0)
	moon.light_energy = 1.1
	moon.light_color = Color("dfe8ff")
	_screen.add_child(moon)


func _set_night(scenery: Dictionary) -> void:
	var palette: Array = scenery.get("palette", ["#0E1420", "#26364A", "#FF7A2F"])
	var high := Color(str(palette[0])).darkened(0.25)
	var low := Color(str(palette[1]))
	_sky_look.set_shader_parameter("high", high)
	_sky_look.set_shader_parameter("low", low.darkened(0.35))
	_sky_look.set_shader_parameter("glow", Color(str(palette[2])))
	_environment.fog_light_color = high.lerp(low, 0.35)


func _build_rain() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var streak := QuadMesh.new()
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = streak
	copies.instance_count = RAIN_STREAKS
	for i in RAIN_STREAKS:
		copies.set_instance_transform(i, Transform3D(Basis.IDENTITY,
				Vector3(random.randf(), random.randf(), random.randf())))
	copies.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	_rain_look.shader = RAIN_SHADER
	_rain_node.multimesh = copies
	_rain_node.material_override = _rain_look
	_rain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_node.visible = false
	_screen.add_child(_rain_node)


func _show_weather(state: Dictionary, share: float) -> void:
	_rain = lerpf(_rain, float(state["rain"]), share)
	_wetness = lerpf(_wetness, float(state["wetness"]), share)
	_rain_node.multimesh.visible_instance_count = int(RAIN_STREAKS * clampf(0.25 + _rain, 0.0, 1.0))
	_rain_look.set_shader_parameter("amount", smoothstep(0.0, 0.35, _rain))
	_rain_look.set_shader_parameter("moment", _moment)
	if absf(_rain - _clouds) > 0.01:
		_clouds = _rain
		_sky_look.set_shader_parameter("cloud", smoothstep(0.0, 0.3, _clouds))
	if _by_day:
		_daylight.set_weather(_wetness, smoothstep(0.0, 0.35, _rain), _moment)
	_fleet.set_weather(_wetness, _moment)
	if _made_track != null:
		_made_track.set_wetness(_wetness)
	else:
		_plain_track.set_wetness(_wetness)


# --- Touch --------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_tap_from = event.position if _touches.size() == 1 else Vector2.INF
		else:
			_touches.erase(event.index)
			if _tap_from.is_finite() and _tap_from.distance_to(event.position) < TAP_SLIP and not event.canceled:
				_tap(event.position)
			_tap_from = Vector2.INF
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _by_day:
			_drag_from_above(event)
		elif _touches.size() == 2:
			var other: Vector2 = _touches[_touches.keys().filter(func(i: int) -> bool: return i != event.index)[0]]
			var before: float = _touches[event.index].distance_to(other)
			var after: float = event.position.distance_to(other)
			if before > 1.0 and after > 1.0:
				_camera.zoom = clampf(_camera.zoom * before / after, RaceCamera.ZOOM_MIN, RaceCamera.ZOOM_MAX)
		_touches[event.index] = event.position


## One finger moves the view, and two also zoom it. What they touch stays under them.
func _drag_from_above(event: InputEventScreenDrag) -> void:
	# A tap that wobbles a little should not let go of a followed car.
	if _touches.size() == 1 and _tap_from.is_finite() and _tap_from.distance_to(event.position) < TAP_SLIP:
		return
	var from: Vector2 = _touches[event.index]
	var to := event.position
	var spread := 1.0
	if _touches.size() > 1:
		var other: Vector2 = _touches[_touches.keys().filter(func(i: int) -> bool: return i != event.index)[0]]
		spread = maxf(to.distance_to(other), 1.0) / maxf(from.distance_to(other), 1.0)
		from = (from + other) / 2.0
		to = (to + other) / 2.0
	_tap_from = Vector2.INF
	_camera.chasing = false
	_camera.overhead.drag(from / size, to / size, spread)


func _tap(at: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var twice := now - _last_tap_ms < DOUBLE_TAP_S * 1000.0 and at.distance_to(_last_tap) < DOUBLE_TAP_REACH
	_last_tap = Vector2.INF if twice else at
	_last_tap_ms = now
	if twice and _by_day:
		_double_tap(at)
		return
	var car := car_at(at)
	if car != "":
		_picked = car
		car_tapped.emit(car)
		_picked = ""


## Zooms in on the place, or on a car if one is there. When already zoomed in, zooms out.
func _double_tap(at: Vector2) -> void:
	var overhead := _camera.overhead
	if overhead.zoom > 0.02:
		show_whole_track()
		return
	# The first of the two taps already told the screen which car it was.
	_camera.chasing = car_at(at) == _followed
	var car := _fleet.place_of(_followed).origin
	overhead.go_to(DOUBLE_TAP_ZOOM, Vector2(car.x, car.z) if _camera.chasing else overhead.ground_under(at / size))


## The car nearest a point in this view, or "" if none is within a thumb's reach.
func car_at(at: Vector2) -> String:
	if _fleet == null:
		return ""
	var shrink := size.x / _screen.size.x
	var best := ""
	var nearest := TAP_REACH
	for id in _fleet.car_ids():
		var spot := _fleet.place_of(id).origin
		if not _fleet.is_away(id) and _camera.is_position_in_frustum(spot):
			var away := at.distance_to(_camera.unproject_position(spot) * shrink)
			if away < nearest:
				nearest = away
				best = id
	return best
