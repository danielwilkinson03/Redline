class_name RuleChanges
extends RefCounted
## Each new season changes one technical rule, and every third season also changes how points work.
## car_effects multiplies every car's rating in that area once, so teams that relied on it lose most.
## "set" changes lasting rules.

const SPORTING_EVERY := 3
## A change cannot return until this many others have been used.
const NO_REPEAT := 3

const STARTING_RULES := {
	"points_system": "standard",
	"fastest_lap_points": 0,
	"final_round_multiplier": 1,
	"recent": [],
}

const TECHNICAL: Array[Dictionary] = [
	{"id": "smaller_intakes", "title": "Smaller air intakes",
		"text": "Engines breathe less, so strong engines lose the most.",
		"car_effects": {"power": 0.78}},
	{"id": "flat_floors", "title": "Flat floors",
		"text": "Cars lose the floor shapes that held them down in corners.",
		"car_effects": {"grip": 0.78}},
	{"id": "closed_bodywork", "title": "Closed bodywork",
		"text": "Cooling vents are covered over, so cooling work must start again.",
		"car_effects": {"cooling": 0.7}},
	{"id": "shared_gearbox", "title": "Shared gearbox",
		"text": "Every team fits the same new gearbox and has to learn its faults.",
		"car_effects": {"reliability": 0.75}},
	{"id": "narrow_cars", "title": "Narrower cars",
		"text": "Slimmer cars have less room for grip and for cooling.",
		"car_effects": {"grip": 0.86, "cooling": 0.86}},
	{"id": "new_fuel", "title": "New fuel",
		"text": "A cleaner fuel costs power and is hard on old engine parts.",
		"car_effects": {"power": 0.86, "reliability": 0.86}},
	{"id": "lighter_cars", "title": "Lighter cars",
		"text": "Lighter frames are fragile and leave less room for cooling.",
		"car_effects": {"reliability": 0.86, "cooling": 0.86}},
	{"id": "clean_sheet", "title": "Clean-sheet cars",
		"text": "Every car is redesigned. Every team loses a little of everything.",
		"car_effects": {"power": 0.88, "grip": 0.88, "cooling": 0.88, "reliability": 0.88}},
]

const SPORTING: Array[Dictionary] = [
	{"id": "points_winner_bonus", "title": "Winning pays more",
		"text": "First place is worth far more than second.",
		"set": {"points_system": "winner_bonus"}},
	{"id": "points_deep_field", "title": "Points down to 16th",
		"text": "Sixteen cars score, so steady finishes add up.",
		"set": {"points_system": "deep_field"}},
	{"id": "points_standard", "title": "Standard points return",
		"text": "Twelve cars score again.",
		"set": {"points_system": "standard"}},
	{"id": "fastest_lap_on", "title": "Points for the fastest lap",
		"text": "The fastest lap of each race is worth two extra points.",
		"set": {"fastest_lap_points": 2}},
	{"id": "fastest_lap_off", "title": "No fastest lap points",
		"text": "The fastest lap no longer scores.",
		"set": {"fastest_lap_points": 0}},
	{"id": "double_final_on", "title": "Double points at the final",
		"text": "The last race of the season counts twice.",
		"set": {"final_round_multiplier": 2}},
	{"id": "double_final_off", "title": "Equal points at every race",
		"text": "The last race counts the same as the rest.",
		"set": {"final_round_multiplier": 1}},
]


## The rules for next_season, worked out from the current ones.
## Adds "changes" (what to show the player) and "car_effects" (what core/team applies).
static func choose(current: Dictionary, next_season: int, seed_text: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var recent: Array = current.get("recent", []).duplicate()
	var next := {}
	for key: String in ["points_system", "fastest_lap_points", "final_round_multiplier"]:
		next[key] = current.get(key, STARTING_RULES[key])

	var options := TECHNICAL.filter(func(c: Dictionary) -> bool: return not c["id"] in recent)
	var technical: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	recent.append(technical["id"])
	while recent.size() > NO_REPEAT:
		recent.pop_front()
	var changes := [_shown(technical)]

	if next_season % SPORTING_EVERY == 0:
		options = SPORTING.filter(func(c: Dictionary) -> bool:
			return c["set"].keys().any(func(key: String) -> bool: return next[key] != c["set"][key]))
		var sporting: Dictionary = options[rng.randi_range(0, options.size() - 1)]
		next.merge(sporting["set"], true)
		changes.append(_shown(sporting))

	next["recent"] = recent
	next["season"] = next_season
	next["changes"] = changes
	next["car_effects"] = technical["car_effects"].duplicate()
	return next


static func _shown(change: Dictionary) -> Dictionary:
	return {"id": change["id"], "title": change["title"], "text": change["text"]}
