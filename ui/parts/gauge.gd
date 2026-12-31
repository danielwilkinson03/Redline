class_name Gauge
extends Control
## A quantity as a bar. When the engineer only knows a range, the part between low and high
## is paler. Past the limit it turns red.

var low := 0.0
var high := 0.0
## Share where red begins; -1 for none.
var limit := -1.0:
	set(value):
		if value != limit:
			limit = value
			queue_redraw()
var limit_is_low := false  ## true for things that run out, such as tires
var color := Look.lit(Look.accent)


static func make(value: float, high_value := -1.0, red_at := -1.0, runs_out := false, tall := 44) -> Gauge:
	var g := Gauge.new()
	g.custom_minimum_size.y = tall
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.limit = red_at
	g.limit_is_low = runs_out
	g.put(value, high_value)
	return g


func put(value: float, high_value := -1.0) -> void:
	var l := clampf(value, 0.0, 1.0)
	var h := clampf(maxf(value, high_value), 0.0, 1.0)
	if l == low and h == high:
		return
	low = l
	high = h
	queue_redraw()


func _draw() -> void:
	var tall := minf(size.y * 0.42, 16.0)
	var top := (size.y - tall) / 2.0
	var in_red := limit_is_low and limit >= 0.0 and low <= limit
	# Some team colors are close to red, so a bar that can turn red starts out cream.
	var c := Look.LIMIT if in_red else Look.CREAM if limit >= 0.0 else color
	draw_rect(Rect2(0, top, size.x, tall), Look.LINE)
	draw_rect(Rect2(0, top, size.x * high, tall), Color(c, 0.45))
	draw_rect(Rect2(0, top, size.x * low, tall), c)
	if limit >= 0.0 and not limit_is_low:
		if high > limit:
			draw_rect(Rect2(size.x * limit, top, size.x * (high - limit), tall), Color(Look.LIMIT, 0.45))
		if low > limit:
			draw_rect(Rect2(size.x * limit, top, size.x * (low - limit), tall), Look.LIMIT)
		draw_rect(Rect2(size.x * limit - 3, top - 8, 6, tall + 16), Look.LIMIT)
	# Quarter marks, to read a bar without its number.
	for i in [1, 2, 3]:
		draw_rect(Rect2(size.x * i / 4.0 - 2, top, 4, tall), Color(Look.NIGHT, 0.6))
