extends UiScreen
## The team has gone broke. Choose which smaller team to run next.

var _pick := ""


func build() -> void:
	header("The money has run out")
	var p := page()
	p.add_child(Ui.text("%s has a new owner, and your time there is over. Your career is not: these teams want you to run them." % data.team))
	var options: Array = data.offers.map(func(o: Dictionary) -> Dictionary: return {"id": o.id, "title": o.name, "note": o.note})
	var c := Choice.make(options, _pick, true)
	c.picked.connect(func(id: String) -> void:
		_pick = id
		refresh())
	p.add_child(c)
	var chosen := {}
	for o: Dictionary in data.offers:
		if o.id == _pick:
			chosen = o
			p.add_child(Ui.text(o.blurb, "body", Look.MUTED))
	footer([Tap.words("Choose a team" if chosen.is_empty() else "Run %s" % chosen.name, "plain" if chosen.is_empty() else "main")
		.set_enabled(not chosen.is_empty()).then(func() -> void: act("take_over", {"id": _pick}))])
