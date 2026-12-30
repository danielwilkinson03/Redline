class_name Helmet
extends Control
## A driver's helmet, drawn from two colors and a pattern number, so every
## driver is recognisable without a portrait. pattern: 0 to 4.

var shell := Look.CREAM
var trim := Look.LIMIT
var pattern := 0


## The same driver always gets the same helmet, on every screen and in every career.
static func look_for(driver_id: String) -> Dictionary:
	var n := absi(driver_id.hash())
	var count := Look.HELMETS.size()
	var shell_at := n % count
	@warning_ignore("integer_division")
	var trim_at := (shell_at + 1 + (n / count) % (count - 1)) % count
	@warning_ignore("integer_division")
	return {"shell": Look.HELMETS[shell_at], "trim": Look.HELMETS[trim_at], "pattern": (n / 97) % 5}


static func make(look: Dictionary, px := 200) -> Helmet:
	var h := Helmet.new()
	h.shell = Look.col(look.get("shell"), Look.CREAM)
	h.trim = Look.col(look.get("trim"), Look.MUTED)
	h.pattern = int(look.get("pattern", 0))
	h.custom_minimum_size = Vector2(px, px)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(Vector2((size.x - 100 * s) / 2.0, (size.y - 100 * s) / 2.0), 0, Vector2(s, s))
	var body := _curve([Vector2(10, 58), Vector2(12, 34), Vector2(30, 14), Vector2(56, 9), Vector2(80, 20), Vector2(91, 40), Vector2(92, 56), Vector2(88, 76), Vector2(78, 88), Vector2(48, 88), Vector2(24, 84), Vector2(13, 72)])
	draw_colored_polygon(body, shell)
	var bands: Array = []
	match pattern % 5:
		0:
			bands = [[Vector2(0, 40), Vector2(100, 4), Vector2(100, 18), Vector2(0, 56)]]
		1:
			bands = [[Vector2(42, 0), Vector2(56, 0), Vector2(48, 100), Vector2(34, 100)]]
		2:
			bands = [[Vector2(0, 60), Vector2(46, 60), Vector2(52, 100), Vector2(0, 100)]]
		3:
			bands = [[Vector2(0, 0), Vector2(34, 0), Vector2(20, 100), Vector2(0, 100)]]
		4:
			bands = [[Vector2(0, 22), Vector2(100, 22), Vector2(100, 28), Vector2(0, 28)], [Vector2(0, 14), Vector2(100, 14), Vector2(100, 18), Vector2(0, 18)]]
	for b: Array in bands:
		for piece in Geometry2D.intersect_polygons(body, PackedVector2Array(b)):
			draw_colored_polygon(piece, trim)
	var visor := _curve([Vector2(46, 38), Vector2(70, 34), Vector2(91, 40), Vector2(93, 55), Vector2(74, 62), Vector2(50, 60), Vector2(42, 50)])
	for piece in Geometry2D.intersect_polygons(body, visor):
		draw_colored_polygon(piece, Look.INK)
	draw_line(Vector2(56, 43), Vector2(80, 41), Color(Look.CREAM, 0.7), 3.0, true)
	draw_polyline(body + PackedVector2Array([body[0]]), Look.NIGHT, 1.5, true)


func _curve(corners: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for i in n:
		for k in 6:
			out.append((corners[i] as Vector2).cubic_interpolate(corners[(i + 1) % n], corners[(i - 1 + n) % n], corners[(i + 2) % n], k / 6.0))
	return out
