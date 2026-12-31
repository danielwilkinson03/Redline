extends LiveScreen
## Live qualifying: a timed session in which each car goes out for a few laps at a time. When it is
## over, the same screen shows the starting grid. See LiveScreen for what it shares with the race.

const WORDS_LEFT := {0: "No runs left", 1: "1 run left"}

var _setup_page: SetupPage


func show_data(new_data: Dictionary) -> void:
	if new_data.phase == "results" and _view != null:
		# From the session to the grid: every part of the live screen is about to go.
		_view = null
		_pages = null
		_question = null
		_mounted = null
		_setup_page = null
	super(new_data)


func is_live() -> bool:
	return data.get("phase", "live") == "live"


func build() -> void:
	if is_live():
		speeds = data.get("speeds", speeds)
		super()
	else:
		_grid()


func handle_back() -> bool:
	return super() if is_live() else false


func _update() -> void:
	if not is_live():
		return
	super()
	if is_instance_valid(_setup_page):
		_setup_page.put(data)


# --- The session --------------------------------------------------------------------------------

func plate_words() -> String:
	return SetupPage.clock_words(data.state.duration - data.state.t) if data.state.t < data.state.duration else "Time is up"


func title_words() -> String:
	return data.get("title", "Qualifying")


func panel_of(id: String, s: Dictionary) -> Dictionary:
	var name: String = data.cars[id].name
	var left := int(s.attempts_left)
	var what := {"place": Look.ordinal(int(s.position)) if s.time_s > 0.0 else "No time", "tire": s.tire, "tire_left": 1.0,
		"facts": [{"text": lap_words(s.time_s)}, {"text": WORDS_LEFT.get(left, "%d runs left" % left)}],
		"button": "Send out", "note": "", "spoken": "Send out %s" % name, "enabled": false}
	match s.phase:
		"garage":
			if s.auto:
				what.merge({"button": "Take over", "note": "Run by the engineer", "spoken": "Take over from the engineer for %s" % name, "enabled": true}, true)
			elif s.can_send:
				what.merge({"note": "Ready to go", "enabled": true}, true)
			elif data.state.t > data.state.last_call_s:
				what.note = "Too late for another lap"
			else:
				what.note = "Ready in %s" % SetupPage.clock_words(s.ready_s)
		"out_lap", "flying":
			what.merge({"button": "Cancel lap", "spoken": "Cancel lap for %s" % name, "enabled": true,
				"note": "On the way to the line" if s.phase == "out_lap" else "Lap %d of %d" % [int(s.run_lap), int(s.run_laps)]}, true)
			if s.phase == "flying":
				what.facts = [{"text": lap_words(snappedf(s.lap_clock_s, 0.1)).trim_suffix("0")}, {"text": s.get("split", "")}]
		"in_lap":
			what.merge({"button": "Coming in", "note": "Back to the garage"}, true)
		"done":
			what.merge({"button": "Finished", "note": "No runs left"}, true)
			what.facts[1].text = ""
	return what


func press_panel(id: String) -> void:
	choose_car(id)
	var s := _state_of(id)
	if s.phase == "garage" and s.auto:
		act("command", {"type": "auto", "car_id": id, "value": "off"})
	elif s.phase == "garage":
		_open_setup(id)
	elif s.cancel_is_final:
		_ask_before_cancelling(id, s)
	else:
		act("command", {"type": "cancel_lap", "car_id": id})


func _open_setup(id := "") -> void:
	if id == "":
		id = car
	var page_ := SetupPage.new()
	open_page(page_)
	page_.prepare(self, data, id, _close_page)
	page_.sent.connect(func(command: Dictionary) -> void:
		_close_page.call_deferred()
		act("command", command))
	page_.handed_over.connect(func() -> void:
		_close_page.call_deferred()
		act("command", {"type": "auto", "car_id": id, "value": "on"}))
	_setup_page = page_


