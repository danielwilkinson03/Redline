extends HelpCase
## The "?" button: every choice on every screen has a plain explanation.

const VARIANTS := {"drivers": ["get_data", "get_talks"], "young": ["get_data", "get_none"], "race": ["get_data", "get_call"], "prep": ["get_data", "get_grid_set"], "qualifying": ["get_data", "get_results"], "what_if": ["get_data", "get_result"]}
## How to bring up the parts of a screen that a sample does not open on.
const STATES := {"prep": [{"_step": "cars"}, {"_step": "plan"}], "drivers": [{"_view": "market"}, {"_who": "vrel"}], "staff": [{"_role": "race_engineer"}, {"_role": "aero"}]}
## Screens whose choices are teams, tables or settings that already say what they do.
const PLAIN: Array[String] = ["settings", "job_offers", "standings"]


func test_every_choice_on_every_screen_is_explained() -> void:
	for id: String in UiApp.SCREENS:
		if id == "menu":
			continue
		check(Guide.ABOUT.has(id), "Guide.ABOUT says nothing about %s" % id)
		if id in PLAIN:
			continue
		for sample: String in VARIANTS.get(id, ["get_data"]):
			for state: Dictionary in [{}] + (STATES.get(id, []) if sample == "get_data" else []):
				var s := UiApp.new_screen(id)
				for key: String in state:
					s.set(key, state[key])
				_frame.add_child(s)
				s.show_data(load("res://ui/sample/%s.gd" % id).call(sample))
				if id == "race" and sample == "get_data":
					s._open_strategy()
				if id == "qualifying" and sample == "get_data":
					s._open_setup()
				await tree.process_frame
				for c: Control in s.find_children("*", "", true, false):
					if c is Choice:
						for o: Dictionary in c.options:
							# The heading above counts, such as "Starting" over "Now".
							var words: String = o.title + "\n" + o.get("note", "") + "\n" + _heading(c)
							check(not Guide.explains(words, id).is_empty(),
								"%s: nothing in ui/help/guide.gd explains the choice \"%s\"" % [id, o.title])
				check(not Guide.find(s, id).is_empty(), "%s has nothing explained" % id)
				s.queue_free()
				await tree.process_frame


func test_explanations_are_short_and_complete() -> void:
	for id: String in Guide.TOPICS:
		var topic: Dictionary = Guide.TOPICS[id]
		check(topic.group in Guide.GROUPS, "%s is in no group" % id)
		check(topic.title.length() <= 34, "%s: the title is too long" % id)
		check(topic.text.length() <= 260, "%s: %d letters is too long" % [id, topic.text.length()])
		for screen_id: String in topic.get("on", []):
			check(UiApp.SCREENS.has(screen_id), "%s: no screen called %s" % [id, screen_id])


func test_words_drawn_on_a_chart_are_found() -> void:
	var d: Dictionary = load("res://ui/sample/debrief.gd").get_data()
	for car: Dictionary in d.cars:
		car.position = 9
	d.headline = "A quiet race"
	var s := UiApp.new_screen("debrief")
	_frame.add_child(s)
	s.show_data(d)
	await tree.process_frame
	check("lines" in Guide.find(s, "debrief"), "the chart is not explained")
	s.queue_free()


func test_the_help_button_explains_what_is_on_top() -> void:
	_app.go("prep")
	await _press("Help")
	check(_has("The plan") or _has("What counts"), "the track's words are not offered")
	await _press("What counts")
	check(_labels().has(Guide.TOPICS.what_counts.text), "the explanation did not open")
	_app.back()
	await _settle()
	check(_has("Passing and traffic"), "back did not return to the list")
	await _press("Show everything")
	await _press("Driver academy")
	_app.back()
	await _settle()
	_app.back()
	await _settle()
	check(_app.help._sheet == null, "back did not close help")
	check_equal(_app.current, "prep", "back left the screen")


func _heading(choice: Choice) -> String:
	var words := ""
	for c in choice.get_parent().get_children():
		if c is Label and c.get_index() < choice.get_index():
			words = c.text
	return words


func test_the_help_button_above_a_panel_can_be_pressed() -> void:
	for text_scale: float in [1.0, 1.12]:
		Look.text_scale = text_scale
		for open: Array in [["race", "_open_strategy"], ["race", "_open_pause"], ["replay", "_open_pause"], ["money", "_ask"], ["new_career", "_show_team"], ["drivers", "_open_training"], ["young", "_ask_join"], ["base", "_ask_expand"], ["sponsors", "_ask_sign"], ["staff", "_ask_terms"]]:
			var s := UiApp.new_screen(open[0])
			_frame.add_child(s)
			s.show_data(load("res://ui/sample/%s.gd" % open[0]).get_data())
			if open[1] == "_show_team":
				s._show_team(s.data.teams[0])
			elif open[1] == "_ask_join":
				s._ask_join(s.data.academy.could_join[0])
			elif open[1] == "_ask_expand":
				s._ask_expand(s.data.buildings[2])
			elif open[1] == "_ask_sign":
				s._ask_sign(s.data.offers[0])
			elif open[1] == "_ask_terms":
				s._ask_terms(s.data.staff[0], s.data.staff[0].candidates[1])
			elif open[1] == "_open_training":
				s._open_training(s.data.drivers[0])
			else:
				s.call(open[1])
			await _settle()
			var sheet: Sheet = s.get_children().filter(func(c: Node) -> bool: return c is Sheet)[0]
			var button := sheet._help.get_global_rect()
			check(button.position.y >= 0.0 and button.end.y <= sheet._panel.get_global_rect().position.y + 1.0,
				"%s %s: the button is at %s and the panel at %s" % [open[0], open[1], button, sheet._panel.get_global_rect()])
			s.queue_free()
			await _settle()
