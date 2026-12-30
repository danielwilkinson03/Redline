class_name GeneratedTrack
extends Node3D
## A complete night track made from the track data alone: road, kerbs, barriers, pit lane,
## garages, lamps and surroundings. Used for any track that has no model of its own.

const ROAD_SHADER := preload("res://view/shaders/road.gdshader")
const BUILDING_SHADER := preload("res://view/shaders/building.gdshader")

const KERB_M := 1.1
const RUNOFF_M := 6.0
const SKIRT_M := 8.0
const SKIRT_DROP_M := 5.0
const BARRIER_HEIGHT_M := 0.9
const LAMP_HEIGHT_M := 8.0
const LAMP_GAP_M := 36.0
## The road is cut into pieces this long so the phone skips the ones out of view.
const PIECE_SAMPLES := 100
const PIT_UV_START := 1000.0
## Words in a track's setting that call for buildings instead of trees.
const BUILT_UP := ["harbour", "capital", "city", "town", "seafront", "village"]
const OPEN_LAND := ["desert", "moor", "chalk", "quarry", "fields"]

var _places: CarPlaces
var _road_materials: Array[ShaderMaterial] = []
var _wetness := -1.0


func build(setup: Dictionary, places: CarPlaces) -> void:
	_places = places
	var track: Dictionary = setup["track"]
	var scenery: Dictionary = track.get("scenery", {})
	var palette := _palette(scenery)
	var road := places.road
	var lamps := maxi(roundi(road.length / LAMP_GAP_M / 2.0) * 2, 2)

	var road_look := _road_material(palette)
	road_look.set_shader_parameter("lamp_gap", road.length / lamps)
	road_look.set_shader_parameter("lamp_side", road.half_widths[0] + 2.0)
	road_look.set_shader_parameter("road_length", road.length)
	_build_road(road_look)
	var pit_look := _road_material(palette)
	pit_look.set_shader_parameter("lamp_gap", 18.0)
	pit_look.set_shader_parameter("lamp_side", 3.0)
	pit_look.set_shader_parameter("road_length", 100000.0)
	_build_pit_lane(pit_look)
	_build_garages(setup)
	_build_ground(palette)
	_build_lamps(lamps, palette)
	_build_surroundings(str(track["id"]), str(scenery.get("setting", "")), palette)


func set_wetness(wetness: float) -> void:
	if absf(wetness - _wetness) < 0.002:
		return
	_wetness = wetness
	for look in _road_materials:
		look.set_shader_parameter("wetness", wetness)


# --- Road and pit lane --------------------------------------------------------

func _road_material(palette: Array[Color]) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = ROAD_SHADER
	look.set_shader_parameter("ground", _ground_color(palette))
	look.set_shader_parameter("accent", palette[2])
	_road_materials.append(look)
	return look


func _build_road(look: Material) -> void:
	var road := _places.road
	var count := road.points.size()
	var from := 0
	while from < count:
		var to := mini(from + PIECE_SAMPLES, count)
		var strips := Strips.new()
		for i in range(from, to + 1):
			var along := i * road.step
			var sample := i % count
			var half := road.half_widths[sample]
			var bend := road.bends[sample]
			var kerb := 1.0 if absf(bend) > 0.006 else 0.0
			var left := _shoulder(along, half, bend, -1.0)
			var right := _shoulder(along, half, bend, 1.0)
			var base := road.points[sample]
			var across := road.rights[sample]
			strips.begin_row(base, across, along, half)
			for side: float in [-1.0, 1.0]:
				var edge := (left if side < 0.0 else right) * side
				var wall := BARRIER_HEIGHT_M if absf(edge) > half + KERB_M + 1.5 else 0.0
				var kerb_edge := minf(half + KERB_M, absf(edge)) * side
				strips.band(half * side, 0.0, kerb_edge, 0.05, Color(kerb, 0, 0, 1))
				strips.band(kerb_edge, 0.0, edge, 0.0, Color(0, 0, 0.25, 1))
				strips.band(edge, 0.0, edge, wall, Color(0, 0, 0, 0))
				strips.band(edge, 0.0, edge + SKIRT_M * side * _room(bend, side, absf(edge)), -SKIRT_DROP_M,
						Color(0, 0, 0.8, 1))
			strips.band(-half, 0.0, half, 0.0, Color(0, 1, 0, 1))
		_add_mesh(strips.commit(), look)
		from = to


