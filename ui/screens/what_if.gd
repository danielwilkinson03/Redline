extends UiScreen
## What if? Pick a moment of the race just finished to take over from, and afterwards see how the
## replay compares with what really happened.

const SAFE := "Just for fun: your real result, money and career stay exactly as they are."

var _lap := 0
var _moment := ""


func build() -> void:
	if data.phase == "result":
		_result()
	else:
		_choose()


# --- Picking a moment ---

func _choose() -> void:
	header("What if?", true)
	var p := page()
	p.add_child(Ui.col([Ui.text("Run the race again from any moment, with you on the pit wall.", "head"), Ui.text(SAFE, "body", Look.MUTED)], 12))
	if data.state == "broken":
		p.add_child(Ui.panel(Ui.text("This race can't be rebuilt exactly, so a replay would not be a fair comparison. That can happen when the game is updated partway through a race.")))
		footer([Tap.words("Back to the debrief", "main").then(func() -> void: act("back"))])
		return
	if _lap == 0:
		_lap = int(data.lap)
	_lap = clampi(_lap, 1, data.laps.size())
	if not data.moments.is_empty():
		# Two moments can start on the same lap, so remember which was pressed.
		var here: Array = data.moments.filter(func(m: Dictionary) -> bool: return int(m.lap) == _lap)
		if not here.any(func(m: Dictionary) -> bool: return m.id == _moment):
			_moment = here[0].id if not here.is_empty() else ""
		var c := Choice.make(data.moments, _moment, true)
		c.picked.connect(func(id: String) -> void:
			for m: Dictionary in data.moments:
				if m.id == id:
					_moment = id
					_to(int(m.lap)))
		p.add_child(Ui.col([Ui.text("Moments that mattered", "strong"), c], 20))
	var place := Ui.col([Ui.text("Lap %d" % _lap, "title"), Ui.text(data.laps[_lap - 1].note, "small", Look.MUTED)], 0)
	for l: Label in place.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(Ui.col([Ui.text("Or any lap", "strong"), Ui.row([
		_step("Earlier", _lap - 1, _lap > 1), place, _step("Later", _lap + 1, _lap < data.laps.size())], 24)], 20))
	var ready: bool = data.state == "ready"
	footer([Tap.words("Take over from lap %d" % _lap if ready else "Getting the race ready...", "main").set_enabled(ready).then(func() -> void:
		act("start_replay", {"lap": _lap}))])


func _step(words: String, lap: int, enabled: bool) -> Tap:
	var t := Tap.words(words).set_enabled(enabled).then(func() -> void: _to(lap))
	t.custom_minimum_size.x = 300
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return t


func _to(lap: int) -> void:
	_lap = lap
	refresh()


# --- Comparing ---

func _result() -> void:
	header("What if?", true)
	var p := page()
	p.add_child(Ui.col([Ui.text(data.headline, "title"),
		Ui.text("You took over from lap %d, with the same weather and the same luck. %s" % [data.from, SAFE], "body", Look.MUTED)], 16))
	for c: Dictionary in data.cars:
		p.add_child(Ui.rule())
		p.add_child(_car(c))
	footer([Tap.words("Try another moment").then(func() -> void: act("choose_again")),
		Tap.words("Back to the debrief", "main").then(func() -> void: act("back"))])


func _car(c: Dictionary) -> Control:
	var gained := int(c.gained)
	var verdict := "No change"
	if gained != 0:
		verdict = "%d %s %s" % [absi(gained), "place" if absi(gained) == 1 else "places", "better" if gained > 0 else "worse"]
	var good := Look.GAIN if gained > 0 else (Look.LIMIT if gained < 0 else Look.MUTED)
	var tall := LineChart.make([
		{"name": "What if", "color": c.color, "values": c.replay_places, "span": _span()},
		{"name": "Real", "color": "#a8beb2", "main": false, "values": c.real_places, "span": _span()},
	], 1, data.field, 360)
	tall.top_label = "1st"
	tall.bottom_label = Look.ordinal(int(data.field))
	tall.marks = [{"x": int(data.from) - 1, "text": "You took over"}]
	var result := func(title: String, place: String, stops: String, color: Color) -> Control:
		var box := Ui.col([Ui.text(title, "small", Look.MUTED), Ui.text(place, "bignum", color), Ui.text(stops, "small", Look.MUTED)], 0)
		box.custom_minimum_size.x = 10
		return box
	return Ui.col([
		Ui.row([Ui.text(c.name, "head"), Ui.text(verdict, "strong", good, false)], 24),
		Ui.row([result.call("Real race", c.real, c.real_stops, Look.CREAM), result.call("What if", c.replay, c.replay_stops, Look.CREAM)], 32),
		tall,
	], 28)


## Both lines run over the whole race, even if a car dropped out.
func _span() -> int:
	var most := 2
	for c: Dictionary in data.cars:
		most = maxi(most, maxi(c.real_places.size(), c.replay_places.size()))
	return int(data.get("race_laps", most - 1)) + 1
