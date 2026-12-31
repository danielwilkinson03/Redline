extends TeamPage
## Headquarters: five buildings, one builder.


func build() -> void:
	header("Headquarters", true, balance(data.money))
	var p := wide_page()
	if data.get("building") != null:
		p.add_child(strip("Expanding: " + data.building.title, data.building.when))
		p.add_child(loose(Gauge.make(data.building.progress)))
	else:
		p.add_child(strip("Your buildings", "The builders are free"))
	for b: Dictionary in data.buildings:
		var full: bool = b.level >= b.max_level
		p.add_child(card(emblem(b.icon, "", b.level < 1), {"name": b.title, "title": "Level %d of %d" % [b.level, b.max_level],
			"rows": [_levels(b.level, b.max_level), Ui.text(b.now, "body")],
			"facts": [["Next level", "Fully expanded"]] if full else [["Next level", Look.money(b.cost), Look.LIMIT if b.cost > data.money else Look.CREAM], ["Takes", b.time]],
			"buttons": [] if full else [button("Expand" if b.level > 0 else "Build", b.title, _ask_expand.bind(b))]}))


func _levels(level: int, most: int) -> Control:
	var r := Ui.row([], 10)
	for i in most:
		var c := ColorRect.new()
		c.color = Look.lit(Look.accent) if i < level else Look.LINE
		c.custom_minimum_size.y = 18
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(c)
	return r


func _ask_expand(b: Dictionary) -> void:
	var blocked := ""
	if data.get("building") != null:
		blocked = "The builders are busy"
	elif b.cost > data.money:
		blocked = "Too expensive right now"
	ask("%s to level %d?" % [b.title, b.level + 1], "It takes %s, and work on other buildings has to wait." % b.time,
		shifts(b.changes) + [money_effect(b.effect)], "Expand for %s" % Look.money(b.cost),
		func() -> void: decide("expand_building", {"id": b.id}), blocked)
