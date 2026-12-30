extends RefCounted
## The engineer's view of the coming weather.
##
## The real weather is fixed before the race starts, so a forecast could cheat by reading it.
## This one never does so directly. It takes blurry readings of the sky: the real rain plus an error,
## larger the further ahead it looks and the weaker the engineer. It then compares many made-up
## afternoons that suit this track with those readings, and counts how many are wet at each moment.
## The result is honest by design: of all the times it says 30%, it rains about 3 in 10.

const Rolls := preload("res://core/race/race_rolls.gd")
const WeatherModel := preload("res://core/race/weather_model.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")

const AFTERNOONS := 500
const STEP_S := 15.0
const RAINING := 0.03  # the same level at which the race announces rain
const SEEN_ERROR := 0.4

var duration: float
var points: int
var _doubt: float
var _error_scale: float
var _dry_prior: float
## The rain at each point in time for each made-up wet afternoon, one after another.
var _rain: PackedFloat32Array
var _readings_truth: PackedFloat32Array
var _reading_noise: PackedFloat32Array


## `truth` is the race's own weather, used only to make the blurry readings.
static func create(race_seed: int, climate: Dictionary, expected_s: float, truth: RefCounted, doubt: float) -> RefCounted:
	var f := new()
	f.duration = expected_s
	f.points = ceili(expected_s * 1.25 / STEP_S) + 1
	f._doubt = doubt
	f._error_scale = float(climate.get("forecast_error", 1.0))
	var rain_chance := clampf(float(climate.get("rain_chance", 0.0)), 0.0, 1.0)
	f._dry_prior = 1.0 - rain_chance
	for i in f.points:
		f._readings_truth.append(truth.rain_at(i * STEP_S))
		f._reading_noise.append(_normal(race_seed, i))
	if rain_chance > 0.0:
		var wet := climate.duplicate()
		wet["rain_chance"] = 1.0
		f._rain.resize(AFTERNOONS * f.points)
		for n in AFTERNOONS:
			# Made-up afternoons have their own seeds, unrelated to the race's.
			var showers: Array[Dictionary] = WeatherModel.create(7919 * (n + 1), wet, expected_s, 1.0).showers
			for shower in showers:
				var first := maxi(0, ceili(shower["start"] / STEP_S))
				var last := mini(f.points - 1, floori(shower["end"] / STEP_S))
				for i in range(first, last + 1):
					var at := i * STEP_S
					var ramp := clampf(minf(at - shower["start"], shower["end"] - at) / WeatherModel.RAMP_S, 0.0, 1.0)
					var spot := n * f.points + i
					f._rain[spot] = maxf(f._rain[spot], ramp * shower["intensity"])
	return f


## The view from time `now`, or from before the race when `now` is below 0.
## {times, chance, low, high, change}. `change` is the next switch between dry and rain:
## {to, chance, from_s, until_s}, or empty when none is at all likely.
func look(now: float, rain_now: float) -> Dictionary:
	var weights := _weigh(now, rain_now)
	var times: Array[float] = []
	var chance: Array[float] = []
	var low: Array[float] = []
	var high: Array[float] = []
	var first := maxi(0, ceili(now / STEP_S))
	for i in range(first, points):
		var p := 0.0
		for n in AFTERNOONS if not _rain.is_empty() else 0:
			if _rain[n * points + i] > RAINING:
				p += weights[n]
		var room := (0.12 + 0.6 * _blur(i * STEP_S - maxf(now, -120.0))) * sqrt(maxf(0.0, p * (1.0 - p)))
		times.append(i * STEP_S)
		chance.append(p)
		low.append(clampf(p - room, 0.0, 1.0))
		high.append(clampf(p + room, 0.0, 1.0))
	return {"times": times, "chance": chance, "low": low, "high": high, "change": _next_change(weights, first, now >= 0.0 and rain_now > RAINING)}


