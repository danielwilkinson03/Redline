class_name Tap
extends PanelContainer
## Anything you can press. A real Button fills the back, so scrolling, focus and
## accessibility behave; whatever you put in front is decoration.
##
## kind: "main" (solid cream, the one thing to press next), "plain", "chosen"
## (outlined in cream), "bare" (no fill), "limit" (red words, for things that
## cannot be undone).

signal tapped

var button := Button.new()
var content: Control
var kind := "plain"
## The sound a press makes, unless what it does makes a sound of its own.
var sound := "ui_tap"


static func make(inside: Control, tap_kind := "plain", spoken := "") -> Tap:
	var t := Tap.new()
	t.kind = tap_kind
	if tap_kind == "main":
		t.sound = "ui_confirm"
	t.content = inside
	t.button.accessibility_name = spoken
	t._build()
	return t


## The usual button: words, an optional smaller line and an optional icon.
static func words(label: String, tap_kind := "plain", icon_name := "", under := "") -> Tap:
	var ink := ink_for(tap_kind)
	var title := Ui.text(label, "button", ink)
	var lines := Ui.col([title], 2)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	if under != "":
		lines.add_child(Ui.text(under, "small", Look.INK_MUTED if tap_kind == "main" else Look.MUTED))
	var r := Ui.row([], 28)
	if icon_name != "":
		r.add_child(Ui.icon(icon_name, 68, ink))
	if under == "" and icon_name == "":
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(lines)
	return make(r, tap_kind, label)


static func glyph(icon_name: String, spoken: String, tap_kind := "bare") -> Tap:
	var i := Ui.icon(icon_name, 72, ink_for(tap_kind))
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var t := make(i, tap_kind, spoken)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.custom_minimum_size = Vector2(Look.TAP, Look.TAP)
	return t


static func ink_for(tap_kind: String) -> Color:
	return {"main": Look.INK, "limit": Look.LIMIT}.get(tap_kind, Look.CREAM)


func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = Look.TAP
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	# PASS lets a drag that starts on a button still scroll the page.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void:
		var own := sound
		var before := UiSound.asked
		tapped.emit()
		if UiSound.asked == before:
			UiSound.play(own))
	add_child(button)
	var tight := kind == "bare"
	add_child(Ui.pad(content, 0 if tight else 40, 0 if tight else 28, 0 if tight else 40, 0 if tight else 28))
	restyle()


func restyle() -> void:
	var fill: Color = {"main": Look.CREAM, "bare": Color.TRANSPARENT, "chosen": Look.PRESSED}.get(kind, Look.RAISED)
	var down: Color = Look.CREAM_PRESSED if kind == "main" else Look.PRESSED
	var rest := Look.box(fill)
	if kind == "chosen":
		rest.border_color = Look.CREAM
		rest.set_border_width_all(7)
	for state in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, rest)
	button.add_theme_stylebox_override("pressed", Look.box(down))
	button.add_theme_stylebox_override("hover_pressed", Look.box(down))
	button.add_theme_stylebox_override("focus", Look.outline(Look.WET))


func set_enabled(on: bool) -> Tap:
	button.disabled = not on
	modulate.a = 1.0 if on else 0.55
	return self


## Handy when chaining: Tap.words("Go").then(func(): ...)
func then(what: Callable) -> Tap:
	tapped.connect(what)
	return self
