class_name CarPlaces
extends RefCounted
## Turns a car's numbers in the race state into a place in the 3D world.

## Meters over which a car moves between its line on the road and the pit lane.
const PIT_BLEND_M := 40.0
## How far to the garage side of the pit lane a car stops.
const BOX_SIDE_M := 3.0
const BOX_SWERVE_M := 16.0
## Keeps wheels inside the white lines when lateral is -1 or 1.
const EDGE_ROOM_M := 1.3

var road: TrackPath
var pit: TrackPath
var pit_entry := 0.0
var pit_exit := 0.0
## 1 when the garages are on the driver's right, -1 on the left.
var garage_side := 1.0
## Distance along the pit lane of each team's stopping place.
var boxes := {}

var _pit_span := 0.0


func _init(setup: Dictionary) -> void:
	var track: Dictionary = setup["track"]
	var lane: Dictionary = track["pit_lane"]
	road = TrackPath.from_track(track)
	pit = TrackPath.from_pit_lane(lane)
	pit_entry = float(lane["entry_m"])
	pit_exit = float(lane["exit_m"])
	_pit_span = fposmod(pit_exit - pit_entry, road.length)
	garage_side = _garage_side(lane)
	var teams: Array[String] = []
	for entry: Dictionary in setup["entries"]:
		if not teams.has(entry["team_id"]):
			teams.append(entry["team_id"])
	var gap := float(lane.get("box_gap_m", pit.length * 0.6 / maxi(teams.size(), 1)))
	var first := float(lane.get("box_first_m", pit.length * 0.2))
	for i in teams.size():
		boxes[teams[i]] = first + i * gap


## Whether a car is drawn on the pit lane. A car can be told to enter just before it
## reaches the entry, or to rejoin just before the exit, so its place on the lap decides.
func in_pits(car: Dictionary) -> bool:
	return (car["status"] == "pit_lane" or car["status"] == "pit_box") \
			and fposmod(float(car["lap_m"]) - pit_entry, road.length) <= _pit_span


## Distance along the pit lane for a car in it.
func pit_along(lap_m: float) -> float:
	var past_entry := fposmod(lap_m - pit_entry, road.length)
	if past_entry > _pit_span:
		# Just before the entry or just after the exit, by a rounding error.
		return 0.0 if road.length - past_entry < past_entry - _pit_span else pit.length
	return past_entry / _pit_span * pit.length


func road_side(lap_m: float, lateral: float) -> float:
	return lateral * (road.half_width_at(lap_m) - EDGE_ROOM_M)


## Meters right of the pit lane's center.
func pit_side(along: float, lap_m: float, lateral: float, team_id: String) -> float:
	var on_road := 1.0 - smoothstep(0.0, PIT_BLEND_M, minf(along, pit.length - along))
	var box: float = boxes.get(team_id, -1000.0)
	var at_box := 1.0 - smoothstep(0.0, BOX_SWERVE_M, absf(along - box))
	return road_side(lap_m, lateral) * on_road + garage_side * BOX_SIDE_M * at_box * (1.0 - on_road)


## A place ahead of or behind a car on the line it is following.
func near(car: Dictionary, offset: float, side: float) -> Vector3:
	var lap_m := float(car["lap_m"])
	if not in_pits(car):
		return road.point_at(lap_m + offset, side)
	var along := pit_along(lap_m) + offset
	if along < 0.0:
		return road.point_at(pit_entry + along, side)
	if along > pit.length:
		return road.point_at(pit_exit + along - pit.length, side)
	return pit.point_at(along, side)


static func _garage_side(lane: Dictionary) -> float:
	if lane.has("side"):
		return 1.0 if lane["side"] == "right" else -1.0
	# The lane leaves the road toward its own side, and the garages are beyond it.
	var raw: Array = lane["points"]
	var start := Vector2(raw[0][0], raw[0][2])
	var finish := Vector2(raw[-1][0], raw[-1][2])
	var middle: Array = raw[raw.size() / 2]
	return 1.0 if (finish - start).cross(Vector2(middle[0], middle[2]) - start) > 0.0 else -1.0
