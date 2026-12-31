extends UiScreen
## The car: how good it is, and the monthly budget three departments share to improve it.

const NAMES := {"power": "Power", "grip": "Grip", "cooling": "Cooling", "reliability": "Reliability"}


func build() -> void:
	header("Car development", false, balance(data.money))
	var p := page()
	p.add_child(CarPlan.make(Look.col(data.color), "", 300))
	var stats := Ui.col([], 24)
	for a: String in NAMES:
		stats.add_child(_stat(NAMES[a], data.car[a]))
	p.add_child(stats)
	p.add_child(Ui.text("In brackets, your rivals' average. In green, what this budget should add in a month.", "small", Look.MUTED))
	if data.stopped:
		p.add_child(Ui.panel(Ui.text("The departments have stopped work until the team is out of debt.", "body", Look.LIMIT)))
	p.add_child(Ui.col([
		Ui.text("Budget each month", "head"),
		_stepper(Look.money(data.monthly), "budget", data.can_lower, data.can_raise, func(by: int) -> void: act("try_budget", {"by": by})),
		Ui.text("Teams in this series usually spend %s." % Look.money(data.usual), "small", Look.MUTED),
	], 16))
	p.add_child(Ui.text("Share it out", "head"))
	for d: Dictionary in data.departments:
		p.add_child(Ui.panel(Ui.col([
			Ui.fact(d.title, Look.money(d.spend)),
			Ui.text("%s. %s. Improves %s." % [d.engineer, d.note, " and ".join(d.areas)], "small", Look.MUTED),
			_stepper("%d%%" % d.share, d.title, d.can_lower, d.can_raise, func(by: int) -> void: act("try_share", {"id": d.id, "by": by})),
		], 16)))
	footer([money_effect(data.effect),
		Tap.words("Set the budget" if data.changed else "The budget is set", "main" if data.changed else "plain")
			.set_enabled(data.changed).then(func() -> void: decide("set_budget"))])


func _stat(label: String, s: Dictionary) -> Control:
	var top := Ui.row([Ui.text(label, "body", Look.MUTED)], 16)
	if s.gain >= 0.05:
		top.add_child(Ui.text("+%.1f" % s.gain, "strong", Look.GAIN, false))
	top.add_child(Ui.text("%d (%d)" % [roundi(s.value), roundi(s.rivals)], "num", Look.CREAM, false))
	return Ui.col([top, Gauge.make(s.value / 100.0)], 4)


## Less, a number, and More.
func _stepper(value: String, what: String, can_lower: bool, can_raise: bool, moved: Callable) -> Control:
	var number := Ui.text(value, "bignum")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var less := Tap.words("Less").set_enabled(can_lower).then(moved.bind(-1))
	var more := Tap.words("More").set_enabled(can_raise).then(moved.bind(1))
	less.button.accessibility_name = "Less for %s" % what
	more.button.accessibility_name = "More for %s" % what
	return Ui.row([less, number, more], 24)
