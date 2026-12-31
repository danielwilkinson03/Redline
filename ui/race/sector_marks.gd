class_name SectorMarks
extends RefCounted
## Remembers the best time anyone has set in each part of the lap during qualifying, and says how
## each car's latest one compares: "best" of all, "better" than its own before, or just "set".

var _best := [INF, INF, INF]
var _own := {}
## Each car's bests as they stood when its latest lap began.
var _before := {}
var _marks := {}
## car_id -> [laps finished, sectors of the next lap] already counted.
var _seen := {}


## Counts every lap of a session that is picked up again partway, in the order they were set.
func catch_up(sim: QualifyingSim) -> void:
	var laps := []
	for car: Dictionary in sim.state()["cars"]:
		for lap: Dictionary in sim.laps_of(car["car_id"]):
			laps.append([lap["at"], car["car_id"], lap["sectors"]])
		_seen[car["car_id"]] = [car["laps_set"], 0]
	laps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for lap: Array in laps:
		for i: int in lap[2].size():
			_count(lap[1], i, lap[2][i])


func look(sim: QualifyingSim, state: Dictionary) -> void:
	for car: Dictionary in state["cars"]:
		var id: String = car["car_id"]
		var seen: Array = _seen.get_or_add(id, [0, 0])
		if int(car["laps_set"]) > seen[0]:
			var laps := sim.laps_of(id)
			while seen[0] < laps.size():
				var times: Array = laps[seen[0]]["sectors"]
				for i in range(seen[1], times.size()):
					_count(id, i, times[i])
				seen[0] += 1
				seen[1] = 0
		var now: Array = car["sectors"]
		if now.size() < seen[1]:
			seen[1] = 0  # That lap was given up.
		while seen[1] < now.size():
			_count(id, seen[1], now[seen[1]])
			seen[1] += 1


func mark_of(car_id: String) -> String:
	return _marks.get(car_id, "")


## How a lap under way compares with the car's best times before it, in the sectors it has done.
func split_of(car: Dictionary) -> String:
	var behind := 0.0
	var own: Array = _before.get(car["car_id"], [])
	var done: Array = car["sectors"]
	if done.is_empty() or own.is_empty() or car["laps_set"] < 1 or done.size() >= own.size():
		return ""
	for i in done.size():
		behind += done[i] - own[i]
	return "%+.2f so far" % behind


func _count(car_id: String, i: int, time: float) -> void:
	var own: Array = _own.get_or_add(car_id, [INF, INF, INF])
	if i == 0:
		_before[car_id] = own.duplicate()
	_marks[car_id] = "best" if time < _best[i] else ("better" if time < own[i] else "set")
	_best[i] = minf(_best[i], time)
	own[i] = minf(own[i], time)
