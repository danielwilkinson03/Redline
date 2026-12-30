## Sample data for the money screen. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"forecast": {"low": 1_620_000, "expected": 2_150_000, "high": 2_800_000},
		"forecast_note": "Counts wages, bills, sponsors and typical race prizes. The prize for your final place comes on top.",
		"warning": "",
		"weekly": [
			{"label": "Drivers", "amount": -24_000}, {"label": "Staff", "amount": -11_000},
			{"label": "Running the team", "amount": -13_000}, {"label": "Buildings", "amount": -6_000},
		],
		"weekly_total": 54_000,
		"season": [{"label": "Sponsors", "amount": 420_000}, {"label": "Race prizes", "amount": 210_000}, {"label": "Building parts", "amount": -260_000}, {"label": "Wages", "amount": -315_000}],
		"season_total": 55_000,
		"loan": {"owed": 0, "weekly": 23_000, "amount": 500_000, "repay": 575_000, "effect": {"now": 2_340_000, "expected": 2_075_000, "before": 2_150_000}},
	}
