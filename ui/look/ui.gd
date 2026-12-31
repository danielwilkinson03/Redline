class_name Ui
## Small builders so screens read as a list of what is on them.


static func text(words: String, style := "body", color := Look.CREAM, wrap := true) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font", Look.font(style))
	l.add_theme_font_size_override("font_size", Look.size(style))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func col(children: Array = [], gap := Look.GAP) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return _fill(b, children)


static func row(children: Array = [], gap := Look.GAP) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return _fill(b, children)


static func _fill(b: BoxContainer, children: Array) -> BoxContainer:
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: Control in children:
		if c != null:
			b.add_child(c)
	return b


static func pad(child: Control, left := Look.MARGIN, top := 0, right := Look.MARGIN, bottom := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m


static func panel(child: Control, fill := Look.PANEL, pad_x := 40, pad_y := 36) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Look.box(fill, Look.RADIUS, pad_x, pad_y))
	p.add_child(child)
	return p


static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Look.LINE
	r.custom_minimum_size.y = 3
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func space(height := 0, width := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func stretch() -> Control:
	var c := space()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func icon(name: String, px := 72, color := Look.CREAM) -> TextureRect:
	var t := TextureRect.new()
	var path := "res://ui/assets/icons/%s.svg" % name
	if ResourceLoader.exists(path):
		t.texture = load(path)
	else:
		push_error("No icon called %s" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Shows another picture in an icon that is already on screen. Cheap enough for every frame.
static func change_icon(t: TextureRect, name: String) -> void:
	var path := "res://ui/assets/icons/%s.svg" % name
	if t.texture.resource_path != path and ResourceLoader.exists(path):
		t.texture = load(path)


## A label on the left and a value on the right.
static func fact(label: String, value: String, value_color := Look.CREAM) -> HBoxContainer:
	var v := text(value, "strong", value_color, false)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return row([text(label, "body", Look.MUTED), v])


## What a choice changes: "48 to 62". better: above 0 for good news, below 0 for bad.
static func shift(label: String, before: String, after: String, better := 0.0) -> HBoxContainer:
	if before == after:
		return fact(label, after)
	return fact(label, "%s to %s" % [before, after], Look.GAIN if better > 0 else (Look.LIMIT if better < 0 else Look.CREAM))


## A stat out of 100 with its gauge.
static func stat(label: String, value: float, change := 0.0) -> VBoxContainer:
	var number := text(str(roundi(value)), "num", Look.CREAM, false)
	var top := row([text(label, "body", Look.MUTED)], 16)
	if absf(change) >= 0.5:
		top.add_child(text("%+d" % roundi(change), "strong", Look.GAIN if change > 0 else Look.LIMIT, false))
	top.add_child(number)
	return col([top, Gauge.make(value / 100.0)], 4)


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
