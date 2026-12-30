extends UiScreen
## After the race: why you finished where you did.


func build() -> void:
	header("Debrief")
	var p := page()
	p.add_child(Ui.text(data.headline, "title"))
	var cars := Ui.row([], 32)
	for c: Dictionary in data.cars:
		var moved: int = c.grid - c.position
		var word := "Started %s" % Look.ordinal(c.grid)
		cars.add_child(Ui.row([_ribbon(c.color), Ui.col([
			Ui.text(c.driver, "strong"),
			Ui.text(Look.ordinal(c.position) if c.status == "finished" else "Out", "bignum", Look.CREAM if moved >= 0 else Look.MUTED),
			Ui.text(word, "small", Look.MUTED),
		], 0)], 24))
	p.add_child(cars)
	var chart := LineChart.make(data.lines, 1, data.field, 440)
	chart.top_label = "1st"
	chart.bottom_label = Look.ordinal(data.field)
	chart.marks = data.marks
	p.add_child(chart)
	p.add_child(Ui.text("What decided it", "head"))
	for m: Dictionary in data.moments:
		var n: int = m.places
		var tally := Ui.col([
			Ui.text("%+d" % n if n != 0 else "0", "bignum", Look.GAIN if n > 0 else (Look.LIMIT if n < 0 else Look.MUTED), false),
			Ui.text("Lap %d" % m.lap, "small", Look.MUTED, false),
		], 0)
		tally.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tally.custom_minimum_size.x = 210
		var words := Ui.col([Ui.text(m.title, "strong"), Ui.text(m.text, "body", Look.MUTED)], 6)
		if m.get("what_if", "") != "":
			words.add_child(Ui.text(m.what_if, "body"))
		p.add_child(Ui.row([tally, words], 24))
	if data.get("learned", "") != "":
		p.add_child(Ui.panel(Ui.col([Ui.text("About your rivals", "strong"), Ui.text(data.learned, "body", Look.MUTED)], 10)))
	var earned := Ui.col([], 16)
	for e: Dictionary in data.earned:
		earned.add_child(Ui.fact(e.title, e.value))
	p.add_child(earned)
	footer([Tap.words("Replay with a different call").then(func() -> void: go("what_if")), Tap.words("Back to the team", "main").then(_done)])


func _done() -> void:
	act("debrief_done")
	go("home")


func handle_back() -> bool:
	if not super():
		_done()
	return true


func _ribbon(color: Variant) -> ColorRect:
	var r := ColorRect.new()
	r.color = Look.col(color)
	r.custom_minimum_size.x = 16
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
