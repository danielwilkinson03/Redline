## Sample data for the calendar. Made up.


static func get_data() -> Dictionary:
	return {
		"title": "Calendar", "subtitle": "Foundry Cup, season 1, week 11",
		"rules": [{"title": "This season: smaller wings", "text": "Every car has less grip, so power counts for more than last year."}],
		"rounds": [
			{"name": "Saltmarsh", "note": "Round 1, week 3", "tip": "Two stops, light rain", "race_id": "r1", "points": SampleWorld.loop("saltmarsh"), "state": "done", "result": "7th"},
			{"name": "High Kiln", "note": "Round 2, week 6", "tip": "Hot, hard on engines", "race_id": "r2", "points": SampleWorld.loop("high_kiln"), "state": "done", "result": "6th"},
			{"name": "Orchard Ring", "note": "Round 3, week 9", "tip": "Easy to pass", "race_id": "r3", "points": SampleWorld.loop("orchard_ring"), "state": "done", "result": "4th"},
			{"name": "Cinder Quay", "note": "Round 4, week 12", "tip": "One stop or two?", "race_id": "r4", "points": SampleWorld.loop("cinder_quay"), "state": "next", "result": "Next"},
			{"name": "Storm Run", "note": "Optional event, week 13, at Glasswater", "tip": "Rain is certain", "points": SampleWorld.loop("glasswater"), "state": "later", "event": true, "open": true},
			{"name": "Glasswater", "note": "Round 5, week 15", "tip": "Rain likely", "race_id": "r5", "points": SampleWorld.loop("glasswater"), "state": "later"},
			{"name": "Saltmarsh by night", "note": "Round 6, week 18", "tip": "Cold tires", "race_id": "r6", "points": SampleWorld.loop("saltmarsh"), "state": "later"},
			{"name": "Kiln Hill sprint", "note": "Round 7, week 21", "tip": "Short, no stops needed", "race_id": "r7", "points": SampleWorld.loop("high_kiln"), "state": "later"},
		],
	}
