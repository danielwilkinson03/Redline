extends TestCase
## Keeps the 3D models light enough for a phone, and the track model true to its data.

## Triangles allowed per car version, nearest first.
const CAR_BUDGET := [9000, 4500, 1800, 500]
const TRACK_ID := "cinder_quay"
const MATERIALS := "res://assets/models/materials/"

var _made: Array[Node] = []


func after_each() -> void:
	for node in _made:
		node.free()


func test_car_versions_get_simpler_and_stay_in_budget() -> void:
	var car := _keep(CarModel.new())
	var last := 1 << 30
	for lod in 4:
		var body: MeshInstance3D = car.find_child("car_lod%d" % lod, true, false)
		check(body != null, "car version %d is missing" % lod)
		if body == null:
			return
		var count := _triangles(body.mesh)
		check(count <= CAR_BUDGET[lod], "car version %d has %d triangles" % [lod, count])
		check(count < last, "car version %d is no simpler than the one before" % lod)
		check_equal(body.mesh.get_surface_count(), 1, "draw calls for car version %d" % lod)
		last = count


func test_car_versions_hand_over_without_a_gap() -> void:
	var car := _keep(CarModel.new())
	for lod in 3:
		var near: MeshInstance3D = car.find_child("car_lod%d" % lod, true, false)
		var far: MeshInstance3D = car.find_child("car_lod%d" % (lod + 1), true, false)
		check_equal(near.visibility_range_end, far.visibility_range_begin, "distance after version %d" % lod)


func test_car_is_real_size_and_faces_forward() -> void:
	var car := _keep(CarModel.new())
	for lod in 4:
		var body: MeshInstance3D = car.find_child("car_lod%d" % lod, true, false)
		var box := body.mesh.get_aabb()
		check_between(box.size.z, 4.8, 5.6, "length")
		check_between(box.size.x, 1.8, 2.1, "width")
		check_near(box.position.y, 0.0, 0.05, "lowest point")
		check(absf(box.position.z) > box.end.z, "the longer nose should point along -Z")


func test_every_model_uses_the_games_materials() -> void:
	var paths := ["car/car", "pit/pit", "scenery/scenery"]
	for id in _modelled():
		paths.append("tracks/" + id)
		if ResourceLoader.exists("res://assets/models/scenery/%s.glb" % id):
			paths.append("scenery/" + id)
	for path: String in paths:
		var root := _keep((load("res://assets/models/%s.glb" % path) as PackedScene).instantiate())
		var meshes := root.find_children("*", "MeshInstance3D", true, false)
		check(meshes.size() > 0, "%s is empty" % path)
		for item: MeshInstance3D in meshes:
			for i in item.mesh.get_surface_count():
				var material := item.mesh.surface_get_material(i)
				check(material is ShaderMaterial and material.resource_path.begins_with(MATERIALS),
						"%s in %s has the wrong material" % [item.name, path])


func test_track_model_follows_its_data() -> void:
	for id in _modelled():
		_check_track_model_follows_its_data(id)


