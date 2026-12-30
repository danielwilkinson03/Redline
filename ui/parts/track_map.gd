class_name TrackMap
extends Control
## A track seen from above. Cars leave a fading ribbon in their team color.
## Give it a track file's points, [[x, y, z, ...], ...], or plain [[x, y], ...].
## cars: [{t: 0..1 around the lap, color, mine?}]

var points := PackedVector2Array()
var cars: Array = []
var road := Look.LINE
var road_width := 10.0
var ribbon := 0.0          ## share of a lap each ribbon covers
var ribbon_width := 12.0
var inset := 24.0
var speed := 0.0           ## laps a second, for idle animation

var _loop := PackedVector2Array()
var _length := PackedFloat32Array()


static func make(raw: Array, tall := 300) -> TrackMap:
	var m := TrackMap.new()
	m.points = from_raw(raw)
	m.custom_minimum_size.y = tall
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	if speed == 0.0 or Look.reduce_motion or not is_visible_in_tree():
		return
	for c: Dictionary in cars:
		c.t = fposmod(c.t + delta * speed * c.get("pace", 1.0), 1.0)
	queue_redraw()


func put(new_cars: Array) -> void:
	cars = new_cars
	queue_redraw()


func _fit() -> void:
	_loop.clear()
	_length.clear()
	if points.size() < 3 or size.x < 1.0 or size.y < 1.0:
		return
	# Catmull-Rom through the points, so a few corners make a flowing track.
	var n := points.size()
	var smooth := PackedVector2Array()
	var steps := maxi(2, 320 / n)
	for i in n:
		var a := points[(i - 1 + n) % n]
		var b := points[i]
		var c := points[(i + 1) % n]
		var d := points[(i + 2) % n]
		for s in steps:
			smooth.append(b.cubic_interpolate(c, a, d, float(s) / steps))
	var bounds := Rect2(smooth[0], Vector2.ZERO)
	for p in smooth:
		bounds = bounds.expand(p)
	var room := size - Vector2.ONE * inset * 2.0
	var zoom := minf(room.x / maxf(bounds.size.x, 0.001), room.y / maxf(bounds.size.y, 0.001))
	var shift := size / 2.0 - bounds.get_center() * zoom
	var total := 0.0
	for i in smooth.size() + 1:
		var p := smooth[i % smooth.size()] * zoom + shift
		if i > 0:
			total += p.distance_to(_loop[i - 1])
		_loop.append(p)
		_length.append(total)
	queue_redraw()


func at(t: float) -> Vector2:
	if _loop.is_empty():
		return size / 2.0
	var want := fposmod(t, 1.0) * _length[-1]
	var i := clampi(_length.bsearch(want), 1, _loop.size() - 1)
	var span := _length[i] - _length[i - 1]
	return _loop[i - 1].lerp(_loop[i], (want - _length[i - 1]) / span if span > 0.0 else 0.0)


func _draw() -> void:
	if _loop.is_empty():
		return
	draw_polyline(_loop, road, road_width, true)
	# Start line.
	var along := (at(0.004) - at(-0.004)).normalized().orthogonal()
	var across := maxf(road_width * 0.5, 15.0)
	draw_line(at(0) - along * across, at(0) + along * across, Look.CREAM, 6.0, true)
	for c: Dictionary in cars:
		var color := Look.col(c.get("color"))
		var head := at(c.t)
		if ribbon > 0.0:
			var trail := PackedVector2Array()
			var fade := PackedColorArray()
			for i in 49:
				var share := i / 48.0
				trail.append(at(c.t - ribbon * (1.0 - share)))
				fade.append(Color(color, share * share))
			draw_polyline_colors(trail, fade, ribbon_width, true)
		var mine: bool = c.get("mine", false)
		draw_circle(head, ribbon_width * (0.95 if mine else 0.7), Look.CREAM if mine else color)


## Track files keep height second, so the map uses the first and third numbers.
static func from_raw(raw: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	# A map does not need every meter, and the smoothing fills the gaps.
	var every := maxi(1, raw.size() / 120)
	for i in range(0, raw.size(), every):
		var p: Array = raw[i]
		out.append(Vector2(p[0], p[2] if p.size() > 2 else p[1]))
	return out
