class_name StartLights
extends Control
## The five red lights before a race. They come on one by one, and the race begins when all go out.

const COUNT := 5
const REACH := 46.0
const STEP := 124.0

var _lit := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(STEP * COUNT + 40, 160)
	visible = false


## How many are on, or -1 once the race has begun.
func put(lit: int) -> void:
	if lit == _lit:
		return
	if lit > maxi(_lit, 0):
		UiSound.play("start_light")
	_lit = lit
	visible = lit >= 0
	queue_redraw()


func _draw() -> void:
	draw_style_box(Look.box(Color(Look.DEEP, 0.92), Look.RADIUS, 0, 0), Rect2(Vector2.ZERO, size))
	for i in COUNT:
		var at := Vector2(20 + STEP * (i + 0.5), size.y / 2.0)
		draw_circle(at, REACH, Look.ACTION if i < _lit else Look.PANEL, true, -1.0, true)
		draw_arc(at, REACH, 0, TAU, 40, Look.CREAM if i < _lit else Look.LINE, 5.0, true)
