## Sample messages. Made up.


static func get_data() -> Dictionary:
	return {
		"subtitle": "Season 1, week 9",
		"items": [
			{"id": "dilemma", "part": "asks", "kind": "fan", "from": "The supporters' club", "title": "Rained out", "text": "\"Our stand flooded and nobody will refund us. We came for your team. Could you help?\"",
				"options": [{"id": "0", "title": "Pay for their tickets.", "note": "Costs money, fans like it."}, {"id": "1", "title": "Point them to the organizers.", "note": "Fans dislike it."}]},
			{"id": "contract_okafor", "part": "asks", "from": "Team office", "title": "Contract ending", "text": "Ines Okafor's contract ends this season.",
				"options": [{"id": "talk", "title": "See drivers"}, {"id": "wait", "title": "Not now"}]},
			{"id": "notice", "part": "asks", "from": "Redline", "title": "Saved game", "text": "One of your recent saves was damaged. The last few moments may be missing.", "options": []},
			{"id": "12", "part": "new", "from": "Headquarters", "title": "The builders have finished", "when": "season 1, week 9", "text": "The simulator is now level 2.", "options": []},
			{"id": "11", "part": "old", "from": "Paddock news", "title": "A rival signs a driver", "when": "season 1, week 6", "text": "Rafe Quill has signed with Cobalt Row.", "options": []},
		],
	}
