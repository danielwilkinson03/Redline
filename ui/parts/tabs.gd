class_name Tabs
extends HBoxContainer
## Light tabs for moving between views of the same thing.
## items: [{id, title}]

signal picked(id: String)


static func make(items: Array, current: String) -> Tabs:
	var t := Tabs.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_constant_override("separation", 0)
	for item: Dictionary in items:
		var on: bool = item.id == current
		var name_label := Ui.text(item.title, "strong", Look.CREAM if on else Look.MUTED)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var line := ColorRect.new()
		line.color = Look.lit(Look.accent) if on else Look.LINE
		line.custom_minimum_size.y = 8 if on else 3
		line.size_flags_vertical = Control.SIZE_SHRINK_END
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var tap := Tap.make(Ui.col([name_label, line], 0), "bare", item.title + (", selected" if on else ""))
		if not on:
			tap.tapped.connect(func() -> void: t.picked.emit(item.id))
		t.add_child(tap)
	return t
