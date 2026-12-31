class_name CarTags
extends Control
## Driver codes floating over the cars, drawn on top of the 3D picture.

const FONT_SIZE := 30
const PADDING := Vector2(12, 5)
const BACKING := Color(0.03, 0.04, 0.08, 0.72)

var _codes := {}
var _colors := {}
var _own := {}
var _tags: Array[Dictionary] = []


func build(entries: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Dictionary in entries:
		_codes[entry["car_id"]] = str(entry["driver"]["code"])
		_colors[entry["car_id"]] = Color(str(entry["color"]))
		_own[entry["car_id"]] = entry["is_player"]


## Shows the player's cars, the followed car and the cars around it, or everyone in close.
func show_cars(cars: Array, followed: String, camera: Camera3D, fleet: CarFleet, shrink: float) -> void:
	_tags.clear()
	var middle := 0
	for i in cars.size():
		if cars[i]["car_id"] == followed:
			middle = i
	for i in cars.size():
		var id: String = cars[i]["car_id"]
		if cars[i]["status"] in ["out", "garage"] or not (_own.get(id, false) or absi(i - middle) <= 2):
			continue
		var spot := fleet.place_of(id).origin + Vector3.UP * 1.6
		if not camera.is_position_in_frustum(spot):
			continue
		_tags.append({
			"at": camera.unproject_position(spot) * shrink, "code": _codes[id], "color": _colors[id],
			"position": int(cars[i]["position"]), "main": id == followed or _own[id]})
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	# Nearer the front of the list is drawn last, so it stays readable.
	for i in range(_tags.size() - 1, -1, -1):
		var tag := _tags[i]
		var text := "%d %s" % [tag["position"], tag["code"]]
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var box := Rect2(tag["at"] - Vector2(wide / 2.0 + PADDING.x, FONT_SIZE + 44.0),
				Vector2(wide + PADDING.x * 2.0, FONT_SIZE + PADDING.y * 2.0))
		draw_rect(box, BACKING)
		draw_rect(Rect2(box.position, Vector2(6, box.size.y)), tag["color"])
		draw_string(font, box.position + Vector2(PADDING.x + 4.0, FONT_SIZE), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, Color.WHITE if tag["main"] else Color(1, 1, 1, 0.7))
