class_name MoneyBar
extends PanelContainer
## The strip under a title: what the team has, and what it gains or loses in a month.

signal tapped


## a_month: the likely change in a month, or null when nobody knows. open: true to make it a button.
static func make(amount: float, a_month: Variant = null, open := false) -> MoneyBar:
	var bar := MoneyBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var band := Look.lit(Look.accent)
	var b := Look.box(Look.DEEP, 0, 0, 0)
	b.border_color = band
	b.border_width_top = 10
	b.border_width_bottom = 10
	bar.add_theme_stylebox_override("panel", b)
	var left := _pair("Bank balance", Look.money(amount), Look.LIMIT if amount < 0 else Look.GAIN, HORIZONTAL_ALIGNMENT_LEFT)
	var coin := PanelContainer.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.add_theme_stylebox_override("panel", SlantBox.make(band, 36, 36))
	coin.custom_minimum_size.x = 230
	var i := Ui.icon("money", 92, Look.ink_on(band))
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coin.add_child(i)
	var right: Control = Ui.space()
	if a_month != null:
		right = _pair("Monthly loss" if a_month < 0 else "Monthly profit", ("+" if a_month > 0 else "") + Look.money(absf(a_month)),
			Look.LIMIT if a_month < 0 else Look.GAIN, HORIZONTAL_ALIGNMENT_RIGHT)
	for side: Control in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.custom_minimum_size.x = 10
	var inside := Ui.row([left, coin, right], 0)
	inside.custom_minimum_size.y = 160
	if open:
		var t := Tap.make(inside, "bare", "Money").then(func() -> void: bar.tapped.emit())
		bar.add_child(t)
	else:
		bar.add_child(inside)
	return bar


static func _pair(label: String, value: String, color: Color, side: HorizontalAlignment) -> Control:
	var words := [Ui.text(label, "small", Look.MUTED), Ui.text(value, "head", color)]
	for l: Label in words:
		l.horizontal_alignment = side
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var c := Ui.col(words, 0)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	return Ui.pad(c, 48, 8, 48, 8)
