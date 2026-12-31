extends UiScreen
## The pit wall. The top is an open window onto the live 3D race; everything you
## press is below it. show_data() may be called many times a second: it changes
## the words and gauges in place and never rebuilds a button.
##
## Hand the 3D race, a Control, to mount_view(). It fills RaceWindow, which is
## about 1280 x 1600 on a Pixel 9 Pro with the lap and weather over its top 330.

const ROWS := 5
const PACES := [
	{"id": "save", "title": "Conserve", "note": "Spare the tires"},
	{"id": "steady", "title": "Neutral", "note": "Hold the plan"},
	{"id": "attack", "title": "Push", "note": "Spend the tires"},
]

var car := ""
## The button once the race is over, and the screen it opens.
var done_words := "See what decided it"
var done_screen := "debrief"

var _view: Control
var _map: TrackMap
var _lap: Label
var _weather: Label
var _weather_icon: TextureRect
var _pause: Tap
var _speed: Tap
var _speed_words: Label
var _controls: VBoxContainer
var _call_box: VBoxContainer
var _call_id := ""
var _over := false
var _pause_sheet: Sheet
var _rows: Array[TimingRow] = []
var _tabs: CarTabs
var _tire: TireMark
var _tire_words: Label
var _tire_gauge: Gauge
var _fuel_words: Label
var _fuel_gauge: Gauge
var _pace: Choice
var _pit: Tap
var _pit_title: Label
var _pit_note: Label
var _mounted: Control
var _strip: Control
var _radio: PanelContainer
var _radio_words: Label
var _radio_id := ""


func show_data(new_data: Dictionary) -> void:
	data = new_data
	if not is_node_ready():
		return
	if _view == null:
		_show()
	else:
		_update()


## Where the 3D race can be seen, in screen units.
func view_rect() -> Rect2:
	return _view.get_global_rect() if _view != null else Rect2()


## How much of the race window the lap and weather cover.
func strip_height() -> float:
	return _strip.size.y if _strip != null else 0.0


## Opens the pause panel, as the button does.
func pause() -> void:
	if not _over and not (is_instance_valid(_pause_sheet) and not _pause_sheet.is_queued_for_deletion()):
		_open_pause()


## True while the player is choosing something, so the race can wait for them.
func is_deciding() -> bool:
	if not _over and _call_id != "":
		return true
	return get_children().any(func(c: Node) -> bool: return c is Sheet and not c.is_queued_for_deletion())


## Switches to one of the player's cars, such as when it is tapped in the 3D race.
func choose_car(id: String) -> void:
	if id == car or not id in data.mine:
		return
	car = id
	_tabs.choose(id)
	act("select_car", {"car_id": id})
	_update()


func mount_view(control: Control) -> void:
	_mounted = control
	if _view != null:
		_place_view()


func _place_view() -> void:
	if _map != null:
		_map.queue_free()
		_map = null
	_mounted.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_mounted)
	_view.move_child(_mounted, 0)


func build() -> void:
	if car == "":
		car = data.mine[0]
	_view = Control.new()
	_view.name = "RaceWindow"
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_view)
	if _mounted != null:
		_place_view()
	elif data.has("track_points"):
		# Until the 3D race is connected: the same ribbons, on a flat map.
		_map = TrackMap.make(data.track_points, 0)
		_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_map.offset_top = safe_insets(self).x + 170
		_map.road_width = 34
		_map.road = Look.PANEL
		_map.ribbon = 0.045
		_map.ribbon_width = 13
		_map.inset = 40
		_view.add_child(_map)
	_strip = _top_strip()
	_view.add_child(_strip)
	_view.add_child(_radio_strip())
	var camera := Tap.glyph("monitor", "Change camera").then(func() -> void: act("camera"))
	camera.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	camera.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_view.add_child(camera)

	var low := PanelContainer.new()
	var b := Look.box(Look.NIGHT, 0, Look.MARGIN, 20)
	b.content_margin_bottom = 28 + safe_insets(self).y
	low.add_theme_stylebox_override("panel", b)
	_root.add_child(low)
	_controls = Ui.col([], 26)
	_call_box = Ui.col([], 26)
	_call_box.visible = false
	low.add_child(Ui.col([_timing(), _controls, _call_box], 26))
	_tabs = CarTabs.make(_tab_data(), car)
	_tabs.picked.connect(func(id: String) -> void:
		car = id
		act("select_car", {"car_id": id})
		_update())
	_controls.add_child(_tabs)
	_controls.add_child(_condition())
	_pace = Choice.make(PACES, "")
	_pace.picked.connect(func(id: String) -> void: act("command", {"type": "pace", "car_id": car, "value": id}))
	_controls.add_child(_pace)
	_pit_title = Ui.text("", "button", Look.CREAM)
	_pit_note = Ui.text("", "small", Look.CREAM)
	_pit = Tap.make(Ui.row([Ui.icon("pit", 72, Look.CREAM), Ui.col([_pit_title, _pit_note], 0)], 28), "main", "Pit stop")
	_pit.size_flags_stretch_ratio = 2.6
	_pit.tapped.connect(_open_pit)
	var orders := Tap.words("Orders").then(_open_orders)
	orders.custom_minimum_size.x = 10
	_controls.add_child(Ui.row([_pit, orders], 16))
	_update()


