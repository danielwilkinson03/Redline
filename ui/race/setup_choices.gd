class_name SetupChoices
extends VBoxContainer
## The two choices that make up a car's setup, each with what the engineer would pick. Used before
## a qualifying run and again before the race.

signal changed(gears: String, aero: String)

const GEARS := {"acceleration": "Acceleration", "neutral": "Neutral", "top_speed": "Top speed"}
const AEROS := {"straights": "Straights", "neutral": "Neutral", "cornering": "Cornering"}
const SURE := {"certain": "%s is sure: %s", "likely": "%s thinks: %s", "guess": "%s's guess: %s"}

var gears := "neutral"
var aero := "neutral"


## current: {gears, aero}. advice: {who, gears, aero, gears_sure, aero_sure}, where `who` is the engineer.
static func make(current: Dictionary, advice: Dictionary) -> SetupChoices:
	var s := SetupChoices.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_theme_constant_override("separation", 28)
	s.gears = current.gears
	s.aero = current.aero
	s._add("Gear ratio", GEARS, s.gears, advice, "gears", func(id: String) -> void: s.gears = id)
	s._add("Aerodynamics", AEROS, s.aero, advice, "aero", func(id: String) -> void: s.aero = id)
	return s


func _add(title: String, names: Dictionary, now: String, advice: Dictionary, key: String, keep: Callable) -> void:
	var pick := Choice.make(names.keys().map(func(id: String) -> Dictionary: return {"id": id, "title": names[id]}), now)
	pick.picked.connect(func(id: String) -> void:
		keep.call(id)
		changed.emit(gears, aero))
	var says := DriverPanel._line(SURE[advice[key + "_sure"]] % [advice.who, names[advice[key]]], "small", Look.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(Ui.col([Ui.row([Ui.text(title, "strong", Look.CREAM, false), says], 24), pick], 12))


## "Top speed, Cornering", for a table.
static func words(setup: Dictionary) -> String:
	return "%s, %s" % [GEARS.get(setup.gears, ""), AEROS.get(setup.aero, "")]
