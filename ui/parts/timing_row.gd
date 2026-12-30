class_name TimingRow
extends HBoxContainer
## One car in a timing list. Call put() to change it without rebuilding.
## car: {pos, name, color, gap, tire?, mine?, note?}

var _pos: Label
var _ribbon: ColorRect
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
	t._ribbon = ColorRect.new()
	t._ribbon.custom_minimum_size = Vector2(16, tall * 0.62)
	t._ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t._ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t._name = Ui.text("", "strong")
	t._name.autowrap_mode = TextServer.AUTOWRAP_OFF
	t._name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t._tire = TireMark.make("steady", 56)
	t._gap = Ui.text("", "num", Look.MUTED, false)
	t._gap.custom_minimum_size.x = 220
	t._gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for c: Control in [t._pos, t._ribbon, t._name, t._tire, t._gap]:
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.add_child(c)
	t.put(car)
	return t


func put(car: Dictionary) -> void:
	_pos.text = "%d" % car.pos if car.has("pos") else ""
	_ribbon.color = Look.col(car.get("color"))
	_name.text = car.get("name", "")
	_gap.text = str(car.get("gap", ""))
	_tire.visible = car.has("tire")
	_tire.put(car.get("tire", "steady"))
	var mine: bool = car.get("mine", false)
	if mine != _is_mine:
		_is_mine = mine
		queue_redraw()
	_name.add_theme_color_override("font_color", Look.CREAM if mine else Look.MUTED.lightened(0.25))
	_gap.add_theme_color_override("font_color", Look.CREAM if mine else Look.MUTED)




func _draw() -> void:
	if _is_mine:
		draw_style_box(Look.box(Look.RAISED, 12), Rect2(Vector2(-16, 2), size + Vector2(32, -4)))
