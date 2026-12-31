extends UiScreen
## Messages: what needs an answer first, then what is new, then what has been read.


func build() -> void:
	header("Mail")
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(28)
	if data.items.is_empty():
		p.add_child(Ui.text("Nothing here yet.", "body", Look.MUTED))
	for part: Array in [["asks", "Needs an answer"], ["new", "New messages"], ["old", "Earlier"]]:
		var found: Array = data.items.filter(func(i: Dictionary) -> bool: return i.part == part[0])
		if not found.is_empty():
			p.add_child(SeasonPage.band(part[1]))
		for item: Dictionary in found:
			p.add_child(Letter.make(item, _answers(item), part[0] == "old"))


func _answers(item: Dictionary) -> Control:
	if item.part != "asks":
		return null
	if item.options.is_empty():
		return Tap.words("OK").then(func() -> void: act("answer", {"id": item.id, "option": ""}))
	var stacked: bool = item.options.size() > 2 or item.options.any(func(o: Dictionary) -> bool: return o.title.length() > 18)
	var answers := Choice.make(item.options, "", stacked)
	answers.picked.connect(func(id: String) -> void: act("answer", {"id": item.id, "option": id}))
	return answers
