class_name StrategyPanel
extends VBoxContainer
## Everything the player can tell one driver during a race: how hard to push, when to stop and for
## which tires, and how to treat the teammate. put() keeps its gauges live while it is open.

signal ordered(command: Dictionary)
signal done

var _car := ""
var _booked: Variant = null
var _where: Label
var _tire: TireMark
var _tire_words: Label
var _tire_gauge: Gauge
var _fuel_words: Label
var _fuel_gauge: Gauge
var _pace: Choice
var _tires: Choice
var _crew: Choice
var _rejoin: Label
var _pit: Tap
var _pit_title: Label
var _cancel: Tap
var _orders: Choice


static func make(data: Dictionary, car_id: String) -> StrategyPanel:
	var p := StrategyPanel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_constant_override("separation", 36)
	p._car = car_id
	p._build(data)
	return p


func _build(data: Dictionary) -> void:
	var who: Dictionary = data.cars[_car]
	var pit: Dictionary = data.pit[_car]
	_booked = pit.get("booked")
	_where = Ui.text("", "body", Look.MUTED)
	var title := DriverPanel._line(who.name, "title", Look.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(Ui.row([Portrait.make(who.get("person", who.name), Look.col(who.color), 148), Ui.col([title, _where], 0)], 28))

	_tire = TireMark.make("steady", 88)
	_tire_words = Ui.text("", "strong")
	_tire_gauge = Gauge.make(0, -1, 0.2, true, 48)
	_fuel_words = Ui.text("", "strong", Look.CREAM, false)
	_fuel_gauge = Gauge.make(0, -1, 0.0, true, 48)
	var fuel := Ui.col([_fuel_words, _fuel_gauge], 4)
	fuel.size_flags_stretch_ratio = 0.5
	add_child(Ui.row([_tire, Ui.col([_tire_words, _tire_gauge], 4), fuel], 28))

	_pace = Choice.make([
		{"id": "save", "title": "Conserve", "note": "Spare the tires"},
		{"id": "steady", "title": "Neutral", "note": "Hold the plan"},
		{"id": "attack", "title": "Push", "note": "Spend the tires"},
	], "")
	_pace.picked.connect(func(id: String) -> void: ordered.emit({"type": "pace", "car_id": _car, "value": id}))
	add_child(Ui.col([Ui.text("Pace", "strong"), _pace], 12))

	_rejoin = Ui.text("", "body", Look.MUTED)
	_tires = Choice.make(pit.tires, _booked.tire if _booked != null else pit.suggested)
	_crew = Choice.make([
		{"id": "careful", "title": "Careful", "note": pit.careful},
		{"id": "quick", "title": "Quick", "note": pit.quick},
	], _booked.crew if _booked != null else "careful")
	_pit_title = Ui.text("", "button")
	_pit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pit = Tap.make(_pit_title, "main", "Pit")
	_pit.tapped.connect(func() -> void:
		done.emit()
		ordered.emit({"type": "pit", "car_id": _car, "tire": _tires.chosen, "crew": _crew.chosen}))
	_cancel = Tap.words("Cancel the stop").then(func() -> void:
		done.emit()
		ordered.emit({"type": "cancel_pit", "car_id": _car}))
	_cancel.custom_minimum_size.x = 10
	_cancel.size_flags_stretch_ratio = 0.6
	add_child(Ui.col([Ui.text("Pit stop", "strong"), _rejoin, _tires, _crew, Ui.row([_pit, _cancel], 16)], 12))

	var other := ""
	for id: String in data.mine:
		if id != _car:
			other = data.cars[id].name
	if other != "":
		var can_let_by: bool = data.get("can_let_by", {}).get(_car, true)
		_orders = Choice.make([
			{"id": "none", "title": "Race freely", "note": "They may fight each other"},
			{"id": "hold", "title": "Hold position", "note": "Costs trust if it holds up the faster one"},
			{"id": "let_by", "title": "Let %s by" % other, "enabled": can_let_by,
				"note": "Gives up the place and costs trust" if can_let_by else "Only the car in front can give way"},
		], data.get("orders", {}).get(_car, "none"))
		_orders.picked.connect(func(id: String) -> void: ordered.emit({"type": "order", "car_id": _car, "value": id}))
		add_child(Ui.col([Ui.text("Team orders", "strong"), _orders], 12))
	add_child(Tap.words("Back to the race", "bare").then(func() -> void: done.emit()))
	put(data)


func put(data: Dictionary) -> void:
	var me: Dictionary = {}
	for c: Dictionary in data.state.cars:
		if c.car_id == _car:
			me = c
	if me.is_empty():
		return
	var pit: Dictionary = data.pit[_car]
	var in_pits: bool = me.status in ["pit_lane", "pit_box"]
	_where.text = "%s, in the pits" % Look.ordinal(int(me.position)) if in_pits else Look.ordinal(int(me.position))
	var low := floori(me.tire_laps_low)
	var high := ceili(me.tire_laps_high)
	_tire.put(me.tire, 1.0 - me.tire_wear)
	_tire_words.text = laps_left(low, high)
	# The gauges cover the race that is left, so a full one means "to the end".
	var run: float = me.lap - 1 + clampf(me.lap_m / data.track_length_m, 0.0, 1.0)
	var span := maxf(data.state.laps - run, 0.05)
	# Red once as few as two laps may be left.
	_tire_gauge.limit = 2.05 / span
	_tire_gauge.put(me.tire_laps_low / span, me.tire_laps_high / span)
	var spare: float = me.fuel_laps - span
	_fuel_words.text = "Fuel %+.1f" % spare
	_fuel_words.add_theme_color_override("font_color", Look.LIMIT if spare < 0.0 else Look.CREAM)
	_fuel_gauge.put(me.fuel_laps / span)
	_pace.put(me.pace)
	var can_stop: bool = me.status == "racing" and pit.get("can_stop", true)
	_booked = pit.get("booked")
	var booked: bool = _booked != null and not in_pits
	if in_pits:
		_rejoin.text = "The crew is at work on this stop."
	elif booked:
		_rejoin.text = "%s, for %s tires. Choose again to change it." % [pit.get("soon", "Pits this lap"), TireMark.NAMES[_booked.tire].to_lower()]
	else:
		_rejoin.text = pit.rejoin if can_stop else pit.hint
	_pit_title.text = "Change the stop" if booked else pit.get("when", "Pit at the end of this lap")
	_pit.button.accessibility_name = _pit_title.text
	_pit.set_enabled(can_stop)
	_cancel.visible = booked


static func laps_left(low: int, high: int) -> String:
	if high <= 0:
		return "Tires worn out"
	if low == high:
		return "%d %s left" % [low, "lap" if low == 1 else "laps"]
	return "%d to %d laps left" % [low, high]
