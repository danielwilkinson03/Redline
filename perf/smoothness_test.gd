extends Node3D
## Smoothness test: a full field of cars lapping a night track for one minute,
## with a frame rate counter and a plain verdict at the end.
##
## The cars here are stand-ins, but deliberately not cheap ones: each has about
## as many triangles as a finished car should, plus its light ribbon, so the
## result says something about the real game.

const TARGET_FPS := 60.0
const FIELD_SIZES: Array[int] = [20, 40]
const RIBBON_POINTS := 40
const RIBBON_SPACING := 1.1
const TRACK_WIDTH := 13.0
const TEAM_COLORS: Array[Color] = [
	Color("ff4d4d"), Color("ffa23a"), Color("ffe04a"), Color("7dff5c"), Color("37f0c0"),
	Color("40b8ff"), Color("6b73ff"), Color("c16bff"), Color("ff66c4"), Color("f2f5ff"),
]

## Shaders and memory settle first, so the opening moments don't count.
@export var warmup_seconds := 4.0
@export var test_seconds := 60.0

var field_size: int = FIELD_SIZES[0]

var _track := Curve3D.new()
var _track_length := 0.0
var _car_mesh: ArrayMesh
var _wheel_mesh: ArrayMesh
var _cars: Array[Node3D] = []
var _ribbon_meshes: Array[ImmediateMesh] = []
var _ribbon_materials: Array[StandardMaterial3D] = []
var _camera := Camera3D.new()
var _clock := 0.0
var _recorder := FrameRecorder.new()
var _running := false
var _elapsed := 0.0
var _recent_frames := 0
var _label_timer := 0.0
var _gpu_ms_sum := 0.0
var _gpu_ms_count := 0
var _last_frame_usec := 0
var _old_msaa := Viewport.MSAA_DISABLED

var _fps_label := Label.new()
var _status_label := Label.new()
var _verdict_panel := PanelContainer.new()
var _verdict_label := Label.new()
var _detail_label := Label.new()
var _choices := HBoxContainer.new()


func _ready() -> void:
	_old_msaa = get_viewport().msaa_3d
	_build_track_curve()
	_car_mesh = _make_car_mesh()
	_wheel_mesh = _make_wheel_mesh()
	_build_world()
	_build_track()
	_build_scenery()
	_build_screen()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_start(field_size)


## These belong to the whole game's window, so put them back when leaving.
func _exit_tree() -> void:
	get_viewport().msaa_3d = _old_msaa
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


# --- Running the test ---------------------------------------------------------

func _start(cars: int) -> void:
	field_size = cars
	for car in _cars:
		car.queue_free()
	_cars.clear()
	_ribbon_meshes.clear()
	_ribbon_materials.clear()
	for index in cars:
		_add_car(index)
	_recorder = FrameRecorder.new()
	_gpu_ms_sum = 0.0
	_gpu_ms_count = 0
	_elapsed = 0.0
	_clock = 0.0
	_running = true
	_verdict_panel.hide()
	_choices.hide()


func _process(delta: float) -> void:
	# Godot smooths delta, which would hide stutters, so time frames directly.
	var now := Time.get_ticks_usec()
	var frame_seconds := (now - _last_frame_usec) / 1000000.0
	_last_frame_usec = now
	_clock += delta
	_move_cars()
	_move_camera()
	_update_counter(frame_seconds)
	if _running:
		_elapsed += delta
		if _elapsed > warmup_seconds:
			_recorder.add(frame_seconds)
			_gpu_ms_sum += RenderingServer.viewport_get_measured_render_time_gpu(
				get_viewport().get_viewport_rid())
			_gpu_ms_count += 1
		if _elapsed >= warmup_seconds + test_seconds:
			_finish()


## If the phone sleeps or the app is switched away, the long gap is not a slow
## frame, so the minute starts again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _running:
		_start.call_deferred(field_size)


