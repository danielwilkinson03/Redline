class_name RaceWhatIf
extends RefCounted
## What another call was likely to do, found by re-running the race.
##
## The race is first replayed from its setup and the player's calls. If the replay doesn't match the
## real race exactly, there are no answers rather than wrong ones. Then, for each stop asked about,
## the race is re-run from that point with the call changed. The weather stays as it was, but luck
## (mistakes, failures, passes, pit errors) is rolled afresh each time, so an answer says what the call
## was likely to do and not what one lucky roll did. The player's own call is re-run the same way.
##
## Takes several seconds. Call prepare(), then work_out(i) for each question and hand each result to
## put(). prepare() and work_out() may run off the main thread, and once prepare() is done the questions
## can run side by side. Set `cancelled` to make them give up at once.

const Rules := preload("res://core/race/race_rules.gd")
const Car := preload("res://core/race/race_car.gd")

const TRIES := 2  # runs of each alternative, to pick the most promising
const RUNS := 8  # runs of the chosen alternative and of the player's own call
const MATTERS := 0.75  # average places before a difference is worth mentioning

const WAITING := "Working out what another call would have done..."

var cancelled := false
## True while answers are on their way, so that the debrief can say so.
var waiting := false
var questions: Array[Dictionary] = []

var _setup: Dictionary
var _result: Dictionary
var _calls: Array[Dictionary] = []
var _answers: Array[Dictionary] = []
## Where each question re-runs from: [{race, calls_done}]. Only the background work touches it, since the
## screen reads `questions` meanwhile.
var _starts: Array[Dictionary] = []


## questions: [{car_id, stop}], where stop counts from 0.
static func create(setup: Dictionary, result: Dictionary, asked: Array[Dictionary]) -> RaceWhatIf:
	var w := RaceWhatIf.new()
	w._setup = setup
	w._result = result
	for event: Dictionary in result["events"]:
		if event["type"] == "call":
			w._calls.append(event)
	for question in asked:
		var item := question.duplicate()
		item["stops"] = RaceDebrief.stops_of(result, question["car_id"])
		item["options"] = w._options(item["stops"], question["stop"])
		item["first_lap"] = maxi(1, mini(item["stops"][question["stop"]]["lap"], _earliest(item["options"], question["stop"])))
		if not item["options"].is_empty():
			w.questions.append(item)
			w._answers.append({})
	return w


## Replays the race and keeps the moment each question starts from. False if there is nothing to
## answer or the replay does not match the race.
func prepare() -> bool:
	if questions.is_empty():
		return false
	var sim := RaceSim.create(_setup)
	var next := 0
	var starts: Array[Dictionary] = []
	for question in questions:
		starts.append({})
	while not sim.is_finished() and not cancelled:
		for i in questions.size():
			if starts[i].is_empty() and _car(sim, questions[i]["car_id"]).laps_done >= questions[i]["first_lap"] - 1:
				starts[i] = {"race": _keep(sim), "calls_done": next}
		while next < _calls.size() and _calls[next]["t"] <= sim.t:
			sim.command(_calls[next]["data"])
			next += 1
		sim.advance(RaceSim.DT)
	_starts = starts
	return not cancelled and _same_race(sim)


## Works out one answer, or {} if cancelled. Changes nothing, so it can run beside others.
## Another `luck` gives a second opinion from different rolls, for checking.
func work_out(i: int, luck: int = 0) -> Dictionary:
	var question := questions[i]
	if _starts[i].is_empty():
		return {}
	var best := {}
	var best_mean := INF
	for option: Dictionary in question["options"]:
		var sum := 0.0
		for n in TRIES:
			sum += _run(i, option["stops"], luck + 5000 + n)
		if sum / TRIES < best_mean:
			best_mean = sum / TRIES
			best = option
	# Fresh luck for the comparison, so that a lucky try can't flatter an alternative.
	var other: Array[int] = []
	var own: Array[int] = []
	for n in RUNS:
		other.append(_run(i, best["stops"], luck + n))
		own.append(_run(i, question["stops"], luck + n))
	return {} if cancelled else _compare(best["title"], other, own)


func put(i: int, found: Dictionary) -> void:
	_answers[i] = found


func work_out_all() -> void:
	if prepare():
		for i in questions.size():
			put(i, work_out(i))


## The answer in words, or "" while there is none.
func answer(car_id: String, stop: int) -> String:
	for i in questions.size():
		if waiting and _answers[i].is_empty() and questions[i]["car_id"] == car_id and questions[i]["stop"] == stop:
			return WAITING
	return details(car_id, stop).get("text", "")


## {title, verdict: "better", "worse" or "same", own: [positions], other: [positions], text}, or {}.
func details(car_id: String, stop: int) -> Dictionary:
	for i in questions.size():
		if questions[i]["car_id"] == car_id and questions[i]["stop"] == stop:
			return _answers[i]
	return {}


# --- Choosing alternatives --------------------------------------------------------------------

