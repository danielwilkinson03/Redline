extends RefCounted
## Which gears and aerodynamics a car's engineer suggests, and how sure they are.
## The engineer reads the track with an error of their own, which shrinks as the car runs laps.
## So the first suggestion can be wrong, and qualifying is the chance to find out.

const Rolls := preload("res://core/race/race_rolls.gd")
const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")

const STREAM_SETUP := 203  # kept clear of the streams core/race uses
const PER_LAP := 0.8  # how much of the error is left after each flying lap
const USUAL_LAPS := 5  # what a team has learned by the time of the race


## {gears, aero, gears_sure, aero_sure}, for a track this wet and after this many flying laps.
## `index` is the car's place in the entries. Each `_sure` is `certain`, `likely` or `guess`.
static func suggest(track: RoadModel, race_setup: Dictionary, index: int, wetness: float, laps: int) -> Dictionary:
	var error := Doubt.of_entry(race_setup["entries"][index], "setup") * pow(PER_LAP, laps)
	var gears := _read(Rules.ideal_gears(track.gear_need, wetness), error, race_setup, index, 0)
	var aero := _read(Rules.ideal_aero(track.power_share, wetness), error, race_setup, index, 1)
	return {"gears": Rules.GEARS[_step(gears) + 1], "aero": Rules.AEROS[_step(aero) + 1],
		"gears_sure": _sure(gears, error), "aero_sure": _sure(aero, error)}


## What a team races with when nothing was chosen for it, as Vector2i(gears, aero).
static func best_guess(track: RoadModel, race_setup: Dictionary, index: int, wetness: float) -> Vector2i:
	return Rules.entry_setup(suggest(track, race_setup, index, wetness, USUAL_LAPS), Vector2i.ZERO)


static func _read(ideal: float, error: float, race_setup: Dictionary, index: int, which: int) -> float:
	return ideal + error * Rolls.bell(int(race_setup["seed"]), STREAM_SETUP, index, which)


static func _step(value: float) -> int:
	return clampi(roundi(value), -1, 1)


## The error is never larger than `error`, so a reading further than that from a tie can't be wrong.
static func _sure(value: float, error: float) -> String:
	var margin := absf(absf(value) - 0.5)
	return "certain" if margin >= error else ("likely" if margin >= error * 0.35 else "guess")
