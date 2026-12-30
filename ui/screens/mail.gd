extends UiScreen
## Messages, newest business first. Each one says who it is from and what it wants.


func build() -> void:
	header("Mail")
	var p := page(36)
	if data.items.is_empty():
		p.add_child(Ui.text("Nothing needs you right now.", "body", Look.MUTED))
	for item: Dictionary in data.items:
		p.add_child(_letter(item))


func _letter(item: Dictionary) -> Control:
	var top := PanelContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := Look.lit(Look.accent).darkened(0.35)
	top.add_theme_stylebox_override("panel", Look.box(band, 0, 40, 22))
	top.add_child(Ui.row([Ui.icon("mail", 76, Look.ink_on(band)), Ui.text(item.title, "head", Look.ink_on(band))], 28))
	var inside := Ui.col([], 28)
	if item.text != "":
		inside.add_child(Ui.text(item.text, "body"))
	if item.options.is_empty():
		inside.add_child(Tap.words("OK").then(func() -> void: act("answer", {"id": item.id, "option": ""})))
	else:
		var answers := Choice.make(item.options, "", item.options.size() > 2)
		answers.picked.connect(func(id: String) -> void: act("answer", {"id": item.id, "option": id}))
		inside.add_child(answers)
	return Ui.col([top, Ui.panel(inside, Look.PANEL)], 0)
