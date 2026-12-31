class_name HubWheel
extends Control
## The five parts of a team around its badge, each with its score.
## areas: {drivers, academy, staff, base, car}, each out of 100, or below 0 for no score yet.

signal picked(screen: String, view: String)

## Where each part sits, as a direction from the middle.
const PLACES := [
	{"id": "drivers", "title": "Drivers", "screen": "drivers", "view": "team", "turn": -126.0},
	{"id": "academy", "title": "Young drivers", "screen": "drivers", "view": "academy", "turn": -54.0},
	{"id": "staff", "title": "Engineers", "screen": "staff", "view": "", "turn": 18.0},
	{"id": "base", "title": "Headquarters", "screen": "base", "view": "", "turn": 90.0},
	{"id": "car", "title": "Car development", "screen": "car", "view": "", "turn": 162.0},
]
const ICONS := {"drivers": "hub_drivers", "academy": "hub_academy", "staff": "hub_engineers", "base": "hub_base", "car": "hub_car"}
const BUTTON := Vector2(400, 290)
const BADGE := 220.0
## The height it is drawn for. In less, such as above a tip card, everything shrinks together.
const FULL := 1100.0
const SMALLEST := 0.62

var _areas := {}
var _color := Look.CREAM
var _badge: TeamBadge
var _taps: Array[Tap] = []


static func make(areas: Dictionary, badge: Dictionary, color: Color) -> HubWheel:
	var w := HubWheel.new()
	w._areas = areas
	w._color = Look.lit(color)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.custom_minimum_size.y = FULL * SMALLEST
	for place: Dictionary in PLACES:
		var icon := Ui.icon(ICONS[place.id], 170, w._color)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var name_label := Ui.text(place.title, "strong")
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var t := Tap.make(Ui.col([icon, name_label], 4), "bare", place.title)
		t.tapped.connect(func() -> void: w.picked.emit(place.screen, place.view))
		w._taps.append(t)
		w.add_child(t)
	w._badge = TeamBadge.make(badge, color, int(BADGE))
	w.add_child(w._badge)
	w.resized.connect(w._place)
	return w


func _zoom() -> float:
	return clampf(size.y / FULL, SMALLEST, 1.0)


## How far out the buttons sit, sideways and up.
func _reach() -> Vector2:
	return Vector2((size.x - BUTTON.x * _zoom()) / 2.0 / cos(deg_to_rad(18.0)) - 12.0, (size.y - BUTTON.y * _zoom()) / 1.81)


func _middle() -> Vector2:
	# Three parts reach up or out and one straight down, so the middle sits a little low.
	return Vector2(size.x / 2.0, BUTTON.y * _zoom() / 2.0 + _reach().y * 0.81)


func _place() -> void:
	for i in PLACES.size():
		var way := Vector2.from_angle(deg_to_rad(PLACES[i].turn))
		_taps[i].size = BUTTON
		_taps[i].scale = Vector2.ONE * _zoom()
		_taps[i].position = _middle() + way * _reach() - BUTTON * _zoom() / 2.0
	_badge.size = Vector2(BADGE, BADGE)
	_badge.scale = Vector2.ONE * _zoom()
	_badge.position = _middle() - _badge.size * _zoom() / 2.0
	queue_redraw()


func _draw() -> void:
	draw_set_transform(_middle(), 0.0, Vector2.ONE * _zoom())
	var c := Vector2.ZERO
	draw_circle(c, 205.0, Color(Look.CREAM, 0.06), true, -1.0, true)
	var font := Look.font("num")
	var px := Look.size("num")
	for place: Dictionary in PLACES:
		var way := Vector2.from_angle(deg_to_rad(place.turn))
		var between := way.rotated(deg_to_rad(36.0))
		draw_line(c + between * 225.0, c + between * 520.0, Color(Look.CREAM, 0.12), 3.0, true)
		var at := c + way * 205.0
		draw_circle(at, 58.0, Look.DEEP, true, -1.0, true)
		draw_arc(at, 58.0, 0, TAU, 48, _color, 5.0, true)
		var score: float = _areas.get(place.id, -1)
		var words := "-" if score < 0 else str(roundi(score))
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at + Vector2(-wide / 2.0, px * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.CREAM)