func _top_strip() -> Control:
	_lap = Ui.text("", "head", Look.CREAM, false)
	_weather_icon = Ui.icon("cloud", 60)
	_weather = Ui.text("", "small")
	_pause = Tap.glyph("pause", "Pause").then(_open_pause)
	_speed_words = Ui.text("1x", "head", Look.CREAM, false)
	_speed_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speed = Tap.make(_speed_words, "bare", "Race speed").then(func() -> void:
		act("speed", {"value": {1: 2, 2: 4}.get(int(data.get("speed", 1)), 1)}))
	_speed.custom_minimum_size = Vector2(Look.TAP, Look.TAP)
	_speed.size_flags_horizontal = Control.SIZE_SHRINK_END
	var words := Ui.col([_lap, Ui.row([_weather_icon, _weather], 16)], 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var strip := PanelContainer.new()
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Look.box(Color(Look.NIGHT, 0.78), 0, 0, 12)
	b.content_margin_left = Look.MARGIN
	b.content_margin_right = 32
	b.content_margin_top = safe_insets(self).x + 12
	strip.add_theme_stylebox_override("panel", b)
	strip.add_child(Ui.row([words, _speed, _pause], 0))
	return strip


## One line from the pit wall over the bottom of the race window.
func _radio_strip() -> Control:
	_radio_words = Ui.text("", "strong")
	_radio = PanelContainer.new()
	_radio.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_radio.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.add_theme_stylebox_override("panel", Look.box(Color(Look.NIGHT, 0.85), 0, Look.MARGIN, 24))
	_radio.add_child(Ui.row([Ui.icon("radio", 60), _radio_words], 24))
	_radio.visible = false
	return _radio


func _timing() -> Control:
	_rows.clear()
	var c := Ui.col([], 0)
	for i in ROWS:
		var r := TimingRow.make({}, 84)
		_rows.append(r)
		c.add_child(r)
	return c


func _condition() -> Control:
	_tire = TireMark.make("steady", 72)
	_tire_words = Ui.text("", "strong")
	_tire_gauge = Gauge.make(0, -1, 0.2, true, 56)
	_fuel_words = Ui.text("", "strong", Look.CREAM, false)
	_fuel_gauge = Gauge.make(0, -1, 0.0, true, 56)
	var fuel := Ui.col([_fuel_words, _fuel_gauge], 8)
	fuel.size_flags_stretch_ratio = 0.5
	return Ui.row([_tire, Ui.col([_tire_words, _tire_gauge], 8), fuel], 32)


func _state_of(id: String) -> Dictionary:
	for c: Dictionary in data.state.cars:
		if c.car_id == id:
			return c
	return {}


func _tab_data() -> Array:
	return data.mine.map(func(id: String) -> Dictionary:
		var who: Dictionary = data.cars[id]
		var s := _state_of(id)
		return {"car_id": id, "name": who.name, "color": who.color, "big": "P%d" % s.get("position", 0),
			"note": _where(s)})


func _where(s: Dictionary) -> String:
	match s.get("status", ""):
		"pit_lane", "pit_box": return "In the pits"
		"out": return "Out of the race"
		"finished": return "Finished"
	return {"save": "Conserving", "steady": "Neutral", "attack": "Pushing"}.get(s.get("pace", ""), "")


func _update() -> void:
	var state: Dictionary = data.state
	_lap.text = "Lap %d of %d" % [state.lap, state.laps]
	_weather.text = data.weather.words
	var pic := "res://ui/assets/icons/%s.svg" % data.weather.icon
	if ResourceLoader.exists(pic) and _weather_icon.texture.resource_path != pic:
		_weather_icon.texture = load(pic)
	_speed_words.text = "%dx" % data.get("speed", 1)

	if _map != null:
		_map.put(state.cars.filter(func(c: Dictionary) -> bool: return c.status != "out").map(func(c: Dictionary) -> Dictionary:
			return {"t": c.lap_m / data.track_length_m, "color": data.cars[c.car_id].color, "mine": c.car_id in data.mine}))

	var me := _state_of(car)
	var first := clampi(int(me.get("position", 1)) - 3, 0, maxi(state.cars.size() - ROWS, 0))
	for i in ROWS:
		_rows[i].visible = first + i < state.cars.size()
		if _rows[i].visible:
			var c: Dictionary = state.cars[first + i]
			var who: Dictionary = data.cars[c.car_id]
			_rows[i].put({"pos": c.position, "name": who.name, "color": who.color, "tire": c.tire,
				"tire_left": 1.0 - c.tire_wear if c.car_id in data.mine else -1.0,
				"mine": c.car_id in data.mine, "gap": _gap(c)})
	_tabs.put(_tab_data())

	if not me.is_empty():
		var running: bool = me.status == "racing"
		_tire.put(me.tire, 1.0 - me.tire_wear)
		var low := floori(me.tire_laps_low)
		var high := ceili(me.tire_laps_high)
		_tire_words.text = "Tires worn out" if high <= 0 else ("%d laps left" % low if low == high else "%d to %d laps left" % [low, high])
		# The gauge covers the race that is left, so a full gauge means "to the end".
		var run: float = me.lap - 1 + clampf(me.lap_m / data.track_length_m, 0.0, 1.0)
		var span := maxf(state.laps - run, 0.05)
		# Red once as few as two laps may be left.
		_tire_gauge.limit = 2.05 / span
		_tire_gauge.put(me.tire_laps_low / span, me.tire_laps_high / span)
		var spare: float = me.fuel_laps - span
		_fuel_words.text = "Fuel %+.1f" % spare
		_fuel_words.add_theme_color_override("font_color", Look.LIMIT if spare < 0.0 else Look.CREAM)
		_fuel_gauge.put(me.fuel_laps / span)
		_pace.put(me.pace)
		var booked: Variant = data.pit[car].get("booked")
		_pit_title.text = "Pit booked" if booked != null else "Pit stop"
		_pit_note.text = ("%s tires, tap to change" % TireMark.NAMES[booked.tire]) if booked != null else data.pit[car].hint
		_pit.set_enabled(running and data.pit[car].get("can_stop", true))
	_update_radio()
	_update_call()


func _gap(c: Dictionary) -> String:
	match c.status:
		"pit_lane", "pit_box": return "Pits"
		"out": return "Out"
	return "Leader" if c.position == 1 else "+%.1f" % c.gap_ahead_s


func _update_radio() -> void:
	var radio: Variant = data.get("radio")
	var id: String = "" if radio == null else str(radio.id)
	if id == _radio_id:
		return
	_radio_id = id
	_radio.visible = radio != null
	if radio != null:
		_radio_words.text = radio.text
		_radio_words.add_theme_color_override("font_color", Look.LIMIT if radio.get("bad", false) else Look.CREAM)
		UiSound.play("alert_warning" if radio.get("bad", false) else "radio_open")


## A call takes the place of the controls, so there is one decision on screen.
func _update_call() -> void:
	if data.state.phase == "finished":
		if not _over:
			_over = true
			_controls.visible = false
			_call_box.visible = true
			Ui.clear(_call_box)
			_call_box.add_child(Ui.text(data.get("finish", "The race is over"), "title"))
			_call_box.add_child(Tap.words(done_words, "main").then(_done))
		return
	var call: Variant = data.get("call")
	var id: String = "" if call == null else str(call.id)
	if id == _call_id:
		return
	_call_id = id
	_controls.visible = call == null
	_call_box.visible = call != null
	Ui.clear(_call_box)
	if call == null:
		return
	UiSound.play("alert_decision")
	if data.cars.has(call.get("car_id", "")):
		_call_box.add_child(Ui.row([Ui.icon("radio", 72), Ui.text(call.from, "strong", Look.MUTED)], 20))
	_call_box.add_child(Ui.text(call.text, "head"))
	if call.get("trust", "") != "":
		_call_box.add_child(Ui.text(call.trust, "body", Look.MUTED))
	var c := Choice.make(call.options, "", true)
	c.picked.connect(func(option: String) -> void: act("call", {"id": id, "option": option, "car_id": call.get("car_id", "")}))
	_call_box.add_child(c)


## Android's back button pauses, so a slip of the thumb never ends a race.
func handle_back() -> bool:
	if is_instance_valid(_pause_sheet) and not _pause_sheet.is_queued_for_deletion():
		_pause_sheet.close()
	elif super():
		pass
	elif _over:
		_done()
	else:
		_open_pause()
	return true


func _done() -> void:
	act("race_done")
	go(done_screen)


func _open_pause() -> void:
	act("pause", {"on": true})
	_pause_sheet = open_sheet(_pause_panel())
	_pause_sheet.closed.connect(func() -> void: act("pause", {"on": false}))


func _pause_panel() -> Control:
	var body := Ui.col([Ui.text("Paused", "title"),
		Tap.words("Back to the race", "main", "play").then(func() -> void: _pause_sheet.close()),
		Tap.words("End this race" if data.get("quick", false) else "Leave for now", "plain", "",
			"A quick race is not kept." if data.get("quick", false) else "Your race is kept, and Continue brings you back.").then(func() -> void:
			act("leave_race")
			go("menu")),
	], 28)
	if data.get("sample", false):
		body.add_child(Tap.words("Preview the debrief", "bare").then(func() -> void: go("debrief")))
	return body


func _open_pit() -> void:
	var for_car := car
	var pit: Dictionary = data.pit[for_car]
	var booked: Variant = pit.get("booked")
	var sheet := [null]
	var tires := Choice.make(pit.tires, booked.tire if booked != null else pit.suggested)
	var crew := Choice.make([
		{"id": "careful", "title": "Careful", "note": pit.careful},
		{"id": "quick", "title": "Quick", "note": pit.quick},
	], booked.crew if booked != null else "careful")
	var body := Ui.col([
		Ui.text("Pit %s" % data.cars[for_car].name, "title"),
		Ui.text(pit.rejoin, "body", Look.MUTED),
		Ui.col([Ui.text("Tires", "strong"), tires], 16),
		Ui.col([Ui.text("Pit crew", "strong"), crew], 16),
		Tap.words(pit.get("when", "Pit at the end of this lap"), "main").then(func() -> void:
			sheet[0].close()
			act("command", {"type": "pit", "car_id": for_car, "tire": tires.chosen, "crew": crew.chosen})),
	], 40)
	if booked != null:
		body.add_child(Tap.words("Cancel the stop").then(func() -> void:
			sheet[0].close()
			act("command", {"type": "cancel_pit", "car_id": for_car})))
	else:
		body.add_child(Tap.words("Stay out", "bare").then(func() -> void: sheet[0].close()))
	sheet[0] = open_sheet(body)


func _open_orders() -> void:
	var for_car := car
	var sheet := [null]
	var other: String = ""
	for id: String in data.mine:
		if id != for_car:
			other = data.cars[id].name
	var can_let_by: bool = data.get("can_let_by", {}).get(for_car, true)
	var c := Choice.make([
		{"id": "none", "title": "Race freely", "note": "They may fight each other."},
		{"id": "hold", "title": "Hold position", "note": "Neither car may pass the other. A faster driver held back loses some trust."},
		{"id": "let_by", "title": "Let %s by" % other, "enabled": can_let_by,
			"note": "Gives up the place. The driver may refuse, and loses trust." if can_let_by else "Only the car in front can give way."},
	], data.get("orders", {}).get(for_car, "none"), true)
	c.picked.connect(func(id: String) -> void:
		act("command", {"type": "order", "car_id": for_car, "value": id})
		sheet[0].close())
	sheet[0] = open_sheet(Ui.col([Ui.text("Orders for %s" % data.cars[for_car].name, "title"), c,
		Tap.words("Close", "bare").then(func() -> void: sheet[0].close())], 32))
