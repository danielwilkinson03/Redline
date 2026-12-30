class_name TrackModel
extends Node3D
## A track's 3D world: road, pits, scenery and ground, in the same axes and
## metres as its data file, so a position from the simulation needs no change.
##
##     var world := TrackModel.create("cinder_quay")
##     add_child(world)
##     world.set_team(0, primary, secondary, ribbon)   # garage 0 to 9
##     world.set_wetness(0.6)

const SCENERY := preload("res://assets/models/scenery/scenery.glb")
## Pieces that belong to one track only, if it has any.
const OWN_SCENERY := "res://assets/models/scenery/%s.glb"
const PIT := preload("res://assets/models/pit/pit.glb")
const ROAD := preload("res://assets/models/materials/road.tres")
const WATER := preload("res://assets/models/materials/water.tres")
# Set here, not in the .tres files: models are imported before the texture is.
const NOISE := preload("res://assets/models/materials/noise.png")
const DEFAULT_RUBBER := 0.55
const PATH := "res://assets/models/tracks/%s.glb"

## Where each garage's car stops, front along -Z.
var pit_boxes: Array[Transform3D] = []

## Every placed piece by name: [x, y, z, turn about y, scale]. See to_transform().
var places: Dictionary = {}

var _team_pieces: Array[Array] = []


static func exists(track_id: String) -> bool:
	return ResourceLoader.exists(PATH % track_id)


static func create(track_id: String) -> TrackModel:
	var model := TrackModel.new()
	model.name = "Track"
	model._build((load(PATH % track_id) as PackedScene).instantiate())
	return model


func set_team(garage: int, primary: Color, secondary: Color, ribbon: Color) -> void:
	for piece: MeshInstance3D in _team_pieces[garage]:
		tint(piece, primary, secondary, ribbon)


## 0 = dry, 1 = soaked.
func set_wetness(amount: float) -> void:
	ROAD.set_shader_parameter(&"wetness", clampf(amount, 0.0, 1.0))


## 0 = clean, 1 = a dark racing line.
func set_rubber(amount: float) -> void:
	ROAD.set_shader_parameter(&"rubber", clampf(amount, 0.0, 1.0))


## A separate pit piece, such as "crew_tire", "crew_jack" or "tire_cart".
static func pit_piece(piece: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = piece
	item.mesh = _meshes(PIT)[piece]
	return item


static func tint(item: MeshInstance3D, primary: Color, secondary: Color, ribbon: Color) -> void:
	item.set_instance_shader_parameter(&"primary", primary)
	item.set_instance_shader_parameter(&"secondary", secondary)
	item.set_instance_shader_parameter(&"ribbon", ribbon)


func _build(geometry: Node3D) -> void:
	add_child(geometry)
	ROAD.set_shader_parameter(&"noise", NOISE)
	WATER.set_shader_parameter(&"noise", NOISE)
	# The road material outlives each race, so clear what the last one left behind
	set_wetness(0.0)
	set_rubber(DEFAULT_RUBBER)
	var marker := geometry.find_child("track_data", true, false)
	var extras: Dictionary = marker.get_meta("extras")
	var info: Dictionary = JSON.parse_string(extras["redline"])
	for box: Array in info["pit_boxes"]:
		pit_boxes.append(to_transform(box))
		_team_pieces.append([])
	var pieces := _meshes(SCENERY)
	var own: String = OWN_SCENERY % info["id"]
	if ResourceLoader.exists(own):
		pieces.merge(_meshes(load(own)), true)
	var team_meshes := _meshes(PIT)
	places = info["places"]
	for kind: String in places:
		var spots: Array = places[kind]
		if team_meshes.has(kind):
			for i in spots.size():
				var item := MeshInstance3D.new()
				item.mesh = team_meshes[kind]
				item.transform = to_transform(spots[i])
				add_child(item)
				_team_pieces[i].append(item)
		else:
			add_child(_crowd(kind, pieces[kind], spots))


## Every copy of one piece, drawn together.
func _crowd(kind: String, mesh: Mesh, spots: Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, to_transform(spots[i]))
	var item := MultiMeshInstance3D.new()
	item.name = kind
	item.multimesh = many
	return item


static func to_transform(spot: Array) -> Transform3D:
	var turned := Basis(Vector3.UP, float(spot[3]))
	if spot.size() > 4:
		turned = turned.scaled(Vector3.ONE * float(spot[4]))
	return Transform3D(turned, Vector3(spot[0], spot[1], spot[2]))


static func _meshes(scene: PackedScene) -> Dictionary:
	var found := {}
	var root := scene.instantiate()
	for item: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		found[str(item.name)] = item.mesh
	root.free()
	return found
