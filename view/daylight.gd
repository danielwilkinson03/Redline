class_name Daylight
extends Node3D
## The daylight look of the view from above. It shows the same track models as the night
## cameras with brighter materials, draws the road again more boldly, and adds shadows.
## Shadows are drawn once into a picture, so the sun costs the phone almost nothing.

const COURSE_SHADER := preload("res://view/shaders/day_course.gdshader")
const GROUND_SHADER := preload("res://view/shaders/day_ground.gdshader")
const PROP_SHADER := preload("res://view/shaders/day_prop.gdshader")
const WATER_SHADER := preload("res://view/shaders/day_water.gdshader")
const SHADE_SHADER := preload("res://view/shaders/day_shade.gdshader")
const SHADE_PIXELS := 2048
## Ground this far past the circuit still gets shadows.
const SHADE_MARGIN_M := 220.0
## Lights that would look odd by day.
const NIGHT_ONLY := ["fireflies", "glowcaps"]
## Scenery that is really more ground.
const MORE_GROUND := ["far_land"]
const KERB_M := 1.8
const RUNOFF_M := 7.0
const LIFT_M := 0.1
## How sharply the road must bend, per meter, to have a kerb.
const KERB_BEND := 0.004
const PIECE_SAMPLES := 200
const FAR_GROUND_M := 9000.0
## Water wider than this reaches past anything the view can show.
const SEA_M := 3000.0

## Two ground colors for each circuit, its kerbs, and its water if it isn't blue.
const LOOKS := {
	"aurel_crown": ["#86985c", "#b0ab78", "#c23b48"],
	"cinder_quay": ["#8f938a", "#a9a89d", "#d8622c"],
	"ember_flats": ["#c0a584", "#d9c9ae", "#c9503a"],
	"fernhollow": ["#4d7a40", "#6f9850", "#c94b32"],
	"harrow_stone": ["#7a8a55", "#a39c66", "#3f7fa8"],
	"highglass_pass": ["#b9cad6", "#d6e0e6", "#d9622f"],
	"hollin_cut": ["#5d8047", "#8a9d5e", "#d0572f"],
	"kestrel_downs": ["#7ca651", "#a9c070", "#2f7fbd"],
	"lantern_row": ["#94928a", "#aea698", "#cf3e2c"],
	"longfall": ["#789452", "#9dab6b", "#d9822b"],
	"mirewater": ["#6b8f57", "#90a76c", "#d2792f"],
	"narrowgate": ["#98a066", "#bbb287", "#c13a37"],
	"saffron_wells": ["#c4a05c", "#dcc083", "#8a4b8c"],
	"stannick_quarry": ["#ad966d", "#cbb88f", "#dd9422"],
	"swiftwater_mile": ["#93ad68", "#cfc08f", "#d63f83"],
	"thimble_ring": ["#789a4e", "#9aae66", "#b9533a"],
}
const PLAIN_LOOK := ["#769a55", "#9bb06c", "#cc3d33"]

var _places: CarPlaces
var _model: TrackModel
var _course := Node3D.new()
var _looks: Array[ShaderMaterial] = []
var _water: ShaderMaterial
## Whether water runs to the horizon, so no far ground is needed.
var _sea := false
## The lowest the land goes.
var _lowest := INF
## Night pieces and the material each wears by day, or null for the ones hidden by day.
var _swaps: Array[Array] = []
var _shade := SubViewport.new()


## model: the track's night model, or null for a track that has none.
func build(track_id: String, places: CarPlaces, model: TrackModel) -> void:
	_places = places
	_model = model
	var colors: Array = LOOKS.get(track_id, PLAIN_LOOK)
	var area := _area().grow(SHADE_MARGIN_M)
	var shared := {
		"noise": TrackModel.NOISE, "shade": _shade.get_texture(),
		"shade_area": Vector4(area.position.x, area.position.y, area.size.x, area.size.y),
		"ground_low": Color(str(colors[0])), "ground_high": Color(str(colors[1])),
	}
	var road := _look(COURSE_SHADER, shared, {
		"kerb_color": Color(str(colors[2])), "road_length": places.road.length})
	var pit := _look(COURSE_SHADER, shared, {"start_line": 0.0, "road_length": 100000.0})
	_build_course(road, pit)
	add_child(_course)
	for point in places.road.points:
		_lowest = minf(_lowest, point.y)
	if model != null:
		_dress(shared)
	if not _sea:
		_build_far_ground(_look(GROUND_SHADER, shared, {"keep_hue": 0.0}))
	_draw_shade(area)
	show_day(false)


