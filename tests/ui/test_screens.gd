extends TestCase
## Every screen, with its sample data: fits the phone, has thumb-sized buttons,
## and survives every button being pressed.

const PHONE := Vector2(1280, 2856)
const VARIANTS := {"drivers": ["get_data", "get_talks"], "young": ["get_data", "get_none"], "race": ["get_data", "get_call", "get_stops", "get_start"],
	"prep": ["get_data", "get_grid_set"], "qualifying": ["get_data", "get_over", "get_results"], "what_if": ["get_data", "get_result"], "round": ["get_data", "get_result"]}

var _frame: SubViewport


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	Look.reduce_motion = true
	UiSettings.path = "user://settings_test.cfg"
	DirAccess.remove_absolute(UiSettings.path)
	load("res://ui/connect/game.gd").root = "user://test_screens"
	_frame = SubViewport.new()
	_frame.size = PHONE
	tree.root.add_child(_frame)


func after_each() -> void:
	_frame.queue_free()
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	Look.text_scale = 1.0
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = "user://settings.cfg"
	load("res://ui/connect/game.gd").root = "user://saves"


func test_screens_fit_and_buttons_are_thumb_sized() -> void:
	for text_scale: float in [1.0, 1.12]:
		Look.text_scale = text_scale
		for id: String in UiApp.SCREENS:
			for sample: String in VARIANTS.get(id, ["get_data"]):
				var s := await _open(id, sample)
				var where := "%s %s at text size %s" % [id, sample, text_scale]
				check(s.size == PHONE, "%s is %s" % [where, s.size])
				check(s._root.get_combined_minimum_size().y <= PHONE.y, "%s is too tall" % where)
				for c: Control in _controls(s):
					var r := c.get_global_rect()
					if c is Button:
						check(r.size.x >= 150 and r.size.y >= 150, "%s: button %s is only %s" % [where, c.accessibility_name, r.size])
						check(c.accessibility_name != "", "%s: a button has no spoken name" % where)
					if (c is Button or c is Label) and c.size.x > 0:
						check(r.position.x >= -1 and r.end.x <= PHONE.x + 1, "%s: %s runs off the side" % [where, c.text if c is Label else c.accessibility_name])
				s.queue_free()
				await tree.process_frame


## What crosses into a screen may have been through JSON, which turns whole
## numbers into decimals.
func test_screens_accept_json_data() -> void:
	for id: String in UiApp.SCREENS:
		for sample: String in VARIANTS.get(id, ["get_data"]):
			var given: Dictionary = _sample(id, sample)
			var s := UiApp.new_screen(id)
			_frame.add_child(s)
			s.show_data(JSON.parse_string(JSON.stringify(given)))
			await tree.process_frame
			for l: Control in _controls(s):
				if l is Label:
					check(not l.text.contains(".0 ") and not l.text.ends_with(".0"), "%s shows a decimal: %s" % [id, l.text])
			s.queue_free()
			await tree.process_frame


func test_every_button_can_be_pressed() -> void:
	for id: String in UiApp.SCREENS:
		for sample: String in VARIANTS.get(id, ["get_data"]):
			var first := await _open(id, sample)
			var count := _buttons(first).size()
			first.queue_free()
			for i in count:
				var s := await _open(id, sample)
				var button := _buttons(s)[i]
				if not button.disabled:
					button.pressed.emit()
					await tree.process_frame
					# Whatever opened, press everything in it once too.
					for n in s.get_children():
						if n is Sheet or (s is LiveScreen and n == s._pages):
							for b in _buttons(n):
								if is_instance_valid(b) and not b.disabled:
									b.pressed.emit()
					await tree.process_frame
					check(s.is_inside_tree(), "%s closed itself" % id)
				s.queue_free()


func test_live_race_updates_without_rebuilding_buttons() -> void:
	var s := await _open("race", "get_data")
	var before := _buttons(s)
	var next := _sample("race", "get_data")
	next.state.lap = 8
	next.state.cars[4].tire_laps_high = 0.0
	next.state.cars[4].tire_laps_low = 0.0
	s.show_data(next)
	await tree.process_frame
	check(_buttons(s) == before, "buttons were replaced")
	check_equal(s._plate.text, "Lap 8 of 16")
	check_equal(s._panels.kestrel_1._facts[1].text, "Tires worn out")
	check(s.view_rect().size.y > 1200, "the 3D window is only %s tall" % s.view_rect().size.y)


