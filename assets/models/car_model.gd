class_name CarModel
extends Node3D
## One race car. Faces -Z, origin on the ground at its centre, about 5 m long.
##
##     var car := CarModel.new()
##     add_child(car)
##     car.set_colors(Color("#ff5a1f"), Color("#141a26"), Color("#ff7a2f"))
##     car.set_tire("sprint")
##     car.set_motion(speed, steer, braking, delta)   # each frame

const SCENE := preload("res://assets/models/car/car.glb")
const GROUND := preload("res://assets/models/materials/car_ground.tres")
const CarDetail := preload("res://assets/models/materials/car_detail.gd")
const WHEEL_RADIUS := 0.35
## The same colors as the tire bars on screen, in ui/parts/stint_bar.gd.
const TIRE_COLORS := {"sprint": Color("#e9d9b0"), "steady": Color("#8fae9f"), "wet": Color("#82ccf5")}

static var _ground_mesh: PlaneMesh

var _bodies: Array[MeshInstance3D] = []
var _ground := MeshInstance3D.new()
var _spin := 0.0


func _init() -> void:
	var model := SCENE.instantiate()
	add_child(model)
	for item: MeshInstance3D in model.find_children("car_lod*", "MeshInstance3D", true, false):
		_bodies.append(item)
	if _ground_mesh == null:
		_ground_mesh = PlaneMesh.new()
		_ground_mesh.size = Vector2(7.0, 16.0)
		_ground_mesh.center_offset = Vector3(0.0, 0.0, -3.5)
		_ground_mesh.material = GROUND
	_ground.mesh = _ground_mesh
	_ground.position.y = 0.04
	add_child(_ground)


func set_colors(primary: Color, secondary: Color, ribbon: Color) -> void:
	_set_all(&"primary", primary)
	_set_all(&"secondary", secondary)
	_set_all(&"ribbon", ribbon)
	_ground.set_instance_shader_parameter(&"ribbon", ribbon)


## `tire` is "sprint", "steady" or "wet".
func set_tire(tire: String) -> void:
	_set_all(&"tire_band", TIRE_COLORS.get(tire, Color.WHITE))


## Speed in m/s, steer in radians (positive = right), braking 0 to 1.
func set_motion(speed: float, steer: float, braking: float, delta: float) -> void:
	_spin = fposmod(_spin + speed / WHEEL_RADIUS * delta, TAU)
	_set_all(&"wheel_spin", _spin)
	_set_all(&"steer", clampf(steer, -0.4, 0.4))
	_ground.set_instance_shader_parameter(&"braking", clampf(braking, 0.0, 1.0))


## Hide wheels during a pit stop. `mask` adds up 1 front left, 2 front right,
## 4 rear left and 8 rear right; 0 puts them all back.
func set_wheels_off(mask: int) -> void:
	_set_all(&"wheels_off", mask)


## Where a wheel sits on the car: 0 front left, 1 front right, 2 rear left, 3 rear right.
static func wheel_position(wheel: int) -> Vector3:
	return [Vector3(-0.80, 0.34, -1.55), Vector3(0.80, 0.34, -1.55),
			Vector3(-0.78, 0.36, 1.60), Vector3(0.78, 0.36, 1.60)][wheel]


## Always show one version (0 = most detailed, 3 = simplest), or -1 to choose by distance.
func force_detail(lod: int) -> void:
	var starts := CarDetail.STARTS
	for i in _bodies.size():
		_bodies[i].visible = lod < 0 or i == lod
		_bodies[i].visibility_range_begin = starts[i] if lod < 0 else 0.0
		_bodies[i].visibility_range_end = starts[i + 1] if lod < 0 and i + 1 < starts.size() else 0.0


func _set_all(key: StringName, value: Variant) -> void:
	for body in _bodies:
		body.set_instance_shader_parameter(key, value)
