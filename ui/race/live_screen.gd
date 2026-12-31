class_name LiveScreen
extends UiScreen
## What the race and live qualifying share: both drivers at the top, the circuit in the middle with
## a few rows of timing and the radio over its foot, and the playback bar at the bottom.
##
## show_data() may be called many times a second: it changes words in place and never rebuilds a
## button. Hand the live view, a Control, to mount_view(). A screen fills in the functions under
## "For each screen to fill in".

const ROWS := 3
## How long a change of place keeps its arrow, in race seconds.
const ARROW_S := 12.0
const CARD_MS := 6000

var car := ""
var speeds: Array = [1, 2, 4]

var _view: Control
var _map: TrackMap
var _mounted: Control
var _plate: Label
var _strip: Control
var _weather: Label
var _weather_icon: TextureRect
var _panels := {}
var _table: TimingTable
var _foot: Control
var _radio_title: Label
var _radio_words: Label
var _radio_id := ""
var _whole: Tap
var _lights: StartLights
var _paused_card: Control
var _paused_by_hand := false
var _bar: PlaybackBar
var _done_bar: ActionBar
var _over := false
var _pause_sheet: Sheet
## Holds a page over the whole screen, such as Live timings, and a question over that.
var _pages: Control
var _question: Control
var _timings: TimingTable
var _call_id := ""
var _dilemma: DilemmaPage
var _places := {}
var _moves := {}
var _best := 0.0
var _best_card: PanelContainer
var _best_until := 0


func show_data(new_data: Dictionary) -> void:
	data = new_data
	if not is_node_ready():
		return
	if _view == null:
		_show()
	else:
		_update()


# --- For each screen to fill in -----------------------------------------------------------------

## The line across the top, such as "Lap 7 of 16".
func plate_words() -> String:
	return ""


## The line under the drivers, such as the name of the track.
func title_words() -> String:
	return ""


## See DriverPanel.put().
func panel_of(_id: String, _state: Dictionary) -> Dictionary:
	return {}


func press_panel(_id: String) -> void:
	pass


## Columns and one row of the timing tables, as TimingTable takes them.
func columns(_everything := false) -> Array:
	return []


func row_of(_state: Dictionary) -> Dictionary:
	return {}


## {time, car_id} of the fastest lap so far, or {}.
func fastest() -> Dictionary:
	return {}


## Buttons under "Paused", besides the way back to racing.
func pause_choices() -> Array:
	return []


## Extra buttons beside the circuit.
func side_buttons() -> Array:
	return []


func is_over() -> bool:
	return data.state.phase == "finished"


func over_words() -> String:
	return ""


## The bottom bar once it is over.
func over_button() -> Tap:
	return null


## False while the screen shows an ordinary page instead, such as the grid after qualifying.
func is_live() -> bool:
	return true


# --- For the app, help and the connector --------------------------------------------------------

## Where the live view can be seen, in screen units.
func view_rect() -> Rect2:
	return _view.get_global_rect() if _view != null else Rect2()


func strip_height() -> float:
	return _strip.get_rect().end.y if _strip != null else 0.0


## How much of the view the timing rows and the radio hide.
func foot_height() -> float:
	return _foot.size.y if _foot != null else 0.0


## Where a card of help can lie: over the timing, so neither the circuit nor the buttons are hidden.
func card_bottom() -> float:
	return size.y - safe_insets(self).y - 24.0 if _call_id != "" else view_rect().end.y - 24.0


## True while a panel or page is open that the player is busy with, other than a question.
func is_busy() -> bool:
	return _has_sheet() or (_pages != null and _pages.get_child_count() > 0)


## True while the player is choosing something, so the race can wait for them.
func is_deciding() -> bool:
	return (not _over and _call_id != "") or _has_sheet() or _page_waits()


## Whether the page that is open is a decision.
func _page_waits() -> bool:
	return false


func _has_sheet() -> bool:
	return get_children().any(func(c: Node) -> bool: return c is Sheet and not c.is_queued_for_deletion())


## Opens the pause panel, as Android's back button does.
func pause() -> void:
	if not _over and not _pause_is_open():
		_open_pause()


func _pause_is_open() -> bool:
	return is_instance_valid(_pause_sheet) and not _pause_sheet.is_queued_for_deletion()