func test_a_question_keeps_up_with_the_lap_and_the_weather() -> void:
	var s := await _open("race", "get_call")
	var d: Dictionary = _sample("race", "get_call")
	d.state.lap = 8
	d.weather = {"icon": "rain", "words": "Raining hard"}
	s.show_data(d)
	var words: Array = s._dilemma.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("Lap 8 of 16" in words and "Raining hard" in words, "the page still shows the old lap or weather")


func test_grid_cards_stay_inside_their_slots() -> void:
	for text_scale: float in [1.0, 1.12]:
		Look.text_scale = text_scale
		var s := await _open("qualifying", "get_results")
		var slots := s.find_children("*", "GridSlot", true, false)
		check(not slots.is_empty(), "no grid to look at")
		for slot: GridSlot in slots:
			for card: Control in slot.get_children():
				check(card.position.y >= 0 and card.position.y + card.size.y <= slot.size.y, "a card is %s tall in a slot of %s" % [card.size.y, slot.size.y])
		s.queue_free()


func test_the_live_race_can_be_put_in_its_window() -> void:
	var s := await _open("race", "get_data")
	var live := Control.new()
	s.mount_view(live)
	await tree.process_frame
	check_equal(live.get_global_rect(), s.view_rect())


func test_pit_choice_becomes_a_command() -> void:
	var s := await _open("race", "get_data")
	var sent := []
	s.action.connect(func(n: String, p: Dictionary) -> void: sent.append([n, p]))
	_press(s, "Strategy for Okafor")
	await tree.process_frame
	_press(s, "Soft")
	await tree.process_frame
	_press(s, "Quick")
	await tree.process_frame
	_press(s, "Pit at the end of this lap")
	check_equal(sent, [["command", {"type": "pit", "car_id": "kestrel_1", "tire": "sprint", "crew": "quick"}]])


func test_a_car_in_the_pits_no_longer_has_a_stop_to_change() -> void:
	var s := await _open("race", "get_stops")
	check_equal([s._panels.kestrel_1._note.text, s._panels.kestrel_2._note.text], ["Pits this lap", "In the pits"])
	s.car = "kestrel_2"
	s._open_strategy()
	await tree.process_frame
	check(_buttons(s).any(func(b: Button) -> bool: return b.accessibility_name.begins_with("Pit at the end") and b.disabled), "a stop can be ordered during a stop")
	check(not _buttons(s).any(func(b: Button) -> bool: return b.accessibility_name in ["Change the stop", "Cancel the stop"]), "a stop under way can be changed")


func test_live_timings_lists_every_car_and_keeps_up() -> void:
	for id: String in ["race", "qualifying"]:
		var s := await _open(id, "get_data")
		_press(s, "Live timings")
		await tree.process_frame
		check(not s._root.visible, "%s is still drawn behind the page" % id)
		var next := _sample(id, "get_data")
		next.state.cars.reverse()
		for i in next.state.cars.size():
			next.state.cars[i].position = i + 1
		s.show_data(next)
		await tree.process_frame
		var names := _controls(s._pages).filter(func(c: Control) -> bool: return c is Label).map(func(l: Label) -> String: return l.text)
		for car: Dictionary in next.cars.values():
			check(car.name in names, "%s: %s is not listed" % [id, car.name])
		check(names.find(next.cars[next.state.cars[0].car_id].name) < names.find(next.cars[next.state.cars[-1].car_id].name), "%s: the order did not change" % id)
		check(s.handle_back(), "back left the %s" % id)
		await tree.process_frame
		check(s._root.visible, "%s did not come back" % id)


func test_the_setup_page_sends_a_car_out() -> void:
	var s := await _open("qualifying", "get_data")
	var sent := []
	s.action.connect(func(n: String, p: Dictionary) -> void: sent.append([n, p]))
	_press(s, "Cancel lap for Okafor")
	check_equal(sent, [["command", {"type": "cancel_lap", "car_id": "kestrel_1"}]])
	_press(s, "Send out Vrel")
	await tree.process_frame
	check(s.is_deciding(), "the clock runs on while the player chooses")
	for choice: String in ["Top speed", "Straights", "Hard", "3 laps", "Send out"]:
		_press(s._pages, choice)
		await tree.process_frame
	check_equal(sent[-1], ["command", {"type": "send", "car_id": "kestrel_2", "laps": 3, "tire": "steady", "gears": "top_speed", "aero": "straights"}])
	await tree.process_frame
	check(not s.is_deciding(), "the page stayed open")


