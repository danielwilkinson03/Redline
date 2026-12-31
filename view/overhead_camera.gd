class_name OverheadCamera
extends RefCounted
## Where to look from to see the race from above. Pulled back, the whole circuit fits the
## part of the picture that shows. Closer in, the view tips over toward the horizon.
## It only does the sums, so it can be tested without a screen.

## Measured across the shorter side. Narrow, so the circuit looks like a small model.
const FOV := 32.0
const TILT_FAR := 20.0
const TILT_CLOSE := 50.0
## Meters from the camera to what it looks at when fully zoomed in.
const CLOSEST_M := 260.0
## Share of the visible picture the whole circuit may fill.
const FILL := 0.92
const TURNS := 24
## A new angle has to fit this much better before the picture turns.
const WORTH_TURNING := 1.06
const GLIDE := 6.0

## 0 shows the whole circuit, 1 is as close as it goes.
var zoom := 0.0

var _points := PackedVector3Array()
var _box := Rect2()
var _level := 0.0
var _yaw := 0.0
var _has_yaw := false
var _size := Vector2.ZERO
var _covered := Vector2.ZERO
## Half the picture's width and height, one meter in front of the camera.
var _half := Vector2.ONE
## How far above the picture's middle the visible part's middle is, on the same scale.
var _lift := 0.0
var _whole_depth := 1000.0
var _whole_focus := Vector2.ZERO
var _focus := Vector2.ZERO
## What a glide still has left to cover.
var _focus_left := Vector2.ZERO
var _zoom_left := 0.0


func build(places: CarPlaces) -> void:
	_points.clear()
	for path: TrackPath in [places.road, places.pit]:
		for i in range(0, path.points.size(), 4):
			var half := path.half_widths[i]
			_points.append(path.points[i] + path.rights[i] * half)
			_points.append(path.points[i] - path.rights[i] * half)
	_box = Rect2(_flat(_points[0]), Vector2.ZERO)
	var low := INF
	var high := -INF
	for point in _points:
		_box = _box.expand(_flat(point))
		low = minf(low, point.y)
		high = maxf(high, point.y)
	_level = (low + high) / 2.0
	_has_yaw = false
	_size = Vector2.ZERO
	zoom = 0.0
	_focus_left = Vector2.ZERO
	_zoom_left = 0.0


## size: the picture. covered: the shares of its height hidden at the top and the bottom.
func fit(size: Vector2, covered: Vector2) -> void:
	if size.is_equal_approx(_size) and covered.is_equal_approx(_covered):
		return
	_size = size
	_covered = covered
	_half = size / minf(size.x, size.y) * tan(deg_to_rad(FOV) / 2.0)
	_lift = _half.y * (covered.y - covered.x)
	var best := INF
	var best_yaw := 0.0
	if _has_yaw:
		best_yaw = _yaw
		best = _reach(_yaw) / WORTH_TURNING
	for i in TURNS:
		var yaw := TAU * i / TURNS
		var needed := _reach(yaw)
		if needed < best - 0.01:
			best = needed
			best_yaw = yaw
	_yaw = best_yaw
	_has_yaw = true
	_whole_depth = _reach(_yaw)
	_whole_focus = _ground(_whole(_yaw), _basis(_yaw, TILT_FAR), Vector2(0, _lift))
	_focus = _allowed(_focus)


## Moves a glide on and, if given, keeps a car in the middle once zoomed in.
func step(delta: float, car := Vector3.INF) -> void:
	var share := exp(-delta * GLIDE)
	_focus_left *= share
	_zoom_left *= share
	if car.is_finite():
		_focus = _allowed(_flat(car))


func pose() -> Transform3D:
	var shown := clampf(zoom + _zoom_left, 0.0, 1.0)
	return _pose(shown, _focus + _focus_left)


## Meters from the camera to what it looks at.
func depth() -> float:
	return _depth(clampf(zoom + _zoom_left, 0.0, 1.0))


## Degrees away from looking straight down.
func tilt() -> float:
	return _tilt(clampf(zoom + _zoom_left, 0.0, 1.0))


