class_name Tap
extends PanelContainer
## Anything you can press. A real Button fills the back, so scrolling, focus and
## accessibility behave; whatever you put in front is decoration.
##
## kind: "main" (slanted red, the one thing to press next), "plain", "chosen"
## (solid red), "bare" (no fill), "limit" (red words, for things that cannot be
## undone). ActionBar turns the last button of a screen into its bottom bar.

signal tapped

var button := Button.new()
var content: Control
var kind := "plain"
var _padding: MarginContainer
## The sound a press makes, unless what it does makes a sound of its own.
var sound := "ui_tap"


static func make(inside: Control, tap_kind := "plain", spoken := "") -> Tap:
	var t := Tap.new()
	t.kind = tap_kind
	if tap_kind == "main":
		t.sound = "ui_confirm"
	t.content = inside
	if tap_kind == "chosen":
		_brighten(inside)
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
		lines.add_child(Ui.text(under, "small", Look.CREAM if tap_kind == "main" else Look.MUTED))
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
	return Look.LIMIT if tap_kind == "limit" else Look.CREAM


## Grey, green and pale red are hard to read on solid red.
static func _brighten(n: Node) -> void:
	if n is Label and n.get_theme_color("font_color") in [Look.MUTED, Look.GAIN, Look.LIMIT]:
		n.add_theme_color_override("font_color", Look.CREAM)
	for c in n.get_children():
		_brighten(c)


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
	_padding = Ui.pad(content, 0 if tight else 40, 0 if tight else 28, 0 if tight else 40, 0 if tight else 28)
	add_child(_padding)
	restyle()


func restyle() -> void:
	if kind == "main":
		_paint(SlantBox.make(Look.ACTION, Look.SLANT, Look.SLANT), SlantBox.make(Look.ACTION_PRESSED, Look.SLANT, Look.SLANT))
		return
	var rest := Look.box({"bare": Color.TRANSPARENT, "chosen": Look.ACTION}.get(kind, Look.RAISED))
	if kind == "plain" or kind == "limit":
		# A red foot says "you can press this" where the fill is quiet.
		rest.border_color = Look.ACTION
		rest.border_width_bottom = 7
	_paint(rest, Look.box(Look.PRESSED))


## Fills the button from its slanted left edge to the bottom right corner of the screen.
func fill_corner(slanted: bool, under: int) -> void:
	var quiet := kind != "main"
	var lean := Look.SLANT * 2.0 if slanted else 0.0
	var fill := Look.RAISED if quiet else Look.ACTION
	_paint(SlantBox.make(fill, lean, 0.0), SlantBox.make(Look.PRESSED if quiet else Look.ACTION_PRESSED, lean, 0.0))
	_padding.add_theme_constant_override("margin_left", 40 + roundi(lean))
	_padding.add_theme_constant_override("margin_bottom", 28 + under)
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func pad_bottom(under: int) -> void:
	_padding.add_theme_constant_override("margin_bottom", under)


func _paint(rest: StyleBox, down: StyleBox) -> void:
	for state in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, rest)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("hover_pressed", down)
	button.add_theme_stylebox_override("focus", Look.outline(Look.WET))


func set_enabled(on: bool) -> Tap:
	button.disabled = not on
	modulate.a = 1.0 if on else 0.55
	return self


## Handy when chaining: Tap.words("Go").then(func(): ...)
func then(what: Callable) -> Tap:
	tapped.connect(what)
	return self