## Moves the view to one of the player's cars, such as when it is tapped on the track.
func choose_car(id: String) -> void:
	if id == car or not id in data.mine:
		return
	car = id
	act("select_car", {"car_id": id})
	_update()


func mount_view(control: Control) -> void:
	_mounted = control
	if _view != null:
		_place_view()


## The live view is showing the whole circuit, or has been moved in closer.
func whole_track_shown(whole: bool) -> void:
	if _whole != null:
		_whole.visible = not whole


func _place_view() -> void:
	if _map != null:
		_map.queue_free()
		_map = null
	_mounted.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_mounted)
	_view.move_child(_mounted, 0)


# --- Building -----------------------------------------------------------------------------------

func build() -> void:
	if car == "":
		car = data.mine[0]
	_root.add_child(_drivers())
	var title := Ui.text(title_words(), "strong")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(Ui.panel(title, Look.PANEL, Look.MARGIN, 10))
	_view = Control.new()
	_view.name = "RaceWindow"
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_view)
	if _mounted != null:
		_place_view()
	elif data.has("track_points"):
		# Until the live view is connected: the same circuit on a flat map.
		_map = TrackMap.make(data.track_points, 0)
		_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_map.offset_top = 150
		_map.offset_bottom = -500
		_map.road_width = 34
		_map.road = Look.PANEL
		_map.ribbon = 0.045
		_map.ribbon_width = 13
		_map.inset = 40
		_view.add_child(_map)
	_over_the_view()
	_bar = PlaybackBar.make(speeds, data.mine.size() > 1, roundi(safe_insets(self).y))
	_bar.timings.connect(_open_timings)
	_bar.paused.connect(func() -> void: _set_paused(true))
	_bar.played.connect(func(speed: int) -> void:
		if speed != int(data.get("speed", 1)):
			act("speed", {"value": speed})
		_set_paused(false))
	_bar.swapped.connect(func() -> void: choose_car(data.mine[(data.mine.find(car) + 1) % data.mine.size()]))
	_root.add_child(_bar)
	_pages = _layer()
	_question = _layer()
	_update()


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


## Both drivers side by side, with the lap or the clock between them.
func _drivers() -> Control:
	var both := Ui.row([], 24)
	for i in data.mine.size():
		var id: String = data.mine[i]
		var p := DriverPanel.make(data.cars[id], i == 1)
		p.picked.connect(choose_car.bind(id))
		p.pressed.connect(func() -> void: press_panel(id))
		_panels[id] = p
		both.add_child(p)
	_plate = Ui.text("", "strong", Look.CREAM, false)
	_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.custom_minimum_size.x = 380
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var b := SlantBox.make(Look.RAISED, 20, 20)
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", b)
	plate.add_child(_plate)
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := Look.box(Look.DEEP, 0, 24, 8)
	back.content_margin_top = safe_insets(self).x
	box.add_theme_stylebox_override("panel", back)
	box.add_child(both)
	box.add_child(plate)
	return box


