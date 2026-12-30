class_name TeamBadge
extends Control
## A team's badge: one of a few shapes and emblems in the team's color.

const EMBLEMS := ["peak", "wing", "bolt", "star", "wave", "gear"]
const SHAPES := ["round", "shield", "hexagon"]

var shape := "round"
var emblem := "peak"
var color := Look.CREAM


## Teams that never chose a badge always get the same one.
static func look_for(team_id: String) -> Dictionary:
	var n := absi(team_id.hash())
	@warning_ignore("integer_division")
	return {"shape": SHAPES[n % SHAPES.size()], "emblem": EMBLEMS[(n / 7) % EMBLEMS.size()]}


static func make(look: Dictionary, team_color: Color, px := 200) -> TeamBadge:
	var b := TeamBadge.new()
	b.shape = look.get("shape", "round")
	b.emblem = look.get("emblem", "peak")
	b.color = Look.lit(team_color)
	b.custom_minimum_size = Vector2(px, px)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(size / 2.0, 0.0, Vector2(s, s))
	for ring: Array in [[1.0, Look.CREAM], [0.93, color], [0.84, Look.DEEP]]:
		draw_colored_polygon(_outline(48.0 * ring[0]), ring[1])
	match emblem:
		"wing":
			for i in 3:
				var y := -14.0 + i * 13.0
				var wide := 28.0 - i * 7.0
				_fill([Vector2(-wide, y), Vector2(wide, y - 8), Vector2(wide - 8, y + 1), Vector2(-wide + 5, y + 8)])
		"bolt":
			_fill([Vector2(6, -30), Vector2(-17, 5), Vector2(-2, 5), Vector2(-7, 30), Vector2(17, -7), Vector2(2, -7)])
		"star":
			var points: Array = []
			for i in 10:
				points.append(Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (29.0 if i % 2 == 0 else 12.0))
			_fill(points)
		"wave":
			for y: float in [-13.0, 2.0, 17.0]:
				var line := PackedVector2Array()
				for i in 25:
					line.append(Vector2(-26 + i * 52 / 24.0, y + sin(i / 24.0 * TAU) * 5.5))
				draw_polyline(line, color, 7.5, true)
		"gear":
			for i in 8:
				var a := Vector2.from_angle(TAU * i / 8.0)
				draw_line(a * 16, a * 29, color, 9.0, true)
			draw_arc(Vector2.ZERO, 16, 0, TAU, 40, color, 9.0, true)
		_:
			_fill([Vector2(-30, 19), Vector2(-9, -15), Vector2(1, 0), Vector2(10, -24), Vector2(30, 19)])


func _fill(points: Array) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _outline(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match shape:
		"shield":
			out = PackedVector2Array([Vector2(-0.86, -0.86), Vector2(0, -1), Vector2(0.86, -0.86), Vector2(0.84, 0.2), Vector2(0.55, 0.68), Vector2(0, 1), Vector2(-0.55, 0.68), Vector2(-0.84, 0.2)])
		"hexagon":
			for i in 6:
				out.append(Vector2.from_angle(PI / 6 + TAU * i / 6.0))
		_:
			for i in 64:
				out.append(Vector2.from_angle(TAU * i / 64.0))
	for i in out.size():
		out[i] *= r
	return out
