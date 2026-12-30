## Sample data for the calendar. Made up.


static func get_data() -> Dictionary:
	return {
		"title": "Foundry Cup",
		"rules": [{"title": "This season: smaller wings", "text": "Every car has less grip, so power counts for more than last year."}],
		"rounds": [
			{"name": "Saltmarsh", "note": "Round 1. Two stops, light rain", "points": SampleWorld.loop("saltmarsh"), "state": "done", "result": "7th"},
			{"name": "High Kiln", "note": "Round 2. Hot, hard on engines", "points": SampleWorld.loop("high_kiln"), "state": "done", "result": "6th"},
			{"name": "Orchard Ring", "note": "Round 3. Easy to pass", "points": SampleWorld.loop("orchard_ring"), "state": "done", "result": "4th"},
			{"name": "Cinder Quay", "note": "Round 4. One stop or two?", "points": SampleWorld.loop("cinder_quay"), "state": "next", "result": "Next"},
			{"name": "Storm Run", "note": "Optional event, week 12, at Glasswater. Rain is certain", "points": SampleWorld.loop("glasswater"), "state": "later", "event": true, "open": true},
			{"name": "Glasswater", "note": "Round 5. Rain likely", "points": SampleWorld.loop("glasswater"), "state": "later"},
			{"name": "Saltmarsh by night", "note": "Round 6. Cold tires", "points": SampleWorld.loop("saltmarsh"), "state": "later"},
			{"name": "Kiln Hill sprint", "note": "Round 7. Short, no stops needed", "points": SampleWorld.loop("high_kiln"), "state": "later"},
		],
	}
