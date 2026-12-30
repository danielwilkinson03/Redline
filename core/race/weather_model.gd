extends RefCounted
## The real weather for a session, fixed by the seed before it starts.
## Forecasts must be built from this by adding honest uncertainty; computer rivals never read ahead.

const Rolls := preload("res://core/race/race_rolls.gd")
const RAMP_S := 14.0
const WETTING := 0.022
const DRYING := 0.0045

var showers: Array[Dictionary] = []  # {start, end, intensity}
var start_wetness := 0.0
var drying_rate := 1.0


static func create(race_seed: int, weather: Dictionary, duration: float, drying: float, salt: int = 0) -> RefCounted:
	var w := new()
	w.drying_rate = drying
	var s := Rolls.Stream.WEATHER
	if Rolls.unit(race_seed, s, salt, 0) < float(weather.get("rain_chance", 0.0)):
		var span: Array = weather.get("rain_intensity", [0.3, 0.8])
		var count := 1
		if Rolls.unit(race_seed, s, salt, 1) < float(weather.get("changeability", 0.3)):
			count = 2
		for i in count:
			var n := 10 + i * 5
			var begin := Rolls.between(race_seed, s, salt, n, -0.12, 0.85) * duration
			var lasts := Rolls.between(race_seed, s, salt, n + 1, 0.12, 0.5) * duration
			w.showers.append({
				"start": begin, "end": begin + lasts,
				"intensity": Rolls.between(race_seed, s, salt, n + 2, float(span[0]), float(span[1])),
			})
	# If it is already raining at the start, the track is already wet.
	for shower in w.showers:
		if shower["start"] < 0.0:
			w.start_wetness = maxf(w.start_wetness, float(shower["intensity"]) * 0.9)
	return w


func rain_at(t: float) -> float:
	var rain := 0.0
	for shower in showers:
		var start: float = shower["start"]
		var end: float = shower["end"]
		if t > start and t < end:
			var ramp := clampf(minf(t - start, end - t) / RAMP_S, 0.0, 1.0)
			rain = maxf(rain, ramp * float(shower["intensity"]))
	return rain


func next_wetness(wetness: float, rain: float, dt: float) -> float:
	# Rain can only soak the track as far as its own strength allows.
	var soaked := minf(1.0, rain * 1.25)
	if wetness < soaked:
		return minf(soaked, wetness + rain * WETTING * dt)
	return maxf(soaked, wetness - DRYING * drying_rate * (1.0 - rain) * dt)


func to_dict() -> Dictionary:
	return {"showers": showers.duplicate(true), "start_wetness": start_wetness, "drying_rate": drying_rate}


static func from_dict(d: Dictionary) -> RefCounted:
	var w := new()
	for shower: Dictionary in d["showers"]:
		w.showers.append(shower.duplicate())
	w.start_wetness = float(d["start_wetness"])
	w.drying_rate = float(d["drying_rate"])
	return w