## Meters from the center line to the barrier. It moves in for tight bends and the pit lane.
func _shoulder(along: float, half: float, bend: float, side: float) -> float:
	var reach := half + KERB_M + RUNOFF_M
	if bend * side > 0.001:
		reach = minf(reach, 0.85 / absf(bend))
	if side == _places.garage_side:
		reach = minf(reach, _pit_gap(along) - _places.pit.half_widths[0] - 1.5)
	return maxf(reach, half + 0.3)


## Keeps the inside of a tight bend from folding over itself.
func _room(bend: float, side: float, reach: float) -> float:
	if bend * side <= 0.001:
		return 1.0
	return clampf((0.95 / absf(bend) - reach) / SKIRT_M, 0.0, 1.0)


## Meters from the road's center to the pit lane's center, level with a place on the lap.
func _pit_gap(along: float) -> float:
	var road := _places.road
	var lap_m := fposmod(along, road.length)
	var past_entry := fposmod(lap_m - _places.pit_entry, road.length)
	if past_entry > fposmod(_places.pit_exit - _places.pit_entry, road.length):
		return INF
	var pit_point := _places.pit.point_at(_places.pit_along(lap_m))
	return absf((pit_point - road.point_at(lap_m)).dot(road.right_at(lap_m)))


func _build_pit_lane(look: Material) -> void:
	var pit := _places.pit
	var side := _places.garage_side
	var strips := Strips.new()
	for i in pit.points.size():
		var along := i * pit.step
		var open := smoothstep(0.0, _places.PIT_BLEND_M, minf(along, pit.length - along))
		var half := pit.half_widths[i] * lerpf(0.35, 1.0, open)
		var lap_m := _places.pit_entry + along / pit.length \
				* fposmod(_places.pit_exit - _places.pit_entry, _places.road.length)
		var road_half := _places.road.half_width_at(lap_m)
		var inner := clampf(_pit_gap(lap_m) - road_half - KERB_M - 0.5, 0.0, 12.0)
		strips.begin_row(pit.points[i], pit.rights[i], PIT_UV_START + along, half)
		strips.band(-half, 0.04, half, 0.04, Color(0, 1, 0, 1))
		if inner > half:
			strips.band(-half * side, 0.03, -inner * side, -0.03, Color(0, 0, 0.25, 1))
		else:
			strips.band(-half * side, 0.03, -half * side, 0.03, Color(0, 0, 0.25, 1))
		strips.band(half * side, 0.03, (half + 14.0 * open) * side, -0.03, Color(0, 0, 0.25, 1))
		strips.band((half + 14.0 * open) * side, -0.03, (half + 22.0 * open) * side, -SKIRT_DROP_M,
				Color(0, 0, 0.8, 1))
	_add_mesh(strips.commit(), look)


func _build_garages(setup: Dictionary) -> void:
	var colors := {}
	for entry: Dictionary in setup["entries"]:
		colors[entry["team_id"]] = TeamPaint.new(entry).ribbon
	var walls: Array[Transform3D] = []
	var signs: Array[Transform3D] = []
	var doors: Array[Transform3D] = []
	var marks: Array[Transform3D] = []
	var paints: Array[Color] = []
	var pit := _places.pit
	var side := _places.garage_side
	for team: String in _places.boxes:
		var spot := pit.frame_at(_places.boxes[team])
		var front := pit.half_widths[0] + 2.5
		walls.append(spot * _block(Vector3(side * (front + 4.5), 2.4, 0), Vector3(9, 5.2, 14)))
		signs.append(spot * _block(Vector3(side * (front - 0.1), 4.4, 0), Vector3(0.3, 0.7, 13)))
		doors.append(spot * _block(Vector3(side * (front - 0.02), 1.7, 0), Vector3(0.1, 3.2, 9)))
		marks.append(spot * _block(Vector3(side * CarPlaces.BOX_SIDE_M, 0.05, 0), Vector3(2.9, 0.02, 6.4)))
		paints.append(colors[team])
	_add_copies(BoxMesh.new(), _plain(Color("1c2233")), walls)
	_add_copies(BoxMesh.new(), _plain(Color("ffe2b0") * 0.75), doors)
	_add_copies(BoxMesh.new(), _painted(1.0), signs, paints)
	_add_copies(BoxMesh.new(), _painted(0.35), marks, paints)