func _finish() -> void:
	_running = false
	var smooth := _recorder.is_smooth(TARGET_FPS)
	_verdict_label.text = "SMOOTH" if smooth else "NOT SMOOTH ENOUGH"
	_verdict_label.modulate = Color("7dff5c") if smooth else Color("ffa23a")
	var gpu_text := "not reported by this phone"
	if _gpu_ms_count > 0 and _gpu_ms_sum > 0.0:
		gpu_text = "%.1f ms" % (_gpu_ms_sum / _gpu_ms_count)
	var refresh := DisplayServer.screen_get_refresh_rate()
	var refresh_text := " at %.0f Hz" % refresh if is_finite(refresh) and refresh > 0.0 else ""
	_detail_label.text = "\n".join([
		"%d cars for %d seconds" % [field_size, roundi(test_seconds)],
		"Average: %.0f frames per second" % _recorder.average_fps(),
		"Slowest 1%%: %.0f frames per second" % _recorder.low_fps(),
		"Held 60 for %.1f%% of the time" % (_recorder.on_time_share(TARGET_FPS) * 100.0),
		"Drawing time per frame: " + gpu_text,
		"Screen: %d x %d%s" % [get_window().size.x, get_window().size.y, refresh_text],
	])
	_verdict_panel.show()
	_status_label.text = "Done. A screenshot of this is all Claude needs."
	_choices.show()


# --- Cars ---------------------------------------------------------------------

func _add_car(index: int) -> void:
	var color := TEAM_COLORS[(index / 2) % TEAM_COLORS.size()]
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color.darkened(0.25)
	paint.metallic = 0.55
	paint.roughness = 0.3
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.18
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("15161a")
	rubber.roughness = 0.9

	var car := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _car_mesh
	body.material_override = paint
	car.add_child(body)
	for corner: Vector3 in [
		Vector3(-0.85, 0.34, -1.55), Vector3(0.85, 0.34, -1.55),
		Vector3(-0.85, 0.34, 1.5), Vector3(0.85, 0.34, 1.5)]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = _wheel_mesh
		wheel.material_override = rubber
		wheel.position = corner
		car.add_child(wheel)
	add_child(car)
	_cars.append(car)

	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = color
	var ribbon_mesh := ImmediateMesh.new()
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = ribbon_mesh
	ribbon.top_level = true
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(ribbon)
	_ribbon_meshes.append(ribbon_mesh)
	_ribbon_materials.append(glow)


## Where a car is, in metres along the track and metres to the side. The field
## stretches and bunches so that packs of cars are regularly in view together.
func _car_place(index: int) -> Vector2:
	var gap := 9.0 + 5.0 * sin(_clock * 0.17)
	var along := _clock * 62.0 - index * gap + 6.0 * sin(_clock * 0.6 + index * 1.7)
	var side := 3.4 * sin(_clock * 0.45 + index * 2.4)
	return Vector2(along, side)


func _track_point(along: float, side: float) -> Transform3D:
	var here := fposmod(along, _track_length)
	var ahead := fposmod(along + 1.0, _track_length)
	var origin := _track.sample_baked(here)
	var forward := (_track.sample_baked(ahead) - origin).normalized()
	var across := forward.cross(Vector3.UP).normalized()
	return Transform3D(Basis(across, Vector3.UP, -forward), origin + across * side)


func _move_cars() -> void:
	for index in _cars.size():
		var place := _car_place(index)
		_cars[index].transform = _track_point(place.x, place.y)
		_draw_ribbon(index, place)


func _draw_ribbon(index: int, place: Vector2) -> void:
	var ribbon := _ribbon_meshes[index]
	ribbon.clear_surfaces()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ribbon_materials[index])
	for step in RIBBON_POINTS:
		var spot := _track_point(place.x - 2.2 - step * RIBBON_SPACING, place.y)
		var fade := 1.0 - float(step) / (RIBBON_POINTS - 1)
		ribbon.surface_set_color(Color(1, 1, 1, fade * 0.85))
		ribbon.surface_add_vertex(spot * Vector3(-0.55 * fade - 0.08, 0.12, 0))
		ribbon.surface_set_color(Color(1, 1, 1, fade * 0.85))
		ribbon.surface_add_vertex(spot * Vector3(0.55 * fade + 0.08, 0.12, 0))
	ribbon.surface_end()