## The weather, buttons, timing rows and radio that lie over the circuit.
func _over_the_view() -> void:
	_weather_icon = Ui.icon("cloud", 60)
	_weather = Ui.text("", "small")
	_weather.custom_minimum_size.x = 500
	_strip = Ui.panel(Ui.row([_weather_icon, _weather], 16), Color(Look.DEEP, 0.86), 24, 14)
	_strip.position = Vector2(20, 20)
	_view.add_child(_strip)

	var side := Ui.col([], 16)
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.offset_top = 20
	side.offset_right = -20
	for b: Tap in [Tap.glyph("help", "Help", "plain").then(func() -> void: act("help")),
			Tap.glyph("monitor", "Change camera", "plain").then(func() -> void: act("camera"))] + side_buttons():
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		side.add_child(b)
	_view.add_child(side)

	_lights = StartLights.new()
	var middle := Ui.col([_lights], 24)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.offset_top = 190
	_lights.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_view.add_child(middle)

	_foot = PanelContainer.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_theme_stylebox_override("panel", Look.box(Color.TRANSPARENT, 0, 0, 0))
	_foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var titles := Ui.panel(TimingTable.heading(columns()), Color(Look.DEEP, 0.86), 0, 4)
	_table = TimingTable.make(columns(), ROWS)
	_radio_title = Ui.text("Team radio", "head", Look.MUTED, false)
	_radio_words = Ui.text("", "strong")
	_radio_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Always room for two lines, so nothing jumps when a message comes.
	_radio_words.custom_minimum_size.y = Look.size("strong") * 2.5
	_radio_words.max_lines_visible = 2
	_radio_words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var radio := Ui.panel(Ui.row([Ui.icon("radio", 72), Ui.col([_radio_title, _radio_words], 0)], 28), Color(Look.DEEP, 0.92), 32, 12)
	_foot.add_child(Ui.col([titles, _table, radio], 4))
	_view.add_child(_foot)

	_whole = Tap.words("Whole track").then(func() -> void: act("whole_track"))
	_whole.custom_minimum_size.x = 360
	_whole.visible = false
	_best_card = PanelContainer.new()
	_best_card.visible = false
	_best_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var above := Ui.row([_whole, Ui.stretch(), _best_card], 24)
	above.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	above.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for part: Control in [_whole, _best_card]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		part.size_flags_vertical = Control.SIZE_SHRINK_END
	_view.add_child(above)
	_foot.resized.connect(func() -> void:
		above.offset_left = 20
		above.offset_right = -20
		above.offset_bottom = -_foot.size.y - 20)

	_paused_card = CenterContainer.new()
	_paused_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paused_card.offset_bottom = -420
	_paused_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := Ui.text("Paused", "title")
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var inside := Ui.col([words] + pause_choices(), 24)
	inside.custom_minimum_size.x = 620
	_paused_card.add_child(Ui.panel(inside, Color(Look.DEEP, 0.92)))
	_paused_card.visible = false
	_view.add_child(_paused_card)


# --- Keeping it up to date ----------------------------------------------------------------------

func _state_of(id: String) -> Dictionary:
	for c: Dictionary in data.state.cars:
		if c.car_id == id:
			return c
	return {}


func _update() -> void:
	var state: Dictionary = data.state
	_plate.text = plate_words()
	_weather.text = data.weather.words
	var pic := "res://ui/assets/icons/%s.svg" % data.weather.icon
	if ResourceLoader.exists(pic) and _weather_icon.texture.resource_path != pic:
		_weather_icon.texture = load(pic)
	if _map != null:
		_map.put(state.cars.filter(func(c: Dictionary) -> bool: return c.get("status", "racing") != "out" and c.get("on_track", true)).map(func(c: Dictionary) -> Dictionary:
			return {"t": c.lap_m / data.track_length_m, "color": data.cars[c.car_id].color, "mine": c.car_id in data.mine}))
	_note_moves()
	for id: String in _panels:
		var s := _state_of(id)
		if not s.is_empty():
			_panels[id].put(panel_of(id, s).merged({"followed": id == car and data.mine.size() > 1}))
	var me := _state_of(car)
	var from := TimingTable.window(int(me.get("position", 1)) - 1, ROWS, state.cars.size())
	_table.put(state.cars.slice(from, from + ROWS).map(_row))
	if is_instance_valid(_timings):
		_timings.put(state.cars.map(_row))
	_bar.put(data.get("paused", false), int(data.get("speed", 1)), data.cars[car].name)
	_paused_by_hand = _paused_by_hand and data.get("paused", false)
	_paused_card.visible = _paused_by_hand and not _over
	_lights.put(int(data.get("lights", -1)))
	_update_radio()
	_update_fastest()
	_update_over()


func _row(s: Dictionary) -> Dictionary:
	var who: Dictionary = data.cars[s.car_id]
	return {"pos": s.position, "name": who.name, "color": who.color, "mine": s.car_id in data.mine,
		"move": _moves.get(s.car_id, [0, 0.0])[0]}.merged(row_of(s))


## Remembers who has just gained or lost a place.
func _note_moves() -> void:
	var now: float = data.state.t
	for s: Dictionary in data.state.cars:
		var id: String = s.car_id
		var before := int(_places.get(id, s.position))
		if before != int(s.position):
			_moves[id] = [signi(before - int(s.position)), now]
		elif _moves.has(id) and now - _moves[id][1] > ARROW_S:
			_moves.erase(id)
		_places[id] = int(s.position)


