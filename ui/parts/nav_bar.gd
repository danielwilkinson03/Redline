class_name NavBar
extends PanelContainer
## The five places between races.

signal picked(screen: String)

const PLACES := [
	{"tab": "home", "screen": "home", "title": "Home", "icon": "home"},
	{"tab": "drivers", "screen": "drivers", "title": "Drivers", "icon": "drivers"},
	{"tab": "car", "screen": "car", "title": "Car", "icon": "car"},
	{"tab": "team", "screen": "staff", "title": "Team", "icon": "team"},
	{"tab": "season", "screen": "calendar", "title": "Season", "icon": "season"},
]


func put(current: String) -> void:
	Ui.clear(self)
	var b := Look.box(Look.PANEL, 0, 16, 0)
	b.content_margin_bottom = UiScreen.safe_insets(self).y
	add_theme_stylebox_override("panel", b)
	var r := Ui.row([], 0)
	add_child(r)
	for place: Dictionary in PLACES:
		var on: bool = place.tab == current
		var ink := Look.CREAM if on else Look.MUTED
		var mark := ColorRect.new()
		mark.color = Look.CREAM if on else Color.TRANSPARENT
		mark.custom_minimum_size = Vector2(96, 8)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var i := Ui.icon(place.icon, 72, ink)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var word := Ui.text(place.title, "small", ink)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.autowrap_mode = TextServer.AUTOWRAP_OFF
		var t := Tap.make(Ui.col([mark, Ui.space(12), i, word, Ui.space(12)], 4), "bare", place.title + (", selected" if on else ""))
		t.custom_minimum_size.x = 10
		t.tapped.connect(func() -> void: picked.emit(place.screen))
		r.add_child(t)