func test_giving_up_a_last_lap_is_asked_first() -> void:
	var s := await _open("qualifying", "get_data")
	var next := _sample("qualifying", "get_data")
	next.state.cars[4].cancel_is_final = true
	s.show_data(next)
	var sent := []
	s.action.connect(func(n: String, _p: Dictionary) -> void: sent.append(n))
	_press(s, "Cancel lap for Okafor")
	await tree.process_frame
	check_equal(sent, [])
	_press(s, "Give up the lap")
	check_equal(sent, ["command"])


func test_leaving_a_race_needs_a_choice() -> void:
	var s := await _open("race", "get_data")
	var sent := []
	s.action.connect(func(n: String, p: Dictionary) -> void: sent.append([n, p]))
	check(s.handle_back(), "back left the race")
	check_equal(sent, [["pause", {"on": true}]])
	check(s.handle_back(), "back left the race")
	await tree.process_frame
	check_equal(sent[-1], ["pause", {"on": false}], "back again carries on")
	var over := _sample("race", "get_data")
	over.state.phase = "finished"
	s.show_data(over)
	await tree.process_frame
	_press(s, "See the result")
	check_equal(sent[-1], ["go", {"screen": "results"}])


func test_back_closes_a_sheet_before_leaving_a_finished_race() -> void:
	var s := await _open("race", "get_data")
	var sent := []
	s._open_strategy()
	var over := _sample("race", "get_data")
	over.state.phase = "finished"
	s.show_data(over)
	s.action.connect(func(n: String, _p: Dictionary) -> void: sent.append(n))
	s.handle_back()
	check_equal(sent, [])
	await tree.process_frame
	s.handle_back()
	check_equal(sent, ["race_done", "go"])


func test_fuel_does_not_run_short_during_a_lap() -> void:
	var s := await _open("race", "get_data")
	var d := _sample("race", "get_data")
	var me: Dictionary = d.state.cars[4]
	d.state.lap = 1
	me.lap = 1
	me.lap_m = 3800.0
	me.fuel_laps = 15.05
	s.show_data(d)
	s._open_strategy()
	check_equal(s._strategy._fuel_words.text, "Fuel +0.0")


func test_paying_twice_is_not_possible() -> void:
	for step: Array in [["base", "Expand Simulator", "Expand for $700k"], ["sponsors", "Sign Voltane", "Sign for this season"]]:
		var s := await _open(step[0], "get_data")
		var sent := []
		s.action.connect(func(n: String, _p: Dictionary) -> void: sent.append(n))
		_press(s, step[1])
		await tree.process_frame
		# Two taps before the game has had time to redraw.
		_press(s, step[2])
		_press(s, step[2])
		await tree.process_frame
		check(not _buttons(s).any(func(b: Button) -> bool: return b.accessibility_name == step[2]), "%s can be pressed again" % step[2])
		check_equal(sent.size(), 1)


func test_mail_can_be_read_and_answered() -> void:
	var s := await _open("mail", "get_data")
	var plain: Dictionary = s.data.items.filter(func(i: Dictionary) -> bool: return i.part == "asks" and i.options.is_empty())[0]
	var asks: Dictionary = s.data.items.filter(func(i: Dictionary) -> bool: return not i.options.is_empty())[0]
	var sent := []
	s.action.connect(func(n: String, p: Dictionary) -> void: sent.append([n, p]))
	_press(s, "OK")
	_press(s, asks.options[0].title)
	check_equal(sent, [["answer", {"id": plain.id, "option": ""}], ["answer", {"id": asks.id, "option": asks.options[0].id}]])


func test_the_hub_leads_to_every_part_of_the_team() -> void:
	var s := await _open("home", "get_data")
	var opened := []
	s.action.connect(func(n: String, p: Dictionary) -> void:
		if n == "go":
			opened.append(p.screen))
	for b in _buttons(s):
		b.pressed.emit()
	for id: String in UiApp.SCREENS:
		if UiApp.SCREENS[id]:
			check(id in opened, "nothing on the hub opens %s" % id)


func test_standings_before_the_first_race() -> void:
	var d := _sample("standings", "get_data")
	d.season.places = []
	var s := UiApp.new_screen("standings")
	_frame.add_child(s)
	s.show_data(d)
	await tree.process_frame
	check(_controls(s).any(func(c: Control) -> bool: return c is Label and c.text == d.season.headline), "the headline is missing")