## Three views, ten seconds each: high above, chasing, and low at the trackside.
func _move_camera() -> void:
	var middle := _car_place(mini(6, _cars.size() - 1))
	var focus := _track_point(middle.x, 0.0)
	var target := focus.origin
	var view := int(_clock / 10.0) % 3
	match view:
		0:
			_camera.position = target + Vector3(40, 115, 52)
			_camera.fov = 50.0
		1:
			_camera.position = focus * Vector3(0, 9, 24)
			_camera.fov = 65.0
		2:
			_camera.position = focus * Vector3(13, 3.0, -26)
			_camera.fov = 60.0
	_camera.look_at(target + Vector3.UP * 0.5)


# --- World --------------------------------------------------------------------

func _build_track_curve() -> void:
	var corners: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(120, 0, -40), Vector3(230, 3, 10), Vector3(250, 6, 130),
		Vector3(160, 6, 180), Vector3(110, 3, 110), Vector3(20, 0, 130), Vector3(-40, 0, 220),
		Vector3(-140, 2, 190), Vector3(-160, 4, 60), Vector3(-90, 2, -20),
	]
	var count := corners.size()
	for index in count + 1:
		var before := corners[(index - 1 + count) % count]
		var after := corners[(index + 1) % count]
		var handle := (after - before) / 6.0
		_track.add_point(corners[index % count], -handle, handle)
	_track_length = _track.get_baked_length()


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("070a16")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a6aa8")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.fog_enabled = true
	environment.fog_light_color = Color("0c1230")
	environment.fog_density = 0.002
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, 35, 0)
	moon.light_color = Color("b9c8ff")
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 160.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(moon)

	_camera.far = 700.0
	add_child(_camera)
	_camera.make_current()
	get_viewport().msaa_3d = Viewport.MSAA_2X


func _build_track() -> void:
	var road := StandardMaterial3D.new()
	road.albedo_color = Color("2a2d38")
	road.roughness = 0.75
	_add_strip(-TRACK_WIDTH / 2, TRACK_WIDTH / 2, 0.02, road)
	for side: float in [-1.0, 1.0]:
		var line := StandardMaterial3D.new()
		line.albedo_color = Color("e8ecff")
		line.emission_enabled = true
		line.emission = Color("6f86ff")
		line.emission_energy_multiplier = 0.8
		var edge := side * TRACK_WIDTH / 2
		_add_strip(minf(edge, edge + side * 0.5), maxf(edge, edge + side * 0.5), 0.05, line)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	ground.mesh = plane
	ground.position.y = -0.6
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("111b22")
	grass.roughness = 1.0
	ground.material_override = grass
	add_child(ground)


