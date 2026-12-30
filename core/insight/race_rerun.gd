class_name RaceRerun
extends RefCounted
## Runs a finished race again from its setup and the player's calls, and says whether it came out
## the same. Everything that asks "what if" starts here, so nothing is ever built on a race that
## did not happen.

var setup: Dictionary
## The player's calls, as `call` events, in order.
var calls: Array[Dictionary] = []

var _lap_log: Array


static func create(race_setup: Dictionary, result: Dictionary) -> RaceRerun:
	var r := RaceRerun.new()
	r.setup = race_setup
	r._lap_log = result["lap_log"]
	for event: Dictionary in result["events"]:
		if event["type"] == "call":
			r.calls.append(event)
	return r


## Makes the calls that are due, the first `done` of them being made already. Returns how many are
## made now. Use it before each step of RaceSim.DT.
func make_calls(sim: RaceSim, done: int) -> int:
	while done < calls.size() and calls[done]["t"] <= sim.t:
		sim.command(calls[done]["data"])
		done += 1
	return done


## Whether a race run to its end matches the real one.
func matches(sim: RaceSim) -> bool:
	if sim.lap_log.size() != _lap_log.size():
		return false
	for i in _lap_log.size():
		if _lap_log[i]["car_id"] != sim.lap_log[i]["car_id"] or absf(_lap_log[i]["t"] - sim.lap_log[i]["t"]) > 0.001:
			return false
	return true
