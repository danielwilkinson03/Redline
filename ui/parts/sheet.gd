class_name Sheet
extends Control
## A panel that rises from the bottom for one decision. Tap outside to close.

signal closed

var _panel: PanelContainer
var _help: Tap


static func open(over: Control, inside: Control) -> Sheet:
	var s := Sheet.new()
	over.add_child(s)
	s._fill(inside)
	return s


func _fill(inside: Control) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ColorRect.new()
	shade.color = Color(Look.NIGHT, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			close())
	add_child(shade)
	_panel = PanelContainer.new()
	var b := Look.box(Look.PANEL, 48, Look.MARGIN, 56)
	b.corner_radius_bottom_left = 0
	b.corner_radius_bottom_right = 0
	b.content_margin_bottom = 56 + (0.0 if get_parent() is UiScreen and get_parent().above_nav else UiScreen.safe_insets(self).y)
	_panel.add_theme_stylebox_override("panel", b)
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.add_child(inside)
	add_child(_panel)
	# Above the panel, so it takes no room from the decision.
	if get_parent() is UiScreen and get_parent().get_parent() != null:
		_help = Tap.glyph("help", "Help").then(func() -> void: get_parent().act("help"))
		add_child(_help)
		_panel.resized.connect(_put_help)
		_put_help()
	if not Look.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func _put_help() -> void:
	_help.position = Vector2(size.x - Look.TAP - 24, maxf(_panel.position.y - Look.TAP, 0.0))


func close() -> void:
	closed.emit()
	queue_free()
