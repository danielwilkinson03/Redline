## Sample data for the drivers screen. Made up.


static func get_data() -> Dictionary:
	var okafor := {"id": "okafor", "name": "Ines Okafor", "age": 24, "summary": "Best in the rain, weaker on tire care", "helmet": {"shell": "#f6edd8", "trim": "#e0483a", "pattern": 0},
		"speed": 71, "tire_care": 54, "racecraft": 66, "wet": 78, "nerve": 60, "overall": 66, "best_high": 82, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 72 to 82 is possible."}
	var vrel := {"id": "vrel", "name": "Tomas Vrel", "age": 35, "summary": "Gentle on tires, slowing with age", "helmet": {"shell": "#2f6f9f", "trim": "#ffc53d", "pattern": 3},
		"speed": 63, "tire_care": 82, "racecraft": 74, "wet": 49, "nerve": 77, "overall": 69, "best_high": 69, "radio_note": "Right 7 of 9 times", "best_note": "At their best already."}
	okafor.merge({"car": 1, "trust": 72, "trust_word": "Good", "trust_note": "Trust makes a new contract cheaper.", "focus": "tire_care",
		"pay": 420_000, "contract": "Ends this season", "contract_hint": "Other teams can offer from week 17", "no_talks": "", "release": null})
	vrel.merge({"car": 2, "trust": 21, "trust_word": "Low", "trust_note": "Low trust makes a new contract dearer. Below 15, they won't sign again.", "focus": "",
		"pay": 380_000, "contract": "2 more seasons", "contract_hint": "", "no_talks": "",
		"release": {"title": "End it after this season?", "text": "Vrel races on until the season ends, but loses trust in you.", "cost": 190_000, "effect": {"now": 1_650_000, "expected": 1_960_000, "before": 2_150_000}}})
	return {
		"color": SampleWorld.COLOR,
		"money": 1_840_000,
		"training_note": "One skill learns 60% faster, and the others 15% slower. It costs nothing.",
		"drivers": [okafor, vrel],
		"talks": null,
		"market_notes": {"now": "Free to join straight away.", "next": "Deals for next season open in week 13."},
		"market": [
			{"id": "aubrey", "start": "now", "name": "Wren Aubrey", "age": 19, "summary": "Raw, very fast", "helmet": {"shell": "#8be3a8", "trim": "#0a1a15", "pattern": 1}, "speed": 74, "tire_care": 38, "racecraft": 45, "wet": 57, "nerve": 41, "pay": 240_000, "fee": 0,
				"overall": 56, "best_high": 88, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 70 to 88 is possible.", "versus": "Vrel", "change": {"speed": 11, "tire_care": -44, "racecraft": -29, "wet": 8, "nerve": -36}},
			{"id": "marenko", "start": "now", "name": "Elio Marenko", "age": 29, "summary": "Best in the rain", "helmet": {"shell": "#7f8cff", "trim": "#f6edd8", "pattern": 4}, "speed": 66, "tire_care": 61, "racecraft": 68, "wet": 88, "nerve": 70, "pay": 580_000, "fee": 0,
				"overall": 68, "best_high": 74, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 68 to 74 is possible.", "versus": "Vrel", "change": {"speed": 3}},
			{"id": "hollis", "start": "next", "name": "Greer Hollis", "age": 31, "summary": "Hard to pass", "helmet": {"shell": "#ff8fb3", "trim": "#40304f", "pattern": 2}, "speed": 64, "tire_care": 66, "racecraft": 85, "wet": 52, "nerve": 73, "pay": 470_000, "fee": 210_000,
				"overall": 68, "best_high": 70, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 68 to 70 is possible.", "versus": "Vrel", "change": {}},
		],
		"academy": {
			"level": 2, "title": "1 of 1 places taken", "note": "Young drivers learn faster here. A place costs $30k a season.",
			"drivers": [_young("moss", "Ada Moss", true, "Could race for you now")],
			"could_join": [_young("finch", "Leo Finch", false, "Will wait 5 more weeks")],
		},
	}


## Partway through contract talks.
static func get_talks() -> Dictionary:
	var d := get_data()
	d.talks = {
		"driver": d.market[1], "message": "Elio Marenko turned it down.",
		"starts": [{"id": "now", "title": "Now"}, {"id": "next", "title": "Next season", "enabled": false}], "start": "now",
		"seats": [{"id": "okafor", "title": "Okafor"}, {"id": "vrel", "title": "Vrel"}], "replaces": "vrel",
		"seasons": 2, "lead": false, "lead_note": "Number one status makes them 10% cheaper, but ordering them to let the other car by costs twice the trust.",
		"offers": [
			{"id": "1.0", "title": "$580k", "note": "What they ask. Certain to be accepted"},
			{"id": "0.95", "title": "$551k", "note": "About 4 in 10 say yes"},
			{"id": "0.9", "title": "$522k", "note": "About 3 in 10 say yes"},
		],
		"share": "1.0", "odds": "Certain to be accepted", "tries_note": "2 more refusals and they end talks for 5 weeks.",
		"changes": [["Your team on paper", "6th", "5th", 1]],
		"costs": [{"label": "Paid now to Vrel", "amount": 190_000}],
		"effect": {"now": 1_650_000, "expected": 1_840_000, "before": 2_150_000}, "refusal": "",
	}
	return d


static func _young(id: String, name: String, joined: bool, line: String) -> Dictionary:
	return {"id": id, "name": name, "age": 18, "summary": "Hard to pass, weaker on speed", "helmet": {"shell": "#ffc53d", "trim": "#2f6f9f", "pattern": 2},
		"speed": 34, "tire_care": 40, "racecraft": 47, "wet": 38, "nerve": 41, "overall": 38, "best_high": 74, "radio_note": "Right 7 of 9 times", "best_note": "Your scouts think 58 to 74 is possible.",
		"joined": joined, "line": line, "no_talks": "", "start": "now", "focus": "", "blocked": "" if joined else "The academy is full",
		"effect": {"now": 1_840_000, "expected": 2_132_000, "before": 2_150_000},
		"release": {"title": "Let them go?", "text": "They leave straight away, and any team can sign them.", "cost": 0, "effect": {"now": 1_840_000, "expected": 2_168_000, "before": 2_150_000}} if joined else null}
