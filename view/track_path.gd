class_name TrackPath
extends RefCounted
## The road as a smooth line that anything can be placed on by its distance along it.
## The track data has a point about every 8 m. This fills in between them, so cars
## turn smoothly and the road, cars and ribbons all agree on where the road is.

const FINE_STEP := 2.0

var length := 0.0
## Meters between neighbouring samples, close to FINE_STEP.
var step := FINE_STEP
var closed := true
var points := PackedVector3Array()
## Unit vectors toward the driver's right, tilted with the road's banking.
var rights := PackedVector3Array()
var half_widths := PackedFloat32Array()
## Signed bend per meter: positive turns right.
var bends := PackedFloat32Array()


static func from_track(track: Dictionary) -> TrackPath:
	var path := TrackPath.new()
	path._build(track["points"], float(track["length_m"]), true, 0.0)
	return path


static func from_pit_lane(pit_lane: Dictionary) -> TrackPath:
	var path := TrackPath.new()
	var raw: Array = pit_lane["points"]
	var measured := 0.0
	for i in raw.size() - 1:
		measured += _to_vector(raw[i]).distance_to(_to_vector(raw[i + 1]))
	path._build(raw, float(pit_lane.get("length_m", measured)), false, float(pit_lane.get("width_m", 10.0)))
	return path


func point_at(along: float, side := 0.0) -> Vector3:
	var spot := _spot(along)
	var low := int(spot)
	var high := _next(low)
	var share := spot - low
	var point := points[low].lerp(points[high], share)
	return point if side == 0.0 else point + rights[low].lerp(rights[high], share) * side


func right_at(along: float) -> Vector3:
	var spot := _spot(along)
	var low := int(spot)
	return rights[low].lerp(rights[_next(low)], spot - low).normalized()


func half_width_at(along: float) -> float:
	var spot := _spot(along)
	var low := int(spot)
	return lerpf(half_widths[low], half_widths[_next(low)], spot - low)


func index_at(along: float) -> int:
	return int(_spot(along))


func forward_at(along: float) -> Vector3:
	var spot := _spot(along)
	var low := int(spot)
	return _tangent(low).lerp(_tangent(_next(low)), spot - low).normalized()


## Something standing on the road and facing the way the cars go (-Z in Godot).
func frame_at(along: float, side := 0.0) -> Transform3D:
	var forward := forward_at(along)
	var right := right_at(along)
	var up := right.cross(forward).normalized()
	return Transform3D(Basis(forward.cross(up).normalized(), up, -forward), point_at(along, side))


func _build(raw: Array, total: float, is_closed: bool, fixed_width: float) -> void:
	closed = is_closed
	length = total
	var spans := raw.size() if closed else raw.size() - 1
	var samples := maxi(roundi(total / FINE_STEP), 2)
	step = total / samples
	var count := samples if closed else samples + 1
	points.resize(count)
	rights.resize(count)
	half_widths.resize(count)
	bends.resize(count)
	var banks := PackedFloat32Array()
	banks.resize(count)
	for i in count:
		var spot := minf(float(i) / samples * spans, spans - 0.0001)
		var from := int(spot)
		var share := spot - from
		var a: Array = _raw(raw, from - 1)
		var b: Array = _raw(raw, from)
		var c: Array = _raw(raw, from + 1)
		var d: Array = _raw(raw, from + 2)
		points[i] = _to_vector(b).cubic_interpolate(_to_vector(c), _to_vector(a), _to_vector(d), share)
		half_widths[i] = (fixed_width if fixed_width > 0.0 else lerpf(float(b[3]), float(c[3]), share)) / 2.0
		banks[i] = 0.0 if fixed_width > 0.0 else lerpf(float(b[4]), float(c[4]), share)
	for i in count:
		var forward := _tangent(i)
		var flat := forward.cross(Vector3.UP).normalized()
		# Leaning into a right-hander drops the right side.
		rights[i] = flat.rotated(forward, deg_to_rad(banks[i]))
		var before := _tangent(_previous(i))
		var after := _tangent(_next(i))
		bends[i] = Vector2(before.x, before.z).angle_to(Vector2(after.x, after.z)) / (2.0 * step)


func _spot(along: float) -> float:
	if closed:
		# fposmod can round up to exactly the length, which is point 0 again.
		return minf(fposmod(along, length) / step, points.size() - 0.0001)
	return clampf(along / step, 0.0, points.size() - 1.0)


func _next(i: int) -> int:
	return (i + 1) % points.size() if closed else mini(i + 1, points.size() - 1)


func _previous(i: int) -> int:
	return (i - 1 + points.size()) % points.size() if closed else maxi(i - 1, 0)


func _tangent(i: int) -> Vector3:
	return (points[_next(i)] - points[_previous(i)]).normalized()


func _raw(raw: Array, i: int) -> Array:
	return raw[posmod(i, raw.size())] if closed else raw[clampi(i, 0, raw.size() - 1)]


static func _to_vector(raw: Array) -> Vector3:
	return Vector3(raw[0], raw[1], raw[2])