## Just the ranges, at the times asked for: {low: [...], high: [...]}.
func at(times: Array, now: float, rain_now: float) -> Dictionary:
	var view := look(now, rain_now)
	var low := []
	var high := []
	for time: float in times:
		low.append(value_at(view, "low", time))
		high.append(value_at(view, "high", time))
	return {"low": low, "high": high}


## `key` is "chance", "low" or "high" of a view from look().
static func value_at(view: Dictionary, key: String, time: float) -> float:
	var values: Array[float] = view[key]
	if values.is_empty():
		return 0.0
	var x := clampf((time - view["times"][0]) / STEP_S, 0.0, values.size() - 1.0)
	return lerpf(values[int(x)], values[mini(int(x) + 1, values.size() - 1)], x - int(x))


## How large the error is for something `ahead` seconds away: near 0 for now, up to about 1.
func _blur(ahead: float) -> float:
	var far := clampf(ahead / maxf(1.0, duration), 0.0, 1.0)
	return _doubt * _error_scale * (0.35 + 0.65 * sqrt(far))


## How well each made-up afternoon fits what has been seen so far and the readings ahead.
func _weigh(now: float, rain_now: float) -> PackedFloat64Array:
	var weights := PackedFloat64Array()
	if _rain.is_empty():
		return weights
	var fit := PackedFloat64Array()
	fit.resize(AFTERNOONS)
	var dry_fit := 0.0
	var best := -INF
	var seen := PackedFloat32Array()
	var trust := PackedFloat32Array()
	for i in points:
		var ahead := i * STEP_S - maxf(now, -120.0)
		var past := now >= 0.0 and ahead <= 0.0
		var error := SEEN_ERROR if past else 2.6 * _blur(ahead)
		var reading := _readings_truth[i] + (0.0 if past else error * _reading_noise[i])
		seen.append(reading)
		trust.append(1.0 / (2.0 * error * error))
		dry_fit -= reading * reading * trust[i]
	for n in AFTERNOONS:
		var sum := 0.0
		var row := n * points
		for i in points:
			var off := _rain[row + i] - seen[i]
			sum -= off * off * trust[i]
		if now >= 0.0:
			# Whether it is raining right now is a plain fact.
			var here := mini(points - 1, roundi(now / STEP_S))
			if (_rain[row + here] > RAINING) != (rain_now > RAINING):
				sum -= 6.0
		fit[n] = sum
		best = maxf(best, sum)
	if now >= 0.0 and rain_now > RAINING:
		dry_fit = -INF
	best = maxf(best, dry_fit)
	var total := _dry_prior * exp(dry_fit - best)
	for n in AFTERNOONS:
		var weight := (1.0 - _dry_prior) / AFTERNOONS * exp(fit[n] - best)
		weights.append(weight)
		total += weight
	for n in AFTERNOONS:
		weights[n] /= total
	return weights


func _next_change(weights: PackedFloat64Array, first: int, raining: bool) -> Dictionary:
	var at := PackedFloat64Array()
	at.resize(points)
	var total := 0.0
	var finish := mini(points, ceili(duration / STEP_S))
	for n in weights.size():
		for i in range(first, finish):
			if (_rain[n * points + i] > RAINING) != raining:
				at[i] += weights[n]
				total += weights[n]
				break
	if total < 0.05:
		return {}
	var from_s := -1.0
	var until_s := 0.0
	var sum := 0.0
	for i in points:
		sum += at[i]
		if from_s < 0.0 and sum >= total * 0.1:
			from_s = maxf(0.0, (i - 1) * STEP_S)
		if sum >= total * 0.9:
			until_s = i * STEP_S
			break
	return {"to": "dry" if raining else "rain", "chance": minf(1.0, total), "from_s": from_s, "until_s": until_s}


## A bell-shaped error with no hard limits, the same every time for the same race.
static func _normal(race_seed: int, i: int) -> float:
	var a := maxf(1.0e-9, Rolls.unit(race_seed, Doubt.STREAM_RAIN, i, 0))
	return sqrt(-2.0 * log(a)) * cos(TAU * Rolls.unit(race_seed, Doubt.STREAM_RAIN, i, 1))
