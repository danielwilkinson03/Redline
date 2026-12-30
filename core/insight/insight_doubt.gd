extends RefCounted
## How unsure a car's engineer is. Everything the forecasts say gets wider or narrower from here.

## What a practice run can study. The keys of an entry's optional `practice`, {topic: runs}.
const TOPICS: Array[String] = ["tires", "rain", "pit"]
const PRACTICE_RUNS := 3  # shared out before each race
const PER_RUN := 0.8

const _TRAITS := {"tires": "tire_reader", "rain": "rain_reader"}
## Numbers for the engineer's own errors, kept clear of the streams core/race uses.
const STREAM_TIRES := 201
const STREAM_RAIN := 202


## From 1 (no idea) down towards 0.1 (nearly certain). `runs` is practice spent on this topic.
static func of(engineer: float, engineer_trait: String, topic: String, runs: int = 0) -> float:
	var doubt := lerpf(1.0, 0.25, clampf(engineer / 100.0, 0.0, 1.0))
	if _TRAITS.get(topic, "") == engineer_trait and engineer_trait != "":
		doubt *= 0.65
	return doubt * pow(PER_RUN, clampi(runs, 0, PRACTICE_RUNS))


static func of_entry(entry: Dictionary, topic: String) -> float:
	var crew: Dictionary = entry.get("crew", {})
	return of(float(crew.get("engineer", 50)), str(crew.get("engineer_trait", "")), topic, practice_runs(entry, topic))


static func practice_runs(entry: Dictionary, topic: String) -> int:
	var practice: Variant = entry.get("practice")
	return int(practice.get(topic, 0)) if practice is Dictionary else 0
