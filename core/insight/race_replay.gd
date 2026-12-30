class_name RaceReplay
extends RefCounted
## Lets the player take over a finished race from any lap and see how it comes out.
##
## prepare() runs the race again exactly as it happened, keeping a copy from the start of each lap.
## start(lap) turns one into a race to play on from. The weather is the same, and so is the luck:
## the same calls at the same times give the same race. A replay is a race of its own, so nothing
## done in it can reach the real result.
##
## prepare() takes about as long as one race at full speed, so call it off the main thread. Set
## `cancelled` to make it give up.

const Car := preload("res://core/race/race_car.gd")

var cancelled := false
## Whether prepare() has finished, and whether it could rebuild the race. Set by the caller, on the
## main thread, with put().
var ready := false
var works := false

var _setup: Dictionary
var _result: Dictionary
var _rerun: RaceRerun
var _mine: Array[String] = []  # best finisher first
var _rows := {}  # car_id -> its line in the classification
var _laps := {}  # car_id -> its lap_log rows, in order
var _starts: Array[Dictionary] = []  # one for each lap, from lap 1


## `setup` must be the race_setup the race was started with.
static func create(setup: Dictionary, result: Dictionary) -> RaceReplay:
	var r := RaceReplay.new()
	r._setup = setup
	r._result = result
	r._rerun = RaceRerun.create(setup, result)
	for row: Dictionary in result["classification"]:
		r._rows[row["car_id"]] = row
		if row["team_id"] == setup["player_team_id"]:
			r._mine.append(row["car_id"])
			r._laps[row["car_id"]] = []
	for row: Dictionary in result["lap_log"]:
		if r._laps.has(row["car_id"]):
			r._laps[row["car_id"]].append(row)
	return r


## The player's cars, best finisher first.
func player_cars() -> Array[String]:
	return _mine


## Each lap the player can take over from, with where their cars were as it began:
## [{lap, places: {car_id: position}}]. Cars already out are left out. Exact once `works` is true;
## before that it comes from the lap times, and may hold a lap too many.
func moments() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for lap in range(1, (_starts.size() if works else int(_setup["laps"])) + 1):
		var places := {}
		if works:
			for car: Dictionary in _starts[lap - 1]["cars"]:
				if car["car_id"] in _mine and car["status"] != Car.Status.OUT:
					places[car["car_id"]] = int(car["position"])
		else:
			for id in _mine:
				var rows: Array = _laps[id]
				if rows.size() >= lap or (rows.size() == lap - 1 and _rows[id]["dnf"]):
					places[id] = int(rows[lap - 2]["position"]) if lap > 1 else int(_rows[id]["grid"])
		if places.is_empty():
			break
		found.append({"lap": lap, "places": places})
	return found


## Runs the race again and returns what put() needs. Empty if it did not come out the same.
func prepare() -> Array[Dictionary]:
	var starts: Array[Dictionary] = []
	var sim := RaceSim.create(_setup)
	var done := 0
	while not sim.is_finished() and not cancelled:
		if starts.size() < sim.laps and _begun(sim) > starts.size():
			sim.take_events()  # A replay's news starts from here.
			var start_ := sim.to_dict()
			for i in sim.cars.size():
				start_["cars"][i]["car_id"] = sim.cars[i].car_id
			starts.append(start_)
		done = _rerun.make_calls(sim, done)
		sim.advance(RaceSim.DT)
	if cancelled or not _rerun.matches(sim):
		starts.clear()
	return starts


func put(starts: Array[Dictionary]) -> void:
	_starts = starts
	works = not starts.is_empty()
	ready = true


## A new race, stopped as the first of the player's cars begins this lap.
func start(lap: int) -> RaceSim:
	return RaceSim.from_dict(_starts[clampi(lap, 1, _starts.size()) - 1])


## The stops one of the player's cars really made, as in RaceDebrief.stops_of().
func real_stops(car_id: String) -> Array[Dictionary]:
	return RaceDebrief.stops_of(_result, car_id)


## The real race beside a finished replay, for each of the player's cars, best real finisher first:
## [{car_id, real, replay, gained}]. `real` and `replay` are {position, out, stops, places}, where
## `places` is the position at the start and after each lap. `gained` is places won by the replay.
func compare(replayed: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id in _mine:
		var real := _story(_result, id)
		var other := _story(replayed, id)
		found.append({"car_id": id, "real": real, "replay": other, "gained": real["position"] - other["position"]})
	return found


## The lap the first of the player's running cars has begun, or 0 if none is running.
func _begun(sim: RaceSim) -> int:
	var lap := 0
	for car in sim.cars:
		if car.car_id in _mine and car.status != Car.Status.OUT:
			lap = maxi(lap, car.laps_done + 1)
	return lap


static func _story(result: Dictionary, car_id: String) -> Dictionary:
	var row: Dictionary = {}
	for line: Dictionary in result["classification"]:
		if line["car_id"] == car_id:
			row = line
	var places: Array[int] = [int(row["grid"])]
	for lap: Dictionary in result["lap_log"]:
		if lap["car_id"] == car_id:
			places.append(int(lap["position"]))
	if not row["dnf"]:
		places[-1] = int(row["position"])
	return {"position": int(row["position"]), "out": bool(row["dnf"]), "stops": RaceDebrief.stops_of(result, car_id), "places": places}
