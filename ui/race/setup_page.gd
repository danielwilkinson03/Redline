class_name SetupPage
extends LivePage
## Gets one car ready for a qualifying run: gears, aerodynamics, tires and how many laps, with the
## laps it has already done below, to see what each change was worth.

signal sent(command: Dictionary)
signal handed_over

const COLUMNS := [["Lap", 90, "lap"], ["Time", 200, "time"], ["Tire", 110, "tire"], ["Gears", 0, "gears"], ["Aero", 0, "aero"]]

var _car := ""
var _place: Label
var _clock: Label
var _sky: TextureRect
var _sky_words: Label
var _setup: SetupChoices
var _tires: Choice
var _laps: Choice
var _send: Tap


## all: what the qualifying screen shows. who: the car's {name, color, person}.
func prepare(over: UiScreen, all: Dictionary, car_id: String, back: Callable) -> void:
	_car = car_id
	var garage: Dictionary = all.garage[car_id]
	var who: Dictionary = all.cars[car_id]
	_send = Tap.words("Send out", "main").then(func() -> void:
		sent.emit({"type": "send", "car_id": _car, "laps": int(_laps.chosen), "tire": _tires.chosen, "gears": _setup.gears, "aero": _setup.aero}))
	setup("Setup", over, back, _send)

	_place = Ui.text("", "strong", Look.CREAM, false)
	_clock = Ui.text("", "strong", Look.CREAM, false)
	var name_line := DriverPanel._line(who.name, "strong", Look.lit(Look.col(who.color)), HORIZONTAL_ALIGNMENT_LEFT)
	_sky = Ui.icon(all.weather.icon, 60)
	_sky_words = DriverPanel._line(all.weather.words, "body", Look.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var about := Ui.col([Ui.row([name_line, _place], 20), Ui.rule(),
		Ui.row([_sky, _sky_words, _clock], 20)], 16)
	var top := Ui.row([Portrait.make(who.get("person", who.name), Look.col(who.color), 176), about], 28)

	_setup = SetupChoices.make(garage, garage.advice)
	_tires = Choice.make(garage.tires, garage.tire)
	_laps = Choice.make([1, 2, 3].map(func(n: int) -> Dictionary: return {"id": str(n), "title": "%d lap%s" % [n, "" if n == 1 else "s"]}), str(int(garage.laps)))
	var all_parts := Ui.col([Ui.panel(top, Look.PANEL, 32, 28), _setup,
		Ui.col([Ui.text("Tires", "strong"), _tires], 12),
		Ui.col([Ui.row([Ui.text("Send out for", "strong", Look.CREAM, false),
			DriverPanel._line("%s would do %d" % [garage.advice.who, int(garage.laps)], "small", Look.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)], 24), _laps], 12),
		_previous(garage),
		Tap.words("Let %s run this car" % garage.advice.who, "bare").then(func() -> void: handed_over.emit())], 40)
	scrolling(Ui.pad(all_parts, 48, 0, 48))
	put(all)


func _previous(garage: Dictionary) -> Control:
	var rows := Ui.col([Ui.text("Previous laps", "strong")], 12)
	if garage.previous.is_empty():
		rows.add_child(Ui.text("No laps yet. The setup can change before every run, so try something and compare.", "body", Look.MUTED))
		return Ui.panel(rows, Look.DEEP, 32, 28)
	rows.add_child(_line_of({"lap": "Lap", "time": "Time", "tire": "Tire", "gears": "Gears", "aero": "Aero"}, "small", Look.MUTED))
	for lap: Dictionary in garage.previous:
		rows.add_child(_line_of(lap, "body", Look.GAIN if lap.get("best", false) else Look.CREAM))
	if garage.get("compared", "") != "":
		rows.add_child(Ui.text(garage.compared, "body", Look.MUTED))
	return Ui.panel(rows, Look.DEEP, 32, 28)


func _line_of(lap: Dictionary, style: String, color: Color) -> Control:
	var line := Ui.row([], 16)
	for column: Array in COLUMNS:
		var cell := DriverPanel._line(str(lap[column[2]]), style, color, HORIZONTAL_ALIGNMENT_LEFT)
		if column[1] > 0:
			cell.size_flags_horizontal = Control.SIZE_FILL
			cell.custom_minimum_size.x = column[1]
		line.add_child(cell)
	return line


## Keeps the place, the weather, the time left and the button up to date while the page is open.
func put(all: Dictionary) -> void:
	for s: Dictionary in all.state.cars:
		if s.car_id == _car:
			_place.text = Look.ordinal(int(s.position)) if s.time_s > 0.0 else "No time yet"
			_send.set_enabled(s.can_send)
	if _sky_words.text != all.weather.words:
		_sky_words.text = all.weather.words
		_sky.texture = load("res://ui/assets/icons/%s.svg" % all.weather.icon)
	_clock.text = "%s left" % clock_words(all.state.duration - all.state.t)


## "8:05"
static func clock_words(seconds: float) -> String:
	var whole := maxi(0, ceili(seconds))
	return "%d:%02d" % [whole / 60, whole % 60]
