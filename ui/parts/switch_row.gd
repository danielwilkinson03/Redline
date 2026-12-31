class_name SwitchRow
## A setting that is on or off, with the whole row as the button.


static func make(title: String, note: String, on: bool, changed: Callable) -> Tap:
	var track := Panel.new()
	track.custom_minimum_size = Vector2(148, 84)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob := Panel.new()
	knob.size = Vector2(64, 64)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(knob)
	var lines := Ui.col([Ui.text(title, "strong")], 2)
	if note != "":
		lines.add_child(Ui.text(note, "small", Look.MUTED))
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var tap := Tap.make(Ui.row([lines, track]), "bare")
	tap.sound = "ui_toggle"
	var state := [on]
	var paint := func() -> void:
		tap.button.accessibility_name = "%s, %s" % [title, "on" if state[0] else "off"]
		track.add_theme_stylebox_override("panel", Look.box(Look.ACTION if state[0] else Look.LINE, 42))
		knob.add_theme_stylebox_override("panel", Look.box(Look.CREAM if state[0] else Look.MUTED, 32))
		knob.position = Vector2(74 if state[0] else 10, 10)
	paint.call()
	tap.tapped.connect(func() -> void:
		state[0] = not state[0]
		paint.call()
		changed.call(state[0]))
	return tap
