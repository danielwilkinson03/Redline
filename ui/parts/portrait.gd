class_name Portrait
extends Control
## A person's face in a ring of their team's color, drawn from a few features picked by their
## id, so the same person looks the same on every screen and in every career.

const SKINS := ["#f3cfae", "#e2ad84", "#c98a5e", "#9c6541", "#6f4630", "#4d2f22"]
const HAIRS := ["#1d1a1c", "#3b2720", "#6d4427", "#a9713a", "#d6ae62", "#8c8f98", "#a3412b"]

var id := ""
var color := Look.CREAM
## "driver" wears a team cap. "staff" wears a headset.
var job := "driver"


static func make(person_id: String, team_color: Color, px := 200, kind := "driver") -> Portrait:
	var p := Portrait.new()
	p.id = person_id
	p.color = Look.lit(team_color)
	p.job = kind
	p.custom_minimum_size = Vector2(px, px)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A number from 0 up to `count`, always the same for this person and feature.
func _pick(feature: String, count: int) -> int:
	return absi((id + feature).hash()) % count


func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(size / 2.0, 0.0, Vector2(s, s))
	var skin := Color(SKINS[_pick("skin", SKINS.size())])
	var hair := Color(HAIRS[_pick("hair", HAIRS.size())])
	var style := _pick("style", 4)
	var shade := skin.darkened(0.16)
	draw_circle(Vector2.ZERO, 48.0, color, true, -1.0, true)
	draw_circle(Vector2.ZERO, 43.5, Color("33475c"), true, -1.0, true)
	# Hair that falls behind the shoulders.
	if style == 2:
		_blob(Vector2(0, 2), Vector2(24, 30), hair)
	elif style == 3:
		draw_circle(Vector2(0, -28), 11.0, hair, true, -1.0, true)
	_inside(_oval(Vector2(0, 46), Vector2(33, 23)), color.darkened(0.12))
	_inside(_oval(Vector2(0, 28), Vector2(11, 9)), Look.CREAM)
	draw_rect(Rect2(-7, 12, 14, 16), shade)
	for side: float in [-1.0, 1.0]:
		_blob(Vector2(side * 19.5, 0), Vector2(4.5, 6), shade)
	_blob(Vector2(0, -1), Vector2(19, 23), skin)
	_blob(Vector2(0, -15), Vector2(20, 12), hair)
	_blob(Vector2(0, -3), Vector2(17, 11), skin)
	if _pick("beard", 5) == 0 and style < 2:
		_blob(Vector2(0, 13), Vector2(14, 9), hair)
		_blob(Vector2(0, 8), Vector2(11, 6), skin)
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(side * 7.5, -1), 2.3, Look.INK, true, -1.0, true)
		draw_line(Vector2(side * 4.5, -6.5), Vector2(side * 11, -7), hair.darkened(0.2), 1.9, true)
	draw_line(Vector2(0, 0), Vector2(-1.6, 6), shade, 1.6, true)
	draw_arc(Vector2(0, 8), 5.5, 0.5, PI - 0.5, 12, shade.darkened(0.35), 1.9, true)
	if _pick("glasses", 4) == 0:
		for side: float in [-1.0, 1.0]:
			draw_arc(Vector2(side * 7.5, -1), 5.6, 0, TAU, 24, Look.INK, 1.5, true)
		draw_line(Vector2(-2, -1), Vector2(2, -1), Look.INK, 1.5, true)
	if job == "driver":
		_blob(Vector2(0, -19), Vector2(21, 12), color)
		draw_rect(Rect2(-21, -19, 42, 6), color)
		_blob(Vector2(0, -12.5), Vector2(23, 3.6), color.darkened(0.3))
		draw_line(Vector2(-6, -22), Vector2(6, -25), Look.ink_on(color), 3.0, true)
	else:
		draw_arc(Vector2(0, -3), 23.5, PI + 0.15, TAU - 0.15, 32, Look.DEEP, 3.6, true)
		for side: float in [-1.0, 1.0]:
			_blob(Vector2(side * 22, 0), Vector2(4.6, 7.5), Look.DEEP)
		draw_polyline(PackedVector2Array([Vector2(22, 5), Vector2(17, 14), Vector2(8, 15)]), Look.DEEP, 1.9, true)
		draw_circle(Vector2(7, 15), 2.4, color, true, -1.0, true)


func _oval(at: Vector2, reach: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 40:
		out.append(at + Vector2.from_angle(TAU * i / 40.0) * reach)
	return out


func _blob(at: Vector2, reach: Vector2, fill: Color) -> void:
	draw_colored_polygon(_oval(at, reach), fill)


## Only the part within the ring.
func _inside(shape: PackedVector2Array, fill: Color) -> void:
	for piece in Geometry2D.intersect_polygons(shape, _oval(Vector2.ZERO, Vector2(43.5, 43.5))):
		draw_colored_polygon(piece, fill)