func test_back_from_the_debrief_goes_to_the_results_then_home() -> void:
	var app := UiApp.new()
	_frame.add_child(app)
	await tree.process_frame
	for id: String in ["home", "race", "results", "debrief"]:
		app.go(id)
	app.back()
	check_equal(app.current, "results")
	app.back()
	check_equal(app.current, "home", "back must not reopen the race")
	app.queue_free()


func test_very_long_names_still_fit() -> void:
	for id: String in UiApp.SCREENS:
		for sample: String in VARIANTS.get(id, ["get_data"]):
			var s := UiApp.new_screen(id)
			_frame.add_child(s)
			s.show_data(_lengthen(_sample(id, sample)))
			await tree.process_frame
			await tree.process_frame
			for c in _controls(s):
				if c is Label or c is Button:
					check(c.get_global_rect().end.x <= PHONE.x + 1, "%s: %s runs off the side" % [id, c.text if c is Label else c.accessibility_name])
			check(s._root.get_combined_minimum_size().y <= PHONE.y, "%s is too tall" % id)
			s.queue_free()


func test_empty_lists_do_not_break() -> void:
	for change: Array in [["mail", "items"], ["drivers", "drivers"], ["drivers", "market"], ["car", "departments"],
			["staff", "staff"], ["base", "buildings"], ["sponsors", "offers"], ["sponsors", "deals"], ["calendar", "rounds"], ["debrief", "moments"], ["debrief", "learned"], ["results", "order"], ["results", "podium"], ["round", "goals"], ["popularity", "posts"], ["history", "seasons"], ["history", "events"]]:
		var d := _sample(change[0], "get_data")
		d[change[1]] = [] if d[change[1]] is Array else ""
		var s := UiApp.new_screen(change[0])
		if change[1] == "market":
			s._view = "market"
		_frame.add_child(s)
		s.show_data(d)
		await tree.process_frame
		check(s._root.get_child_count() > 0, "%s without %s is blank" % change)
		s.queue_free()


func test_font_license_in_the_app_is_complete() -> void:
	var file := FileAccess.get_file_as_string("res://ui/assets/fonts/Archivo-OFL.txt").replace("\r", "").strip_edges()
	check_equal(preload("res://ui/look/font_license.gd").TEXT, file)


func _lengthen(value: Variant, key := "") -> Variant:
	if value is Dictionary:
		var out := {}
		for k: Variant in value:
			out[k] = _lengthen(value[k], str(k))
		return out
	if value is Array:
		return value.map(func(v: Variant) -> Variant: return _lengthen(v))
	if key in ["name", "driver", "team"]:
		return "Maximiliana Featherstonehaugh-Papadimitriou"
	return value


func test_erasing_a_career_takes_two_presses() -> void:
	var s := await _open("settings", "get_data")
	var sent := []
	s.action.connect(func(n: String, _p: Dictionary) -> void: sent.append(n))
	_press(s, "Erase career")
	await tree.process_frame
	check_equal(sent, [])
	_press(s, "Erase it")
	check_equal(sent, ["erase_career"])


func test_two_moments_on_one_lap_can_both_be_chosen() -> void:
	var d := _sample("what_if", "get_data")
	d.moments[1].lap = d.moments[0].lap
	var s := UiApp.new_screen("what_if")
	_frame.add_child(s)
	s.show_data(d)
	await tree.process_frame
	_press(s, d.moments[1].title)
	await tree.process_frame
	await tree.process_frame
	check(_buttons(s).any(func(b: Button) -> bool: return b.accessibility_name == d.moments[1].title + ", chosen"), "the second was not chosen")
	s.queue_free()


func test_moving_around() -> void:
	var app := UiApp.new()
	_frame.add_child(app)
	await tree.process_frame
	check_equal(app.current, "menu")
	app.go("home")
	app.go("car")
	app.back()
	check_equal(app.current, "home", "back from a part of the team")
	app.go("prep")
	app.screen.show_data(_sample("prep", "get_grid_set"))
	app.screen._to("plan")
	await tree.process_frame
	app.back()
	check_equal(app.screen._step, "cars", "back goes one step first")
	app.back()
	check_equal(app.current, "home")
	app.back()
	check_equal(app.current, "menu")
	for id: String in UiApp.SCREENS:
		app.go(id)
		check(app.screen.is_node_ready(), "%s did not open" % id)
	app.queue_free()


