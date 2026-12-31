class_name SeasonPage
## Pieces the season screens share.


## Words between two thin lines, centered under a title.
static func subtitle(words: String) -> Control:
	var label := Ui.text(words, "body", Look.MUTED, false)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	# Long words give way to the screen's edges, short ones leave the lines room.
	label.custom_minimum_size.x = minf(1000.0, Look.font("body").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.size("body")).x + 4.0)
	return Ui.row([_line(), label, _line()], 28)


static func _line() -> ColorRect:
	var r := ColorRect.new()
	r.color = Look.LINE
	r.custom_minimum_size = Vector2(20, 3)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A light strip that starts a new part of a page.
static func band(words: String) -> Control:
	var label := Ui.text(words, "head", Look.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, 0, 24, 10))
	p.add_child(label)
	return p


## What each sponsor pays for in the next race. list: [{text, sponsor, pay}].
static func goals(list: Array) -> Control:
	var rows := Ui.col([], 18)
	for g: Dictionary in list:
		var pay := Ui.text(Look.money(g.pay), "strong", Look.GAIN, false)
		pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rows.add_child(Ui.row([Ui.col([Ui.text(g.text, "strong"), Ui.text(g.sponsor, "small", Look.MUTED)], 0), pay]))
	return Ui.col([band("What sponsors want"), Ui.panel(rows)])


## Three drivers side by side, the winner in the middle and a little larger.
## people: up to three {id, name, color}, best first.
static func podium(people: Array) -> Control:
	var r := Ui.row([], 16)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for place: int in [1, 0, 2]:
		if place >= people.size():
			continue
		var who: Dictionary = people[place]
		var face := Portrait.make(who.id, Look.col(who.color), 210 if place == 0 else 160)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var step := Ui.text(Look.ordinal(place + 1), "head" if place == 0 else "strong")
		var name_label := Ui.text(who.name, "small", Look.MUTED)
		for l: Label in [step, name_label]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.clip_text = true
			l.custom_minimum_size.y = Look.font("body").get_height(Look.size("small")) + 4.0
		step.clip_text = false
		var c := Ui.col([face, step, name_label], 0)
		c.custom_minimum_size.x = 10
		c.size_flags_vertical = Control.SIZE_SHRINK_END
		r.add_child(c)
	return r
