class_name LineChart
extends Control
## Lines over laps or rounds. Labels sit at the line ends, so no legend.
## lines: [{name, color, values: Array[float]}]
## band: optional {low: Array, high: Array, color} for a forecast range.
## marks: [{x: index, text}] small notes along the bottom.

var lines: Array = []
var band := {}
var marks: Array = []
var top_value := 1.0       ## value at the top edge; may be below bottom_value
var bottom_value := 0.0    ## (positions run 1 at the top to 12 at the bottom)
var top_label := ""
var bottom_label := ""


static func make(chart_lines: Array, top: float, bottom: float, tall := 380) -> LineChart:
	var c := LineChart.new()
	c.lines = chart_lines
	c.top_value = top
	c.bottom_value = bottom
	c.custom_minimum_size.y = tall
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _spot(i: int, count: int, value: float, area: Rect2) -> Vector2:
	var x := area.position.x + area.size.x * (float(i) / maxi(count - 1, 1))
	var y := area.position.y + area.size.y * clampf(inverse_lerp(top_value, bottom_value, value), 0.0, 1.0)
	return Vector2(x, y)


func _draw() -> void:
	var f := Look.font("small")
	var fs := Look.size("small")
	var left := 0.0
	for t: String in [top_label, bottom_label]:
		if t != "":
			left = maxf(left, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0)
	# Room for the longest name, up to a third of the chart.
	var right := 14.0
	for l: Dictionary in lines:
		if l.get("name", "") != "":
			right = maxf(right, f.get_string_size(l.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0)
	right = minf(right, size.x / 3.0)
	var foot := fs * 1.5 if not marks.is_empty() else 8.0
	var area := Rect2(left, fs * 0.5, size.x - left - right, size.y - foot - fs * 0.5)
	for y: float in [area.position.y, area.end.y]:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Look.LINE, 3.0)
	draw_string(f, Vector2(0, area.position.y + fs * 0.35), top_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.MUTED)
	draw_string(f, Vector2(0, area.end.y + fs * 0.35), bottom_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.MUTED)
	if not band.is_empty() and band.low.size() > 1:
		var n: int = band.low.size()
		var c := Look.col(band.get("color"), Look.WET)
		for i in n - 1:
			var quad := PackedVector2Array([
				_spot(i, n, band.high[i], area), _spot(i + 1, n, band.high[i + 1], area),
				_spot(i + 1, n, band.low[i + 1], area), _spot(i, n, band.low[i], area)])
			# Two triangles, because a pinched band is not a valid polygon.
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var p := PackedVector2Array([quad[tri[0]], quad[tri[1]], quad[tri[2]]])
				if absf((p[1] - p[0]).cross(p[2] - p[0])) > 0.5:
					draw_primitive(p, PackedColorArray([Color(c, 0.35), Color(c, 0.35), Color(c, 0.35)]), PackedVector2Array())
	for m: Dictionary in marks:
		var count: int = lines[0].get("span", lines[0].values.size()) if not lines.is_empty() else band.low.size()
		var x := _spot(m.x, count, 0, area).x
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y + 10), Look.LINE, 3.0)
		var w := f.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(clampf(x - w / 2.0, 0.0, size.x - w), size.y - 6), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.MUTED)
	var used: Array[float] = []
	for l: Dictionary in lines:
		var c := Look.col(l.get("color"), Look.CREAM)
		var pts := PackedVector2Array()
		for i: int in l.values.size():
			pts.append(_spot(i, l.get("span", l.values.size()), l.values[i], area))
		if pts.size() > 1:
			draw_polyline(pts, c, 9.0 if l.get("main", true) else 5.0, true)
		if pts.is_empty():
			continue
		draw_circle(pts[-1], 13.0, c)
		if l.get("name", "") != "":
			var y := pts[-1].y + fs * 0.35
			for u in used:
				if absf(u - y) < fs:
					y = u + fs * (1.0 if y >= u else -1.0)
			used.append(y)
			draw_string(f, Vector2(pts[-1].x + 24, y), _fit(l.name, f, fs, size.x - pts[-1].x - 24), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.CREAM)


func _fit(words: String, f: Font, fs: int, room: float) -> String:
	if f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room:
		return words
	while words.length() > 1 and f.get_string_size(words + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		words = words.left(-1)
	return words.strip_edges() + "..."
