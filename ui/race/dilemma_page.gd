class_name DilemmaPage
extends LivePage
## A question from a driver or the engineer in the middle of a race: who is asking, what they said,
## the answers, and the timing around the car it is about.

signal answered(option: String)

const SHOWN := 7

var _timing: TimingTable
var _car := ""
var _lap: Label
var _sky: Label
var _sky_icon: TextureRect


## call_: as RaceCalls gives it. asking: {name, color, person, job, place, tire, tire_left}.
func ask(over: UiScreen, call_: Dictionary, asking: Dictionary, columns: Array) -> void:
	setup("Dilemma", over, Callable())
	_car = call_.get("car_id", "")
	var color := Look.col(asking.color)
	var face := Ui.col([Portrait.make(asking.person, color, 236, asking.job)], 12)
	face.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var name_line := DriverPanel._line(call_.from, "strong", Look.lit(color), HORIZONTAL_ALIGNMENT_LEFT)
	var about := Ui.row([name_line, Ui.text(asking.place, "strong", Look.CREAM, false), TireMark.make(asking.tire, 72, asking.tire_left)], 20)
	var said := Ui.col([about, Ui.rule(), Ui.text("\"%s\"" % call_.text, "head")], 16)
	if call_.get("trust", "") != "":
		said.add_child(Ui.text(call_.trust, "body", Look.MUTED))
	body.add_child(Ui.pad(Ui.panel(Ui.row([face, said], 32), Look.PANEL, 32, 32), 32, 8, 32))
	_lap = Ui.text("", "strong", Look.CREAM, false)
	_sky = Ui.text("", "body")
	_sky.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sky_icon = Ui.icon("cloud", 60)
	body.add_child(Ui.pad(Ui.panel(Ui.row([_lap, _sky, _sky_icon], 20), Look.PANEL, 32, 14), 32, 0, 32))
	var answers := Ui.col([], 24)
	for o: Dictionary in call_.options:
		answers.add_child(_answer(o))
	body.add_child(Ui.pad(answers, 32, 0, 32))
	body.add_child(Ui.stretch())
	_timing = TimingTable.make(columns, SHOWN)
	body.add_child(Ui.pad(Ui.col([TimingTable.heading(columns), _timing], 4), 0, 0, 0, roundi(UiScreen.safe_insets(over).y) + 24))


## One answer: what you say in red, and under it what is likely to follow.
func _answer(o: Dictionary) -> Tap:
	var title := Ui.text(o.title, "button")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := Ui.text(o.get("note", ""), "body")
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var top := Ui.panel(title, Look.ACTION, 32, 20)
	var t := Tap.make(Ui.col([top, Ui.pad(Ui.row([note, Ui.icon("next", 64)], 20), 32, 24, 32, 28)], 0), "bare", o.title)
	for state in ["normal", "hover"]:
		t.button.add_theme_stylebox_override(state, Look.box(Look.RAISED))
	t.sound = "ui_confirm"
	t.tapped.connect(func() -> void: answered.emit(o.id))
	return t


## rows: every car in order, with `car_id`. weather: {icon, words}. The race runs on behind the page.
func put(rows: Array, lap: String, weather: Dictionary) -> void:
	_lap.text = lap
	_sky.text = weather.words
	Ui.change_icon(_sky_icon, weather.icon)
	var at := rows.find_custom(func(r: Dictionary) -> bool: return r.car_id == _car)
	var from := TimingTable.window(maxi(at, 0), SHOWN, rows.size())
	_timing.put(rows.slice(from, from + SHOWN))
