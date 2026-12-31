extends UiScreen
## Starting a career. Make a team of your own, in three steps, or take charge of one that already
## races. Starting asks again if it would replace a career.

const STEPS: Array[String] = ["name", "look", "series"]

## Set by the connector when it is asked to check the team: what is wrong with it, or "".
var problem := ""

var _step := "name"
var _name := ""
var _main := 0
var _second := 10
var _badge := {"shape": "shield", "mark": "bolt"}
var _suggested := -1


func build() -> void:
	match _step:
		"name": _name_page()
		"look": _look_page()
		"series": _series_page()
		"teams": _teams_page()


func handle_back() -> bool:
	if super():
		return true
	if _step == "name":
		return false
	_to("name" if _step == "teams" else STEPS[STEPS.find(_step) - 1])
	return true


func _to(step: String) -> void:
	_step = step
	problem = ""
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	refresh()


# --- A team of your own ---

func _spec() -> Dictionary:
	return {"name": _name, "series_id": data.own.series.filter(func(s: Dictionary) -> bool: return s.open)[0].id,
		"colors": TeamColors.of(TeamColors.PAINTS[_main][1], TeamColors.PAINTS[_second][1]), "badge": _badge}


func _name_page() -> void:
	header("Create your team", true)
	fixed(SeasonPage.subtitle("Step 1 of 3"))
	var p := page(32)
	if data.get("problem", "") != "":
		p.add_child(Ui.text(data.problem, "strong", Look.LIMIT))
	p.add_child(Ui.text("What is it called?", "head"))
	var field := LineEdit.new()
	field.text = _name
	field.placeholder_text = "Team name"
	field.max_length = int(data.own.longest)
	field.custom_minimum_size.y = 180
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_font_override("font", Look.font("title"))
	field.add_theme_font_size_override("font_size", Look.size("title"))
	field.add_theme_color_override("font_color", Look.CREAM)
	field.add_theme_color_override("font_placeholder_color", Look.MUTED)
	field.add_theme_color_override("caret_color", Look.CREAM)
	field.add_theme_constant_override("caret_width", 5)
	var rest := Look.box(Look.DEEP, Look.RADIUS, 24, 20)
	rest.border_color = Look.ACTION
	rest.border_width_bottom = 7
	field.add_theme_stylebox_override("normal", rest)
	field.add_theme_stylebox_override("focus", Look.outline(Look.WET))
	var wrong := Ui.text(problem, "strong", Look.LIMIT)
	field.text_changed.connect(func(words: String) -> void:
		_name = words
		problem = ""
		wrong.text = "")
	field.text_submitted.connect(func(_words: String) -> void: field.release_focus())
	p.add_child(field)
	p.add_child(wrong)
	p.add_child(Tap.words("Suggest a name").then(func() -> void:
		_suggested = (_suggested + 1) % data.own.names.size()
		_name = data.own.names[_suggested]
		problem = ""
		refresh()))
	p.add_child(Ui.space(40))
	p.add_child(Ui.text("Or skip this and run a team that already races.", "body", Look.MUTED))
	p.add_child(Tap.words("Choose an existing team").then(_to.bind("teams")))
	footer([Tap.words("Colors and badge", "main").then(_check_name)])


func _check_name() -> void:
	problem = ""
	act("check_team", _spec())
	if problem == "":
		_to("look")
	else:
		refresh()


func _look_page() -> void:
	header(_name if _name != "" else "Create your team", true)
	fixed(SeasonPage.subtitle("Step 2 of 3"))
	var main := Look.col(TeamColors.PAINTS[_main][1])
	var plan := CarPlan.make(main, "", 300)
	plan.trim = Look.col(TeamColors.PAINTS[_second][1])
	fixed(Ui.panel(Ui.row([TeamBadge.make(_badge, main, 280), plan], 24), Look.PANEL, 32, 20))
	var p := page(28)
	p.add_child(Ui.text("Main color", "head"))
	p.add_child(_paints(_main, func(i: int) -> void: _main = i))
	p.add_child(Ui.text("Second color, for the car's details", "head"))
	p.add_child(_paints(_second, func(i: int) -> void: _second = i))
	p.add_child(Ui.text("Badge", "head"))
	p.add_child(_badges("shape", TeamBadge.SHAPES, 3))
	p.add_child(_badges("mark", TeamBadge.MARKS, 3))
	footer([Tap.words("Championship", "main").then(_to.bind("series"))])


func _paints(chosen: int, pick: Callable) -> Control:
	var taps := []
	for i in TeamColors.PAINTS.size():
		var paint: Array = TeamColors.PAINTS[i]
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(90, 100)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_theme_stylebox_override("panel", SlantBox.make(Look.col(paint[1]), 18, 18))
		if i == chosen:
			# A pale edge, so a red paint still shows on the red button.
			var edge := Panel.new()
			edge.show_behind_parent = true
			edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			edge.add_theme_stylebox_override("panel", SlantBox.make(Look.CREAM, 20, 20))
			swatch.add_child(edge)
			edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -9)
		taps.append(Tap.make(swatch, "chosen" if i == chosen else "plain", paint[0] + (", chosen" if i == chosen else "")).then(func() -> void:
			pick.call(i)
			refresh()))
	return _grid(taps, 5)


