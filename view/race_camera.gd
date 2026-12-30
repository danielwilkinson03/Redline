class_name RaceCamera
extends Camera3D
## Picks and moves the view. Every shot is worked out from how far along the road the
## followed car is, so it stays steady at any race speed and when the race is paused.

const MODES := ["overhead", "auto", "high", "chase", "trackside", "map"]
const BLEND_SECONDS := 0.8
## Farther than this, a camera change is a cut instead of a glide.
const GLIDE_M := 260.0
## How close to its garage a car gets before the pit wall camera takes over.
const PIT_SHOT_M := 45.0
const TRACKSIDE_GAP_M := 170.0
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.2
## What "auto" shows, and for how many real seconds, while nothing special is happening.
const AUTO_SHOTS := [["high", 16.0], ["chase", 7.0], ["high", 16.0], ["trackside", 8.0]]
const AUTO_EVENT_SECONDS := 6.0
## Above this race speed, close shots pass too fast to follow.
const CLOSE_SHOT_RATE := 2.5
## Once pulled back, the race has to slow to this before close shots return.
const CLOSE_AGAIN_RATE := 2.2

## 1 is the normal height. Larger is farther away.
var zoom := 1.0

## Share of the picture's height hidden behind something at its top, 0 to 0.5.
var covered := 0.0
## The same at its bottom. Only the overhead view makes room for it.
var covered_below := 0.0

## The view of the whole circuit by day.
var overhead := OverheadCamera.new()
## Whether the overhead view, once zoomed in, keeps the followed car in the middle.
var chasing := false

var _places: CarPlaces
var _mode := "overhead"
var _shot := ""
var _shot_car := ""
var _spot := -1
var _bearing := 0.0
var _has_bearing := false
var _blend := 1.0
## Where a glide starts, measured from the followed car so the glide keeps up with it.
var _blend_from := Transform3D.IDENTITY
var _was_in_pits := false
var _too_fast := false
var _blend_fov := 50.0
var _auto_step := 0
var _auto_seconds := 0.0
var _event_seconds := 0.0
var _middle := Vector3.ZERO
var _extent := Vector2.ONE


func build(places: CarPlaces) -> void:
	_places = places
	overhead.build(places)
	chasing = false
	near = 0.5
	far = 8000.0
	fov = 50.0
	var box := AABB(places.road.points[0], Vector3.ZERO)
	for point in places.road.points:
		box = box.expand(point)
	_middle = box.get_center()
	_extent = Vector2(box.size.x, box.size.z)


func set_mode(mode: String) -> void:
	if not MODES.has(mode):
		push_error("There is no camera called %s" % mode)
		return
	_mode = mode
	_auto_step = 0
	_auto_seconds = 0.0


func mode() -> String:
	return _mode


func shot() -> String:
	return _shot


## Moves "auto" in close for a moment, such as when a followed car makes a pass.
func look_closer() -> void:
	_event_seconds = AUTO_EVENT_SECONDS


## car: the followed car's state. place: where it is. rate: race seconds per real second.
func follow(car: Dictionary, place: Transform3D, rate: float, delta: float) -> void:
	var size := get_viewport().get_visible_rect().size
	keep_aspect = Camera3D.KEEP_WIDTH if size.y > size.x else Camera3D.KEEP_HEIGHT
	if _mode == "overhead":
		_look_down(car, place, size, delta)
		return
	near = 0.5
	var wanted := _auto(car, rate, delta) if _mode == "auto" else _mode
	var changed: bool = wanted != _shot or car["car_id"] != _shot_car
	var spot_before := _spot
	var next_fov := fov
	var pose := Transform3D.IDENTITY
	match wanted:
		"chase":
			next_fov = 58.0
			pose = _chase(car, place)
		"trackside":
			var target := place.origin + Vector3.UP * 0.6
			var stand := _trackside_stand(car)
			next_fov = clampf(rad_to_deg(2.0 * atan(8.0 / stand.distance_to(target))), 9.0, 60.0) * sqrt(zoom)
			pose = _look(stand, target)
		"pit":
			next_fov = 46.0
			pose = _pit_wall(car, place)
		"map":
			next_fov = 50.0
			pose = _map(size)
		_:
			next_fov = 50.0
			pose = _high(car, delta)
	if wanted != "map":
		# Tip the camera up, so its subject sits in the middle of the part that shows.
		pose.basis = pose.basis * Basis(Vector3.RIGHT, _tall_angle(size, next_fov) * covered / 2.0)
	# The view ahead switches between the road and the pit lane, so glide across.
	var in_pits := _places.in_pits(car)
	var turned_off := in_pits != _was_in_pits
	_was_in_pits = in_pits
	if changed or turned_off:
		_blend = 0.0 if _shot != "" and _can_glide(wanted, pose) else 1.0
		_blend_from = Transform3D(global_basis, global_position - place.origin)
		_blend_fov = fov
		_shot = wanted
		_shot_car = car["car_id"]
	elif wanted == "trackside" and _spot != spot_before:
		_blend = 1.0
	_blend = minf(_blend + delta / BLEND_SECONDS, 1.0)
	var share := smoothstep(0.0, 1.0, _blend)
	global_transform = _glide(place, pose, share) if share < 1.0 else pose
	fov = lerpf(_blend_fov, next_fov, share)


