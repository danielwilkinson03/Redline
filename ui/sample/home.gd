## Sample data for the team home. Made up.


static func get_data() -> Dictionary:
	return {
		"team": "Kestrel Works",
		"color": SampleWorld.COLOR,
		"money": 1_840_000,
		"next_race": {"name": "Cinder Quay", "series": "Foundry Cup", "round": 4, "rounds": 10, "points": SampleWorld.loop("cinder_quay"),
			"problem": "One stop and two stops take almost the same time here. Traffic will decide it."},
		"inbox": [
			{"id": "contract_okafor", "title": "Ines Okafor wants to talk", "text": "Two other teams have asked about next season. Ines would like an answer before the race.",
				"options": [{"id": "talk", "title": "Open talks"}, {"id": "wait", "title": "Ask to wait"}]},
			{"id": "part", "title": "New front wing is ready", "text": "", "options": []},
		],
		"next_step": {"title": "Go to Cinder Quay", "note": "Race week"},
		"season": {"headline": "Up to 4th of 6 teams", "places": [6, 5, 4], "teams": 6},
		"goal": {"title": "Promotion", "now": "11 points short", "value": 0.62, "note": "The top two teams move up to the Meridian Series."},
	}
