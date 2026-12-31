## Sample data for the car screen. Made up.
## `gain` is what the budget being tried should add in a month. `effect` is what money_effect() shows.


static func get_data() -> Dictionary:
	return {
		"color": SampleWorld.COLOR,
		"money": 1_840_000,
		"car": {
			"power": {"value": 58, "rivals": 62, "gain": 0.8}, "grip": {"value": 66, "rivals": 60, "gain": 0.6},
			"cooling": {"value": 47, "rivals": 55, "gain": 1.1}, "reliability": {"value": 71, "rivals": 64, "gain": 0.4},
		},
		"monthly": 150_000, "usual": 150_000, "can_lower": true, "can_raise": true, "stopped": false, "changed": true,
		"departments": [
			_department("aero", "grip", "Aerodynamics", 35, 52_500, "Petra Lund", "Wind tunnel level 2", ["grip"]),
			_department("design", "power", "Design", 40, 60_000, "Ivo Hartnell", "Design studio level 1", ["power"]),
			_department("manufacturing", "wrench", "Manufacturing", 25, 37_500, "Nobody runs it", "Factory level 0", ["cooling", "reliability"]),
		],
		"effect": {"now": 1_840_000, "expected": 2_020_000, "before": 2_150_000},
	}


static func _department(id: String, icon: String, title: String, share: int, spend: int, engineer: String, note: String, areas: Array) -> Dictionary:
	return {"id": id, "icon": icon, "engineer_id": "" if engineer.begins_with("Nobody") else engineer, "title": title, "share": share, "spend": spend, "engineer": engineer, "note": note, "areas": areas,
		"can_lower": true, "can_raise": true}