func _badges(part: String, options: Array, wide: int) -> Control:
	var taps := []
	for option: String in options:
		var badge := TeamBadge.make(_badge.merged({part: option}, true), Look.col(TeamColors.PAINTS[_main][1]), 150)
		var on: bool = _badge[part] == option
		taps.append(Tap.make(badge, "chosen" if on else "plain", option.capitalize() + (", chosen" if on else "")).then(func() -> void:
			_badge[part] = option
			refresh()))
	return _grid(taps, wide)


func _grid(taps: Array, wide: int) -> Control:
	var g := GridContainer.new()
	g.columns = wide
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 16)
	for t: Tap in taps:
		g.add_child(t)
	return g


func _series_page() -> void:
	header(_name if _name != "" else "Create your team", true)
	fixed(SeasonPage.subtitle("Step 3 of 3"))
	var p := page(28)
	if data.get("problem", "") != "":
		p.add_child(Ui.text(data.problem, "strong", Look.LIMIT))
	p.add_child(Ui.text("Championships", "head"))
	for s: Dictionary in data.own.series:
		var note := Ui.text("You start here" if s.open else "By invitation. Finish in the top two below it to be asked.", "strong", Look.GAIN if s.open else Look.MUTED)
		var card := Ui.panel(Ui.row([SeriesCrest.make(s.id, 210), Ui.col([Ui.text(s.name, "head"), Ui.text(s.blurb, "body", Look.MUTED), note], 6)], 32),
			Look.RAISED if s.open else Look.PANEL, 32, 24)
		if not s.open:
			card.modulate.a = 0.7
		p.add_child(card)
	var from: Dictionary = data.own.seller
	p.add_child(Ui.text("What you begin with", "head"))
	p.add_child(Ui.text("There are ten places, so you buy the entry of the weakest team, %s. Its people and buildings come with it." % from.name, "body", Look.MUTED))
	p.add_child(Ui.fact("Drivers", "\n".join(from.drivers)))
	p.add_child(Ui.fact("Money", Look.money(from.money)))
	footer([Tap.words("Start your career", "main").then(func() -> void: _start("start_own_team", {"spec": _spec()}, _name))])


func _start(action_name: String, payload: Dictionary, team_name: String) -> void:
	if data.replaces == "":
		act(action_name, payload)
	else:
		_ask_to_replace(action_name, payload, team_name)


# --- A team that already races ---

func _teams_page() -> void:
	header("Choose your team", true)
	var p := page()
	if data.get("problem", "") != "":
		p.add_child(Ui.text(data.problem, "strong", Look.LIMIT))
	p.add_child(Ui.text(data.intro, "body", Look.MUTED))
	var list := Ui.col([], 16)
	for t: Dictionary in data.teams:
		var ribbon := ColorRect.new()
		ribbon.color = Look.col(t.color)
		ribbon.custom_minimum_size.x = 16
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var note := "Strength: %s of %d" % [Look.ordinal(t.place), data.teams.size()]
		if t.starter:
			note = "Good first team. " + note
		var words := Ui.col([Ui.text(t.name, "head"), Ui.text(note, "small", Look.MUTED)], 4)
		list.add_child(Tap.make(Ui.row([ribbon, words], 28), "plain", t.name).then(_show_team.bind(t)))
	p.add_child(list)


func _show_team(t: Dictionary) -> void:
	var inside := Ui.col([
		Ui.text(t.name, "title"),
		Ui.text(t.blurb, "body", Look.MUTED),
		Ui.fact("Home", t.home),
		Ui.fact("Drivers", "\n".join(t.drivers)),
		Ui.fact("Money", Look.money(t.money)),
	], 24)
	for area: String in ["power", "grip", "cooling", "reliability"]:
		inside.add_child(Ui.stat(area.capitalize(), t.ratings[area]))
	inside.add_child(Ui.space(8))
	inside.add_child(Tap.words("Take charge", "main").then(func() -> void:
		handle_back()
		_start("start_career", {"id": t.id}, t.name)))
	open_sheet(inside)


func _ask_to_replace(action_name: String, payload: Dictionary, team_name: String) -> void:
	open_sheet(Ui.col([
		Ui.text("Replace your career?", "title"),
		Ui.text("%s.\n\nStarting with %s erases it. This cannot be undone." % [data.replaces, team_name], "body", Look.MUTED),
		Tap.words("Keep my career", "main").then(func() -> void: go("menu")),
		Tap.words("Erase it and start", "limit").then(func() -> void: act(action_name, payload)),
	]))
