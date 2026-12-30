extends Node3D
## Lights and cameras for photographing the 3D models. Colours are made up.

enum View { CAR, PIT, GRID, TRACK }

const PAINT := ["#ff5a1f", "#1fb5a8", "#6b3df0", "#e8e8ea", "#f0c93a", "#3f8cff", "#e0338a", "#7bd44a", "#c23b2e",
		"#9fb4c8"]

@export var view := View.CAR
@export var track_id := "cinder_quay"
@export_range(0.0, 1.0) var wetness := 0.0


func _ready() -> void:
	_light()
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.5
	camera.far = 5000.0
	add_child(camera)
	if view == View.CAR:
		for lod in 4:
			var car := _car(lod, lod % 3)
			car.force_detail(lod)
			car.position = Vector3(0.0, 0.0, lod * 6.4 - 9.6)
			car.rotation.y = 0.6
		camera.look_at_from_position(Vector3(-9.0, 26.0, 22.0), Vector3.ZERO)
		return
	var world := TrackModel.create(track_id)
	add_child(world)
	world.set_wetness(wetness)
	for garage in 10:
		world.set_team(garage, Color(PAINT[garage]), _trim(garage), Color(PAINT[garage]).lightened(0.2))
	var track: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks/%s.json" % track_id))
	var points: Array = track["points"]
	for i in 20:
		var at := posmod(-2 - i, points.size())
		var car := _car(i / 2, i % 3)
		car.look_at_from_position(_point(points, at), _point(points, at + 1))
		car.translate_object_local(Vector3(3.0 if i % 2 else -3.0, 0.0, 0.0))
	match view:
		View.PIT:
			var box := world.pit_boxes[1]
			_car(1, 0).transform = box
			_crew(box, "crew_wheel_gun", Vector3(1.75, 0.0, -1.55), PI / 2.0)
			_crew(box, "crew_tire", Vector3(1.9, 0.0, 1.6), PI / 2.0)
			_crew(box, "crew_jack", Vector3(0.0, 0.0, -4.6), PI)
			_crew(box, "crew_board", Vector3(-1.9, 0.0, -3.2), 0.0)
			camera.look_at_from_position(box * Vector3(-16.0, 17.0, -15.0), box.origin)
		View.GRID:
			var line := _point(points, 0)
			camera.look_at_from_position(line + Vector3(-62.0, 62.0, 58.0), line + Vector3(-22.0, 0.0, 0.0))
		View.TRACK:
			var low := Vector3.INF
			var high := -Vector3.INF
			for i in points.size():
				low = low.min(_point(points, i))
				high = high.max(_point(points, i))
			var middle := (low + high) / 2.0
			var size := maxf(high.x - low.x, high.z - low.z)
			# Seen from the west, so the long side fills the tall screen
			camera.look_at_from_position(middle + Vector3(-0.85 * size, 1.75 * size, 0.0), middle)


func _car(team: int, tire: int) -> CarModel:
	var car := CarModel.new()
	add_child(car)
	car.set_colors(Color(PAINT[team]), _trim(team), Color(PAINT[team]).lightened(0.2))
	car.set_tire(["sprint", "steady", "wet"][tire])
	car.set_motion(30.0, 0.1, 0.0, 0.02)
	return car


func _crew(box: Transform3D, piece: String, at: Vector3, turn: float) -> void:
	var person := TrackModel.pit_piece(piece)
	add_child(person)
	person.transform = box * Transform3D(Basis(Vector3.UP, turn), at)
	TrackModel.tint(person, Color(PAINT[1]), _trim(1), Color(PAINT[1]))


func _trim(team: int) -> Color:
	return Color("#1a2130") if team % 2 else Color("#e8ecf0")


func _point(points: Array, i: int) -> Vector3:
	var p: Array = points[posmod(i, points.size())]
	return Vector3(p[0], p[1], p[2])


func _light() -> void:
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#0a101c")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#8fa6cc")
	sky.ambient_light_energy = 0.55
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.glow_enabled = true
	sky.glow_intensity = 0.5
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	moon.light_energy = 1.3
	moon.light_color = Color("#dfe8ff")
	add_child(moon)
