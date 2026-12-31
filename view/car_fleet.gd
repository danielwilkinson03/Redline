class_name CarFleet
extends Node3D
## Every car in the race, with its light ribbon, spray, shadow and lights.

const RIBBON_SHADER := preload("res://view/shaders/ribbon.gdshader")

## A ribbon shows where the car was this long ago, so a ribbon that touches the car
## behind means a gap of about a second.
const RIBBON_SECONDS := 1.0
const RIBBON_ROWS := 24
const SPRAY_SECONDS := 0.45
## A longer move than this in one frame is a jump, such as after loading a race.
const JUMP_M := 150.0
const PACE_BRIGHTNESS := {"save": 0.6, "steady": 0.85, "attack": 1.25}
const JACK_LIFT_M := 0.14
## Race seconds after stopping when the old wheels come off and the new ones are on.
const WHEELS_OFF_S := 0.5
const WHEELS_ON_S := 1.7
const ALL_WHEELS := 15

var spray_enabled := true

var _places: CarPlaces
var _cars := {}
var _ribbons: MultiMesh
var _sprays: MultiMesh
var _spray_node: MultiMeshInstance3D
var _spray_look: ShaderMaterial


func build(entries: Array, places: CarPlaces) -> void:
	_places = places
	var shape := _road_shape(places.road)
	var area := _area(places.road)
	_ribbons = _add_strips(entries.size(), shape, area, {}).multimesh
	_spray_node = _add_strips(entries.size(), shape, area, {
		"half_width": 1.5, "height": 0.35, "rise": 1.5, "far_width": 0.0, "cloudy": 1.0, "strength": 0.0})
	_sprays = _spray_node.multimesh
	_spray_look = _spray_node.material_override
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var car := Car.new()
		car.index = i
		car.team_id = entry["team_id"]
		var paint := TeamPaint.new(entry)
		car.color = paint.ribbon
		add_child(car.body)
		car.body.set_colors(paint.primary, paint.secondary, paint.ribbon)
		_cars[entry["car_id"]] = car
		_ribbons.set_instance_color(i, car.color.srgb_to_linear())
		_sprays.set_instance_color(i, Color(0.5, 0.58, 0.72))


## race_time: the race's own clock. seconds: how far the effects move on, zero while paused.
func show_cars(cars: Array, race_time: float, seconds: float) -> void:
	for state: Dictionary in cars:
		var car: Car = _cars.get(state["car_id"])
		if car != null:
			_show_car(car, state, race_time, seconds)


func set_weather(wetness: float, moment: float) -> void:
	_spray_node.visible = spray_enabled and wetness > 0.05
	_spray_look.set_shader_parameter("strength", 0.8 * smoothstep(0.05, 0.6, wetness))
	_spray_look.set_shader_parameter("moment", moment)


func place_of(car_id: String) -> Transform3D:
	var car: Car = _cars.get(car_id)
	return car.body.transform if car != null else Transform3D.IDENTITY


func node_of(car_id: String) -> Node3D:
	return _cars[car_id].body


func car_ids() -> Array:
	return _cars.keys()


func has_car(car_id: String) -> bool:
	return _cars.has(car_id)


## A car in its garage, during qualifying, can't be seen.
func is_away(car_id: String) -> bool:
	return not _cars[car_id].body.visible


func _show_car(car: Car, state: Dictionary, race_time: float, seconds: float) -> void:
	var road := _places.road
	var lap_m := float(state["lap_m"])
	var status: String = state["status"]
	var speed := float(state["speed"])
	var in_pits := _places.in_pits(state)
	car.body.visible = status != "garage"
	var moved := fposmod(lap_m - car.lap_m + road.length / 2.0, road.length) - road.length / 2.0
	var side := _places.road_side(lap_m, float(state["lateral"]))
	var along := lap_m
	var path := road
	if in_pits:
		path = _places.pit
		along = _places.pit_along(lap_m)
		side = _places.pit_side(along, lap_m, float(state["lateral"]), car.team_id)

	var out := status == "out"
	car.aside = move_toward(car.aside, 1.0 if out else 0.0, seconds / 2.0) if car.seen else float(out)
	if car.aside > 0.0:
		# A retired car coasts onto the grass, so the others don't drive through it.
		var edge := road.half_width_at(lap_m) + 3.0
		side = lerpf(side, edge if side >= 0.0 else -edge, smoothstep(0.0, 1.0, car.aside))

	if not car.seen or absf(moved) > JUMP_M or moved < -5.0:
		car.restart(side)
		moved = 0.0
	car.travelled += moved
	car.remember(side)
	if in_pits != car.in_pits:
		car.in_pits = in_pits
		car.ribbon_from = car.travelled
	# Point the nose where the car is actually heading when it changes line.
	if moved > 0.05:
		var drift := clampf(atan2(side - car.side, moved), -0.2, 0.2)
		car.drift = lerpf(car.drift, drift, 1.0 - exp(-moved / 6.0))
	car.lap_m = lap_m
	car.side = side
	car.seen = true

	var frame := path.frame_at(along, side)
	frame.basis = frame.basis * Basis(Vector3.UP, -car.drift + car.aside * 0.5)
	car.lift = move_toward(car.lift, JACK_LIFT_M if status == "pit_box" else 0.0, seconds * 0.6)
	car.body.transform = frame.translated_local(Vector3(0, car.lift, 0))
	_show_wheels(car, state, race_time)
	if seconds > 0.0:
		var braking := clampf((car.speed - speed) / seconds / 15.0, 0.0, 1.0)
		car.braking = lerpf(car.braking, braking, 1.0 - exp(-seconds * 12.0))
		car.speed = speed
	car.body.set_motion(speed, car.drift + path.bends[path.index_at(along)] * 3.2, car.braking, seconds)
	_show_ribbon(car, state, speed)