## Coming in now would be the end of it for this car.
func _ask_before_cancelling(id: String, s: Dictionary) -> void:
	var name: String = data.cars[id].name
	var sheet := [null]
	var rest := "They keep %s, from %s." % [Look.ordinal(int(s.position)), lap_words(s.time_s)] if s.time_s > 0.0 else "They would start at the back, with no time."
	sheet[0] = open_sheet(Ui.col([Ui.text("Give up this lap?", "title"),
		Ui.text("There is no time or no run left for %s to go out again. %s" % [name, rest], "body", Look.MUTED),
		Tap.words("Keep going", "main").then(func() -> void: sheet[0].close()),
		Tap.words("Give up the lap").then(func() -> void:
			sheet[0].close()
			act("command", {"type": "cancel_lap", "car_id": id}))], 28))


func _page_waits() -> bool:
	return is_instance_valid(_setup_page) and not _setup_page.is_queued_for_deletion()


func columns(everything := false) -> Array:
	var found := [{"key": "gap", "title": "Gap", "wide": 214}, {"key": "sector", "title": "Sector", "wide": 130},
		{"key": "laps", "title": "Laps", "wide": 96}, {"key": "latest", "title": "Latest", "wide": 190}]
	if everything:
		found.push_front({"key": "tire", "title": "Tire", "wide": 100})
	return found


func row_of(s: Dictionary) -> Dictionary:
	var gap := "No time"
	if s.time_s > 0.0:
		gap = lap_words(s.time_s) if int(s.position) == 1 else "+%.2f" % s.gap_best_s
	var latest: String = {"garage": "Garage", "done": "Garage", "out_lap": "Out lap", "in_lap": "In lap"}.get(s.phase, "")
	if s.phase == "flying":
		latest = lap_words(snappedf(s.lap_clock_s, 0.1)).trim_suffix("0")
	return {"gap": gap, "sector": s.get("mark", ""), "laps": str(int(s.laps_set)), "latest": latest, "tire": s.tire, "tire_left": -1.0}


func fastest() -> Dictionary:
	var first: Dictionary = data.state.cars[0]
	return {"time": first.time_s, "car_id": first.car_id} if first.time_s > 0.0 else {}


func over_words() -> String:
	return data.get("finish", "Qualifying is over")


func over_button() -> Tap:
	return Tap.words("See the grid", "main").then(func() -> void: act("qualifying_done"))


func _leave_when_over() -> void:
	act("qualifying_done")


func pause_choices() -> Array:
	return [_skip_button(), Tap.words("Leave qualifying").then(_open_pause)]


func _skip_button() -> Tap:
	return Tap.words("Skip to the end", "plain", "", "Your engineer runs both cars from here.").then(func() -> void:
		if _pause_is_open():
			_pause_sheet.close()
		act("skip"))


func _pause_panel() -> Control:
	return Ui.col([Ui.text("Paused", "title"),
		Tap.words("Back to qualifying", "main", "play").then(func() -> void: _carry_on()),
		_skip_button(),
		Tap.words("End this race" if data.get("quick", false) else "Leave for now", "plain", "",
			"A quick race is not kept." if data.get("quick", false) else "Your session is kept, and Continue brings you back.").then(func() -> void:
			act("leave_race")
			go("menu"))], 28)


# --- The grid -----------------------------------------------------------------------------------

func _grid() -> void:
	header("Starting grid", true)
	var words := Ui.col([Ui.text(data.result_headline, "head"), Ui.text(data.result_note, "body", Look.MUTED)], 8)
	fixed(words)
	_root.add_child(_flag())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 24
	var slots := Ui.col([], 0)
	for r: Dictionary in data.results:
		slots.add_child(GridSlot.make(r))
	_scroll.add_child(Ui.pad(slots, 0, 16, 0, 40))
	_root.add_child(_scroll)
	footer([Tap.words("Start now", "plain", "", "With the setup, tires and plan you have.").then(func() -> void: go("race")),
		Tap.words("Set up for the race", "main").then(func() -> void: go("prep"))])


## A checkered strip, as painted across a start line.
func _flag() -> Control:
	var c := Ui.space(40)
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Look.DEEP)
		for i in ceili(c.size.x / 20.0):
			c.draw_rect(Rect2(i * 20.0, 20.0 * (i % 2), 20, 20), Look.CREAM))
	return c
