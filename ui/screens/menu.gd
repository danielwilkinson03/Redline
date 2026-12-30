extends UiScreen
## Main menu. The ribbons of light behind it are the game's signature.


func _init() -> void:
	super()
	backdrop = false  # It paints its own.


func build() -> void:
	var map := TrackMap.make(data.get("points", []))
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.anchor_top = 0.2
	map.anchor_bottom = 0.68
	map.offset_left = -120
	map.offset_right = 260
	map.road = Look.PANEL
	map.road_width = 60.0
	map.ribbon = 0.16
	map.ribbon_width = 15.0
	map.speed = 0.022
	map.cars = data.get("ribbons", []).duplicate(true)
	add_child(map)
	move_child(map, 0)

	_root.add_child(Ui.space(roundi(safe_insets(self).x) + 72))
	var name_label := Ui.text("Redline", "hero", Look.CREAM, false)
	var full := get_viewport_rect().size.x - Look.MARGIN * 2.0
	var font := Look.font("hero")
	var wide := font.get_string_size("Redline", HORIZONTAL_ALIGNMENT_LEFT, -1, 200).x
	name_label.add_theme_font_size_override("font_size", floori(200.0 * full / maxf(wide, 1.0)))
	fixed(name_label, 0, 0)
	# A rev counter that has just touched the red.
	fixed(Gauge.make(0.92, -1, 0.8, false, 64), 0, 0)
	_root.add_child(Ui.stretch())

	var choices := Ui.col([], 20)
	if data.get("continue") != null:
		var c: Dictionary = data["continue"]
		choices.add_child(Tap.words("Continue", "main", "play", c.get("note", "")).then(func() -> void: act("continue_career")))
	choices.add_child(Tap.words("New career", "plain" if data.get("continue") != null else "main").then(func() -> void: act("new_career")))
	var last := Ui.row([], 20)
	if data.get("quick_race", false):
		last.add_child(Tap.words("Quick race").then(func() -> void: act("quick_race")))
	last.add_child(Tap.words("Settings").then(func() -> void: go("settings")))
	choices.add_child(last)
	if data.get("smoothness_test", false):
		choices.add_child(Tap.words("Smoothness test", "bare").then(func() -> void: act("smoothness_test")))
	if data.get("note", "") != "":
		var n := Ui.text(data.note, "small", Look.MUTED)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		choices.add_child(n)
	fixed(choices, 0, 48 + roundi(safe_insets(self).y))
