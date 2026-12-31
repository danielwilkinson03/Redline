extends LiveScreen
## The live race. The cars drive themselves; the player gives each driver a strategy and settles
## what comes up on the way. See LiveScreen for the parts it shares with qualifying.

const PACE_WORDS := {"save": "Conserving", "steady": "Neutral", "attack": "Pushing"}

## The button once the race is over, and the screen it opens.
var done_words := "See the result"
var done_screen := "results"

var _strategy: StrategyPanel
var _strategy_sheet: Sheet


func plate_words() -> String:
	return "Lap %d of %d" % [data.state.lap, data.state.laps]


func title_words() -> String:
	return data.get("title", "")


func panel_of(id: String, s: Dictionary) -> Dictionary:
	var low := floori(s.tire_laps_low)
	var high := ceili(s.tire_laps_high)
	var running: bool = s.status == "racing"
	var gap := {"text": ""}
	var tires := {"text": StrategyPanel.laps_left(low, high), "bad": low <= 2}
	var note: String = PACE_WORDS.get(s.pace, "")
	match s.status:
		"pit_lane", "pit_box":
			gap.text = "In the pits"
			note = "In the pits"
		"out", "finished":
			gap.text = "Out of the race" if s.status == "out" else "Finished"
			tires.text = ""
			note = gap.text
		_:
			if data.state.phase == "grid":
				gap.text = "On the grid"
			else:
				gap.text = "Leading" if int(s.position) == 1 else "+%.1f to %s" % [s.gap_ahead_s, Look.ordinal(int(s.position) - 1)]
			if data.pit[id].get("booked") != null:
				note = data.pit[id].get("soon", "Pits this lap")
			elif _fuel_short(s):
				note = "Short of fuel"
	return {"place": Look.ordinal(int(s.position)) if s.status != "out" else "Out", "tire": s.tire, "tire_left": 1.0 - s.tire_wear, "facts": [gap, tires],
		"button": "Strategy", "note": note, "spoken": "Strategy for %s" % data.cars[id].name,
		"enabled": running or s.status in ["pit_lane", "pit_box"]}


func _fuel_short(s: Dictionary) -> bool:
	return s.fuel_laps < data.state.laps - (s.lap - 1 + clampf(s.lap_m / data.track_length_m, 0.0, 1.0))


func press_panel(id: String) -> void:
	choose_car(id)
	_open_strategy()


func columns(everything := false) -> Array:
	var found := [{"key": "tire", "title": "Tire", "wide": 100}, {"key": "stops", "title": "Stops", "wide": 110},
		{"key": "last", "title": "Last lap", "wide": 214}, {"key": "gap", "title": "Gap", "wide": 176}]
	if everything:
		found.insert(3, {"key": "behind", "title": "Leader", "wide": 190})
		found.remove_at(1)
	return found


func row_of(s: Dictionary) -> Dictionary:
	var started: bool = data.state.phase != "grid"
	var gap := "+%.1f" % s.gap_ahead_s if started else ""
	var behind := "+%.1f" % s.get("gap_leader_s", 0.0) if started else ""
	match s.status:
		"pit_lane", "pit_box": gap = "Pits"
		"out":
			gap = "Out"
			behind = ""
	if int(s.position) == 1:
		gap = "" if s.status == "racing" else gap
		behind = "Leader"
	return {"tire": s.tire, "tire_left": 1.0 - s.tire_wear if s.car_id in data.mine else -1.0,
		"stops": str(int(s.get("stops", 0))), "last": lap_words(s.get("last_lap_s", 0.0)), "gap": gap, "behind": behind}


func fastest() -> Dictionary:
	var best := {}
	for s: Dictionary in data.state.cars:
		var time: float = s.get("best_lap_s", 0.0)
		if time > 0.0 and (best.is_empty() or time < best.time):
			best = {"time": time, "car_id": s.car_id}
	return best


func over_words() -> String:
	return data.get("finish", "The race is over")


func over_button() -> Tap:
	return Tap.words(done_words, "main").then(_done)


func _leave_when_over() -> void:
	_done()


func _done() -> void:
	act("race_done")
	go(done_screen)


func _update() -> void:
	super()
	if is_instance_valid(_strategy_sheet) and not _strategy_sheet.is_queued_for_deletion():
		_strategy.put(data)
	_update_call()


# --- Dilemmas -----------------------------------------------------------------------------------

## A question takes over the screen, so there is one decision to look at.
func _update_call() -> void:
	var call_: Variant = data.get("call") if not _over else null
	var id: String = "" if call_ == null else str(call_.id)
	if id != _call_id:
		_call_id = id
		Ui.clear(_question)
		_dilemma = null
		if call_ != null:
			UiSound.play("alert_decision")
			_ask(call_)
		_hide_what_is_behind()
	if _dilemma != null:
		_dilemma.put(data.state.cars.map(func(s: Dictionary) -> Dictionary: return _row(s).merged({"car_id": s.car_id})))


func _ask(call_: Dictionary) -> void:
	var id: String = call_.get("car_id", "")
	var who: Dictionary = data.cars.get(id, {"name": "", "color": Look.accent})
	var s := _state_of(id)
	var engineer: bool = call_.get("kind", "") == "tires"
	var helper: Dictionary = data.get("engineer", {})
	_dilemma = DilemmaPage.new()
	_dilemma.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_question.add_child(_dilemma)
	_dilemma.ask(self, call_, {"color": who.color, "person": helper.get("id", "engineer") if engineer else who.get("person", who.name),
		"job": "staff" if engineer else "driver", "place": Look.ordinal(int(s.get("position", 1))),
		"tire": s.get("tire", "steady"), "tire_left": 1.0 - s.get("tire_wear", 0.0),
		"lap": plate_words(), "sky": data.weather.words, "sky_icon": data.weather.icon}, columns())
	_dilemma.answered.connect(func(option: String) -> void: act("call", {"id": call_.id, "option": option, "car_id": id}))


# --- Panels -------------------------------------------------------------------------------------

func _open_strategy() -> void:
	_strategy = StrategyPanel.make(data, car)
	var sheet := open_sheet(_strategy)
	_strategy_sheet = sheet
	_strategy.ordered.connect(func(command: Dictionary) -> void: act("command", command))
	_strategy.done.connect(sheet.close)


func pause_choices() -> Array:
	return [Tap.words("Leave the race").then(_open_pause)]


func _pause_panel() -> Control:
	var body := Ui.col([Ui.text("Paused", "title"),
		Tap.words("Back to the race", "main", "play").then(func() -> void: _carry_on()),
		Tap.words("End this race" if data.get("quick", false) else "Leave for now", "plain", "",
			"A quick race is not kept." if data.get("quick", false) else "Your race is kept, and Continue brings you back.").then(func() -> void:
			act("leave_race")
			go("menu")),
	], 28)
	if data.get("sample", false):
		body.add_child(Tap.words("Preview the debrief", "bare").then(func() -> void: go("debrief")))
	return body
