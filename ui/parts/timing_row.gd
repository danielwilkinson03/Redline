class_name TimingRow
extends HBoxContainer
## One car in a timing list. Call put() to change it without rebuilding.
## car: {pos, name, color, gap, tire?, tire_left?, mine?, note?}

var _pos: Label
var _ribbon: Panel
var _color := Color.TRANSPARENT
var _name: Label
var _gap: Label
var _tire: TireMark
var _is_mine := false


static func make(car: Dictionary, tall := 92) -> TimingRow:
	var t := TimingRow.new()
	t.custom_minimum_size.y = tall
	t.add_theme_constant_override("separation", 24)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t._pos = Ui.text("", "num", Look.CREAM, false)
	t._pos.custom_minimum_size.x = 84
	t._pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t._ribbon = Panel.new()
	t._ribbon.custom_minimum_size = Vector2(34, tall * 0.62)
	t._ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t._name = Ui.text("", "strong")
	t._name.autowrap_mode = TextServer.AUTOWRAP_OFF
	t._name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t._tire = TireMark.make("steady", 56)
	t._gap = Ui.text("", "num", Look.CREAM, false)
	t._gap.custom_minimum_size.x = 220
	t._gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for c: Control in [t._pos, t._ribbon, t._name, t._tire, t._gap]:
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.add_child(c)
	t.put(car)
	return t


func put(car: Dictionary) -> void:
	_pos.text = "%d" % car.pos if car.has("pos") else ""
	_name.text = car.get("name", "")
	_gap.text = str(car.get("gap", ""))
	_tire.visible = car.has("tire")
	_tire.put(car.get("tire", "steady"), car.get("tire_left", 1.0))
	var mine: bool = car.get("mine", false)
	var color := Look.col(car.get("color"))
	if mine != _is_mine or color != _color:
		_is_mine = mine
		_color = color
		_ribbon.add_theme_stylebox_override("panel", SlantBox.make(Look.ink_on(color) if mine else color, 18, 18))
		for l: Label in [_pos, _name, _gap]:
			l.add_theme_color_override("font_color", Look.ink_on(color) if mine else Look.CREAM)
		queue_redraw()


## The player's own rows are painted in the team's color.
func _draw() -> void:
	if _is_mine:
		draw_style_box(SlantBox.make(_color, 14, 14), Rect2(Vector2(-20, 3), size + Vector2(40, -6)))