## Fingers moved from one place in the picture to another, and apart by `spread`. Places
## run from (0, 0) at the top left to (1, 1), so they hold at any sharpness.
## What was under them stays under them.
func drag(from: Vector2, to: Vector2, spread := 1.0) -> void:
	_settle()
	var held := ground_under(from)
	if spread != 1.0 and _whole_depth > CLOSEST_M:
		zoom = clampf(zoom + log(spread) / log(_whole_depth / CLOSEST_M), 0.0, 1.0)
	_focus = _allowed(_focus + held - ground_under(to))


## Glides to a zoom level, looking at a place on the ground.
func go_to(level: float, spot: Vector2) -> void:
	var shown_zoom := zoom + _zoom_left
	var shown_focus := _focus + _focus_left
	zoom = clampf(level, 0.0, 1.0)
	_focus = _allowed(spot)
	_zoom_left = shown_zoom - zoom
	_focus_left = shown_focus - _focus


## Glides back out to the whole circuit.
func show_whole() -> void:
	go_to(0.0, _whole_focus)


## The place on the ground, as x and z, at a place in the picture, from 0 to 1.
func ground_under(point: Vector2) -> Vector2:
	var at := pose()
	var spot := (point * 2.0 - Vector2.ONE) * Vector2(1, -1) * _half
	return _ground(at.origin, at.basis, spot)


## Stops a glide where it is.
func _settle() -> void:
	zoom = clampf(zoom + _zoom_left, 0.0, 1.0)
	_focus += _focus_left
	_zoom_left = 0.0
	_focus_left = Vector2.ZERO


func _depth(level: float) -> float:
	return _whole_depth * pow(minf(CLOSEST_M / _whole_depth, 1.0), level)


func _tilt(level: float) -> float:
	return lerpf(TILT_FAR, TILT_CLOSE, smoothstep(0.0, 1.0, level))


func _pose(level: float, focus: Vector2) -> Transform3D:
	var facing := _basis(_yaw, _tilt(level))
	var toward := facing * Vector3(0, _lift, -1)
	return Transform3D(facing, Vector3(focus.x, _level, focus.y) - toward * _depth(level))


## Pulled back, the view stays on the whole circuit. Closer in, it can reach all of it.
func _allowed(focus: Vector2) -> Vector2:
	var freedom := clampf((1.0 - _depth(zoom) / _whole_depth) * 1.7, 0.0, 1.0)
	return focus.clamp(_whole_focus.lerp(_box.position, freedom), _whole_focus.lerp(_box.end, freedom))


## The closest place to stand, looking one way, that still shows every point of the circuit.
func _whole(yaw: float) -> Vector3:
	var facing := _basis(yaw, TILT_FAR)
	var side := _half.x * FILL
	var tall := _half.y * (1.0 - _covered.x - _covered.y) * FILL
	var above := tall + _lift
	var below := tall - _lift
	var right := -INF
	var left := -INF
	var top := -INF
	var bottom := -INF
	for point in _points:
		# The same place along the camera's own axes: right, up and backward.
		var seen := point * facing
		right = maxf(right, seen.x + side * seen.z)
		left = maxf(left, -seen.x + side * seen.z)
		top = maxf(top, seen.y + above * seen.z)
		bottom = maxf(bottom, -seen.y + below * seen.z)
	var back := maxf((right + left) / (2.0 * side), (top + bottom) / (above + below))
	return facing * Vector3((right - left) / 2.0, (top - bottom - (above - below) * back) / 2.0, back)


## How far it is from there to the ground in the middle of the visible part.
func _reach(yaw: float) -> float:
	return (_level - _whole(yaw).y) / (_basis(yaw, TILT_FAR) * Vector3(0, _lift, -1)).y


## Where a line from the camera through a spot in the picture meets the ground.
func _ground(from: Vector3, facing: Basis, spot: Vector2) -> Vector2:
	var toward := facing * Vector3(spot.x, spot.y, -1)
	return _flat(from + toward * ((_level - from.y) / minf(toward.y, -0.01)))


static func _basis(yaw: float, tilted: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(tilted - 90.0))


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