func _look_down(car: Dictionary, place: Transform3D, size: Vector2, delta: float) -> void:
	overhead.fit(size, Vector2(covered, covered_below))
	overhead.step(delta, place.origin if chasing and overhead.zoom > 0.0 else Vector3.INF)
	_shot = "overhead"
	_shot_car = car["car_id"]
	_blend = 1.0
	_was_in_pits = _places.in_pits(car)
	fov = OverheadCamera.FOV
	# Nothing is ever near the camera up here, and distant shapes then sort more exactly.
	near = overhead.depth() * 0.2
	global_transform = overhead.pose()


## The picture's height as an angle. fov is measured along the shorter side.
func _tall_angle(size: Vector2, across: float) -> float:
	return 2.0 * atan(tan(deg_to_rad(across) / 2.0) * maxf(size.y / size.x, 1.0))


func _glide(place: Transform3D, pose: Transform3D, share: float) -> Transform3D:
	return Transform3D(_blend_from.basis, _blend_from.origin + place.origin).interpolate_with(pose, share)


func _can_glide(wanted: String, pose: Transform3D) -> bool:
	if wanted in ["trackside", "pit"] or _shot in ["trackside", "pit", "overhead"]:
		return false
	return wanted == "map" or _shot == "map" or global_position.distance_to(pose.origin) < GLIDE_M


func _auto(car: Dictionary, rate: float, delta: float) -> String:
	_event_seconds = maxf(_event_seconds - delta, 0.0)
	_too_fast = rate > (CLOSE_AGAIN_RATE if _too_fast else CLOSE_SHOT_RATE)
	if _too_fast or car["status"] == "out":
		return "high"
	if _at_garage(car):
		return "pit"
	if _places.in_pits(car) or _event_seconds > 0.0:
		return "chase"
	if rate > 0.0:
		_auto_seconds += delta
	if _auto_seconds > AUTO_SHOTS[_auto_step][1]:
		_auto_seconds = 0.0
		_auto_step = (_auto_step + 1) % AUTO_SHOTS.size()
	return AUTO_SHOTS[_auto_step][0]


## High above, turned so the road ahead runs up the screen.
func _high(car: Dictionary, delta: float) -> Transform3D:
	var focus := Vector3.ZERO
	for offset: float in [-20.0, 5.0, 30.0, 55.0]:
		focus += _places.near(car, offset, 0.0) / 4.0
	var way := _places.near(car, 110.0, 0.0) - _places.near(car, -70.0, 0.0)
	var bearing := atan2(-way.x, -way.z)
	_bearing = lerp_angle(_bearing, bearing, 1.0 - exp(-delta * 1.6)) if _has_bearing else bearing
	_has_bearing = true
	var back := Vector3(sin(_bearing), 0, cos(_bearing))
	return _look(focus + (Vector3.UP * 104.0 + back * 72.0) * zoom, focus)


func _chase(car: Dictionary, place: Transform3D) -> Transform3D:
	var side := place.origin.dot(place.basis.x) - _places.near(car, 0.0, 0.0).dot(place.basis.x)
	var away := 10.5 * zoom
	var from := (_places.near(car, -away, side) + _places.near(car, -away * 0.6, side)) / 2.0
	var ahead := (_places.near(car, 9.0, side) + _places.near(car, 20.0, side * 0.6)) / 2.0
	return _look(from + Vector3.UP * 3.6 * zoom, ahead + Vector3.UP * 0.6)


func _at_garage(car: Dictionary) -> bool:
	if not _places.in_pits(car):
		return false
	var box: float = _places.boxes[car["team_id"]]
	return absf(_places.pit_along(float(car["lap_m"])) - box) < PIT_SHOT_M


## From over the pit wall, turning to watch the car come in, stop and leave.
func _pit_wall(car: Dictionary, place: Transform3D) -> Transform3D:
	var box := _places.pit.frame_at(_places.boxes[car["team_id"]])
	var stand := box * Vector3(-_places.garage_side * 6.5, 4.6 * zoom, -8.5 * zoom)
	return _look(stand, place.origin + Vector3.UP * 0.7)


## Cameras stand around the lap on the outside of the bends. Uses the next one ahead.
func _trackside_stand(car: Dictionary) -> Vector3:
	var road := _places.road
	var stands := maxi(roundi(road.length / TRACKSIDE_GAP_M), 1)
	var gap := road.length / stands
	_spot = posmod(floori((float(car["lap_m"]) + 40.0) / gap), stands)
	var along := (_spot + 0.6) * gap
	var bend := road.bends[road.index_at(along)]
	var side := -signf(bend) if absf(bend) > 0.002 else -_places.garage_side
	return road.point_at(along, side * (road.half_width_at(along) + 5.0)) + Vector3.UP * 4.5


func _map(size: Vector2) -> Transform3D:
	# The long side of the track goes along the long side of the picture.
	var turned := (_extent.x > _extent.y) == (size.x < size.y)
	var across := _extent.y if turned else _extent.x
	var tall := _extent.x if turned else _extent.y
	var shorter := minf(size.x, size.y)
	var width_need := across / size.x * shorter
	var height_need := tall / (size.y * (1.0 - covered)) * shorter
	var height := maxf(width_need, height_need) * 1.18 / (2.0 * tan(deg_to_rad(25.0))) * zoom
	var up := Vector3.LEFT if turned else Vector3.FORWARD
	var shift := height * 2.0 * tan(deg_to_rad(25.0)) * size.y / shorter * covered / 2.0
	return Transform3D(Basis.looking_at(Vector3.DOWN, up), _middle + Vector3.UP * height + up * shift)


func _look(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
