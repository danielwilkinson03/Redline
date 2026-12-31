class_name CarPlan
extends Control
## The car from above as a workshop drawing, with one area lit up.
## area: "power", "grip", "cooling", "reliability" or "".

var paint := Look.CREAM
var area := ""
## The wings' color. See-through means a darker shade of `paint`.
var trim := Color.TRANSPARENT

const AREAS := {
	"power": [Rect2(-60, 60, 120, 150)],
	"grip": [Rect2(-150, -330, 300, 50), Rect2(-125, 285, 250, 50)],
	"cooling": [Rect2(-112, -30, 46, 150), Rect2(66, -30, 46, 150)],
	"reliability": [Rect2(-34, 215, 68, 70)],
}


static func make(color: Color, lit := "", tall := 380) -> CarPlan:
	var c := CarPlan.new()
	c.paint = color
	c.area = lit
	c.custom_minimum_size.y = tall
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	# Drawn nose up, then turned to point right.
	var s := minf(size.y / 340.0, size.x / 720.0)
	draw_set_transform(size / 2.0, PI / 2.0, Vector2(s, s))
	var outline := Look.MUTED
	for w: Rect2 in [Rect2(-160, -250, 52, 100), Rect2(108, -250, 52, 100), Rect2(-164, 160, 60, 112), Rect2(104, 160, 60, 112)]:
		draw_style_box(Look.box(Look.LINE, 14), w)
	for arm: Array in [[Vector2(-108, -200), Vector2(-20, -180)], [Vector2(108, -200), Vector2(20, -180)], [Vector2(-104, 215), Vector2(-30, 200)], [Vector2(104, 215), Vector2(30, 200)]]:
		draw_line(arm[0], arm[1], outline, 7.0, true)
	var half: Array[Vector2] = [Vector2(0, -345), Vector2(20, -330), Vector2(30, -190), Vector2(48, -90), Vector2(108, -50), Vector2(114, 70), Vector2(66, 190), Vector2(36, 300), Vector2(0, 306)]
	var hull := PackedVector2Array(half)
	for i in range(half.size() - 2, 0, -1):
		hull.append(Vector2(-half[i].x, half[i].y))
	for wing: Rect2 in AREAS.grip:
		draw_style_box(Look.box(trim if trim.a > 0.0 else paint.darkened(0.35), 10), wing)
	draw_colored_polygon(hull, paint)
	draw_polyline(PackedVector2Array([Vector2(0, -325), Vector2(0, -110)]), paint.darkened(0.45), 8.0, true)
	draw_style_box(Look.box(Look.INK, 26), Rect2(-28, -86, 56, 104))
	draw_circle(Vector2(0, -28), 21, Look.CREAM)
	draw_polyline(PackedVector2Array([Vector2(-40, 60), Vector2(0, 34), Vector2(40, 60)]), paint.darkened(0.45), 7.0, true)
	for r: Rect2 in AREAS.get(area, []):
		draw_style_box(Look.box(Color(Look.NIGHT, 0.55), 10), r)
		draw_style_box(Look.outline(Look.CREAM, 6, 10), r)
