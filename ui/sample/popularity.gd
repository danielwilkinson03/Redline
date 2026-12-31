## Sample data for the popularity page. Made up.


static func get_data() -> Dictionary:
	return {
		"subtitle": "Kestrel Works", "badge": {"shape": "hexagon", "mark": "gear"}, "value": 52, "rank": "4th most popular of 10 teams in the Foundry Cup",
		"posts": [
			{"kind": "fan", "from": "@gravel_trap_gail", "text": "3rd for Ines Okafor. We'll take that all day long.", "good": true, "when": "This week"},
			{"kind": "press", "from": "The Paddock Lantern", "text": "Tidy stops, clear thinking: 3rd was no accident for Kestrel Works.", "good": true, "when": "This week"},
			{"kind": "sponsor", "from": "Voltane Batteries", "text": "Not the afternoon we paid for, but there's always the next one.", "good": false, "when": "Season 1, week 6"},
		],
	}