func _options(stops: Array[Dictionary], which: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var laps := int(_setup["laps"])
	var here := stops[which]
	if here["error"] and here["crew"] == "quick":
		# The crew's mistake is what the player will be wondering about.
		options.append({"title": "Asking for a careful stop", "stops": _changed(stops, which, {"crew": "careful"})})
		return options
	var after: int = stops[which - 1]["lap"] + 1 if which > 0 else 0
	var before: int = stops[which + 1]["lap"] - 1 if which + 1 < stops.size() else laps - 1
	for shift: int in [-2, 2]:
		var lap: int = here["lap"] + shift
		if lap > after and lap < before and lap >= 2:
			options.append({"title": "Stopping on lap %d" % lap, "stops": _changed(stops, which, {"lap": lap})})
	var swap: String = {"sprint": "steady", "steady": "sprint", "wet": "steady"}[here["tire"]]
	options.append({"title": "Taking %s tires instead" % swap, "stops": _changed(stops, which, {"tire": swap})})
	if which + 1 < stops.size():
		var rest := stops.duplicate(true)
		rest.remove_at(which)
		options.append({"title": "Staying out until lap %d" % stops[which + 1]["lap"], "stops": rest})
	return options


## The lap to start re-running from: early enough for every alternative.
static func _earliest(options: Array[Dictionary], which: int) -> int:
	var lap := 1000
	for option in options:
		if which < option["stops"].size():
			lap = mini(lap, option["stops"][which]["lap"])
	return lap


static func _changed(stops: Array[Dictionary], which: int, change: Dictionary) -> Array[Dictionary]:
	var copy: Array[Dictionary] = stops.duplicate(true)
	copy[which].merge(change, true)
	return copy


# --- Running ----------------------------------------------------------------------------------

## A race frozen for re-running. The record so far is left out, because only the finish matters.
static func _keep(sim: RaceSim) -> Dictionary:
	var d := sim.to_dict()
	d["events"] = []
	d["lap_log"] = []
	d["events_taken"] = 0
	return d


## Runs to the finish with the car making the given stops, and returns its position.
func _run(i: int, stops: Array, luck: int) -> int:
	var sim := RaceSim.from_dict(_starts[i]["race"])
	sim.race_seed = (int(_setup["seed"]) + 104729 * (luck + 1)) & 0xffffffff
	var car := _car(sim, questions[i]["car_id"])
	car.plan.clear()
	car.follow_plan = false
	car.pit_tire = -1
	var next: int = _starts[i]["calls_done"]
	var told := 0  # the last lap on which a stop was called
	while not cancelled and not sim.is_finished() and not car.done and car.status != Car.Status.OUT:
		while next < _calls.size() and _calls[next]["t"] <= sim.t:
			var call_: Dictionary = _calls[next]["data"]
			if call_["car_id"] != car.car_id or not _moves_a_stop(call_, car):
				sim.command(call_)
			next += 1
		var lap := car.laps_done + 1
		if lap > told and car.status == Car.Status.RACING:
			told = lap
			for stop: Dictionary in stops:
				if stop["lap"] == lap:
					sim.command({"type": "pit", "car_id": car.car_id, "tire": stop["tire"], "crew": stop["crew"]})
		sim.advance(RaceSim.DT)
	return car.position


## True for calls about when to stop, including the player's answer to a driver who asked about it.
static func _moves_a_stop(call_: Dictionary, car: Car) -> bool:
	if call_["type"] == "answer":
		return not car.ask.get("kind", "") in ["release", "swap"]
	return call_["type"] in ["pit", "cancel_pit"]


func _same_race(sim: RaceSim) -> bool:
	var real: Array = _result["lap_log"]
	if sim.lap_log.size() != real.size():
		return false
	for i in real.size():
		if real[i]["car_id"] != sim.lap_log[i]["car_id"] or absf(real[i]["t"] - sim.lap_log[i]["t"]) > 0.001:
			return false
	return true


static func _car(sim: RaceSim, car_id: String) -> Car:
	for car in sim.cars:
		if car.car_id == car_id:
			return car
	return null


# --- Words ------------------------------------------------------------------------------------

static func _compare(title: String, other: Array[int], own: Array[int]) -> Dictionary:
	var gain := 0.0
	for i in own.size():
		gain += own[i] - other[i]
	gain /= own.size()
	var spread := 0.0
	for i in own.size():
		spread += pow(own[i] - other[i] - gain, 2.0)
	spread = sqrt(spread / (own.size() - 1) / own.size())  # how far luck alone could move the average
	var verdict := "same"
	if absf(gain) >= MATTERS and absf(gain) > 1.5 * spread:
		verdict = "better" if gain > 0.0 else "worse"
	var text := "%s would probably have changed little." % title
	if verdict == "better":
		text = "%s would probably have meant %s. Your call usually leads to %s." % [title, _usual(other), _usual(own)]
	elif verdict == "worse":
		text = "Good call: %s would probably have meant %s. Yours usually leads to %s." % [title.left(1).to_lower() + title.substr(1), _usual(other), _usual(own)]
	return {"title": title, "verdict": verdict, "own": own, "other": other, "text": text}


## The middle of the results, without the luckiest and unluckiest: "5th" or "4th to 6th".
static func _usual(places: Array[int]) -> String:
	var sorted := places.duplicate()
	sorted.sort()
	var low: int = sorted[2]
	var high: int = sorted[-3]
	return ordinal(low) if low == high else "%s to %s" % [ordinal(low), ordinal(high)]


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