func _check_track_model_follows_its_data(id: String) -> void:
	var track := _track(id)
	var world := _keep(TrackModel.create(id))
	var corners: Array[PackedVector3Array] = []
	for item: MeshInstance3D in world.find_children("road_*", "MeshInstance3D", true, false):
		corners.append(item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	check_on(id, not corners.is_empty(), "the model has no road")
	var points: Array = track["points"]
	for i in range(0, points.size(), 9):
		var p: Array = points[i]
		var q: Array = points[(i + 1) % points.size()]
		var here := Vector3(p[0], p[1], p[2])
		# Direction from the points on either side, as the model does, so tight bends measure true
		var before: Array = points[posmod(i - 1, points.size())]
		var ahead := Vector3(float(q[0]) - float(before[0]), 0.0, float(q[2]) - float(before[2]))
		var side := ahead.cross(Vector3.UP).normalized() * float(p[3]) / 2.0
		for edge: Vector3 in [here + side, here - side]:
			# Height is looser, because banking lifts one edge and lowers the other
			var off := _nearest(corners, edge)
			check_on(id, Vector2(off.x, off.z).length() < 1.2, "road edge is %.1f m off at point %d" % [off.length(), i])
			check_on(id, absf(off.y) < 1.2, "road is %.1f m too high or low at point %d" % [off.y, i])


func test_nothing_stands_on_the_road_or_pit_lane() -> void:
	for id in _modelled():
		_check_nothing_stands_on_the_road_or_pit_lane(id)


func _check_nothing_stands_on_the_road_or_pit_lane(id: String) -> void:
	var track := _track(id)
	var world: TrackModel = _keep(TrackModel.create(id))
	for many: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		if many.name == &"start_gantry":
			continue
		var box := many.multimesh.mesh.get_aabb()
		# Read from the model's list, because without a screen Godot forgets instance positions
		var spots: Array = world.places[str(many.name)]
		for i in spots.size():
			var into := TrackModel.to_transform(spots[i]).affine_inverse()
			for p: Array in track["points"] + track["pit_lane"]["points"]:
				var half: float = p[3] / 2.0 if p.size() > 3 else track["pit_lane"]["width_m"] / 2.0
				var at := into * Vector3(p[0], p[1], p[2])
				if box.position.y > at.y + 8.0:
					continue
				var gap := Vector2(maxf(maxf(box.position.x - at.x, at.x - box.end.x), 0.0),
						maxf(maxf(box.position.z - at.z, at.z - box.end.z), 0.0)).length()
				check_on(id, gap >= half, "%s %d stands on the road" % [many.name, i])


func test_ten_garages_with_a_box_each_in_the_pit_lane() -> void:
	for id in _modelled():
		_check_ten_garages_with_a_box_each_in_the_pit_lane(id)


func _check_ten_garages_with_a_box_each_in_the_pit_lane(id: String) -> void:
	var track := _track(id)
	var world: TrackModel = _keep(TrackModel.create(id))
	check_equal(world.pit_boxes.size(), 10, id)
	for i in world.pit_boxes.size():
		world.set_team(i, Color.RED, Color.WHITE, Color.BLUE)
		var nearest := INF
		for p: Array in track["pit_lane"]["points"]:
			nearest = minf(nearest, world.pit_boxes[i].origin.distance_to(Vector3(p[0], p[1], p[2])))
		check_on(id, nearest < float(track["pit_lane"]["width_m"]) / 2.0 + 2.0, "box %d is outside the pit lane" % i)


func test_track_and_scenery_stay_in_budget() -> void:
	for id in _modelled():
		_check_track_and_scenery_stay_in_budget(id)


func _check_track_and_scenery_stay_in_budget(id: String) -> void:
	var world := _keep(TrackModel.create(id))
	var triangles := 0
	var draws := 0
	for item in world.find_children("*", "GeometryInstance3D", true, false):
		if item is MultiMeshInstance3D:
			triangles += _triangles(item.multimesh.mesh) * item.multimesh.instance_count
		elif item is MeshInstance3D:
			triangles += _triangles(item.mesh)
		draws += 1
	check_on(id, triangles < 160000, "the whole track has %d triangles" % triangles)
	check_on(id, draws < 100, "the whole track needs %d draw calls" % draws)


func test_tire_colors_match_the_screens() -> void:
	check_equal(CarModel.TIRE_COLORS, preload("res://ui/parts/tire_mark.gd").COLORS)


func test_every_pit_piece_loads_by_name() -> void:
	for piece: String in ["garage", "pit_stand", "crew_wheel_gun", "crew_tire", "crew_jack", "crew_board",
			"crew_ready", "tire_cart", "loose_tire"]:
		var item: MeshInstance3D = _keep(TrackModel.pit_piece(piece))
		check(item.mesh != null, "%s has no shape" % piece)


func test_a_new_track_starts_dry() -> void:
	var world: TrackModel = _keep(TrackModel.create(TRACK_ID))
	world.set_wetness(1.0)
	world.set_rubber(1.0)
	_keep(TrackModel.create(TRACK_ID))
	check_equal(TrackModel.ROAD.get_shader_parameter("wetness"), 0.0, "wetness")
	check_equal(TrackModel.ROAD.get_shader_parameter("rubber"), TrackModel.DEFAULT_RUBBER, "rubber")


func test_missing_track_is_reported_not_crashed() -> void:
	check(TrackModel.exists(TRACK_ID), "the first track has no model")
	check(not TrackModel.exists("no_such_track"), "a made-up id should have no model")


func _keep(node: Node) -> Node:
	_made.append(node)
	return node


func check_on(id: String, condition: bool, message: String) -> void:
	check(condition, "%s: %s" % [id, message])


func _track(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks/%s.json" % id))


## Every track in data/ that has a 3D model.
func _modelled() -> Array[String]:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at("res://data/tracks"):
		if TrackModel.exists(file.get_basename()):
			ids.append(file.get_basename())
	return ids


func _triangles(mesh: Mesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		total += (index.size() if index else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return total


func _nearest(groups: Array[PackedVector3Array], to: Vector3) -> Vector3:
	var best := Vector3.INF
	for group in groups:
		for v in group:
			if (v - to).length_squared() < best.length_squared():
				best = v - to
	return best
