class_name TickGauge
extends Control
## Redline's signature: every quantity is a row of rev-counter ticks.
## Solid ticks are certain. When the engineer only knows a range, the ticks
## between low and high are hollow. Ticks past the limit turn red.

var low := 0.0
var high := 0.0
## Share where red begins; -1 for none.
var limit := -1.0:
	set(value):
		if value != limit:
			limit = value
			queue_redraw()
var limit_is_low := false  ## true for things that run out, such as tires
var color := Look.CREAM
var ticks := 40


static func make(value: float, high_value := -1.0, red_at := -1.0, runs_out := false, tall := 44) -> TickGauge:
	var g := TickGauge.new()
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
	var step := size.x / ticks
	var wide := maxf(4.0, step * 0.42)
	var in_red := limit_is_low and limit >= 0.0 and low <= limit
	for i in ticks:
		var share := (i + 1.0) / ticks
		var major := i % 10 == 9 or i == 0
		var h := size.y if major else size.y * 0.68
		var r := Rect2(i * step + (step - wide) / 2.0, size.y - h, wide, h)
		var c := color
		if in_red or (limit >= 0.0 and not limit_is_low and share > limit):
			c = Look.LIMIT
		if share <= low + 0.001:
			draw_rect(r, c)
		elif share <= high + 0.001:
			draw_rect(r.grow(-1.5), Color(c, 0.8), false, 3.0)
		else:
			draw_rect(r, Look.LIMIT.darkened(0.55) if limit >= 0.0 and not limit_is_low and share > limit else Look.LINE)