func test_a_drag_scrolls_and_does_not_press() -> void:
	var s := await _open("car", "get_data")
	var pressed := []
	s.action.connect(func(n: String, _p: Dictionary) -> void: pressed.append(n))
	# Scrolling by touch only works where Godot believes there is a touch screen.
	Input.emulate_touch_from_mouse = true
	var at := Vector2(640, 1900)
	_touch(at, true)
	for i in 12:
		# Android turns a finger into mouse events, which is what Godot scrolls by.
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = at - Vector2(0, 40 * (i + 1))
		e.global_position = e.position
		e.relative = Vector2(0, -40)
		_frame.push_input(e)
		await tree.process_frame
	_touch(at - Vector2(0, 480), false)
	await tree.process_frame
	Input.emulate_touch_from_mouse = false
	check(s._scroll.scroll_vertical > 200, "scrolled only %d" % s._scroll.scroll_vertical)
	check_equal(pressed, [])


func test_settings_are_remembered_and_survive_damage() -> void:
	UiSettings.put("slow_for_calls", false)
	UiSettings.put("text_scale", 1.12)
	check_equal(UiSettings.get_all().slow_for_calls, false)
	check_near(Look.text_scale, 1.12, 0.001)
	UiSettings.put("text_scale", "huge")
	check_equal(UiSettings.get_all().text_scale, 1.0, "a wrong value falls back")


func _touch(at: Vector2, down: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = at
	m.global_position = at
	m.pressed = down
	m.device = InputEvent.DEVICE_ID_EMULATION
	_frame.push_input(m)


func _sample(id: String, sample: String) -> Dictionary:
	return load("res://ui/sample/%s.gd" % id).call(sample)


func _open(id: String, sample: String) -> UiScreen:
	var s := UiApp.new_screen(id)
	_frame.add_child(s)
	s.show_data(_sample(id, sample))
	await tree.process_frame
	await tree.process_frame
	return s


func _press(s: Node, spoken: String) -> void:
	for b in _buttons(s):
		if b.accessibility_name.begins_with(spoken):
			b.pressed.emit()
			return
	check(false, "no button called %s" % spoken)


func _buttons(n: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c in _controls(n):
		if c is Button:
			out.append(c)
	return out


func _controls(n: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree():
			out.append(c)
			out.append_array(_controls(c))
	return out


func test_the_results_lead_from_the_order_to_both_tables_and_the_money() -> void:
	var s := await _open("results", "get_data")
	var sent := []
	s.action.connect(func(n: String, _p: Dictionary) -> void: sent.append(n))
	var shown := []
	for i in 4:
		shown.append(_controls(s).filter(func(c: Control) -> bool: return c is Label).map(func(l: Label) -> String: return l.text))
		check_equal(sent, [], "left early")
		_press(s, "Continue")
		await tree.process_frame
	check("A. Kinvara" in shown[0] and "Out" in shown[0], "not the whole order")
	check("Drivers' championship" in shown[1] and "Teams' championship" in shown[2], "a table is missing")
	check("Voltane Batteries" in shown[3] and "Missed" in shown[3], "no sponsor pay")
	check_equal(sent, ["results_done", "go"])


func test_a_new_team_is_checked_before_moving_on() -> void:
	var s := await _open("new_career", "get_data")
	var sent := []
	s.action.connect(func(n: String, p: Dictionary) -> void:
		sent.append([n, p])
		if n == "check_team" and p.name == "":
			s.problem = "The team needs a name.")
	_press(s, "Colors and badge")
	await tree.process_frame
	check_equal(s._step, "name")
	check(_controls(s).any(func(c: Control) -> bool: return c is Label and c.text == "The team needs a name."), "no reason given")
	_press(s, "Suggest a name")
	await tree.process_frame
	_press(s, "Colors and badge")
	await tree.process_frame
	for button: String in ["Teal", "Hexagon", "Star"]:
		_press(s, button)
		await tree.process_frame
	_press(s, "Championship")
	await tree.process_frame
	_press(s, "Start your career")
	await tree.process_frame
	_press(s, "Erase it and start")
	var spec: Dictionary = sent[-1][1].spec
	check_equal([sent[-1][0], spec.name, spec.badge, spec.colors.primary], ["start_own_team", "Red Kite Racing", {"shape": "hexagon", "mark": "star"}, "#23b5ae"])
	check(s.handle_back() and s.handle_back(), "back left the page")
