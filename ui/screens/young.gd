extends "res://ui/screens/drivers.gd"
## Young drivers: who is in your academy, and who could join it.


func build() -> void:
	if data.get("talks") != null:
		_show_talks(data.talks)
		return
	var a: Dictionary = data.academy
	header("Young drivers", true, balance(data.money))
	var p := wide_page()
	if a.level < 1:
		p.add_child(strip(a.title))
		p.add_child(card(emblem("academy", "", true), {"name": "Driver academy", "title": "Not built yet", "rows": [Ui.text(a.note, "body")]}))
		footer([Tap.words("Go to headquarters", "main").then(func() -> void: go("base"))])
		return
	p.add_child(strip("Your academy", a.title))
	p.add_child(loose(Ui.text(a.note, "small", Look.MUTED)))
	for d: Dictionary in a.drivers:
		p.add_child(_mine(d))
	p.add_child(strip("Could join"))
	if a.could_join.is_empty():
		p.add_child(loose(Ui.text("Nobody right now. Your academy keeps looking.", "body", Look.MUTED)))
	for d: Dictionary in a.could_join:
		p.add_child(_driver_card(d, {"under": "Age %d" % d.age,
			"buttons": [button("Sign up", d.name, _ask_join.bind(d))]}))


func _mine(d: Dictionary) -> Control:
	var buttons := [button("Race seat", "for %s" % d.name, func() -> void: act("open_talks", {"driver_id": d.id, "start": d.start}))]
	if d.no_talks != "":
		buttons[0].set_enabled(false)
	if d.release != null:
		buttons.push_front(button("Let go", d.name, _ask_release.bind(d), "limit"))
	buttons.push_front(button("Train", d.name, _open_training.bind(d), "plain"))
	return _driver_card(d, {"under": "Age %d" % d.age, "buttons": buttons})


func _ask_join(d: Dictionary) -> void:
	ask("Add %s to your academy?" % d.name, "Only your team can sign them while they are here, and they learn faster.",
		[money_effect(d.effect)], "Add to the academy", func() -> void: act("join_academy", {"driver_id": d.id}), d.blocked)
