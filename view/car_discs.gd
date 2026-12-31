class_name CarDiscs
extends Control
## The cars in the view from above: a colored counter for each, drawn on top of the picture
## so none is ever hidden or blurred, and a name plate for each of the player's own.

const FONT_SIZE := 34
const PLATE_HIGH := 54.0
const PLACE_WIDE := 58.0
const SLANT := 14.0
const PLATE_GAP := 95.0
## How many places around a car its plate can go.
const SPOTS := 8
## Real-world size of a counter. It never gets smaller on screen than MIN_RADIUS.
const RADIUS_M := 5.0
const MIN_RADIUS := 15.0
const OWN_SCALE := 1.25
const EDGE_ROOM := 14.0
const PLATE := Color(0.07, 0.09, 0.14, 0.9)
const CREAM := Color("f7efdc")
const DOT_PIXELS := 96

var _colors := {}
var _names := {}
var _own := {}
var _discs: Array[Dictionary] = []
var _plates: Array[Dictionary] = []
## Where each plate sits from its car. Eased, so plates drift instead of jumping.
var _offsets := {}
var _spots := {}
var _flat := 1.0
var _radius := MIN_RADIUS
var _dot := _make_dot()


func build(entries: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for entry: Dictionary in entries:
		var id: String = entry["car_id"]
		var full := str(entry["driver"]["name"])
		_colors[id] = Color(str(entry["color"]))
		_names[id] = full.substr(full.find(" ") + 1)
		_own[id] = entry["is_player"]


## spots: each car's place in this control. pixels_per_m: at the middle of the picture.
## tilt: degrees away from straight down. open: the part of the picture that shows.
func show_cars(cars: Array, spots: Dictionary, followed: String, pixels_per_m: float, tilt: float,
		open: Rect2, delta: float) -> void:
	_flat = cos(deg_to_rad(tilt))
	_radius = maxf(RADIUS_M * pixels_per_m, MIN_RADIUS)
	_discs.clear()
	_plates.clear()
	# Leaders last, and the player's own cars after everyone, so those are never covered.
	for own: bool in [false, true]:
		for i in range(cars.size() - 1, -1, -1):
			var id: String = cars[i]["car_id"]
			if _own.get(id, false) != own or not spots.has(id) or cars[i]["status"] == "garage":
				continue
			var out: bool = cars[i]["status"] == "out"
			_discs.append({"at": spots[id], "color": _colors[id], "own": own, "out": out})
			if (own or id == followed) and not out:
				_plates.append({"id": id, "at": spots[id], "place": int(cars[i]["position"])})
	_set_plates(open.grow(-EDGE_ROOM), delta)
	queue_redraw()


## Gives each plate the clearest spot around its car. It only moves for a much better one,
## so plates stay put instead of hopping about.
func _set_plates(open: Rect2, delta: float) -> void:
	var font := get_theme_default_font()
	var share := 1.0 - exp(-delta * 5.0)
	var taken: Array[Rect2] = []
	for plate in _plates:
		var id: String = plate["id"]
		var at: Vector2 = plate["at"]
		var wide := font.get_string_size(_names[id], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var room := Vector2(PLACE_WIDE + wide + 56.0, PLATE_HIGH)
		var best := 0
		var least := INF
		for spot in SPOTS:
			var cost := _crowding(_spot(at, room, spot, open), at, taken)
			if spot != _spots.get(id, -1):
				cost += 1.6
			if cost < least:
				least = cost
				best = spot
		_spots[id] = best
		var box := _spot(at, room, best, open)
		taken.append(box)
		var offset: Vector2 = _offsets.get(id, box.position - at)
		_offsets[id] = offset.lerp(box.position - at, share)
		plate["box"] = _inside(Rect2(at + _offsets[id], room), open)
		plate["shown"] = open.grow(EDGE_ROOM + _radius).has_point(at)


## One of the places around a car where its plate could go, moved in from the edges.
func _spot(at: Vector2, room: Vector2, spot: int, open: Rect2) -> Rect2:
	var away := Vector2.from_angle(TAU * (spot + 0.5) / SPOTS)
	var middle := at + away * (Vector2(PLATE_GAP + room.x * 0.35, PLATE_GAP) + Vector2.ONE * _radius)
	return _inside(Rect2(middle - room / 2.0, room), open)


## How much a plate there would hide: other plates most of all, then the player's cars.
func _crowding(box: Rect2, at: Vector2, taken: Array[Rect2]) -> float:
	var cost := box.get_center().distance_to(at) / 400.0
	for other in taken:
		if box.grow(8.0).intersects(other):
			cost += 40.0
	for disc in _discs:
		if box.grow(_radius * OWN_SCALE + 6.0).has_point(disc["at"]):
			cost += 12.0 if disc["own"] else 1.0
	return cost


func _inside(box: Rect2, open: Rect2) -> Rect2:
	box.position = box.position.clamp(open.position, (open.end - box.size).max(open.position))
	return box


func _draw() -> void:
	for plate in _plates:
		if plate["shown"]:
			var box: Rect2 = plate["box"]
			draw_line(plate["at"], box.get_center(), Color(CREAM, 0.75), 3.0, true)
	for disc in _discs:
		var reach := _radius * (OWN_SCALE if disc["own"] else 1.0)
		var at: Vector2 = disc["at"]
		var color: Color = disc["color"]
		var seen := 0.35 if disc["out"] else 1.0
		var thick := reach * (0.12 + 0.35 * (1.0 - _flat))
		_dot_at(at + Vector2(reach * 0.22, reach * 0.3), reach * 1.16, Color(0, 0, 0, 0.32 * seen))
		_dot_at(at, reach, Color(color.darkened(0.55), seen))
		_dot_at(at - Vector2(0, thick), reach, Color(CREAM if disc["own"] else color.darkened(0.3), seen))
		_dot_at(at - Vector2(0, thick), reach * 0.78, Color(color, seen))
	var font := get_theme_default_font()
	for plate in _plates:
		if plate["shown"]:
			_draw_plate(font, plate)


func _dot_at(at: Vector2, reach: float, color: Color) -> void:
	var half := Vector2(reach, reach * _flat)
	draw_texture_rect(_dot, Rect2(at - half, half * 2.0), false, color)


func _draw_plate(font: Font, plate: Dictionary) -> void:
	var box: Rect2 = plate["box"]
	draw_rect(box, PLATE)
	var from := box.position.x + PLACE_WIDE
	draw_colored_polygon(PackedVector2Array([
		Vector2(from + SLANT, box.position.y), Vector2(from + SLANT + 14.0, box.position.y),
		Vector2(from + 14.0, box.end.y), Vector2(from, box.end.y)]), _colors[plate["id"]])
	var base := box.position.y + (PLATE_HIGH + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0
	draw_string(font, Vector2(box.position.x, base), str(plate["place"]), HORIZONTAL_ALIGNMENT_CENTER,
			PLACE_WIDE, FONT_SIZE, Color.WHITE)
	draw_string(font, Vector2(from + 40.0, base), _names[plate["id"]], HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE, Color.WHITE)


## A smooth white circle, tinted for every layer so all the cars are drawn in one go.
static func _make_dot() -> ImageTexture:
	var picture := Image.create(DOT_PIXELS, DOT_PIXELS, false, Image.FORMAT_RGBA8)
	var middle := (DOT_PIXELS - 1) / 2.0
	for y in DOT_PIXELS:
		for x in DOT_PIXELS:
			var away := Vector2(x - middle, y - middle).length()
			picture.set_pixel(x, y, Color(1, 1, 1, clampf(DOT_PIXELS / 2.0 - 0.5 - away, 0.0, 1.0)))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