## Switches the track between its night and day looks.
func show_day(on: bool) -> void:
	visible = on
	for swap in _swaps:
		var piece: GeometryInstance3D = swap[0]
		if swap[1] == null:
			piece.visible = not on
		else:
			piece.material_override = swap[1] if on else null


func set_weather(wetness: float, cloud: float, moment: float) -> void:
	for look in _looks:
		look.set_shader_parameter("wetness", wetness)
		look.set_shader_parameter("cloud", cloud)
	if _water != null:
		_water.set_shader_parameter("moment", moment)


func _look(shader: Shader, shared: Dictionary, own: Dictionary) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	for settings: Dictionary in [shared, own]:
		for key: String in settings:
			look.set_shader_parameter(key, settings[key])
	_looks.append(look)
	return look


## Picks a day material for every piece of the night model.
func _dress(shared: Dictionary) -> void:
	var prop := _look(PROP_SHADER, shared, {})
	var beside := _look(PROP_SHADER, shared, {"beside_road": 1.0})
	var ground := _look(GROUND_SHADER, shared, {})
	var plain := _look(GROUND_SHADER, shared, {"keep_hue": 0.0})
	var usual := Vector3.ZERO
	var counted := 0
	for piece: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		var title := str(piece.name)
		var night := _night_look(piece)
		if night == TrackModel.ROAD or title in NIGHT_ONLY:
			_swaps.append([piece, null])
		elif night == TrackModel.WATER:
			if _water == null:
				_water = _look(WATER_SHADER, shared, {})
			_swaps.append([piece, _water])
			_sea = _sea or piece.get_aabb().size.x > SEA_M
		elif title.begins_with("ground_"):
			_swaps.append([piece, ground])
			_lowest = minf(_lowest, (piece.transform * piece.get_aabb()).position.y)
			var colors: PackedColorArray = (piece as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			for i in range(0, colors.size(), 50):
				usual += Vector3(colors[i].r, colors[i].g, colors[i].b)
				counted += 1
		elif title in MORE_GROUND:
			_swaps.append([piece, plain])
		elif title.begins_with("edge_"):
			_swaps.append([piece, beside])
		else:
			_swaps.append([piece, prop])
	if counted > 0:
		usual /= counted
		ground.set_shader_parameter("usual", Color(usual.x, usual.y, usual.z))


func _night_look(piece: GeometryInstance3D) -> Material:
	var mesh: Mesh = null
	if piece is MeshInstance3D:
		mesh = piece.mesh
	elif piece is MultiMeshInstance3D:
		mesh = piece.multimesh.mesh
	return mesh.surface_get_material(0) if mesh != null and mesh.get_surface_count() > 0 else null


# --- Road and ground ----------------------------------------------------------

func _build_course(road_look: Material, pit_look: Material) -> void:
	var road := _places.road
	var count := road.points.size()
	var kerbs := _kerbs()
	for from in range(0, count, PIECE_SAMPLES):
		var strips := GeneratedTrack.Strips.new()
		for i in range(from, mini(from + PIECE_SAMPLES, count) + 1):
			var at := i % count
			var half := road.half_widths[at]
			strips.begin_row(road.points[at] + Vector3.UP * LIFT_M, road.rights[at], i * road.step, half)
			for side: float in [-1.0, 1.0]:
				var kerb: float = kerbs[at] * KERB_M
				var room := _runoff(i * road.step, half, side, road.bends[at])
				var out := maxf(half + room, half + kerb)
				strips.band((half + kerb) * side, -0.01, out * side, -0.04, Color(0, 0, 1, 1))
				strips.band(half * side, 0.0, (half + kerb) * side, 0.0, Color(1, 0, 0, 1))
			strips.band(-half, 0.0, half, 0.0, Color(0, 1, 0, 1))
		_add_mesh(strips.commit(), road_look)
	var pit := _places.pit
	var lane := GeneratedTrack.Strips.new()
	for i in pit.points.size():
		# Just under the road where the two join, so the road's edge line stays whole.
		lane.begin_row(pit.points[i] + Vector3.UP * (LIFT_M - 0.03), pit.rights[i], i * pit.step, pit.half_widths[i])
		lane.band(-pit.half_widths[i], 0.0, pit.half_widths[i], 0.0, Color(0, 1, 0, 1))
	_add_mesh(lane.commit(), pit_look)


## 1 beside a bend, easing to 0 along the straights.
func _kerbs() -> PackedFloat32Array:
	var road := _places.road
	var count := road.points.size()
	var kerbs := PackedFloat32Array()
	kerbs.resize(count)
	for i in count:
		if absf(road.bends[i]) > KERB_BEND:
			for near in range(-4, 5):
				var at := posmod(i + near, count)
				kerbs[at] = maxf(kerbs[at], 1.0 - absf(near) / 5.0)
	return kerbs


## Meters of gravel past the road's edge: wide outside a bend, none beside the pits.
func _runoff(along: float, half: float, side: float, bend: float) -> float:
	var past_entry := fposmod(along - _places.pit_entry, _places.road.length)
	if side == _places.garage_side and past_entry < fposmod(_places.pit_exit - _places.pit_entry, _places.road.length):
		return 0.0
	var outside := -bend * side
	return RUNOFF_M * smoothstep(0.002, 0.01, outside)


func _build_far_ground(look: Material) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * FAR_GROUND_M
	var middle := _area().get_center()
	_add_mesh(plane, look).position = Vector3(middle.x, _lowest - 1.0, middle.y)


func _area() -> Rect2:
	var first := _places.road.points[0]
	var box := Rect2(first.x, first.z, 0, 0)
	for path: TrackPath in [_places.road, _places.pit]:
		for point in path.points:
			box = box.expand(Vector2(point.x, point.z))
	return box


func _add_mesh(mesh: Mesh, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_course.add_child(node)
	return node


# --- Shadows ------------------------------------------------------------------

## Photographs every piece's flattened shadow from straight above, once.
func _draw_shade(area: Rect2) -> void:
	_shade.own_world_3d = true
	_shade.size = Vector2i(SHADE_PIXELS, SHADE_PIXELS)
	_shade.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shade.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_shade)
	var paper := Environment.new()
	paper.background_mode = Environment.BG_COLOR
	paper.background_color = Color.WHITE
	var holder := WorldEnvironment.new()
	holder.environment = paper
	_shade.add_child(holder)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = area.size.y
	camera.near = 1.0
	camera.far = 2000.0
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0),
			Vector3(area.get_center().x, 1000.0, area.get_center().y))
	_shade.add_child(camera)
	if _model == null:
		return
	# The picture is square, so one side is squeezed to fit the circuit and undone on reading.
	var squeeze := Node3D.new()
	var narrow := area.size.y / area.size.x
	squeeze.transform = Transform3D(Basis.from_scale(Vector3(narrow, 1, 1)),
			Vector3(area.get_center().x * (1.0 - narrow), 0, 0))
	_shade.add_child(squeeze)
	var look := ShaderMaterial.new()
	look.shader = SHADE_SHADER
	look.set_shader_parameter("reach", Vector2(0.63 * narrow, 0.57))
	for swap in _swaps:
		var piece: GeometryInstance3D = swap[0]
		if swap[1] == null or piece.get_parent() != _model:
			continue
		var copy: GeometryInstance3D
		if piece is MultiMeshInstance3D:
			copy = MultiMeshInstance3D.new()
			copy.multimesh = piece.multimesh
		else:
			copy = MeshInstance3D.new()
			copy.mesh = (piece as MeshInstance3D).mesh
		copy.transform = piece.transform
		copy.material_override = look
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		squeeze.add_child(copy)
