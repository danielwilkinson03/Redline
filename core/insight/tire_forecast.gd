extends RefCounted
## How many laps a set of tires has left, as the range an engineer can honestly give.

const Rules := preload("res://core/race/race_rules.gd")
const RoadModel := preload("res://core/race/track_model.gd")

const WORN_OUT := 0.95


## [low, high]. `error` is the engineer's own mistake about this set, from -1 to 1: it moves the range
## but never so far that the likely answer falls outside it.
static func laps_left(track: RoadModel, tire: int, wear: float, pace: int, wear_factor: float, wetness: float,
		doubt: float, error: float) -> Array[float]:
	var per_lap: float = Rules.wear_per_m(tire, track.tire_wear, track.race_m) * track.length * wear_factor \
		* Rules.PACE_WEAR[pace] * Rules.surface_wear(tire, wetness)
	var spread := 0.05 + 0.27 * doubt
	var guess := maxf(0.0, (WORN_OUT - wear) / per_lap) * (1.0 + 0.7 * spread * error)
	# Running close behind another car wears tires faster, and nobody knows how much of that is coming.
	return [guess / (1.0 + spread) / (1.0 + 0.08 * track.dirty_air), guess * (1.0 + spread)]
