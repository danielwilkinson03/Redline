class_name TireMark
extends Control
## Tire types differ by shape as well as color: sprint is a broken ring,
## steady a full ring, wet a ring with a drop.

const NAMES := {"sprint": "Sprint", "steady": "Steady", "wet": "Wet"}

var tire := "steady"


static func make(kind: String, px := 60) -> TireMark:
	var t := TireMark.new()
	t.tire = kind
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func put(kind: String) -> void:
	if kind != tire:
		tire = kind
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.4
	var w := r * 0.36
	var ink := Look.CREAM
	match tire:
		"sprint":
			for i in 3:
				var a := i * TAU / 3.0 - 0.9
				draw_arc(c, r, a, a + TAU / 3.0 * 0.62, 16, ink, w, true)
			draw_circle(c, r * 0.26, ink)
		"wet":
			draw_arc(c, r, 0, TAU, 40, Look.WET, w * 0.7, true)
			var drop := PackedVector2Array()
			for i in 17:
				var a := deg_to_rad(-30.0 + i * 15.0)
				drop.append(c + Vector2(0, r * 0.12) + Vector2(cos(a), sin(a)) * r * 0.32)
			drop.append(c - Vector2(0, r * 0.52))
			draw_colored_polygon(drop, Look.WET)
		_:
			draw_arc(c, r, 0, TAU, 40, ink, w, true)
