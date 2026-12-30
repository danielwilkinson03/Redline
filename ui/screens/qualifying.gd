extends UiScreen
## Qualifying: choose when each car goes out, then see the grid.

var _car := ""
var _window := {}


func build() -> void:
	header(data.get("title", "Qualifying"), true)
	if data.phase == "results":
		_results()
		return
	if _car == "":
		for c: Dictionary in data.cars:
			_window[c.car_id] = c.get("window", "")
		_car = data.cars[0].car_id
	var p := page()
	p.add_child(Ui.text(data.headline, "title"))
	var chart := LineChart.make([], 1, 0, 420)
	chart.band = {"low": data.grip.low, "high": data.grip.high, "color": Look.CREAM}
	chart.top_label = "Fast"
	chart.bottom_label = "Slow"
	chart.marks = data.grip.marks
	p.add_child(Ui.col([chart, Ui.text(data.grip.words, "body", Look.MUTED)], 20))
	var tabs := CarTabs.make(data.cars.map(func(c: Dictionary) -> Dictionary:
		return {"car_id": c.car_id, "name": c.driver, "color": c.color, "note": _word(_window[c.car_id])}), _car)
	tabs.picked.connect(func(id: String) -> void:
		_car = id
		refresh())
	p.add_child(tabs)
	var pick := Choice.make(data.windows, _window[_car], true)
	pick.picked.connect(func(id: String) -> void:
		_window[_car] = id
		act("send_window", {"car_id": _car, "window": id})
		refresh())
	p.add_child(pick)
	var waiting: Array = data.cars.filter(func(c: Dictionary) -> bool: return _window[c.car_id] == "")
	if waiting.is_empty():
		footer([Tap.words("Start qualifying", "main").then(func() -> void: act("start_qualifying", {"windows": _window}))])
	else:
		var next: Dictionary = waiting[0]
		footer([Tap.words("Choose a time for %s" % next.driver, "plain").set_enabled(next.car_id != _car).then(func() -> void:
			_car = next.car_id
			refresh())])


func _word(id: String) -> String:
	for w: Dictionary in data.windows:
		if w.id == id:
			return w.title
	return "Not chosen"


func _results() -> void:
	var p := page(0)
	p.add_child(Ui.text(data.result_headline, "title"))
	p.add_child(Ui.pad(Ui.text(data.result_note, "body", Look.MUTED), 0, 16, 0, 40))
	for r: Dictionary in data.results:
		p.add_child(TimingRow.make(r, 104))
		p.add_child(Ui.rule())
	footer([Tap.words("Change tires and plan", "plain").then(func() -> void: go("prep")),
		Tap.words("Start the race", "main", "play").then(func() -> void: go("race"))])
