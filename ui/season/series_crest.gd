class_name SeriesCrest
extends Control
## A championship's emblem: a rev counter near its red line, with the series' own mark inside.

## Colors belong to the artwork, as a team's do.
const COLORS := {"foundry_cup": "#e8833a", "meridian_series": "#3fb6a8", "world_title": "#e6b94a"}

var series := ""


static func make(series_id: String, px := 260) -> SeriesCrest:
	var c := SeriesCrest.new()
	c.series = series_id
	c.custom_minimum_size = Vector2(px, px)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(size / 2.0, 0.0, Vector2(s, s))
	var color := Look.col(COLORS.get(series), Look.CREAM)
	draw_circle(Vector2.ZERO, 49.0, Look.CREAM, true, -1.0, true)
	draw_circle(Vector2.ZERO, 46.5, Look.DEEP, true, -1.0, true)
	# The dial runs from bottom left round to bottom right, and ends in the red.
	var from := deg_to_rad(140.0)
	var to := deg_to_rad(400.0)
	draw_arc(Vector2.ZERO, 41.0, from, lerpf(from, to, 0.78), 48, color, 4.0, true)
	draw_arc(Vector2.ZERO, 41.0, lerpf(from, to, 0.81), to, 24, Look.ACTION, 6.0, true)
	for i in 11:
		var way := Vector2.from_angle(lerpf(from, to, i / 10.0))
		draw_line(way * 36.0, way * (31.0 if i % 2 == 0 else 33.5), Look.CREAM, 1.6, true)
	match series:
		"foundry_cup":
			# An anvil under a spark.
			_fill([Vector2(-23, -4), Vector2(19, -4), Vector2(19, 4), Vector2(7, 8), Vector2(7, 14), Vector2(15, 21), Vector2(-13, 21), Vector2(-5, 14), Vector2(-5, 8), Vector2(-15, 4)], color)
			_star(Vector2(2, -17), 9.0, Look.CREAM)
		"meridian_series":
			# A globe and its lines.
			draw_arc(Vector2.ZERO, 21.0, 0, TAU, 48, color, 3.2, true)
			draw_line(Vector2(-21, 0), Vector2(21, 0), color, 2.4, true)
			draw_line(Vector2(0, -21), Vector2(0, 21), color, 2.4, true)
			for wide: float in [11.0, -11.0]:
				var line := PackedVector2Array()
				for i in 25:
					var a := -PI / 2 + PI * i / 24.0
					line.append(Vector2(cos(a) * wide, sin(a) * 21.0))
				draw_polyline(line, color, 2.4, true)
		_:
			# A crown.
			_fill([Vector2(-22, 14), Vector2(-25, -11), Vector2(-11, 1), Vector2(0, -20), Vector2(11, 1), Vector2(25, -11), Vector2(22, 14)], color)
			draw_line(Vector2(-22, 20), Vector2(22, 20), Look.CREAM, 4.0, true)


func _star(at: Vector2, reach: float, fill: Color) -> void:
	var points: Array = []
	for i in 8:
		points.append(at + Vector2.from_angle(TAU * i / 8.0) * (reach if i % 2 == 0 else reach * 0.32))
	_fill(points, fill)


func _fill(points: Array, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), fill)
