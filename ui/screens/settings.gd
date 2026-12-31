extends UiScreen
## Settings, updates, licenses, and erasing a career.

const LEVELS := [{"id": "0", "title": "Off"}, {"id": "0.35", "title": "Low"}, {"id": "0.7", "title": "Mid"}, {"id": "1", "title": "Full"}]


func build() -> void:
	header("Settings", true)
	var p := page(56)
	p.add_child(_level("Sound effects", "sound"))
	p.add_child(_level("Music", "music"))
	var size_pick := Choice.make([{"id": "1", "title": "Normal"}, {"id": "1.12", "title": "Large"}], "1.12" if Look.text_scale > 1.0 else "1")
	size_pick.picked.connect(func(id: String) -> void: act("text_size", {"value": float(id)}))
	p.add_child(Ui.col([Ui.text("Text size", "strong"), size_pick], 16))
	p.add_child(Ui.col([
		_switch("Slow down for decisions", "The race eases off when a call needs you.", "slow_for_calls"),
		_switch("Tips for new players", "Short help in your first week and first race. Turning it on starts it again.", "tips"),
		_switch("Less motion", "Turns off fades and moving backgrounds.", "reduce_motion"),
	], 16))
	p.add_child(Ui.col([
		Ui.text("Updates", "strong"),
		Ui.text("You have version %s. Install a newer one over this one. Your career stays." % data.get("version", "preview"), "small", Look.MUTED),
		Tap.words("See the newest version").then(func() -> void: act("see_newest")),
	], 16))
	p.add_child(Ui.col([
		Tap.words("Licenses").then(_licenses),
		Tap.words("Erase career", "limit").set_enabled(data.get("has_career", false)).then(_erase),
	], 20))


func _level(title: String, key: String) -> Control:
	var c := Choice.make(LEVELS, _nearest(data.get(key, 1.0)))
	c.picked.connect(func(id: String) -> void: act("volume", {"which": key, "value": float(id)}))
	return Ui.col([Ui.text(title, "strong"), c], 16)


func _nearest(value: float) -> String:
	var best := "1"
	for l: Dictionary in LEVELS:
		if absf(float(l.id) - value) < absf(float(best) - value):
			best = l.id
	return best


func _switch(title: String, note: String, key: String) -> Control:
	return SwitchRow.make(title, note, data.get(key, false), func(on: bool) -> void:
		data[key] = on
		act(key, {"on": on}))


func _licenses() -> void:
	var s := [null]
	var words := Ui.text("Font: Archivo\n%s\n\nEngine: Godot\n%s" % [
		preload("res://ui/look/font_license.gd").TEXT, Engine.get_license_text()], "small", Look.MUTED)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 1500
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(words)
	s[0] = open_sheet(Ui.col([Ui.text("Licenses", "head"), scroll,
		Tap.words("Close", "main").then(func() -> void: s[0].close())]))


func _erase() -> void:
	var s := [null]
	s[0] = open_sheet(Ui.col([
		Ui.text("Erase this career?", "title"),
		Ui.text("%s\n\nThis cannot be undone." % data.get("career_note", ""), "body", Look.MUTED),
		Tap.words("Keep my career", "main").then(func() -> void: s[0].close()),
		Tap.words("Erase it", "limit").then(func() -> void:
			s[0].close()
			act("erase_career", {"confirmed": true})),
	]))
