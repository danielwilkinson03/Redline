class_name DriverPanel
extends VBoxContainer
## One of the player's drivers at the top of a live screen: face, place, tires, two facts and one
## button. The second driver's panel is the mirror image. put() changes it without rebuilding.

signal picked
signal pressed

const FACE := 196

var _name: Label
var _place: Label
var _tire: TireMark
var _facts: Array[Label] = []
var _button: Tap
var _title: Label
var _note: Label
var _mark: ColorRect


## who: {name, color, person}, where `person` is the driver's id.
static func make(who: Dictionary, mirrored: bool) -> DriverPanel:
	var p := DriverPanel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.x = 10
	p.add_theme_constant_override("separation", 8)
	p._build(who, mirrored)
	return p


func _build(who: Dictionary, mirrored: bool) -> void:
	var side := HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	var color := Look.col(who.color)
	_name = _line(who.name, "strong", Look.lit(color), side)
	_place = Ui.text("", "title", Look.CREAM, false)
	_tire = TireMark.make("steady", 88)
	var standing: Array = [_place, _tire]
	if mirrored:
		standing.reverse()
	var place := Ui.row(standing, 20)
	place.alignment = BoxContainer.ALIGNMENT_END if mirrored else BoxContainer.ALIGNMENT_BEGIN
	var words := Ui.col([Ui.space(60), _name, place], 0)
	words.alignment = BoxContainer.ALIGNMENT_END
	var top: Array = [Portrait.make(who.get("person", who.name), color, FACE), words]
	if mirrored:
		top.reverse()
	var face := Tap.make(Ui.row(top, 24), "bare", "Follow %s" % who.name)
	face.tapped.connect(func() -> void: picked.emit())
	add_child(face)

	for i in 2:
		_facts.append(_line("", "small", Look.CREAM, side if i == 0 else HORIZONTAL_ALIGNMENT_LEFT + HORIZONTAL_ALIGNMENT_RIGHT - side))
	var facts: Array = _facts.duplicate()
	if mirrored:
		facts.reverse()
	add_child(Ui.row(facts, 16))

	_title = _line("", "button", Look.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_note = _line("", "small", Look.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_button = Tap.make(Ui.col([_title, _note], 0), "main", who.name)
	_button.sound = "ui_tap"
	_button.tapped.connect(func() -> void: pressed.emit())
	add_child(_button)
	_mark = ColorRect.new()
	_mark.custom_minimum_size.y = 8
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mark)


## Words on one line, cut short rather than pushed off the screen.
static func _line(words: String, style: String, color: Color, side: HorizontalAlignment) -> Label:
	var l := Ui.text(words, style, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = side
	return l


## what: {place, tire, tire_left, facts: [two of {text, bad?}], button, note, spoken, enabled, followed}.
## `spoken` is the button's name for a screen reader, with the driver's name in it.
func put(what: Dictionary) -> void:
	_place.text = what.place
	_tire.visible = what.tire != ""
	if what.tire != "":
		_tire.put(what.tire, what.get("tire_left", -1.0))
	for i in 2:
		var fact: Dictionary = what.facts[i]
		_facts[i].text = fact.text
		var color := Look.LIMIT if fact.get("bad", false) else Look.CREAM
		if _facts[i].get_theme_color("font_color") != color:
			_facts[i].add_theme_color_override("font_color", color)
	_title.text = what.button
	_note.text = what.note
	_button.button.accessibility_name = what.spoken
	if _button.button.disabled == what.enabled:
		_button.set_enabled(what.enabled)
	_mark.color = Look.lit(Look.accent) if what.followed else Color.TRANSPARENT
