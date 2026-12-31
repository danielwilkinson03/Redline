extends TeamPage
## Car development: how good the car is, and the monthly budget three departments share to improve it.

const NAMES := {"power": "Power", "grip": "Grip", "cooling": "Cooling", "reliability": "Reliability"}


func build() -> void:
	header("Car development", true, balance(data.money))
	var p := wide_page()
	p.add_child(Ui.pad(CarPlan.make(Look.col(data.color), "", 250), Look.MARGIN, 8, Look.MARGIN))
	var ratings := NAMES.keys().map(func(a: String) -> Control:
		return score("%s (%d)" % [NAMES[a], roundi(data.car[a].rivals)], data.car[a].value))
	p.add_child(_box(Ui.col([pairs(ratings), Ui.text("Your rivals' average is in brackets.", "small", Look.MUTED)], 14), Look.DEEP, 28))
	if data.stopped:
		p.add_child(loose(Ui.text("The departments have stopped work until the team is out of debt.", "body", Look.LIMIT)))
	p.add_child(strip("Budget each month"))
	p.add_child(loose(Ui.col([
		_stepper(Look.money(data.monthly), "budget", data.can_lower, data.can_raise, func(by: int) -> void: act("try_budget", {"by": by})),
		Ui.text("Teams in this series usually spend %s." % Look.money(data.usual), "small", Look.MUTED),
	], 16)))
	p.add_child(strip("Departments", "In green, what this budget should add in a month"))
	for d: Dictionary in data.departments:
		p.add_child(_department(d))
	footer([money_effect(data.effect),
		Tap.words("Set the budget" if data.changed else "The budget is set", "main" if data.changed else "plain")
			.set_enabled(data.changed).then(func() -> void: decide("set_budget"))])


func _department(d: Dictionary) -> Control:
	var rows: Array = [Ui.text(d.note, "small", Look.MUTED)]
	for a: String in d.areas:
		rows.append(Ui.fact(NAMES[a], "+%.1f" % data.car[a].gain, Look.GAIN if data.car[a].gain >= 0.05 else Look.CREAM))
	var c := card(face_of(d.engineer_id, "staff") if d.engineer_id != "" else emblem("help", "", true), {
		"name": d.engineer, "icon": d.icon, "title": d.title, "rows": rows, "facts": [["Each month", Look.money(d.spend)]]})
	var share := _stepper("%d%%" % d.share, d.title, d.can_lower, d.can_raise, func(by: int) -> void: act("try_share", {"id": d.id, "by": by}))
	return Ui.col([c, loose(share)], 0)


## Less, a number, and More.
func _stepper(value: String, what: String, can_lower: bool, can_raise: bool, moved: Callable) -> Control:
	var number := Ui.text(value, "bignum")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Ui.row([button("Less", "for %s" % what, moved.bind(-1), "plain").set_enabled(can_lower), number,
		button("More", "for %s" % what, moved.bind(1), "plain").set_enabled(can_raise)], 24)