func _update_radio() -> void:
	if _over:
		return
	var radio: Variant = data.get("radio")
	var id: String = "" if radio == null else str(radio.id)
	if id == _radio_id:
		return
	_radio_id = id
	if radio == null:
		# The last message stays readable until the next one.
		for l: Label in [_radio_title, _radio_words]:
			l.add_theme_color_override("font_color", Look.MUTED)
		return
	_radio_title.text = radio.get("title", "Team radio")
	_radio_title.add_theme_color_override("font_color", Look.LIMIT if radio.get("bad", false) else Look.lit(Look.accent))
	_radio_words.text = radio.text
	_radio_words.add_theme_color_override("font_color", Look.LIMIT if radio.get("bad", false) else Look.CREAM)
	if not radio.get("quiet", false):
		UiSound.play("alert_warning" if radio.get("bad", false) else "radio_open")


## Shows a new fastest lap for a moment. The first one is only the first lap, so it isn't news.
func _update_fastest() -> void:
	var found := fastest()
	if not found.is_empty() and (_best <= 0.0 or found.time < _best - 0.0005):
		if _best > 0.0:
			var who: Dictionary = data.cars[found.car_id]
			Ui.clear(_best_card)
			var words := Ui.col([Ui.text("Fastest lap", "small", Look.MUTED, false), Ui.text(who.name, "strong", Look.lit(Look.col(who.color)), false),
				Ui.text(lap_words(found.time), "num", Look.CREAM, false)], 0)
			for l: Label in words.get_children():
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			words.custom_minimum_size.x = 300
			_best_card.add_theme_stylebox_override("panel", Look.box(Color(Look.DEEP, 0.92), Look.RADIUS, 24, 12))
			_best_card.add_child(Ui.row([Portrait.make(who.get("person", who.name), Look.col(who.color), 140), words], 20))
			_best_until = Time.get_ticks_msec() + CARD_MS
		_best = found.time
	_best_card.visible = Time.get_ticks_msec() < _best_until


func _update_over() -> void:
	if _over or not is_over():
		return
	_over = true
	_close_page()
	_paused_card.visible = false
	_radio_title.text = "Finished"
	_radio_title.add_theme_color_override("font_color", Look.lit(Look.accent))
	_radio_words.text = over_words()
	_radio_words.add_theme_color_override("font_color", Look.CREAM)
	_bar.visible = false
	_done_bar = ActionBar.make(over_button(), Callable(), roundi(safe_insets(self).y))
	_root.add_child(_done_bar)


static func lap_words(seconds: float) -> String:
	if seconds <= 0.0:
		return ""
	var minutes := int(seconds / 60.0)
	return "%d:%05.2f" % [minutes, seconds - minutes * 60.0] if minutes > 0 else "%.2f" % seconds


# --- Pausing and pages --------------------------------------------------------------------------

func _set_paused(on: bool) -> void:
	_paused_by_hand = on
	if on != data.get("paused", false):
		act("pause", {"on": on})
	_update()


func _open_pause() -> void:
	var was: bool = _paused_by_hand
	act("pause", {"on": true})
	_pause_sheet = open_sheet(_pause_panel())
	_pause_sheet.closed.connect(func() -> void:
		if not was:
			act("pause", {"on": false}))


func _pause_panel() -> Control:
	return Ui.col([], 28)


## Closes the pause panel and gets going again, however it was paused.
func _carry_on() -> void:
	_pause_sheet.close()
	_set_paused(false)


## Android's back button closes what is open, then pauses, so a slip of the thumb never ends a race.
func handle_back() -> bool:
	if _pause_is_open():
		_pause_sheet.close()
	elif super():
		pass
	elif _call_id == "" and is_busy():
		_close_page()
	elif _over:
		_leave_when_over()
	else:
		_open_pause()
	return true


func _leave_when_over() -> void:
	pass


## Puts a page over the whole screen. The circuit behind it is not drawn, which saves power.
func open_page(page_: Control) -> void:
	_close_page()
	page_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages.add_child(page_)
	_hide_what_is_behind()


func _close_page() -> void:
	Ui.clear(_pages)
	_timings = null
	_hide_what_is_behind()


func _hide_what_is_behind() -> void:
	_pages.visible = _call_id == ""
	_root.visible = _call_id == "" and _pages.get_child_count() == 0


func _open_timings() -> void:
	var wide := columns(true)
	var page_ := LivePage.new()
	page_.setup("Live timings", self, _close_page)
	page_.body.add_child(TimingTable.heading(wide))
	var table := TimingTable.make(wide, data.state.cars.size())
	page_.scrolling(table)
	open_page(page_)
	_timings = table
	_update()
