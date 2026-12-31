class_name TimingTable
extends VBoxContainer
## Cars in order with a few columns about each. put() changes it without rebuilding, so it can run
## during a live race.
##
## columns: [{key, title, wide}]. A row is {pos, name, color, mine?, move?} and a value for each key.
## `move` is 1 for a car that has just gained a place and -1 for one that has lost it. Two keys draw
## something: `tire` (with `tire_left`, below 0 if not known) and `sector` ("best", "better", "set" or "").

const TALL := 76

var _columns: Array = []
var _rows: Array[Row] = []


static func make(columns: Array, count: int) -> TimingTable:
	var t := TimingTable.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 4)
	t._columns = columns
	for i in count:
		var row := Row.new()
		row.build(columns)
		t._rows.append(row)
		t.add_child(row)
	return t


## The titles, on their own so they can stay put above rows that scroll.
static func heading(columns: Array) -> Control:
	var titles := Ui.row([], 12)
	var place := Ui.text("Pos", "small", Look.MUTED, false)
	place.custom_minimum_size.x = Row.PLACE + Row.FLAG + 12
	titles.add_child(place)
	titles.add_child(Ui.text("Driver", "small", Look.MUTED))
	for column: Dictionary in columns:
		var l := Ui.text(column.title, "small", Look.MUTED, false)
		l.custom_minimum_size.x = column.wide
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if column.key in ["tire", "sector"] else HORIZONTAL_ALIGNMENT_RIGHT
		titles.add_child(l)
	return Ui.pad(titles, Row.EDGE, 0, Row.EDGE)


func put(rows: Array) -> void:
	for i in _rows.size():
		_rows[i].visible = i < rows.size()
		if i < rows.size():
			_rows[i].put(rows[i])


## Where a row sits, to scroll to it.
func top_of(index: int) -> float:
	return index * (TALL + 4.0)


## The first of `shown` rows to show so that the one at `at` is in the middle of them.
static func window(at: int, shown: int, count: int) -> int:
	return clampi(at - shown / 2, 0, maxi(count - shown, 0))


class Row extends MarginContainer:
	const PLACE := 72
	const FLAG := 72
	const EDGE := 20
	var _pos: Label
	var _name: Label
	var _values := {}
	var _color := Color.TRANSPARENT
	var _mine := false
	var _move := 0

	func build(columns: Array) -> void:
		custom_minimum_size.y = TALL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("margin_left", EDGE)
		add_theme_constant_override("margin_right", EDGE)
		var line := Ui.row([], 12)
		_pos = Ui.text("", "strong", Look.CREAM, false)
		_pos.custom_minimum_size.x = PLACE
		_name = Ui.text("", "strong")
		_name.autowrap_mode = TextServer.AUTOWRAP_OFF
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for part: Control in [_pos, Ui.space(0, FLAG), _name]:
			line.add_child(part)
		for column: Dictionary in columns:
			var value: Control
			if column.key == "tire":
				value = CenterContainer.new()
				value.mouse_filter = Control.MOUSE_FILTER_IGNORE
				value.add_child(TireMark.make("steady", 60, -1.0))
			elif column.key == "sector":
				value = SectorMark.new()
			else:
				value = Ui.text("", "body", Look.CREAM, false)
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.custom_minimum_size.x = column.wide
			line.add_child(value)
			_values[column.key] = value
		for part: Control in line.get_children():
			part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(line)

	func put(car: Dictionary) -> void:
		_pos.text = "%d" % car.pos
		_name.text = car.name
		for key: String in _values:
			if key == "tire":
				var mark: TireMark = _values.tire.get_child(0)
				mark.visible = car.get("tire", "") != ""
				if mark.visible:
					mark.put(car.tire, car.get("tire_left", -1.0))
			elif key == "sector":
				_values.sector.put(car.get("sector", ""))
			else:
				_values[key].text = str(car.get(key, ""))
		var color := Look.col(car.color)
		var mine: bool = car.get("mine", false)
		var move := int(car.get("move", 0))
		if color == _color and mine == _mine and move == _move:
			return
		if mine != _mine or color != _color:
			for l: Variant in [_pos, _name] + _values.values():
				if l is Label:
					l.add_theme_color_override("font_color", Look.ink_on(color) if mine else Look.CREAM)
			if _values.has("sector"):
				_values.sector.on_color = mine
		_color = color
		_mine = mine
		_move = move
		queue_redraw()

	## The player's rows are painted in the team's color, and the others carry theirs as a flag.
	func _draw() -> void:
		draw_style_box(Look.box(_color if _mine else Color(Look.DEEP, 0.86), 0, 0, 0), Rect2(Vector2.ZERO, size))
		var ink := Look.ink_on(_color) if _mine else _color
		var middle := size.y / 2.0
		draw_style_box(SlantBox.make(ink, 16, 16), Rect2(EDGE + PLACE + 8, middle - 24, 34, 48))
		if _move != 0:
			var at := Vector2(EDGE + PLACE + 62, middle)
			var up := 10.0 * signf(_move)
			var tone := Look.ink_on(_color) if _mine else (Look.GAIN if _move > 0 else Look.LIMIT)
			draw_polyline(PackedVector2Array([at + Vector2(-12, up / 2.0), at + Vector2(0, -up / 2.0), at + Vector2(12, up / 2.0)]), tone, 6.0, true)


## How a car's latest sector went: a diamond for the best of anyone, a triangle for its own best,
## a ring for neither. The shapes differ, so nothing hangs on the color.
class SectorMark extends Control:
	const COLORS := {"best": Color("c58bff"), "better": Look.GAIN, "set": Look.CREAM}
	var on_color := false:
		set(value):
			on_color = value
			queue_redraw()
	var _what := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 40

	func put(what: String) -> void:
		if what != _what:
			_what = what
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		if _what == "":
			return
		var ink: Color = COLORS[_what]
		if on_color:
			draw_circle(c, 25, Look.DEEP, true, -1.0, true)
		match _what:
			"best":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(17, 0), c + Vector2(0, 17), c + Vector2(-17, 0)]), ink)
			"better":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(16, 12), c + Vector2(-16, 12)]), ink)
			_:
				draw_arc(c, 11, 0, TAU, 24, ink, 6.0, true)
