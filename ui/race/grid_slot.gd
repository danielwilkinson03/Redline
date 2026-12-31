class_name GridSlot
extends Control
## One place on the starting grid: the car seen from above in its painted box, with its driver
## beside it. Odd places stand on the left and even ones on the right.

const TALL := 316
const CAR_WIDE := 250.0
const EDGE := 32

var _color := Look.CREAM
var _on_right := false
var _mine := false


## car: {pos, name, person, team, color, gap, tire, mine, standing: championship place, or 0 before anyone has scored}
static func make(car: Dictionary) -> GridSlot:
	var s := GridSlot.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = TALL
	s._color = Look.col(car.color)
	s._on_right = int(car.pos) % 2 == 0
	s._mine = car.get("mine", false)
	s._build(car)
	return s


func _build(car: Dictionary) -> void:
	var ink := Look.ink_on(_color) if _mine else Look.CREAM
	var quiet := ink if _mine else Look.MUTED
	var place := Ui.text(Look.ordinal(int(car.pos)), "title", ink, false)
	var gap := Ui.text(car.get("gap", ""), "num", ink)
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gap.autowrap_mode = TextServer.AUTOWRAP_OFF
	gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := Ui.col([Ui.row([place, gap], 20),
		DriverPanel._line(car.name, "strong", ink, HORIZONTAL_ALIGNMENT_LEFT),
		DriverPanel._line(car.get("team", ""), "small", quiet, HORIZONTAL_ALIGNMENT_LEFT)], 0)
	if int(car.get("standing", 0)) > 0:
		words.add_child(DriverPanel._line("%s in championship" % Look.ordinal(int(car.standing)), "small", quiet, HORIZONTAL_ALIGNMENT_LEFT))
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var inside := Ui.panel(Ui.row([Portrait.make(car.get("person", car.name), _color, 168), words], 28), _color if _mine else Look.PANEL, 28, 24)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_top = 34
	inside.offset_bottom = -34
	inside.offset_left = EDGE if _on_right else EDGE + CAR_WIDE + 40
	inside.offset_right = -(EDGE + CAR_WIDE + 40) if _on_right else -EDGE
	add_child(inside)
	if car.get("tire", "") != "":
		var tire := TireMark.make(car.tire, 72)
		tire.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT if _on_right else Control.PRESET_CENTER_LEFT)
		var middle := CAR_WIDE + EDGE + 4
		tire.offset_left = -middle - 36 if _on_right else middle - 36
		tire.offset_right = tire.offset_left + 72
		tire.offset_top = 46
		tire.offset_bottom = 118
		add_child(tire)


func _draw() -> void:
	var middle := Vector2(size.x - EDGE - CAR_WIDE / 2.0 if _on_right else EDGE + CAR_WIDE / 2.0, TALL / 2.0 + 10.0)
	# The painted box a car lines up in.
	var half := CAR_WIDE / 2.0
	draw_polyline(PackedVector2Array([middle + Vector2(-half, -100), middle + Vector2(-half, -156), middle + Vector2(half, -156), middle + Vector2(half, -100)]), Look.MUTED, 5.0)
	var line := Look.lit(_color)
	var fill := Color(line, 0.22)
	var s := 0.86
	for side: float in [-1.0, 1.0]:
		for wheel: Rect2 in [Rect2(52, -104, 28, 52), Rect2(50, 74, 32, 60)]:
			var at := Vector2(wheel.position.x if side > 0.0 else -wheel.end.x, wheel.position.y)
			draw_rect(Rect2(middle + at * s, wheel.size * s), Look.DEEP)
			draw_rect(Rect2(middle + at * s, wheel.size * s), line, false, 4.0)
		for arm: Array in [[Vector2(14, -86), Vector2(52, -78)], [Vector2(24, 92), Vector2(50, 102)]]:
			draw_line(middle + arm[0] * Vector2(side, 1) * s, middle + arm[1] * Vector2(side, 1) * s, line, 4.0, true)
	for wing: Rect2 in [Rect2(-72, -152, 144, 22), Rect2(-52, 146, 104, 22)]:
		draw_rect(Rect2(middle + wing.position * s, wing.size * s), fill)
		draw_rect(Rect2(middle + wing.position * s, wing.size * s), line, false, 4.0)
	var right: Array[Vector2] = [Vector2(9, -130), Vector2(16, -60), Vector2(26, -28), Vector2(52, -8), Vector2(50, 44), Vector2(28, 92), Vector2(18, 146)]
	var hull := PackedVector2Array()
	for p in right:
		hull.append(middle + p * s)
	for i in range(right.size() - 1, -1, -1):
		hull.append(middle + right[i] * Vector2(-1, 1) * s)
	draw_colored_polygon(hull, fill)
	hull.append(hull[0])
	draw_polyline(hull, line, 5.0, true)
	draw_arc(middle + Vector2(0, -10) * s, 13.0, 0, TAU, 24, line, 5.0, true)