# --- Surroundings -------------------------------------------------------------

func _build_ground(palette: Array[Color]) -> void:
	var box := _bounds().grow(260.0)
	var cells := 36
	var guides := PackedVector3Array()
	for i in range(0, _places.road.points.size(), 14):
		guides.append(_places.road.points[i])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in cells + 1:
		for column in cells + 1:
			var x := box.position.x + box.size.x * column / cells
			var z := box.position.y + box.size.y * row / cells
			tool.add_vertex(Vector3(x, _land_height(x, z, guides) - 3.2, z))
	for row in cells:
		for column in cells:
			var a := row * (cells + 1) + column
			var b := a + cells + 1
			for corner: int in [a, a + 1, b, b, a + 1, b + 1]:
				tool.add_index(corner)
	_add_mesh(tool.commit(), _plain(_ground_color(palette) * 0.5))


## The height of nearby road, weighted toward the closest.
func _land_height(x: float, z: float, guides: PackedVector3Array) -> float:
	var total := 0.0
	var weights := 0.0
	for guide in guides:
		var dx := guide.x - x
		var dz := guide.z - z
		var closeness := 1.0 / (dx * dx + dz * dz + 25.0)
		closeness *= closeness
		total += guide.y * closeness
		weights += closeness
	return total / weights


func _build_lamps(count: int, palette: Array[Color]) -> void:
	var road := _places.road
	var gap := road.length / count
	var posts: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	for i in count:
		var along := (i + 0.5) * gap
		var side := 1.0 if i % 2 == 0 else -1.0
		var half := road.half_width_at(along)
		if side == _places.garage_side and _pit_gap(along) < half + 14.0:
			continue
		var base := road.frame_at(along, side * (half + 3.2))
		base.basis = Basis(Vector3.UP, atan2(base.basis.z.x, base.basis.z.z))
		posts.append(base * _block(Vector3(0, LAMP_HEIGHT_M / 2.0, 0), Vector3(0.16, LAMP_HEIGHT_M, 0.16)))
		heads.append(base * _block(Vector3(-side * 0.9, LAMP_HEIGHT_M, 0), Vector3(2.0, 0.14, 0.5)))
	_add_copies(BoxMesh.new(), _plain(Color("2b3040")), posts)
	_add_copies(BoxMesh.new(), _plain(palette[3].lerp(Color.WHITE, 0.5) * 1.6), heads)


