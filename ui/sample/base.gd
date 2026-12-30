## Sample data for the home base. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"building": null,
		"buildings": [
			{"id": "workshop", "icon": "wrench", "title": "Workshop", "level": 2, "max_level": 5, "now": "Builds one part at a time.", "next": "builds two at once.", "cost": 1_500_000, "time": "4 races"},
			{"id": "simulator", "icon": "monitor", "title": "Simulator", "level": 1, "max_level": 5, "now": "Drivers learn a track before race day.", "next": "a narrower first forecast.", "cost": 700_000, "time": "2 races"},
			{"id": "test_lab", "icon": "lab", "title": "Test lab", "level": 1, "max_level": 5, "now": "Proves a new part in 100 laps.", "next": "proves it in 70.", "cost": 850_000, "time": "3 races"},
			{"id": "academy", "icon": "academy", "title": "Driver academy", "level": 0, "max_level": 5, "now": "Not built yet.", "next": "one young driver to train.", "cost": 2_400_000, "time": "5 races"},
		],
	}
