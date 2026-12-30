extends RefCounted
## Chance for the race simulation.
##
## Every roll is worked out from (seed, stream, who, when) and nothing else, so there is no
## generator state to save, and changing one call never changes the luck of an unrelated one.
## That keeps "what if I had pitted a lap earlier" replays fair.

enum Stream {
	WEATHER, FORM, LAP_NOISE, MISTAKE, MISTAKE_SIZE, FAILURE, FAILURE_KIND,
	OVERTAKE, CONTACT, LAUNCH, PIT_TIME, PIT_ERROR, SAFETY_CAR, DEBRIS, ORDERS,
	AI_PLAN, AI_PACE, QUALI, RADIO,
}


static func _mix(h: int) -> int:
	# Kept inside 32 bits so that no multiplication can overflow on any device.
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	return h ^ (h >> 16)


## A number from 0 up to but not including 1.
static func unit(race_seed: int, stream: int, who: int = 0, when: int = 0) -> float:
	var h := _mix((race_seed & 0xffffffff) ^ 0x5bd1e995)
	h = _mix((h + stream * 0x9e3779b1 + 1) & 0xffffffff)
	h = _mix((h + who * 0x1f123bb5 + 7) & 0xffffffff)
	h = _mix((h + when * 0x6c8e9cf5 + 13) & 0xffffffff)
	return h / 4294967296.0


static func between(race_seed: int, stream: int, who: int, when: int, low: float, high: float) -> float:
	return lerpf(low, high, unit(race_seed, stream, who, when))


## A bell-shaped number centred on 0, always between -1 and 1.
static func bell(race_seed: int, stream: int, who: int = 0, when: int = 0) -> float:
	var sum := 0.0
	for i in 3:
		sum += unit(race_seed, stream, who, when * 3 + i)
	return sum / 1.5 - 1.0