func _build_surroundings(track_id: String, setting: String, palette: Array[Color]) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = track_id.hash()
	var built_up := _mentions(setting, BUILT_UP)
	var count := 300 if built_up else (130 if _mentions(setting, OPEN_LAND) else 700)
	var box := _bounds().grow(120.0)
	var guides := PackedVector3Array()
	for i in range(0, _places.road.points.size(), 7):
		guides.append(_places.road.points[i])
	for i in range(0, _places.pit.points.size(), 7):
		guides.append(_places.pit.points[i])
	var blocks: Array[Transform3D] = []
	var clearance := 44.0 if built_up else 32.0
	for attempt in count:
		var x := random.randf_range(box.position.x, box.end.x)
		var z := random.randf_range(box.position.y, box.end.y)
		var ground := 0.0
		var nearest := INF
		for guide in guides:
			var away := Vector2(guide.x - x, guide.z - z).length_squared()
			if away < nearest:
				nearest = away
				ground = guide.y
		var size: Vector3
		if built_up:
			size = Vector3(random.randf_range(12, 30), random.randf_range(7, 32), random.randf_range(12, 30))
		else:
			var tall := random.randf_range(6, 15)
			size = Vector3(tall * 0.55, tall, tall * 0.55)
		if nearest < clearance * clearance:
			continue
		blocks.append(Transform3D(Basis(Vector3.UP, 0.0 if built_up else random.randf() * TAU).scaled_local(size),
				Vector3(x, ground - 4.0 + size.y / 2.0, z)))
	if built_up:
		var look := ShaderMaterial.new()
		look.shader = BUILDING_SHADER
		look.set_shader_parameter("wall", palette[1].darkened(0.35))
		look.set_shader_parameter("window_light", palette[3])
		_add_copies(BoxMesh.new(), look, blocks)
	else:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.5
		cone.height = 1.0
		cone.radial_segments = 6
		cone.rings = 1
		var look := StandardMaterial3D.new()
		look.albedo_color = palette[1].darkened(0.1)
		look.roughness = 1.0
		_add_copies(cone, look, blocks)


func _bounds() -> Rect2:
	var first := _places.road.points[0]
	var box := Rect2(first.x, first.z, 0, 0)
	for point in _places.road.points:
		box = box.expand(Vector2(point.x, point.z))
	return box


# --- Small helpers ------------------------------------------------------------

func _palette(scenery: Dictionary) -> Array[Color]:
	var colors: Array[Color] = []
	for text: String in scenery.get("palette", ["#0E1420", "#26364A", "#FF7A2F", "#FFC46B", "#5FB8C9"]):
		colors.append(Color(text))
	return colors


func _ground_color(palette: Array[Color]) -> Color:
	return palette[0].lerp(palette[1], 0.45)


func _mentions(setting: String, words: Array) -> bool:
	return words.any(func(word: String) -> bool: return word in setting)


func _block(center: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), center)


func _plain(color: Color) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = color
	return look


func _painted(brightness: float) -> StandardMaterial3D:
	var look := _plain(Color(brightness, brightness, brightness))
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	return look


func _add_mesh(mesh: Mesh, look: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_copies(mesh: Mesh, look: Material, spots: Array[Transform3D], colors: Array[Color] = []) -> void:
	if spots.is_empty():
		return
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = not colors.is_empty()
	copies.mesh = mesh
	copies.instance_count = spots.size()
	for i in spots.size():
		copies.set_instance_transform(i, spots[i])
		if copies.use_colors:
			copies.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Builds long flat bands, one row of points at a time.
class Strips:
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _tangents := PackedFloat32Array()
	var _uvs := PackedVector2Array()
	var _widths := PackedVector2Array()
	var _colors := PackedColorArray()
	var _base := Vector3.ZERO
	var _across := Vector3.RIGHT
	var _along := 0.0
	var _half := 0.0
	var _row_size := 0
	var _this_row := 0

	func begin_row(base: Vector3, across: Vector3, along: float, half: float) -> void:
		_row_size = maxi(_row_size, _this_row)
		_this_row = 0
		_base = base
		_across = across
		_along = along
		_half = half

	func band(from: float, from_height: float, to: float, to_height: float, color: Color) -> void:
		_point(from, from_height, 0.0, color)
		_point(to, to_height, 1.0, color)

	func _point(side: float, height: float, share: float, color: Color) -> void:
		_points.append(_base + _across * side + Vector3.UP * height)
		_normals.append(Vector3.UP)
		_tangents.append_array([_across.x, _across.y, _across.z, 1.0])
		_uvs.append(Vector2(side, _along))
		_widths.append(Vector2(_half, share))
		_colors.append(color)
		_this_row += 1

	func commit() -> ArrayMesh:
		var row := maxi(_row_size, _this_row)
		var indices := PackedInt32Array()
		for r in _points.size() / row - 1:
			for i in range(0, row, 2):
				var a := r * row + i
				var b := a + row
				indices.append_array([a, a + 1, b, b, a + 1, b + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_TANGENT] = _tangents
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_TEX_UV2] = _widths
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