func _show_wheels(car: Car, state: Dictionary, race_time: float) -> void:
	if state["tire"] != car.tire:
		car.tire = state["tire"]
		car.body.set_tire(car.tire)
	if state["status"] != "pit_box":
		car.stopped_at = race_time
	var stopped := race_time - car.stopped_at
	var off := ALL_WHEELS if stopped > WHEELS_OFF_S and stopped < WHEELS_ON_S else 0
	if off != car.wheels_off:
		car.wheels_off = off
		car.body.set_wheels_off(off)


func _show_ribbon(car: Car, state: Dictionary, speed: float) -> void:
	var head := car.lap_m
	var reach := speed * RIBBON_SECONDS
	var hidden := 0.0
	var since := car.travelled - car.ribbon_from
	if car.in_pits:
		# The ribbon stays on the road and runs out where the car turned off.
		head = _places.pit_entry
		hidden = since
		reach = maxf(reach - since, 0.0)
	else:
		reach = minf(reach, since)
	var mid := car.side_ago(hidden + reach * 0.5)
	var tail := car.side_ago(hidden + reach)
	var front := car.side_ago(hidden) if car.in_pits else car.side
	_ribbons.set_instance_transform(car.index, Transform3D(Basis.IDENTITY, Vector3(head, reach, 0)))
	_ribbons.set_instance_custom_data(car.index, Color(front, mid, tail, 0))
	if state["pace"] != car.pace:
		car.pace = state["pace"]
		var brightness: float = PACE_BRIGHTNESS.get(car.pace, 0.85)
		_ribbons.set_instance_color(car.index, car.color.srgb_to_linear() * brightness)
	if _spray_node.visible:
		var spray := minf(reach, SPRAY_SECONDS * maxf(speed - 12.0, 0.0)) if not car.in_pits else 0.0
		_sprays.set_instance_transform(car.index, Transform3D(Basis.IDENTITY, Vector3(head - 2.0, spray, 0)))
		_sprays.set_instance_custom_data(car.index, Color(front, car.side_ago(spray * 0.5), car.side_ago(spray), 0))


func _add_strips(count: int, shape: Texture2D, area: AABB, settings: Dictionary) -> MultiMeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = RIBBON_SHADER
	look.set_shader_parameter("road_shape", shape)
	look.set_shader_parameter("samples", _places.road.points.size())
	look.set_shader_parameter("step_m", _places.road.step)
	for key: String in settings:
		look.set_shader_parameter(key, settings[key])
	var mesh := PlaneMesh.new()
	mesh.subdivide_depth = RIBBON_ROWS - 2
	return _add_copies(mesh, look, count, area)


func _add_copies(mesh: Mesh, look: Material, count: int, area: AABB) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = count
	copies.custom_aabb = area
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _road_shape(road: TrackPath) -> ImageTexture:
	var count := road.points.size()
	var picture := Image.create(count, 2, false, Image.FORMAT_RGBAF)
	for i in count:
		var point := road.points[i]
		var right := road.rights[i]
		picture.set_pixel(i, 0, Color(point.x, point.y, point.z))
		picture.set_pixel(i, 1, Color(right.x, right.y, right.z))
	return ImageTexture.create_from_image(picture)


func _area(road: TrackPath) -> AABB:
	var box := AABB(road.points[0], Vector3.ZERO)
	for point in road.points:
		box = box.expand(point)
	return box.grow(60.0)


## What the view remembers about one car between frames.
class Car:
	const MARK_M := 6.0
	const MARKS := 24

	var index := 0
	var team_id := ""
	var color := Color.WHITE
	var body := CarModel.new()
	var seen := false
	var in_pits := false
	var pace := ""
	var lap_m := 0.0
	var side := 0.0
	var drift := 0.0
	var speed := 0.0
	var braking := 0.0
	var tire := ""
	var wheels_off := 0
	var stopped_at := 0.0
	var lift := 0.0
	var aside := 0.0
	var travelled := 0.0
	var ribbon_from := 0.0
	var _sides := PackedFloat32Array()
	var _mark := 0

	func _init() -> void:
		_sides.resize(MARKS)

	func restart(at_side: float) -> void:
		_sides.fill(at_side)
		drift = 0.0
		ribbon_from = travelled

	func remember(at_side: float) -> void:
		var mark := int(travelled / MARK_M)
		while _mark < mark:
			_mark += 1
			_sides[_mark % MARKS] = at_side

	## Meters right of center when the car was this far back.
	func side_ago(meters: float) -> float:
		var spot := maxf(travelled - meters, 0.0) / MARK_M
		var low := int(spot)
		if low >= _mark:
			return lerpf(_sides[_mark % MARKS], side, clampf(spot - _mark, 0.0, 1.0))
		if _mark - low >= MARKS:
			return _sides[(_mark + 1) % MARKS]
		return lerpf(_sides[low % MARKS], _sides[(low + 1) % MARKS], spot - low)
