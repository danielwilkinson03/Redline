class_name PitCrews
extends Node3D
## The people who run out to a car when it stops. They come out as it arrives down the
## pit lane and step back when it leaves.

const COMES_OUT_M := 70.0
const RUN_SECONDS := 0.9
## Each person: what they carry, where they wait and where they work, in meters from the
## stopped car. x is toward the garage, z toward the back of the car. The turn is in
## radians, where 0 faces the way the car does.
const PEOPLE := [
	["crew_jack", Vector3(4.6, 0, -4.6), Vector3(0.0, 0, -4.5), PI],
	["crew_wheel_gun", Vector3(4.8, 0, -2.6), Vector3(1.75, 0, -1.55), PI / 2.0],
	["crew_wheel_gun", Vector3(4.8, 0, 2.6), Vector3(1.75, 0, 1.6), PI / 2.0],
	["crew_tire", Vector3(5.2, 0, -0.8), Vector3(-1.9, 0, -1.55), -PI / 2.0],
	["crew_tire", Vector3(5.2, 0, 0.8), Vector3(-1.9, 0, 1.6), -PI / 2.0],
]

var _places: CarPlaces
var _paints := {}
var _crews := {}


func build(entries: Array, places: CarPlaces) -> void:
	_places = places
	for entry: Dictionary in entries:
		_paints[entry["team_id"]] = TeamPaint.new(entry)


func show_cars(cars: Array, seconds: float) -> void:
	var needed := {}
	for car: Dictionary in cars:
		if not _places.in_pits(car):
			continue
		var away: float = _places.boxes[car["team_id"]] - _places.pit_along(float(car["lap_m"]))
		if car["status"] == "pit_box" or (away > 0.0 and away < COMES_OUT_M):
			needed[car["team_id"]] = true
	for team: String in needed:
		if not _crews.has(team):
			_crews[team] = _make_crew(team)
	for team: String in _crews:
		var crew: Crew = _crews[team]
		crew.out = move_toward(crew.out, 1.0 if needed.has(team) else 0.0, seconds / RUN_SECONDS)
		crew.visible = crew.out > 0.0
		if crew.visible:
			crew.pose(_places.garage_side)


func _make_crew(team: String) -> Crew:
	var crew := Crew.new()
	var paint: TeamPaint = _paints[team]
	for person: Array in PEOPLE:
		var figure := TrackModel.pit_piece(person[0])
		TrackModel.tint(figure, paint.primary, paint.secondary, paint.ribbon)
		crew.add_child(figure)
	crew.transform = _places.pit.frame_at(_places.boxes[team], _places.garage_side * CarPlaces.BOX_SIDE_M)
	add_child(crew)
	return crew


class Crew:
	extends Node3D
	## 0 waiting at the garage, 1 at the car.
	var out := 0.0

	func pose(garage_side: float) -> void:
		var share := smoothstep(0.0, 1.0, out)
		for i in PEOPLE.size():
			var from: Vector3 = PEOPLE[i][1]
			var to: Vector3 = PEOPLE[i][2]
			var spot := from.lerp(to, share)
			# Run around the nose or tail rather than through the car.
			if to.x < 0.0:
				var end := -4.2 if to.z < 0.0 else 4.2
				var corner := Vector3(0, 0, end)
				spot = from.lerp(corner, share).lerp(corner.lerp(to, share), share)
			spot.x *= garage_side
			get_child(i).transform = Transform3D(Basis(Vector3.UP, PEOPLE[i][3] * garage_side), spot)
