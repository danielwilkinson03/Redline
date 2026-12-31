class_name Backdrop
extends Control
## The faint picture behind every page: a bend of track running through dark country, and
## the corner of a checkered flag.


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.NIGHT)
	var w := size.x
	var h := size.y
	var bend := Curve2D.new()
	bend.add_point(Vector2(-120, h * 0.86), Vector2.ZERO, Vector2(w * 0.5, -h * 0.05))
	bend.add_point(Vector2(w * 0.72, h * 0.6), Vector2(0, h * 0.12), Vector2(0, -h * 0.13))
	bend.add_point(Vector2(w * 0.3, h * 0.36), Vector2(0, h * 0.1), Vector2(0, -h * 0.08))
	bend.add_point(Vector2(w + 140, h * 0.2), Vector2(-w * 0.4, 0), Vector2.ZERO)
	var road := bend.get_baked_points()
	draw_polyline(road, Color(Look.CREAM, 0.035), 190.0, true)
	draw_polyline(road, Color(Look.NIGHT.darkened(0.12)), 150.0, true)
	# Trees, always in the same places.
	for i in 70:
		var at := Vector2(fposmod(i * 0.6180, 1.0) * w, h * (0.22 + 0.76 * fposmod(i * 0.7549, 1.0)))
		if at.distance_to(bend.get_closest_point(at)) > 130.0:
			draw_circle(at, 12.0 + 14.0 * fposmod(i * 0.37, 1.0), Color(Look.CREAM, 0.022), true, -1.0, true)
	# The flag, leaning away into the corner.
	for row in 5:
		for step in 7:
			if (row + step) % 2 == 0:
				var fade := 0.07 * (1.0 - step / 7.0)
				var a := Vector2(step * 130.0 + row * 26.0 - 60.0, row * 92.0 - step * 14.0)
				draw_colored_polygon(PackedVector2Array([a, a + Vector2(130, -14), a + Vector2(156, 78), a + Vector2(26, 92)]), Color(Look.CREAM, fade))
