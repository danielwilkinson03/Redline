## Sample data for the young drivers screen. Made up. `talks` is as on the drivers screen.


static func get_data() -> Dictionary:
	return {
		"color": SampleWorld.COLOR, "money": 1_840_000, "talks": null,
		"training_note": "One skill learns 60% faster, and the others 15% slower. It costs nothing.",
		"academy": {
			"level": 2, "title": "1 of 1 places taken", "note": "They learn 60% faster here, and only your team can sign them. A place costs $30k a season.",
			"drivers": [_young("moss", "Ada Moss", true, "In your academy")],
			"could_join": [_young("finch", "Leo Finch", false, "Found by your academy. Will wait 5 more weeks")],
		},
	}


## Before the academy is built.
static func get_none() -> Dictionary:
	var d := get_data()
	d.academy = {"level": 0, "title": "No academy yet", "drivers": [], "could_join": [],
		"note": "Build one at your headquarters to find young drivers before anyone else and train them for a race seat."}
	return d


static func _young(id: String, name: String, joined: bool, line: String) -> Dictionary:
	return {"id": id, "name": name, "age": 18, "summary": "Hard to pass, weaker on speed",
		"speed": 34, "tire_care": 40, "racecraft": 47, "wet": 38, "nerve": 41, "overall": 38, "best_high": 74, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 58 to 74 is possible.",
		"joined": joined, "line": line, "no_talks": "", "start": "now", "focus": "", "blocked": "" if joined else "The academy is full",
		"effect": {"now": 1_840_000, "expected": 2_132_000, "before": 2_150_000},
		"release": {"title": "Let them go?", "text": "They leave straight away, and any team can sign them.", "cost": 0, "effect": {"now": 1_840_000, "expected": 2_168_000, "before": 2_150_000}} if joined else null}
