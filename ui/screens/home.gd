extends UiScreen
## The hub between races. Everything about the team is one press away, around its badge.


func build() -> void:
	header(data.team, false, null, Tap.glyph("settings", "Settings").then(func() -> void: go("settings")))
	var series := Ui.text(data.series, "body", Look.MUTED)
	series.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fixed(series)
	var bar := MoneyBar.make(data.money, data.get("a_month"), true)
	bar.tapped.connect(func() -> void: go("money"))
	_root.add_child(bar)
	_root.add_child(Ui.space(40))
	fixed(_tiles(data.top))
	var wheel := HubWheel.make(data.areas, data.badge, Look.col(data.color))
	wheel.picked.connect(go)
	_root.add_child(wheel)
	fixed(_tiles(data.bottom), 0, 32)
	var next := Ui.panel(Ui.row([Ui.text("Next", "strong", Look.MUTED, false), Ui.text(data.next, "body")], 28), Look.DEEP, Look.MARGIN, 22)
	next.add_theme_stylebox_override("panel", Look.box(Look.DEEP, 0, Look.MARGIN, 22))
	_root.add_child(next)
	footer([Tap.words(data.next_step.title, "main").then(func() -> void: act("next_step"))])


## Red buttons side by side, each with a value under it or a count beside it.
func _tiles(tiles: Array) -> Control:
	var r := Ui.row([], 20)
	for t: Dictionary in tiles:
		var title := Ui.text(t.title, "button")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var inside: Control = title
		if t.has("value"):
			var value := Ui.text(t.value, "body")
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# A darker band behind the figure, so it reads apart from the button's name.
			inside = Ui.col([title, Ui.panel(value, Look.ACTION_PRESSED, 8, 2)], 6)
		elif t.get("count", 0) > 0:
			# Never the team's color: a red team's count would vanish on the red button.
			var count := PanelContainer.new()
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
			count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			count.add_theme_stylebox_override("panel", Look.box(Look.CREAM, 40, 26, 4))
			count.add_child(Ui.text(str(int(t.count)), "strong", Look.INK, false))
			inside = Ui.row([title, count], 8)
		var tap := Tap.make(inside, "chosen", t.title + (", %d waiting" % t.count if t.get("count", 0) > 0 else ""))
		tap.custom_minimum_size.x = 10
		r.add_child(tap.then(func() -> void: go(t.screen)))
	return r
