class_name Choice
extends BoxContainer
## Two to four large options side by side (or stacked). The chosen one is outlined
## in cream.
## options: [{id, title, note?, tire?, icon?, enabled?}]

signal picked(id: String)

var options: Array = []
var chosen := ""


static func make(list: Array, current := "", stacked := false) -> Choice:
	var c := Choice.new()
	c.vertical = stacked
	c.options = list
	c.chosen = current
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_constant_override("separation", 16)
	c._build()
	return c


func put(current: String) -> void:
	if current != chosen:
		chosen = current
		_build()


func _build() -> void:
	Ui.clear(self)
	for o: Dictionary in options:
		var on: bool = o.id == chosen
		var soft := Look.CREAM if on else Look.MUTED
		var lines := Ui.col([], 4)
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := Ui.text(o.title, "button")
		lines.add_child(title)
		if o.get("note", "") != "":
			lines.add_child(Ui.text(o.note, "small", soft))
		var mark: Control = null
		if o.has("tire"):
			mark = TireMark.make(o.tire, 76)
		elif o.has("icon"):
			mark = Ui.icon(o.icon, 72)
		var inside: Control = lines
		if mark != null and vertical:
			inside = Ui.row([mark, lines], 28)
		elif mark != null:
			mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			lines.add_child(mark)
			lines.move_child(mark, 0)
		elif not vertical and o.get("note", "") == "":
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var t := Tap.make(inside, "chosen" if on else "plain", o.title + (", chosen" if on else ""))
		t.size_flags_stretch_ratio = 1.0
		t.set_enabled(o.get("enabled", true))
		t.tapped.connect(_pick.bind(o.id))
		# Equal widths whatever the words are.
		if not vertical:
			t.custom_minimum_size.x = 10
		add_child(t)


func _pick(id: String) -> void:
	if id == chosen:
		return
	chosen = id
	# Rebuilding frees the button being pressed, so wait until it is done.
	_build.call_deferred()
	picked.emit(id)