func _add_strip(left: float, right: float, height: float, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := int(_track_length / 2.0)
	for step in steps + 1:
		var spot := _track_point(_track_length * step / steps, 0.0)
		tool.set_normal(Vector3.UP)
		tool.add_vertex(spot * Vector3(right, height, 0))
		tool.set_normal(Vector3.UP)
		tool.add_vertex(spot * Vector3(left, height, 0))
	var strip := MeshInstance3D.new()
	strip.mesh = tool.commit()
	strip.material_override = material
	add_child(strip)


func _build_scenery() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var blocks: Array[Transform3D] = []
	while blocks.size() < 420:
		var spot := Vector3(random.randf_range(-330, 420), 0, random.randf_range(-230, 400))
		var near := _track.get_closest_point(spot)
		if Vector2(near.x - spot.x, near.z - spot.z).length() < 26.0:
			continue
		var size := Vector3(random.randf_range(7, 16), random.randf_range(4, 26), random.randf_range(7, 16))
		blocks.append(Transform3D(Basis.from_scale(size), spot + Vector3.UP * (size.y / 2 - 0.6)))
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("27304e")
	concrete.roughness = 0.85
	_add_copies(BoxMesh.new(), concrete, blocks)

	var posts: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var spacing := 18.0
	for step in int(_track_length / spacing):
		var side := 9.5 if step % 2 == 0 else -9.5
		var spot := _track_point(step * spacing, side).origin
		posts.append(Transform3D(Basis.from_scale(Vector3(0.18, 7, 0.18)), spot + Vector3.UP * 3.0))
		lamps.append(Transform3D(Basis.from_scale(Vector3(1.5, 0.22, 1.5)), spot + Vector3.UP * 6.6))
		if step % 6 == 0:
			var light := OmniLight3D.new()
			light.position = spot + Vector3.UP * 6.0
			light.omni_range = 24.0
			light.light_energy = 2.5
			light.light_color = Color("ffd9a0")
			add_child(light)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("3a4058")
	_add_copies(BoxMesh.new(), metal, posts)
	var lamp := StandardMaterial3D.new()
	lamp.emission_enabled = true
	lamp.emission = Color("ffd9a0")
	lamp.emission_energy_multiplier = 3.0
	_add_copies(BoxMesh.new(), lamp, lamps)


func _add_copies(mesh: Mesh, material: Material, places: Array[Transform3D]) -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = places.size()
	for index in places.size():
		copies.set_instance_transform(index, places[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = material
	add_child(node)


## A smooth wedge-shaped body of about 6,000 triangles.
func _make_car_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rings := 60
	var sides := 50
	for ring in rings + 1:
		var t := float(ring) / rings
		var z := lerpf(-2.35, 2.35, t)
		var taper := pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.35)
		var cabin := 0.42 * exp(-pow((t - 0.56) / 0.16, 2.0))
		for side in sides:
			var angle := TAU * side / sides
			var x := signf(cos(angle)) * pow(absf(cos(angle)), 0.55) * 0.92 * taper
			var y := signf(sin(angle)) * pow(absf(sin(angle)), 0.6) * 0.27 * taper
			if y > 0.0:
				y += cabin * pow(sin(angle), 2.0)
				x *= 1.0 - 0.3 * clampf(cabin * sin(angle) * 2.0, 0.0, 1.0)
			tool.add_vertex(Vector3(x, y + 0.45, z))
	for ring in rings:
		for side in sides:
			var a := ring * sides + side
			var b := ring * sides + (side + 1) % sides
			for vertex: int in [a, a + sides, b, b, a + sides, b + sides]:
				tool.add_index(vertex)
	tool.generate_normals()
	return tool.commit()


func _make_wheel_mesh() -> ArrayMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.34
	cylinder.bottom_radius = 0.34
	cylinder.height = 0.3
	cylinder.radial_segments = 28
	var tool := SurfaceTool.new()
	tool.append_from(cylinder, 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	return tool.commit()


# --- On-screen text -----------------------------------------------------------

func _build_screen() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 56)
	margin.add_theme_constant_override("margin_top", 140)
	margin.add_theme_constant_override("margin_bottom", 100)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 28)
	margin.add_child(column)

	_style(_fps_label, 104)
	column.add_child(_fps_label)
	_style(_status_label, 50)
	column.add_child(_status_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.04, 0.1, 0.88)
	box.set_corner_radius_all(40)
	box.set_content_margin_all(48)
	_verdict_panel.add_theme_stylebox_override("panel", box)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 24)
	_verdict_panel.add_child(lines)
	_style(_verdict_label, 92)
	lines.add_child(_verdict_label)
	_style(_detail_label, 50)
	lines.add_child(_detail_label)
	column.add_child(_verdict_panel)

	_choices.add_theme_constant_override("separation", 28)
	column.add_child(_choices)
	for cars in FIELD_SIZES:
		_choices.add_child(_make_button("Test %d cars" % cars, _start.bind(cars)))
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main_scene != "" and ResourceUID.ensure_path(main_scene) != scene_file_path:
		column.add_child(_make_button("Back to the game",
			func() -> void: get_tree().change_scene_to_file(main_scene)))


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 170
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 52)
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
		_status_label.text = "Testing %d cars. %d seconds left." % [field_size, left]
