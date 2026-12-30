class_name SampleRace
extends RefCounted
## A made-up race for testing and photographing the 3D view: cars loop at a speed that
## dips in corners, one stops in the pits, one retires, and rain comes and goes. It
## follows no racing rules. The state depends only on the time asked for.

const GRID_GAP_M := 8.0
const STOP_SECONDS := 2.6
const PIT_SPEED := 22.0
const PACES: Array[String] = ["steady", "attack", "save"]
const TIRES: Array[String] = ["sprint", "steady", "wet"]

var setup: Dictionary
## Lap on which each car pits, by its order in the entries. None by default.
var stops := {}
## Race seconds at which each car retires.
var failures := {}
var rain := 0.0
var wetness := 0.0
var gap_m := 26.0

var _places: CarPlaces


func _init(track: Dictionary = {}, car_count := 20) -> void:
	setup = SampleData.race_setup(7, car_count / 2)
	if not track.is_empty():
		setup["track"] = track
	_places = CarPlaces.new(setup)


static func real_track(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks/%s.json" % id))


func state(t: float) -> Dictionary:
	var cars := []
	for i in setup["entries"].size():
		cars.append(_car(i, t))
	cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["_far"] > b["_far"])
	for i in cars.size():
		cars[i]["position"] = i + 1
		cars[i].erase("_far")
	return {
		"t": t, "lap": 1, "laps": 12, "phase": "racing" if t > 0.0 else "grid", "rain": rain,
		"wetness": wetness, "cars": cars}


func _car(i: int, t: float) -> Dictionary:
	var entry: Dictionary = setup["entries"][i]
	var length := _places.road.length
	var clock := minf(t, failures.get(i, INF))
	var far := _distance(clock) - GRID_GAP_M * (i + 1) - (gap_m - GRID_GAP_M) * i * smoothstep(0.0, 25.0, clock)
	var status := "out" if t > failures.get(i, INF) else "racing"
	var speed := _distance(clock + 0.5) - _distance(clock - 0.5)
	if stops.has(i):
		var turn_in: float = (int(stops[i]) - 1) * length + _places.pit_entry
		if far > turn_in:
			var arrived := _time_at(turn_in, i)
			var in_lane := t - arrived
			var span := fposmod(_places.pit_exit - _places.pit_entry, length)
			var lane := _places.pit.length
			var box: float = _places.boxes[entry["team_id"]]
			var to_box := box / PIT_SPEED
			var along := minf(in_lane * PIT_SPEED, box)
			speed = PIT_SPEED
			status = "pit_lane"
			if in_lane > to_box:
				along = box + maxf(in_lane - to_box - STOP_SECONDS, 0.0) * PIT_SPEED
				if in_lane < to_box + STOP_SECONDS:
					status = "pit_box"
					speed = 0.0
			if along >= lane:
				var out_for := in_lane - to_box - STOP_SECONDS - (lane - box) / PIT_SPEED
				far = turn_in + span + out_for * 55.0
				status = "racing"
				speed = 55.0
			else:
				far = turn_in + along / lane * span
	return {
		"car_id": entry["car_id"], "driver_id": entry["driver"]["id"], "team_id": entry["team_id"],
		"position": i + 1, "lap": maxi(floori(far / length) + 1, 1), "lap_m": fposmod(far, length),
		"lateral": 0.75 * sin(far / 90.0 + i * 1.3), "speed": 0.0 if status == "out" or t <= 0.0 else speed,
		"status": status, "tire": TIRES[i % 3], "tire_wear": 0.3, "tire_age": 4.0, "fuel_laps": 9.0,
		"pace": PACES[i % 3], "stops": 0, "gap_leader_s": 0.0, "gap_ahead_s": 0.0, "last_lap_s": 0.0,
		"best_lap_s": 0.0, "tire_laps_low": 5.0, "tire_laps_high": 8.0, "_far": far}


## Pulls away from the grid, then runs between 45 and 65 m/s.
func _distance(t: float) -> float:
	var going := maxf(t, 0.0)
	var pulling_away := 55.0 * (going - 4.0 * (1.0 - exp(-going / 4.0)))
	return pulling_away + 20.0 * (1.0 - cos(going * 0.5)) * smoothstep(0.0, 10.0, going)


func _time_at(far: float, i: int) -> float:
	var low := 0.0
	var high := 2000.0
	for step in 40:
		var middle := (low + high) / 2.0
		var there := _distance(middle) - GRID_GAP_M * (i + 1) \
				- (gap_m - GRID_GAP_M) * i * smoothstep(0.0, 25.0, middle)
		if there < far:
			low = middle
		else:
			high = middle
	return low
